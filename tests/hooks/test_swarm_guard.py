"""Tests for CUE-projected swarm_guard.py and hooks.json across enrolled repositories."""

from __future__ import annotations

import json
import os
from pathlib import Path
import subprocess
from typing import Any

import pytest

DOTFILES_REPO = Path(__file__).resolve().parents[2]
SWARM_GUARD = DOTFILES_REPO / ".agents" / "hooks" / "swarm_guard.py"
ENROLLED_REPOS = {
    "dotfiles": DOTFILES_REPO,
    "pinnacle-desktop": DOTFILES_REPO.parent / "pinnacle-desktop",
    "ivac": DOTFILES_REPO.parent / "ivac",
}


def _run_guard(
    mode: str,
    payload: dict[str, Any] | str,
    *,
    state_dir: Path | None = None,
    env_overrides: dict[str, str] | None = None,
    script: Path = SWARM_GUARD,
) -> tuple[int, dict[str, Any], str]:
    env = os.environ.copy()
    for key in list(env):
        if key.startswith("AGY_"):
            env.pop(key, None)
    if state_dir is not None:
        env["AGY_SWARM_STATE_DIR"] = str(state_dir)
    if env_overrides:
        env.update(env_overrides)

    raw_in = payload if isinstance(payload, str) else json.dumps(payload)
    proc = subprocess.run(
        ["python3", str(script), mode],
        cwd=script.parent.parent,
        env=env,
        input=raw_in,
        text=True,
        capture_output=True,
        check=False,
    )
    out_lines = proc.stdout.strip().splitlines()
    assert len(out_lines) == 1, f"expected 1 JSON line on stdout, got: {proc.stdout!r} (stderr={proc.stderr!r})"
    return proc.returncode, json.loads(out_lines[0]), proc.stderr


@pytest.mark.parametrize(("target_id", "repo"), list(ENROLLED_REPOS.items()))
def test_enrolled_repos_hooks_json_valid_and_no_dead_files(
    tmp_path: Path, target_id: str, repo: Path
) -> None:
    if target_id != "dotfiles" and not repo.is_dir():
        pytest.skip(f"sibling repository not present: {repo}")

    agents_dir = repo / ".agents"
    hooks_path = agents_dir / "hooks.json"
    guard_path = agents_dir / "hooks" / "swarm_guard.py"
    plugins_path = agents_dir / "plugins.json"

    assert hooks_path.is_file(), f"missing {hooks_path}"
    assert guard_path.is_file() and os.access(guard_path, os.X_OK), f"missing executable {guard_path}"
    assert not plugins_path.exists(), f"dead plugins.json still present: {plugins_path}"

    data = json.loads(hooks_path.read_text(encoding="utf-8"))
    assert "swarm-output-trimmer" not in data
    assert "swarm-model-and-step-gate" in data
    assert "swarm-fanout-and-read-gate" in data
    assert "swarm-ledger-stop" in data
    if target_id == "dotfiles":
        assert "workflow-gate" in data
    else:
        assert "workflow-gate" not in data

    # Execute every swarm_guard command from cwd=.agents/ exactly as Antigravity does.
    for hook_name, spec in data.items():
        if not hook_name.startswith("swarm-"):
            continue
        for event_name, entries in spec.items():
            handlers = (
                [h for group in entries for h in group["hooks"]]
                if event_name in ("PreToolUse", "PostToolUse")
                else entries
            )
            for handler in handlers:
                assert "./hooks/swarm_guard.py" in handler["command"]
                proc = subprocess.run(
                    handler["command"],
                    shell=True,
                    cwd=agents_dir,
                    env={**os.environ, "AGY_SWARM_STATE_DIR": str(tmp_path / target_id)},
                    input=json.dumps({"conversationId": f"smoke-{target_id}"}),
                    text=True,
                    capture_output=True,
                    check=False,
                )
                assert proc.returncode == 0, f"{target_id} {hook_name} failed: {proc.stderr}"
                json.loads(proc.stdout)


@pytest.mark.parametrize(
    ("model", "blocked"),
    [
        ("claude-opus", True),
        ("claude-sonnet-4-5", True),
        ("claude_opus", True),
        ("MODEL_CLAUDE_4_5_SONNET", True),
        ("Claude 4.5 Opus", True),
        ("gemini-2.5-pro", False),
        ("gemini-flash", False),
        ("auto", False),
    ],
)
def test_pre_invocation_model_blocking(tmp_path: Path, model: str, blocked: bool) -> None:
    rc, out, _ = _run_guard(
        "pre-invocation",
        {"conversationId": "conv-model", "modelName": model, "invocationNum": 0},
        state_dir=tmp_path,
    )
    assert rc == 0
    if blocked:
        assert out["terminationBehavior"] == "terminate"
        assert "Blocked model" in out["injectSteps"][0]["errorMessage"]["userMessage"]
    else:
        assert out == {}


