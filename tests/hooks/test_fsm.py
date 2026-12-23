"""Tests for the append-only #History ledger and pydantic-graph FSM (M4.3)."""

from __future__ import annotations

from concurrent.futures import ProcessPoolExecutor
import json
from pathlib import Path
from typing import Any

import pytest

from host_admin.modules.hooks_state import (
    HISTORY_FILENAME,
    HookStateHandler,
    POLICY_DIGEST,
    derive_state,
    project_metrics,
    verify_history,
)

FP_A = "sha256:" + "a" * 64
FP_B = "sha256:" + "b" * 64
HEAD_1 = "1" * 40


def _payload(
    artifact_dir: Path,
    *,
    tool: str = "run_command",
    command: str = "",
    error: str | None = None,
    conv_id: str = "conv-test",
    cwd: Path | None = None,
) -> dict[str, Any]:
    args = {"CommandLine": command} if tool == "run_command" else {"Path": "src/example.py"}
    data: dict[str, Any] = {
        "conversationId": conv_id,
        "artifactDirectoryPath": str(artifact_dir),
        "workspacePaths": [str(cwd or artifact_dir)],
        "toolCall": {"name": tool, "args": args},
    }
    if error is not None:
        data["error"] = error
    return data


def _read_history(artifact_dir: Path) -> dict[str, Any]:
    return json.loads((artifact_dir / HISTORY_FILENAME).read_text(encoding="utf-8"))


def _worker_append(args: tuple[str, int]) -> None:
    artifact_str, idx = args
    handler = HookStateHandler(
        fingerprint_fn=lambda _cwd: FP_A,
        head_fn=lambda _cwd: HEAD_1,
        pr_resolver=lambda _cwd: 42,
    )
    handler.handle_post_tool_use(
        _payload(Path(artifact_str), command=f"ruff check #{idx}")
    )


def test_full_happy_path(tmp_path: Path) -> None:
    fp = FP_A
    ticks = iter(range(1000, 2000, 10))
    handler = HookStateHandler(
        fingerprint_fn=lambda _cwd: fp,
        head_fn=lambda _cwd: HEAD_1,
        pr_resolver=lambda _cwd: 91,
        clock_ms=lambda: next(ticks),
    )

    # Commit blocked before lint & pre-commit.
    v = handler.handle_pre_tool_use(_payload(tmp_path, command="git commit -m 'init'"))
    assert v.decision == "deny"

    # Lint -> PreCommitNode
    assert handler.handle_post_tool_use(_payload(tmp_path, command="ruff check .")) == {}
    st = derive_state(_read_history(tmp_path))
    assert st.lint_ok is True
    assert st.precommit_ok is False
    assert st.current_node == "PreCommitNode"

    # Pre-commit -> PRNode (no PR yet)
    assert handler.handle_post_tool_use(_payload(tmp_path, command="pre-commit run --all-files")) == {}
    st = derive_state(_read_history(tmp_path))
    assert st.precommit_ok is True
    assert st.current_node == "PRNode"

    # Commit allowed now with matching fingerprint.
    v = handler.handle_pre_tool_use(_payload(tmp_path, command="git commit -m 'ready'"))
    assert v.decision == "allow"

    # PR creation -> ReviewLoopNode with pr_number
    assert handler.handle_post_tool_use(_payload(tmp_path, command="gh pr create --fill")) == {}
    st = derive_state(_read_history(tmp_path))
    assert st.pr_number == 91
    assert st.current_node == "ReviewLoopNode"

    # Merge blocked until review approval.
    v = handler.handle_pre_tool_use(_payload(tmp_path, command="gh pr merge 91 --squash"))
    assert v.decision == "deny"

    # Review approval -> MergeGateNode
    assert handler.handle_post_tool_use(_payload(tmp_path, command="gh pr review 91 --approve")) == {}
    st = derive_state(_read_history(tmp_path))
    assert st.review_approved is True
    assert st.current_node == "MergeGateNode"

    # Merge allowed now.
    v = handler.handle_pre_tool_use(_payload(tmp_path, command="gh pr merge 91 --squash"))
    assert v.decision == "allow"

    # Merge -> PruneNode
    assert handler.handle_post_tool_use(_payload(tmp_path, command="gh pr merge 91 --squash")) == {}
    st = derive_state(_read_history(tmp_path))
    assert st.merged is True
    assert st.current_node == "PruneNode"

    # Prune -> End
    assert handler.handle_post_tool_use(_payload(tmp_path, command="git branch -d feat")) == {}
    st = derive_state(_read_history(tmp_path))
    assert st.pruned is True
    assert st.current_node == "End"

    history = _read_history(tmp_path)
    assert verify_history(history) == []


