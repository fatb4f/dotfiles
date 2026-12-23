"""Append-only SHA-256 workflow history ledger and pydantic-graph FSM for Antigravity hooks."""

from __future__ import annotations

from collections import Counter
from collections.abc import Callable
from contextlib import contextmanager
from dataclasses import dataclass
import fcntl
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import subprocess
import tempfile
import time
from typing import Any, Literal

from pydantic import BaseModel, Field
from pydantic_graph import Graph, GraphBuilder, StepContext

from host_admin.modules.hooks_protocol import StepVerdict, is_gated_command

SCHEMA_VERSION = "host.hooks-state/v1"
POLICY_DIGEST = "sha256:" + hashlib.sha256(b"host.hooks.workflow-gate/v1").hexdigest()
UNAVAILABLE_FINGERPRINT = "sha256:" + ("0" * 64)
HISTORY_FILENAME = "workflow_history.json"
LOCK_FILENAME = "workflow_history.lock"
TOOLING_CUE = "0.18.1"
TOOLING_UV = "0.14.0"
METRIC_NAME = "host.hooks.evaluations"
METRIC_UNIT = "{evaluation}"

NodeName = Literal[
    "LintNode",
    "PreCommitNode",
    "PRNode",
    "ReviewLoopNode",
    "MergeGateNode",
    "PruneNode",
    "End",
]

GateName = Literal["lint", "precommit", "pr", "review", "merge", "prune"]

_LINT_RE = re.compile(r"\b(?:cue\s+fmt|ruff\s+check|stylua\s+--check|selene|lint)\b")
_PRECOMMIT_RE = re.compile(
    r"\b(?:pre-commit\s+run|cue\s+vet\b|pytest\b|tree/check\.py\b|deploy\.py\s+--check\b)"
)
_COMMIT_RE = re.compile(r"\bgit\s+commit\b")
_PUSH_MAIN_RE = re.compile(r"\bgit\s+push\b.*\b(?:origin\s+)?(?:HEAD:)?(?:refs/heads/)?main\b")
_PR_CREATE_RE = re.compile(r"\bgh\s+pr\s+create\b")
_REVIEW_APPROVE_RE = re.compile(r"\bgh\s+pr\s+review\b.*--approve\b|\breview-approve\b")
_MERGE_RE = re.compile(r"\bgh\s+pr\s+merge\b")
_PRUNE_RE = re.compile(r"\bgit\s+branch\s+-[dD]\b|\bgit\s+worktree\s+remove\b|\bgit\s+pull\b")
_EDIT_TOOLS = frozenset({"write_file", "edit_file"})


def _canonical_json(obj: Any) -> str:
    return json.dumps(obj, sort_keys=True, separators=(",", ":"), ensure_ascii=True)


def compute_digest(obj: Any) -> str:
    """Return sha256:<hex> digest over canonical JSON representation."""
    return "sha256:" + hashlib.sha256(_canonical_json(obj).encode("utf-8")).hexdigest()


def compute_entry_digest(sequence: int, parent: str | None, sample: dict[str, Any]) -> str:
    """Compute the chained SHA-256 digest for a #History #Entry."""
    return compute_digest({"sequence": sequence, "parent": parent, "sample": sample})


def compute_repo_fingerprint(cwd: str, timeout_s: float = 1.5) -> str:
    """Compute a SHA-256 fingerprint over HEAD and git status --porcelain.

    Returns an empty string on failure so gate checks fail closed.
    """
    try:
        head = subprocess.run(
            ["git", "rev-parse", "HEAD"],
            cwd=cwd,
            text=True,
            capture_output=True,
            check=True,
            timeout=timeout_s,
        ).stdout.strip()
        status = subprocess.run(
            ["git", "status", "--porcelain", "-z"],
            cwd=cwd,
            capture_output=True,
            check=True,
            timeout=timeout_s,
        ).stdout
    except (OSError, subprocess.SubprocessError):
        return ""
    digest = hashlib.sha256()
    digest.update(head.encode("utf-8"))
    digest.update(b"\0")
    digest.update(status)
    return f"sha256:{digest.hexdigest()}"