def test_normal_conversation_never_hits_swarm_lockout(tmp_path: Path) -> None:
    # 12 invocations across turns without spawning any subagent/swarm must stay allowed
    # even with AGY_MAX_SWARM_STEPS=3.
    for turn in range(4):
        for inv in range(3):
            rc, out, _ = _run_guard(
                "pre-invocation",
                {
                    "conversationId": "conv-normal",
                    "modelName": "gemini-2.5-pro",
                    "invocationNum": inv,
                    "lastUserInput": f"turn {turn}",
                },
                state_dir=tmp_path,
                env_overrides={"AGY_MAX_SWARM_STEPS": "3", "AGY_MAX_WORKER_STEPS": "10"},
            )
            assert rc == 0
            assert out == {}


def test_turn_ceiling_enforced(tmp_path: Path) -> None:
    rc, out, _ = _run_guard(
        "pre-invocation",
        {"conversationId": "conv-turn", "modelName": "gemini-2.5-pro", "invocationNum": 5},
        state_dir=tmp_path,
        env_overrides={"AGY_MAX_WORKER_STEPS": "5"},
    )
    assert rc == 0
    assert out["terminationBehavior"] == "terminate"


def test_swarm_step_ceiling_activates_after_spawn_and_resets_on_new_user_prompt(tmp_path: Path) -> None:
    env = {"AGY_MAX_SWARM_STEPS": "2", "AGY_MAX_SUBAGENTS": "3"}
    # Spawn 1 subagent -> activates swarm accounting.
    rc, out, _ = _run_guard(
        "pre-subagent",
        {
            "conversationId": "conv-swarm",
            "toolCall": {
                "name": "invoke_subagent",
                "args": {"TypeName": "research", "Role": "Codebase Researcher", "Prompt": "check"},
            },
        },
        state_dir=tmp_path,
        env_overrides=env,
    )
    assert rc == 0
    assert out == {"decision": "allow"}

    # Two invocations in same user prompt / wakeup wave succeed.
    for inv in (1, 0):
        rc, out, _ = _run_guard(
            "pre-invocation",
            {
                "conversationId": "conv-swarm",
                "modelName": "gemini-2.5-pro",
                "invocationNum": inv,
                "lastUserInput": "run the swarm",
            },
            state_dir=tmp_path,
            env_overrides=env,
        )
        assert rc == 0
        assert out == {}

    # Third invocation in same wave hits swarm ceiling.
    rc, out, _ = _run_guard(
        "pre-invocation",
        {
            "conversationId": "conv-swarm",
            "modelName": "gemini-2.5-pro",
            "invocationNum": 1,
            "lastUserInput": "run the swarm",
        },
        state_dir=tmp_path,
        env_overrides=env,
    )
    assert rc == 0
    assert out["terminationBehavior"] == "terminate"
    assert "Swarm invocation ceiling" in out["injectSteps"][0]["errorMessage"]["userMessage"]

    # New distinct user prompt at invocationNum == 0 resets wave counters cleanly.
    rc, out, _ = _run_guard(
        "pre-invocation",
        {
            "conversationId": "conv-swarm",
            "modelName": "gemini-2.5-pro",
            "invocationNum": 0,
            "lastUserInput": "now review the results",
        },
        state_dir=tmp_path,
        env_overrides=env,
    )
    assert rc == 0
    assert out == {}