def test_failed_post_tool_does_not_advance(tmp_path: Path) -> None:
    handler = HookStateHandler(
        fingerprint_fn=lambda _cwd: FP_A,
        head_fn=lambda _cwd: HEAD_1,
        pr_resolver=lambda _cwd: 91,
    )
    handler.handle_post_tool_use(_payload(tmp_path, command="ruff check .", error="exit status 1"))
    st = derive_state(_read_history(tmp_path))
    assert st.lint_ok is False
    assert st.current_node == "LintNode"


def test_review_loop_edit_regression_preserves_pr(tmp_path: Path) -> None:
    handler = HookStateHandler(
        fingerprint_fn=lambda _cwd: FP_A,
        head_fn=lambda _cwd: HEAD_1,
        pr_resolver=lambda _cwd: 77,
    )
    handler.handle_post_tool_use(_payload(tmp_path, command="ruff check ."))
    handler.handle_post_tool_use(_payload(tmp_path, command="pre-commit run"))
    handler.handle_post_tool_use(_payload(tmp_path, command="gh pr create"))
    handler.handle_post_tool_use(_payload(tmp_path, command="gh pr review 77 --approve"))

    # Edit during review resets gates while preserving pr_number.
    handler.handle_post_tool_use(_payload(tmp_path, tool="edit_file"))
    st = derive_state(_read_history(tmp_path))
    assert st.current_node == "LintNode"
    assert st.lint_ok is False
    assert st.precommit_ok is False
    assert st.review_approved is False
    assert st.pr_number == 77

    # Re-running lint + pre-commit routes directly back to ReviewLoopNode (skips PRNode).
    handler.handle_post_tool_use(_payload(tmp_path, command="ruff check ."))
    handler.handle_post_tool_use(_payload(tmp_path, command="pre-commit run"))
    st = derive_state(_read_history(tmp_path))
    assert st.current_node == "ReviewLoopNode"
    assert st.pr_number == 77


def test_fingerprint_drift_resets_and_preserves_pr(tmp_path: Path) -> None:
    current_fp = [FP_A]
    handler = HookStateHandler(
        fingerprint_fn=lambda _cwd: current_fp[0],
        head_fn=lambda _cwd: HEAD_1,
        pr_resolver=lambda _cwd: 88,
    )
    handler.handle_post_tool_use(_payload(tmp_path, command="ruff check ."))
    handler.handle_post_tool_use(_payload(tmp_path, command="pre-commit run"))
    handler.handle_post_tool_use(_payload(tmp_path, command="gh pr create"))
    handler.handle_post_tool_use(_payload(tmp_path, command="gh pr review 88 --approve"))

    # Simulate out-of-band edit (e.g., sed -i / git apply) changing fingerprint.
    current_fp[0] = FP_B
    verdict = handler.handle_pre_tool_use(_payload(tmp_path, command="gh pr merge 88 --squash"))
    assert verdict.decision == "deny"
    assert "drift" in (verdict.reason or "").lower()
    st = derive_state(_read_history(tmp_path))
    assert st.current_node == "LintNode"
    assert st.lint_ok is False
    assert st.precommit_ok is False
    assert st.review_approved is False
    assert st.pr_number == 88


