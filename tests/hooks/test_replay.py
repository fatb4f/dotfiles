"""End-to-end 5-gate Antigravity hook replay and CUE parity tests (M4.4)."""

from __future__ import annotations

import json
import os
from pathlib import Path
import shutil
import stat
import subprocess

from host_admin.modules.hooks_state import (
    HISTORY_FILENAME,
    derive_state,
    project_metrics,
    verify_history,
)

REPO_ROOT = Path(__file__).resolve().parents[2]
AGENTS_DIR = REPO_ROOT / ".agents"
HOOKS_JSON = AGENTS_DIR / "hooks.json"
HOOKS_CUE_DIR = REPO_ROOT / ".admin" / "contracts" / "hooks" / "modules"
FIXTURE_PATH = Path(__file__).resolve().parent / "fixtures" / "five_gate_replay.json"


def _resolve_cue() -> str:
    found = os.environ.get("CUE_BIN") or shutil.which("cue")
    if found:
        return found
    candidate = Path.home() / ".local" / "share" / "go" / "bin" / "cue"
    if candidate.is_file():
        return str(candidate)
    raise AssertionError("cue executable not found on PATH or CUE_BIN")


def _load_workflow_gate_commands() -> dict[str, str]:
    manifest = json.loads(HOOKS_JSON.read_text(encoding="utf-8"))
    wf = manifest["workflow-gate"]
    commands: dict[str, str] = {}
    for event in ("PreToolUse", "PostToolUse"):
        groups = wf[event]
        assert isinstance(groups, list) and groups, f"missing {event} groups"
        handler = groups[0]["hooks"][0]
        assert handler["type"] == "command"
        commands[event] = handler["command"]
    return commands


def _init_temp_repo(repo_dir: Path) -> None:
    repo_dir.mkdir(parents=True, exist_ok=True)
    subprocess.run(["git", "init", "-q", "-b", "main"], cwd=repo_dir, check=True)
    subprocess.run(["git", "config", "user.email", "replay@example.test"], cwd=repo_dir, check=True)
    subprocess.run(["git", "config", "user.name", "Replay Test"], cwd=repo_dir, check=True)
    (repo_dir / "README.md").write_text("# replay test\n", encoding="utf-8")
    subprocess.run(["git", "add", "README.md"], cwd=repo_dir, check=True)
    subprocess.run(["git", "commit", "-q", "-m", "init"], cwd=repo_dir, check=True)


def _install_gh_stub(bin_dir: Path, pr_number: int) -> None:
    bin_dir.mkdir(parents=True, exist_ok=True)
    gh_path = bin_dir / "gh"
    gh_path.write_text(
        f'#!/bin/sh\nif [ "$1" = "pr" ] && [ "$2" = "view" ]; then\n'
        f'  printf \'{{"number": {pr_number}}}\\n\'\n'
        f'  exit 0\n'
        f'fi\n'
        f'printf \'{{}}\\n\'\n',
        encoding="utf-8",
    )
    gh_path.chmod(gh_path.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)


def _cue_vet_json(cue_bin: str, definition: str, payload: dict) -> None:
    proc = subprocess.run(
        [cue_bin, "vet", "-c", ".", "-d", definition, "json:", "-"],
        cwd=HOOKS_CUE_DIR,
        input=json.dumps(payload),
        text=True,
        capture_output=True,
        check=False,
    )
    assert proc.returncode == 0, f"cue vet -d {definition} failed:\n{proc.stderr}"


def test_five_gate_replay_and_cue_parity(tmp_path: Path) -> None:
    cue_bin = _resolve_cue()
    commands = _load_workflow_gate_commands()
    fixture = json.loads(FIXTURE_PATH.read_text(encoding="utf-8"))

    repo_dir = tmp_path / "repo"
    artifact_dir = tmp_path / "artifacts"
    stub_bin = tmp_path / "bin"
    _init_temp_repo(repo_dir)
    _install_gh_stub(stub_bin, int(fixture["prNumber"]))

    env = os.environ.copy()
    env["PATH"] = f"{stub_bin}{os.pathsep}{env.get('PATH', '')}"

    history_path = artifact_dir / HISTORY_FILENAME

    for step in fixture["steps"]:
        event = step["event"]
        payload = dict(step["payload"])
        payload["artifactDirectoryPath"] = str(artifact_dir)
        payload["workspacePaths"] = [str(repo_dir)]

        proc = subprocess.run(
            commands[event],
            shell=True,
            cwd=AGENTS_DIR,
            env=env,
            input=json.dumps(payload),
            text=True,
            capture_output=True,
            check=False,
        )
        assert proc.returncode == 0, (
            f"step {step['id']} exited {proc.returncode}; stderr={proc.stderr!r}"
        )
        out = json.loads(proc.stdout)
        assert isinstance(out, dict), f"step {step['id']} stdout must be JSON object"

        if event == "PreToolUse":
            assert out.get("decision") == step["expectedDecision"], (
                f"step {step['id']}: got {out}, want decision={step['expectedDecision']}"
            )
            if "expectedReasonContains" in step:
                assert step["expectedReasonContains"] in (out.get("reason") or ""), (
                    f"step {step['id']}: reason {out.get('reason')!r} missing {step['expectedReasonContains']!r}"
                )
        else:
            assert "decision" not in out, f"step {step['id']}: PostToolUse must not emit decision"
            assert out == {}, f"step {step['id']}: expected empty PostToolUse output, got {out}"

        history = json.loads(history_path.read_text(encoding="utf-8"))
        assert verify_history(history) == [], f"step {step['id']}: history chain invalid"
        state = derive_state(history)
        assert state.current_node == step["expectedNode"], (
            f"step {step['id']}: got node {state.current_node}, want {step['expectedNode']}"
        )
        if "expectedPrNumber" in step:
            assert state.pr_number == step["expectedPrNumber"], (
                f"step {step['id']}: got pr_number={state.pr_number}, want {step['expectedPrNumber']}"
            )
        if "expectedLintOk" in step:
            assert state.lint_ok is step["expectedLintOk"]
        if "expectedPrecommitOk" in step:
            assert state.precommit_ok is step["expectedPrecommitOk"]
        if "expectedReviewApproved" in step:
            assert state.review_approved is step["expectedReviewApproved"]

    final_history = json.loads(history_path.read_text(encoding="utf-8"))
    entries = final_history["entries"]
    assert len(entries) == len(fixture["steps"])

    # Validate recorded ledger directly against CUE #History.
    _cue_vet_json(cue_bin, "#History", final_history)

    # Validate every consecutive prefix transition directly against CUE #Transition.
    for i in range(1, len(entries)):
        transition = {
            "before": {"entries": entries[:i]},
            "after": {"entries": entries[: i + 1]},
        }
        _cue_vet_json(cue_bin, "#Transition", transition)

    # Validate bounded telemetry projection directly against CUE #HooksMetrics.
    metrics = project_metrics(final_history)
    _cue_vet_json(cue_bin, "#HooksMetrics", metrics)

    # Validate `host-admin hooks replay --mode check` CLI against the recorded history.
    host_admin_bin = REPO_ROOT / ".venv" / "bin" / "host-admin"
    replay_proc = subprocess.run(
        [str(host_admin_bin), "hooks", "replay", "--mode", "check", "--history", str(history_path)],
        cwd=REPO_ROOT,
        text=True,
        capture_output=True,
        check=False,
    )
    assert replay_proc.returncode == 0, f"replay CLI failed: {replay_proc.stderr}"
    replay_out = json.loads(replay_proc.stdout)
    assert replay_out["mode"] == "check"
    assert replay_out["entries"] == len(entries)