def _head_revision(cwd: str, timeout_s: float = 1.5) -> str | None:
    try:
        head = subprocess.run(
            ["git", "rev-parse", "HEAD"],
            cwd=cwd,
            text=True,
            capture_output=True,
            check=True,
            timeout=timeout_s,
        ).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return None
    if re.fullmatch(r"[0-9a-f]{40}", head):
        return head
    return None


def default_pr_resolver(cwd: str, timeout_s: float = 2.0) -> int | None:
    """Resolve the current branch's PR number via `gh pr view --json number`."""
    try:
        proc = subprocess.run(
            ["gh", "pr", "view", "--json", "number"],
            cwd=cwd,
            text=True,
            capture_output=True,
            check=True,
            timeout=timeout_s,
        )
        data = json.loads(proc.stdout)
        num = data.get("number")
        if isinstance(num, int) and not isinstance(num, bool) and num > 0:
            return num
    except (OSError, subprocess.SubprocessError, ValueError, TypeError):
        return None
    return None


def _default_clock_ms() -> int:
    return int(time.time() * 1000)


class RepoState(BaseModel):
    """Derived mutable snapshot reconstructed from the latest #History entry."""

    branch: str | None = None
    pr_number: int | None = None
    lint_ok: bool = False
    precommit_ok: bool = False
    review_approved: bool = False
    merged: bool = False
    pruned: bool = False
    verified_fingerprint: str = ""
    last_edit_step: int = 0
    last_command: str | None = None
    current_node: NodeName = "LintNode"
    updated_at: int = 0
    schema_version: str = Field(default=SCHEMA_VERSION)


@dataclass(frozen=True, slots=True)
class StepInput:
    """Normalized single-step transition event fed into the pydantic-graph FSM."""

    event: Literal["PreToolUse", "PostToolUse"]
    tool_name: str
    command: str = ""
    error: str | None = None
    fingerprint: str = ""
    pr_number: int | None = None
    sequence: int = 1
    now_ms: int = 0


@dataclass(slots=True)
class WorkflowDeps:
    """Dependencies passed into pydantic-graph node execution."""

    step: StepInput
    gate: GateName = "lint"
    decision: Literal["allow", "deny"] = "allow"
    reason: str | None = None
    regressed: bool = False


def _regress_state(state: RepoState, sequence: int, now_ms: int, command: str | None) -> RepoState:
    """Reset verification gates while preserving pr_number across review edits."""
    return state.model_copy(
        update={
            "lint_ok": False,
            "precommit_ok": False,
            "review_approved": False,
            "verified_fingerprint": "",
            "last_edit_step": sequence,
            "last_command": command,
            "current_node": "LintNode",
            "updated_at": now_ms,
        }
    )