def test_hash_chain_and_policy_invariants(tmp_path: Path) -> None:
    ticks = iter([1000, 1005, 1010])
    handler = HookStateHandler(
        fingerprint_fn=lambda _cwd: FP_A,
        head_fn=lambda _cwd: HEAD_1,
        clock_ms=lambda: next(ticks),
    )
    handler.handle_post_tool_use(_payload(tmp_path, command="ruff check ."))
    handler.handle_post_tool_use(_payload(tmp_path, command="pre-commit run"))
    history = _read_history(tmp_path)
    assert verify_history(history) == []
    assert history["entries"][0]["parent"] is None
    assert history["entries"][0]["sequence"] == 1
    assert history["entries"][1]["parent"] == history["entries"][0]["digest"]
    assert history["entries"][1]["sample"]["policyDigest"] == POLICY_DIGEST

    # Tampering breaks verification.
    tampered = json.loads(json.dumps(history))
    tampered["entries"][0]["sample"]["conversationId"] = "other"
    assert verify_history(tampered)


def test_multiprocess_flock_concurrency(tmp_path: Path) -> None:
    workers = 8
    with ProcessPoolExecutor(max_workers=4) as pool:
        list(pool.map(_worker_append, [(str(tmp_path), i) for i in range(workers)]))
    history = _read_history(tmp_path)
    assert len(history["entries"]) == workers
    assert verify_history(history) == []


def test_telemetry_metric_projection_closed_attributes(tmp_path: Path) -> None:
    handler = HookStateHandler(
        fingerprint_fn=lambda _cwd: FP_A,
        head_fn=lambda _cwd: HEAD_1,
    )
    handler.handle_pre_tool_use(_payload(tmp_path, command="git commit -m 'nope'"))
    handler.handle_post_tool_use(_payload(tmp_path, command="ruff check ."))
    handler.handle_post_tool_use(_payload(tmp_path, command="pre-commit run"))
    snapshot = project_metrics(_read_history(tmp_path))
    assert snapshot["name"] == "host.hooks.evaluations"
    assert snapshot["unit"] == "{evaluation}"
    assert snapshot["points"]
    allowed_keys = {"host.hooks.gate", "host.hooks.event", "host.hooks.decision"}
    for point in snapshot["points"]:
        assert set(point["attributes"].keys()) == allowed_keys
        assert point["value"] > 0


@pytest.mark.parametrize(
    "cmd",
    [
        "pre-commit run --all-files",
        "cue vet -c ./.admin/contracts/hooks",
        ".venv/bin/pytest tests/hooks -v",
        "python3 -IB .admin/contracts/tree/check.py --index",
        "python3 -IB .admin/contracts/projector/deploy.py --check",
    ],
)
def test_precommit_gate_accepts_repo_verification_commands(tmp_path: Path, cmd: str) -> None:
    from host_admin.modules.hooks_protocol import is_gated_command

    assert is_gated_command(cmd) is True
    handler = HookStateHandler(
        fingerprint_fn=lambda _cwd: FP_A,
        head_fn=lambda _cwd: HEAD_1,
    )
    handler.handle_post_tool_use(_payload(tmp_path, command="cue fmt --check"))
    handler.handle_post_tool_use(_payload(tmp_path, command=cmd))
    st = derive_state(_read_history(tmp_path))
    assert st.lint_ok is True
    assert st.precommit_ok is True
    assert st.current_node == "PRNode"


def test_post_tool_empty_string_error_advances_and_nonempty_blocks(tmp_path: Path) -> None:
    handler = HookStateHandler(
        fingerprint_fn=lambda _cwd: FP_A,
        head_fn=lambda _cwd: HEAD_1,
    )
    handler.handle_post_tool_use(_payload(tmp_path, command="cue fmt --check", error=""))
    st = derive_state(_read_history(tmp_path))
    assert st.lint_ok is True
    assert st.current_node == "PreCommitNode"

    handler.handle_post_tool_use(_payload(tmp_path, command="pytest -q", error="   "))
    st = derive_state(_read_history(tmp_path))
    assert st.precommit_ok is True
    assert st.current_node == "PRNode"

    # Non-empty error must still block advancement.
    other = tmp_path / "blocked"
    other.mkdir()
    handler.handle_post_tool_use(_payload(other, command="cue fmt --check", error="exit status 1"))
    st_blocked = derive_state(_read_history(other))
    assert st_blocked.lint_ok is False
    assert st_blocked.current_node == "LintNode"