def test_pre_subagent_define_invoke_and_swarm_tools(tmp_path: Path) -> None:
    # define_subagent: PascalCase EnableMCPTools is overwritten to False.
    rc, out, _ = _run_guard(
        "pre-subagent",
        {
            "conversationId": "conv-tools",
            "toolCall": {
                "name": "define_subagent",
                "args": {"Name": "helper", "EnableMCPTools": True},
            },
        },
        state_dir=tmp_path,
    )
    assert rc == 0
    assert out["decision"] == "allow"
    assert out["overwrite"] == {"EnableMCPTools": False}

    # invoke_subagent: blocks multi-word monitor role and blocked model.
    rc, out, _ = _run_guard(
        "pre-subagent",
        {
            "conversationId": "conv-tools",
            "toolCall": {
                "name": "invoke_subagent",
                "args": {"TypeName": "self", "Role": "Swarm Monitor", "Prompt": "watch"},
            },
        },
        state_dir=tmp_path,
    )
    assert rc == 0
    assert out["decision"] == "deny"

    rc, out, _ = _run_guard(
        "pre-subagent",
        {
            "conversationId": "conv-tools",
            "toolCall": {
                "name": "invoke_subagent",
                "args": {"TypeName": "self", "Role": "Coder", "Model": "claude-opus-4"},
            },
        },
        state_dir=tmp_path,
    )
    assert rc == 0
    assert out["decision"] == "deny"

    # swarm add: blocks monitor name and claude model; counts tasks/n against cap of 3.
    rc, out, _ = _run_guard(
        "pre-subagent",
        {
            "conversationId": "conv-tools",
            "toolCall": {"name": "swarm", "args": {"action": "add", "name": "swarm-monitor"}},
        },
        state_dir=tmp_path,
    )
    assert rc == 0
    assert out["decision"] == "deny"

    rc, out, _ = _run_guard(
        "pre-subagent",
        {
            "conversationId": "conv-tools",
            "toolCall": {"name": "swarm", "args": {"action": "model", "model": "Claude Sonnet 4.5"}},
        },
        state_dir=tmp_path,
    )
    assert rc == 0
    assert out["decision"] == "deny"

    # Spawn 2 via tasks list (allowed: 2 <= 3)
    rc, out, _ = _run_guard(
        "pre-subagent",
        {
            "conversationId": "conv-tools",
            "toolCall": {
                "name": "swarm",
                "args": {"action": "add", "name": "worker", "tasks": ["a", "b"]},
            },
        },
        state_dir=tmp_path,
    )
    assert rc == 0
    assert out == {"decision": "allow"}

    # Spawn 2 more via n=2 (denied: 2 + 2 > 3)
    rc, out, _ = _run_guard(
        "pre-subagent",
        {
            "conversationId": "conv-tools",
            "toolCall": {"name": "swarm", "args": {"action": "add", "name": "extra", "n": 2}},
        },
        state_dir=tmp_path,
    )
    assert rc == 0
    assert out["decision"] == "deny"

    # Spawn 1 via invoke_subagent (allowed: 2 + 1 == 3)
    rc, out, _ = _run_guard(
        "pre-subagent",
        {
            "conversationId": "conv-tools",
            "toolCall": {
                "name": "invoke_subagent",
                "args": {"TypeName": "research", "Role": "Verifier", "Prompt": "verify"},
            },
        },
        state_dir=tmp_path,
    )
    assert rc == 0
    assert out == {"decision": "allow"}

    # 4th spawn denied
    rc, out, _ = _run_guard(
        "pre-subagent",
        {
            "conversationId": "conv-tools",
            "toolCall": {
                "name": "invoke_subagent",
                "args": {"TypeName": "research", "Role": "Extra", "Prompt": "extra"},
            },
        },
        state_dir=tmp_path,
    )
    assert rc == 0
    assert out["decision"] == "deny"


def test_pre_read_caps_large_text_but_skips_binary_and_byte_offset(tmp_path: Path) -> None:
    large_txt = tmp_path / "large.txt"
    large_txt.write_text("line\n" * 10000, encoding="utf-8")

    large_png = tmp_path / "image.png"
    large_png.write_bytes(b"\x89PNG\r\n\x1a\n" + b"\x00" * 40000)

    large_bin = tmp_path / "blob.dat"
    large_bin.write_bytes(b"abc\x00def" * 8000)

    # Unbounded large text -> capped to 1..300
    rc, out, _ = _run_guard(
        "pre-read",
        {"toolCall": {"name": "read_file", "args": {"Path": str(large_txt)}}},
        state_dir=tmp_path,
    )
    assert rc == 0
    assert out["decision"] == "allow"
    assert out["overwrite"] == {"StartLine": 1, "EndLine": 300}

    # ByteOffset continuation -> untouched
    rc, out, _ = _run_guard(
        "pre-read",
        {"toolCall": {"name": "read_file", "args": {"Path": str(large_txt), "ByteOffset": 46080}}},
        state_dir=tmp_path,
    )
    assert rc == 0
    assert out == {"decision": "allow"}

    # Media / binary files -> untouched
    for binary_path in (large_png, large_bin):
        rc, out, _ = _run_guard(
            "pre-read",
            {"toolCall": {"name": "read_file", "args": {"Path": str(binary_path)}}},
            state_dir=tmp_path,
        )
        assert rc == 0
        assert out == {"decision": "allow"}


def test_hardening_bad_env_bad_json_and_artifact_state_dir(tmp_path: Path) -> None:
    artifact_dir = tmp_path / "artifacts"
    rc, out, _ = _run_guard(
        "stop",
        {
            "conversationId": "conv-art",
            "artifactDirectoryPath": str(artifact_dir),
            "terminationReason": "NO_TOOL_CALL",
            "fullyIdle": True,
        },
        state_dir=None,
        env_overrides={"AGY_MAX_SUBAGENTS": "not-an-int", "AGY_MAX_WORKER_STEPS": ""},
    )
    assert rc == 0
    assert out == {"decision": "stop"}
    assert (artifact_dir / "scratch" / "swarm-guard" / "conv-art.json").is_file()

    # Malformed stdin fails closed with exit 0
    rc, out, _ = _run_guard("pre-subagent", "{bad json", state_dir=tmp_path)
    assert rc == 0
    assert out["decision"] == "deny"

    rc, out, _ = _run_guard("pre-invocation", "{bad json", state_dir=tmp_path)
    assert rc == 0
    assert out["terminationBehavior"] == "terminate"