def _advance_post_tool(state: RepoState, deps: WorkflowDeps) -> RepoState:
    step = deps.step
    cmd = step.command

    if step.tool_name in _EDIT_TOOLS:
        deps.gate = "lint"
        deps.decision = "allow"
        deps.regressed = True
        return _regress_state(state, step.sequence, step.now_ms, step.tool_name)

    if step.tool_name != "run_command":
        deps.decision = "allow"
        return state

    if _LINT_RE.search(cmd):
        deps.gate = "lint"
        if step.error is not None:
            deps.decision = "deny"
            deps.reason = "lint failed"
            return state
        if not step.fingerprint:
            deps.decision = "deny"
            deps.reason = "repository fingerprint unavailable"
            return state
        deps.decision = "allow"
        return state.model_copy(
            update={
                "lint_ok": True,
                "verified_fingerprint": step.fingerprint,
                "last_command": cmd,
                "current_node": "PreCommitNode",
                "updated_at": step.now_ms,
            }
        )

    if _PRECOMMIT_RE.search(cmd):
        deps.gate = "precommit"
        if step.error is not None:
            deps.decision = "deny"
            deps.reason = "pre-commit failed"
            return state
        if not step.fingerprint:
            deps.decision = "deny"
            deps.reason = "repository fingerprint unavailable"
            return state
        next_node: NodeName = "ReviewLoopNode" if state.pr_number is not None else "PRNode"
        deps.decision = "allow"
        return state.model_copy(
            update={
                "precommit_ok": True,
                "verified_fingerprint": step.fingerprint,
                "last_command": cmd,
                "current_node": next_node,
                "updated_at": step.now_ms,
            }
        )

    if _PR_CREATE_RE.search(cmd):
        deps.gate = "pr"
        if step.error is not None:
            deps.decision = "deny"
            deps.reason = "gh pr create failed"
            return state
        deps.decision = "allow"
        return state.model_copy(
            update={
                "pr_number": step.pr_number if step.pr_number is not None else state.pr_number,
                "last_command": cmd,
                "current_node": "ReviewLoopNode",
                "updated_at": step.now_ms,
            }
        )

    if _REVIEW_APPROVE_RE.search(cmd):
        deps.gate = "review"
        if step.error is not None:
            deps.decision = "deny"
            deps.reason = "review approval failed"
            return state
        deps.decision = "allow"
        return state.model_copy(
            update={
                "review_approved": True,
                "last_command": cmd,
                "current_node": "MergeGateNode",
                "updated_at": step.now_ms,
            }
        )

    if _MERGE_RE.search(cmd):
        deps.gate = "merge"
        if step.error is not None:
            deps.decision = "deny"
            deps.reason = "gh pr merge failed"
            return state
        deps.decision = "allow"
        return state.model_copy(
            update={
                "merged": True,
                "last_command": cmd,
                "current_node": "PruneNode",
                "updated_at": step.now_ms,
            }
        )

    if _PRUNE_RE.search(cmd):
        deps.gate = "prune"
        if step.error is not None:
            deps.decision = "deny"
            deps.reason = "cleanup failed"
            return state
        deps.decision = "allow"
        return state.model_copy(
            update={
                "pruned": True,
                "last_command": cmd,
                "current_node": "End",
                "updated_at": step.now_ms,
            }
        )

    deps.decision = "allow"
    return state


def _evaluate_pre_tool(state: RepoState, deps: WorkflowDeps) -> RepoState:
    step = deps.step
    cmd = step.command

    if step.tool_name != "run_command" or not is_gated_command(cmd):
        deps.decision = "allow"
        return state

    if _MERGE_RE.search(cmd) or _PUSH_MAIN_RE.search(cmd):
        deps.gate = "merge"
        if not step.fingerprint:
            deps.decision = "deny"
            deps.reason = "repository fingerprint unavailable"
            return state
        if state.verified_fingerprint and step.fingerprint != state.verified_fingerprint:
            deps.decision = "deny"
            deps.reason = "fingerprint drift detected; re-run lint and pre-commit"
            deps.regressed = True
            return _regress_state(state, step.sequence, step.now_ms, cmd)
        if not state.lint_ok:
            deps.decision = "deny"
            deps.reason = "merge blocked: lint gate has not passed"
            return state
        if not state.precommit_ok:
            deps.decision = "deny"
            deps.reason = "merge blocked: pre-commit gate has not passed"
            return state
        if not state.review_approved:
            deps.decision = "deny"
            deps.reason = "merge blocked: review approval required"
            return state
        if step.fingerprint != state.verified_fingerprint:
            deps.decision = "deny"
            deps.reason = "merge blocked: repository fingerprint not verified"
            return state
        deps.decision = "allow"
        return state

    if _COMMIT_RE.search(cmd):
        deps.gate = "precommit"
        if not step.fingerprint:
            deps.decision = "deny"
            deps.reason = "repository fingerprint unavailable"
            return state
        if state.verified_fingerprint and step.fingerprint != state.verified_fingerprint:
            deps.decision = "deny"
            deps.reason = "fingerprint drift detected; re-run lint and pre-commit"
            deps.regressed = True
            return _regress_state(state, step.sequence, step.now_ms, cmd)
        if not state.lint_ok:
            deps.decision = "deny"
            deps.reason = "commit blocked: lint gate has not passed"
            return state
        if not state.precommit_ok:
            deps.decision = "deny"
            deps.reason = "commit blocked: pre-commit gate has not passed"
            return state
        if step.fingerprint != state.verified_fingerprint:
            deps.decision = "deny"
            deps.reason = "commit blocked: repository fingerprint not verified"
            return state
        deps.decision = "allow"
        return state

    deps.decision = "allow"
    return state


