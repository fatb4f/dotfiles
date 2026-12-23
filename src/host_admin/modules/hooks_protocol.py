"""Shared pure-stdlib protocol and helpers enabling parallel Wave B development."""

from __future__ import annotations

from dataclasses import dataclass
import hashlib
import re
import subprocess
from typing import Any, Literal, Protocol, runtime_checkable

HookDecision = Literal["allow", "deny"]

_GATED_COMMAND_PATTERNS: tuple[re.Pattern[str], ...] = (
    re.compile(r"\bgit\s+commit\b"),
    re.compile(r"\bgit\s+push\b"),
    re.compile(r"\bgit\s+pull\b"),
    re.compile(r"\bgit\s+branch\s+-[dD]\b|\bgit\s+worktree\s+remove\b"),
    re.compile(r"\bgh\s+pr\s+create\b"),
    re.compile(r"\bgh\s+pr\s+review\b.*--approve\b|\breview-approve\b"),
    re.compile(r"\bgh\s+pr\s+merge\b"),
    re.compile(
        r"\b(?:pre-commit\s+run|cue\s+vet\b|pytest\b|tree/check\.py\b|deploy\.py\s+--check\b)"
    ),
    re.compile(r"\b(?:cue\s+fmt|ruff\s+check|stylua\s+--check|selene|lint)\b"),
)


@dataclass(frozen=True, slots=True)
class StepVerdict:
    """Computed verdict returned by a workflow gate handler."""

    decision: HookDecision
    reason: str | None = None
    gate: str = "lint"


@runtime_checkable
class StepHandler(Protocol):
    """Protocol implemented by hooks_state.py and consumed by hooks.py."""

    def handle_pre_tool_use(self, payload: dict[str, Any]) -> StepVerdict: ...

    def handle_post_tool_use(self, payload: dict[str, Any]) -> dict[str, Any]: ...


def is_gated_command(cmd: str) -> bool:
    """Return True if a shell command matches a git/GitHub/lint lifecycle gate."""
    if not cmd:
        return False
    return any(pattern.search(cmd) is not None for pattern in _GATED_COMMAND_PATTERNS)


def compute_repo_fingerprint(cwd: str) -> str:
    """Compute a SHA-256 fingerprint over HEAD revision and git status --porcelain."""
    head = subprocess.run(
        ["git", "rev-parse", "HEAD"],
        cwd=cwd,
        text=True,
        capture_output=True,
        check=True,
        timeout=2.0,
    ).stdout.strip()
    status = subprocess.run(
        ["git", "status", "--porcelain", "-z"],
        cwd=cwd,
        capture_output=True,
        check=True,
        timeout=2.0,
    ).stdout
    digest = hashlib.sha256()
    digest.update(head.encode("utf-8"))
    digest.update(b"\0")
    digest.update(status)
    return f"sha256:{digest.hexdigest()}"