def _execute_step(ctx: StepContext[RepoState, WorkflowDeps, RepoState]) -> RepoState:
    if ctx.deps.step.event == "PreToolUse":
        return _evaluate_pre_tool(ctx.state, ctx.deps)
    return _advance_post_tool(ctx.state, ctx.deps)


def _build_workflow_graph() -> Graph[RepoState, WorkflowDeps, RepoState, RepoState]:
    gb = GraphBuilder(
        name="host_hooks_workflow",
        state_type=RepoState,
        deps_type=WorkflowDeps,
        input_type=RepoState,
        output_type=RepoState,
        auto_instrument=False,
    )

    @gb.step(node_id="LintNode")
    async def lint_node(ctx: StepContext[RepoState, WorkflowDeps, RepoState]) -> RepoState:
        return _execute_step(ctx)

    @gb.step(node_id="PreCommitNode")
    async def precommit_node(ctx: StepContext[RepoState, WorkflowDeps, RepoState]) -> RepoState:
        return _execute_step(ctx)

    @gb.step(node_id="PRNode")
    async def pr_node(ctx: StepContext[RepoState, WorkflowDeps, RepoState]) -> RepoState:
        return _execute_step(ctx)

    @gb.step(node_id="ReviewLoopNode")
    async def review_loop_node(ctx: StepContext[RepoState, WorkflowDeps, RepoState]) -> RepoState:
        return _execute_step(ctx)

    @gb.step(node_id="MergeGateNode")
    async def merge_gate_node(ctx: StepContext[RepoState, WorkflowDeps, RepoState]) -> RepoState:
        return _execute_step(ctx)

    @gb.step(node_id="PruneNode")
    async def prune_node(ctx: StepContext[RepoState, WorkflowDeps, RepoState]) -> RepoState:
        return _execute_step(ctx)

    @gb.step(node_id="RouteNode")
    async def route_node(ctx: StepContext[RepoState, WorkflowDeps, RepoState]) -> str:
        return ctx.state.current_node

    gb.add(
        gb.edge_from(gb.start_node).to(route_node),
        gb.edge_from(route_node).to(
            gb.decision()
            .branch(gb.match(str, matches=lambda s: s == "LintNode").to(lint_node))
            .branch(gb.match(str, matches=lambda s: s == "PreCommitNode").to(precommit_node))
            .branch(gb.match(str, matches=lambda s: s == "PRNode").to(pr_node))
            .branch(gb.match(str, matches=lambda s: s == "ReviewLoopNode").to(review_loop_node))
            .branch(gb.match(str, matches=lambda s: s == "MergeGateNode").to(merge_gate_node))
            .branch(gb.match(str, matches=lambda s: s == "PruneNode").to(prune_node))
            .branch(gb.match(str, matches=lambda s: s == "End").to(prune_node))
        ),
        gb.edge_from(
            lint_node,
            precommit_node,
            pr_node,
            review_loop_node,
            merge_gate_node,
            prune_node,
        ).to(gb.end_node),
    )
    return gb.build()


workflow_graph: Graph[RepoState, WorkflowDeps, RepoState, RepoState] = _build_workflow_graph()


def derive_state(history: dict[str, Any]) -> RepoState:
    """Reconstruct RepoState from an append-only #History ledger."""
    entries = history.get("entries")
    if not isinstance(entries, list) or not entries:
        return RepoState()
    state = RepoState()
    for entry in entries:
        if not isinstance(entry, dict):
            continue
        sample = entry.get("sample") or {}
        obs = sample.get("observation") or {}
        seq = entry.get("sequence", 0)
        obs_fp = obs.get("repoFingerprint", "")
        verified_fp = ""
        if obs_fp and obs_fp != UNAVAILABLE_FINGERPRINT:
            verified_fp = obs_fp
        lint_ok = bool(obs.get("lintOk", False))
        precommit_ok = bool(obs.get("precommitOk", False))
        review_approved = bool(obs.get("reviewApproved", False))
        merged = bool(obs.get("merged", False))
        pruned = bool(obs.get("pruned", False))
        pr_number = obs.get("prNumber")
        if pr_number is not None and (not isinstance(pr_number, int) or isinstance(pr_number, bool)):
            pr_number = None
        if pruned:
            node: NodeName = "End"
        elif merged:
            node = "PruneNode"
        elif review_approved:
            node = "MergeGateNode"
        elif lint_ok and precommit_ok and pr_number is not None:
            node = "ReviewLoopNode"
        elif lint_ok and precommit_ok:
            node = "PRNode"
        elif lint_ok:
            node = "PreCommitNode"
        else:
            node = "LintNode"
        state = RepoState(
            pr_number=pr_number,
            lint_ok=lint_ok,
            precommit_ok=precommit_ok,
            review_approved=review_approved,
            merged=merged,
            pruned=pruned,
            verified_fingerprint=verified_fp if (lint_ok or precommit_ok) else "",
            last_edit_step=seq if not (lint_ok or precommit_ok or review_approved) else state.last_edit_step,
            current_node=node,
            updated_at=int(sample.get("evaluatedAt", 0)),
        )
    return state


def verify_history(history: dict[str, Any]) -> list[str]:
    """Validate append-only SHA-256 chain invariants from monotonic.cue."""
    errors: list[str] = []
    entries = history.get("entries")
    if not isinstance(entries, list) or not entries:
        return ["history must contain at least one entry"]
    first_sample = entries[0].get("sample") or {}
    first_policy = first_sample.get("policyDigest")
    first_conv = first_sample.get("conversationId")
    prev_digest: str | None = None
    prev_ts: int | None = None
    for idx, entry in enumerate(entries):
        if not isinstance(entry, dict):
            errors.append(f"entry[{idx}] is not an object")
            continue
        seq = entry.get("sequence")
        if seq != idx + 1:
            errors.append(f"entry[{idx}] sequence mismatch: {seq} != {idx + 1}")
        parent = entry.get("parent")
        if idx == 0:
            if parent is not None:
                errors.append("entry[0] parent must be null")
        elif parent != prev_digest:
            errors.append(f"entry[{idx}] broken parent link")
        sample = entry.get("sample")
        if not isinstance(sample, dict):
            errors.append(f"entry[{idx}] missing sample")
            continue
        if sample.get("policyDigest") != first_policy:
            errors.append(f"entry[{idx}] policyDigest changed")
        if sample.get("conversationId") != first_conv:
            errors.append(f"entry[{idx}] conversationId changed")
        ts = sample.get("evaluatedAt")
        if not isinstance(ts, int) or isinstance(ts, bool):
            errors.append(f"entry[{idx}] invalid evaluatedAt")
        elif prev_ts is not None and not (prev_ts < ts):
            errors.append(f"entry[{idx}] evaluatedAt not strictly increasing: {prev_ts} >= {ts}")
        prev_ts = ts if isinstance(ts, int) and not isinstance(ts, bool) else prev_ts
        expected_digest = compute_entry_digest(seq if isinstance(seq, int) else -1, parent, sample)
        actual_digest = entry.get("digest")
        if actual_digest != expected_digest:
            errors.append(f"entry[{idx}] digest mismatch")
        prev_digest = actual_digest if isinstance(actual_digest, str) else None
    return errors


def project_metrics(history: dict[str, Any]) -> dict[str, Any]:
    """Project bounded host.hooks.evaluations counters matching telemetry.cue."""
    counts: Counter[tuple[str, str, str]] = Counter()
    entries = history.get("entries")
    if isinstance(entries, list):
        for entry in entries:
            if not isinstance(entry, dict):
                continue
            obs = (entry.get("sample") or {}).get("observation") or {}
            gate = obs.get("gate")
            event = obs.get("event")
            decision = obs.get("decision")
            if isinstance(gate, str) and isinstance(event, str) and isinstance(decision, str):
                counts[(gate, event, decision)] += 1
    points = [
        {
            "attributes": {
                "host.hooks.gate": gate,
                "host.hooks.event": event,
                "host.hooks.decision": decision,
            },
            "value": value,
        }
        for (gate, event, decision), value in sorted(counts.items())
    ]
    return {"name": METRIC_NAME, "unit": METRIC_UNIT, "points": points}


def _atomic_write_json(path: Path, data: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    raw = (json.dumps(data, indent=2, sort_keys=True) + "\n").encode("utf-8")
    fd, tmp_name = tempfile.mkstemp(prefix=".workflow_history.", suffix=".tmp", dir=path.parent)
    tmp_path = Path(tmp_name)
    try:
        with os.fdopen(fd, "wb") as handle:
            handle.write(raw)
            handle.flush()
            os.fsync(handle.fileno())
        os.replace(tmp_path, path)
    except Exception:
        try:
            tmp_path.unlink(missing_ok=True)
        except OSError:
            pass
        raise


@contextmanager
def _history_lock(artifact_dir: Path):
    artifact_dir.mkdir(parents=True, exist_ok=True)
    lock_path = artifact_dir / LOCK_FILENAME
    fd = os.open(lock_path, os.O_CREAT | os.O_RDWR, 0o600)
    try:
        fcntl.flock(fd, fcntl.LOCK_EX)
        yield
    finally:
        try:
            fcntl.flock(fd, fcntl.LOCK_UN)
        finally:
            os.close(fd)


def _load_history(path: Path) -> dict[str, Any]:
    if not path.is_file():
        return {"entries": []}
    data = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(data, dict) or not isinstance(data.get("entries"), list):
        raise ValueError("corrupt workflow_history.json")
    return data


def _append_entry(
    history: dict[str, Any],
    *,
    conversation_id: str,
    policy_digest: str,
    now_ms: int,
    gate: GateName,
    event: Literal["PreToolUse", "PostToolUse"],
    decision: Literal["allow", "deny"],
    repo_fingerprint: str,
    head_revision: str | None,
    state: RepoState,
    witness_payload: dict[str, Any],
) -> dict[str, Any]:
    entries = history["entries"]
    sequence = len(entries) + 1
    parent: str | None = entries[-1]["digest"] if entries else None
    last_ts = int(entries[-1]["sample"]["evaluatedAt"]) if entries else -1
    evaluated_at = max(now_ms, last_ts + 1)
    observed_at = min(now_ms, evaluated_at)
    obs_fp = repo_fingerprint if re.fullmatch(r"sha256:[0-9a-f]{64}", repo_fingerprint) else UNAVAILABLE_FINGERPRINT
    observation: dict[str, Any] = {
        "gate": gate,
        "event": event,
        "decision": decision,
        "repoFingerprint": obs_fp,
        "headRevision": head_revision,
        "lintOk": state.lint_ok,
        "precommitOk": state.precommit_ok,
        "prNumber": state.pr_number,
        "reviewApproved": state.review_approved,
        "merged": state.merged,
        "pruned": state.pruned,
        "observedAt": observed_at,
        "witness": compute_digest(witness_payload),
    }
    sample: dict[str, Any] = {
        "conversationId": conversation_id,
        "policyDigest": policy_digest,
        "tooling": {
            "cue": TOOLING_CUE,
            "uv": TOOLING_UV,
            "python": platform.python_version(),
        },
        "evaluatedAt": evaluated_at,
        "observation": observation,
    }
    digest = compute_entry_digest(sequence, parent, sample)
    entries.append(
        {
            "sequence": sequence,
            "parent": parent,
            "sample": sample,
            "digest": digest,
        }
    )
    return history


class HookStateHandler:
    """Stateful StepHandler backed by a flock-guarded #History ledger and pydantic-graph FSM."""

    def __init__(
        self,
        *,
        fingerprint_fn: Callable[[str], str] | None = None,
        pr_resolver: Callable[[str], int | None] | None = None,
        head_fn: Callable[[str], str | None] | None = None,
        clock_ms: Callable[[], int] | None = None,
        policy_digest: str = POLICY_DIGEST,
        default_artifact_dir: str | Path | None = None,
    ) -> None:
        self._fingerprint_fn = compute_repo_fingerprint if fingerprint_fn is None else fingerprint_fn
        self._pr_resolver = default_pr_resolver if pr_resolver is None else pr_resolver
        self._head_fn = _head_revision if head_fn is None else head_fn
        self._clock_ms = _default_clock_ms if clock_ms is None else clock_ms
        self._policy_digest = policy_digest
        self._default_artifact_dir = Path(default_artifact_dir) if default_artifact_dir else None

    def _artifact_dir(self, payload: dict[str, Any]) -> Path:
        raw = payload.get("artifactDirectoryPath")
        if isinstance(raw, str) and raw.strip():
            return Path(raw)
        if self._default_artifact_dir is not None:
            return self._default_artifact_dir
        raise ValueError("missing artifactDirectoryPath for workflow history")

    def _workspace_cwd(self, payload: dict[str, Any]) -> str:
        paths = payload.get("workspacePaths")
        if isinstance(paths, list) and paths and isinstance(paths[0], str) and paths[0]:
            return paths[0]
        return os.getcwd()

    def _conversation_id(self, payload: dict[str, Any]) -> str:
        raw = payload.get("conversationId")
        if isinstance(raw, str) and raw.strip():
            return raw.strip()
        return "unknown"

    def _run_step(
        self,
        event: Literal["PreToolUse", "PostToolUse"],
        payload: dict[str, Any],
    ) -> tuple[StepVerdict, RepoState]:
        tool_call = payload.get("toolCall") if isinstance(payload.get("toolCall"), dict) else {}
        tool_name = tool_call.get("name") if isinstance(tool_call.get("name"), str) else ""
        args = tool_call.get("args") if isinstance(tool_call.get("args"), dict) else {}
        command = args.get("CommandLine") if isinstance(args.get("CommandLine"), str) else ""
        raw_err = payload.get("error")
        error = raw_err if isinstance(raw_err, str) and raw_err.strip() else None
        cwd = self._workspace_cwd(payload)
        artifact_dir = self._artifact_dir(payload)
        history_path = artifact_dir / HISTORY_FILENAME
        conv_id = self._conversation_id(payload)

        needs_fp = tool_name == "run_command" and is_gated_command(command)
        fingerprint = self._fingerprint_fn(cwd) if needs_fp else ""
        head_rev = self._head_fn(cwd) if needs_fp else None
        pr_number: int | None = None
        if event == "PostToolUse" and tool_name == "run_command" and error is None and _PR_CREATE_RE.search(command):
            pr_number = self._pr_resolver(cwd)

        with _history_lock(artifact_dir):
            history = _load_history(history_path)
            if history["entries"]:
                errors = verify_history(history)
                if errors:
                    raise ValueError(f"corrupt workflow history: {errors[0]}")
            state = derive_state(history)
            now_ms = self._clock_ms()
            sequence = len(history["entries"]) + 1
            step = StepInput(
                event=event,
                tool_name=tool_name,
                command=command,
                error=error,
                fingerprint=fingerprint,
                pr_number=pr_number,
                sequence=sequence,
                now_ms=now_ms,
            )
            deps = WorkflowDeps(step=step)
            new_state = workflow_graph.run_sync(state=state, deps=deps, inputs=state)
            _append_entry(
                history,
                conversation_id=conv_id,
                policy_digest=self._policy_digest,
                now_ms=now_ms,
                gate=deps.gate,
                event=event,
                decision=deps.decision,
                repo_fingerprint=fingerprint or new_state.verified_fingerprint or UNAVAILABLE_FINGERPRINT,
                head_revision=head_rev,
                state=new_state,
                witness_payload={
                    "event": event,
                    "tool": tool_name,
                    "command": command,
                    "error": error,
                    "node": new_state.current_node,
                    "regressed": deps.regressed,
                },
            )
            _atomic_write_json(history_path, history)
            return StepVerdict(decision=deps.decision, reason=deps.reason, gate=deps.gate), new_state

    def handle_pre_tool_use(self, payload: dict[str, Any]) -> StepVerdict:
        verdict, _ = self._run_step("PreToolUse", payload)
        return verdict

    def handle_post_tool_use(self, payload: dict[str, Any]) -> dict[str, Any]:
        self._run_step("PostToolUse", payload)
        return {}
