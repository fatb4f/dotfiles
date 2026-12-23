"""Tests for the fast-path cyclopts hook dispatcher (M4.2)."""

from __future__ import annotations

import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time
from typing import Any

from pydantic import ValidationError
import pytest

from host_admin.modules import hooks, hooks_models
from host_admin.modules.hooks_protocol import StepVerdict

REPO_ROOT = Path(__file__).resolve().parents[2]
HOST_ADMIN_BIN = REPO_ROOT / ".venv" / "bin" / "host-admin"
SHIM_PATH = REPO_ROOT / ".agents" / "hooks" / "run-hook.sh"


class _StubHandler:
    def __init__(
        self,
        *,
        verdict: StepVerdict | None = None,
        post_result: dict[str, Any] | None = None,
        error: Exception | None = None,
        sleep_s: float = 0.0,
    ) -> None:
        self.verdict = verdict or StepVerdict(decision="allow", gate="lint")
        self.post_result = {} if post_result is None else post_result
        self.error = error
        self.sleep_s = sleep_s
        self.pre_calls: list[dict[str, Any]] = []
        self.post_calls: list[dict[str, Any]] = []

    def handle_pre_tool_use(self, payload: dict[str, Any]) -> StepVerdict:
        if self.sleep_s:
            time.sleep(self.sleep_s)
        if self.error is not None:
            raise self.error
        self.pre_calls.append(payload)
        return self.verdict

    def handle_post_tool_use(self, payload: dict[str, Any]) -> dict[str, Any]:
        if self.sleep_s:
            time.sleep(self.sleep_s)
        if self.error is not None:
            raise self.error
        self.post_calls.append(payload)
        return self.post_result


def _call_fast(
    event: str,
    raw_input: str,
    *,
    handler: Any = None,
    timeout_s: float | None = None,
) -> tuple[int, dict[str, Any], str]:
    stdout = io.StringIO()
    stderr = io.StringIO()
    rc = hooks.fast_main(
        ["--event", event],
        stdin=io.StringIO(raw_input),
        stdout=stdout,
        stderr=stderr,
        handler=handler,
        timeout_s=timeout_s,
    )
    out_text = stdout.getvalue().strip()
    assert len(out_text.splitlines()) == 1, f"stdout must be a single JSON line: {out_text!r}"
    return rc, json.loads(out_text), stderr.getvalue()


def test_fast_path_skips_heavy_imports_in_fresh_python() -> None:
    payload = json.dumps(
        {
            "conversationId": "conv-1",
            "toolCall": {"name": "run_command", "args": {"CommandLine": "echo ok"}},
        }
    )
    code = (
        "import io, json, sys\n"
        "from host_admin.main import main\n"
        f"sys.stdin = io.StringIO({payload!r})\n"
        "buf = io.StringIO()\n"
        "old = sys.stdout\n"
        "sys.stdout = buf\n"
        "rc = main(['hooks', 'handle', '--event', 'PreToolUse'])\n"
        "sys.stdout = old\n"
        "out = {'rc': rc, 'json': json.loads(buf.getvalue()), "
        "'loaded': [m for m in ('cyclopts', 'pydantic', 'pydantic_graph') if m in sys.modules]}\n"
        "print(json.dumps(out))\n"
    )
    env = {**os.environ, "PYTHONPATH": str(REPO_ROOT / "src")}
    proc = subprocess.run(
        [sys.executable, "-c", code],
        cwd=REPO_ROOT,
        env=env,
        text=True,
        capture_output=True,
        check=True,
    )
    result = json.loads(proc.stdout)
    assert result["rc"] == 0
    assert result["json"] == {"decision": "allow"}
    assert result["loaded"] == []


def test_pre_tool_use_gated_allow_and_deny() -> None:
    payload = json.dumps(
        {
            "conversationId": "conv-1",
            "toolCall": {"name": "run_command", "args": {"CommandLine": "git commit -m test"}},
        }
    )
    allow_handler = _StubHandler(verdict=StepVerdict(decision="allow", gate="precommit"))
    rc, out, err = _call_fast("PreToolUse", payload, handler=allow_handler)
    assert rc == 0
    assert out == {"decision": "allow"}
    assert err == ""
    assert len(allow_handler.pre_calls) == 1

    deny_handler = _StubHandler(
        verdict=StepVerdict(decision="deny", reason="lint gate not passed", gate="lint")
    )
    rc, out, _ = _call_fast("PreToolUse", payload, handler=deny_handler)
    assert rc == 0
    assert out == {"decision": "deny", "reason": "lint gate not passed"}


def test_post_tool_use_returns_empty_object_without_decision() -> None:
    payload = json.dumps(
        {
            "conversationId": "conv-1",
            "toolCall": {"name": "write_file", "args": {"Path": "/tmp/example.py"}},
            "error": None,
        }
    )
    handler = _StubHandler(post_result={})
    rc, out, err = _call_fast("PostToolUse", payload, handler=handler)
    assert rc == 0
    assert out == {}
    assert "decision" not in out
    assert err == ""
    assert len(handler.post_calls) == 1


def test_open_inputs_accept_extra_fields() -> None:
    pre_payload = json.dumps(
        {
            "conversationId": "conv-1",
            "futureCommonField": {"nested": True},
            "toolCall": {
                "name": "run_command",
                "args": {"CommandLine": "git commit -m x"},
                "futureToolField": 123,
            },
        }
    )
    rc, out, _ = _call_fast("PreToolUse", pre_payload, handler=_StubHandler())
    assert rc == 0
    assert out == {"decision": "allow"}

    post_payload = json.dumps(
        {
            "conversationId": "conv-1",
            "toolCall": {"name": "edit_file", "args": {"Path": "a.py"}},
            "toolResponse": "ok",
            "futurePostField": ["x", "y"],
        }
    )
    rc, out, _ = _call_fast("PostToolUse", post_payload, handler=_StubHandler())
    assert rc == 0
    assert out == {}


def test_closed_outputs_reject_extra_fields() -> None:
    with pytest.raises(ValidationError):
        hooks_models.pre_tool_use_output_adapter.validate_python(
            {"decision": "allow", "extraField": True}
        )
    with pytest.raises(ValidationError):
        hooks_models.post_tool_use_output_adapter.validate_python({"decision": "allow"})

    bad_post_handler = _StubHandler(post_result={"decision": "allow"})
    payload = json.dumps(
        {
            "conversationId": "conv-1",
            "toolCall": {"name": "write_file", "args": {"Path": "a.py"}},
        }
    )
    rc, out, err = _call_fast("PostToolUse", payload, handler=bad_post_handler)
    assert rc == 0
    assert out == {}
    assert "ValidationError" in err


def test_fail_closed_on_malformed_oversized_exception_and_timeout() -> None:
    gated = json.dumps(
        {
            "conversationId": "conv-1",
            "toolCall": {"name": "run_command", "args": {"CommandLine": "git push origin main"}},
        }
    )
    oversized = "x" * (hooks.MAX_STDIN_BYTES + 16)

    cases: list[tuple[str, Any, float | None, str]] = [
        ("{not valid json", _StubHandler(), None, "JSONDecodeError"),
        (oversized, _StubHandler(), None, "_OversizedInputError"),
        (gated, _StubHandler(error=RuntimeError("boom")), None, "RuntimeError"),
        (gated, _StubHandler(sleep_s=0.5), 0.1, "deadline"),
    ]
    for raw_in, handler, timeout_s, marker in cases:
        rc, pre_out, pre_err = _call_fast("PreToolUse", raw_in, handler=handler, timeout_s=timeout_s)
        assert rc == 0
        assert pre_out["decision"] == "deny"
        assert marker in pre_out["reason"] or marker in pre_err

        rc, post_out, post_err = _call_fast("PostToolUse", raw_in, handler=handler, timeout_s=timeout_s)
        assert rc == 0
        assert post_out == {}
        assert post_err.strip() != ""


def test_missing_venv_shim_fallback(tmp_path: Path) -> None:
    hooks_dir = tmp_path / ".agents" / "hooks"
    hooks_dir.mkdir(parents=True)
    shim_copy = hooks_dir / "run-hook.sh"
    shutil.copy2(SHIM_PATH, shim_copy)

    pre = subprocess.run(
        [str(shim_copy), "--event", "PreToolUse"],
        cwd=tmp_path / ".agents",
        input="{}",
        text=True,
        capture_output=True,
        check=False,
    )
    assert pre.returncode == 0
    assert json.loads(pre.stdout) == {
        "decision": "deny",
        "reason": "host-admin virtualenv unavailable",
    }

    post = subprocess.run(
        [str(shim_copy), "--event", "PostToolUse"],
        cwd=tmp_path / ".agents",
        input="{}",
        text=True,
        capture_output=True,
        check=False,
    )
    assert post.returncode == 0
    assert json.loads(post.stdout) == {}
    assert "warning:" in post.stderr


def _p95_ms(samples_ms: list[float]) -> float:
    ordered = sorted(samples_ms)
    idx = max(0, int(round(0.95 * (len(ordered) - 1))))
    return ordered[idx]


def test_cold_start_latency_benchmark() -> None:
    assert HOST_ADMIN_BIN.is_file(), f"missing {HOST_ADMIN_BIN}; run uv sync"

    non_gated_payload = json.dumps(
        {
            "conversationId": "bench",
            "toolCall": {"name": "run_command", "args": {"CommandLine": "echo ok"}},
        }
    )
    gated_payload = json.dumps(
        {
            "conversationId": "bench",
            "toolCall": {"name": "run_command", "args": {"CommandLine": "git commit -m bench"}},
        }
    )

    non_gated_ms: list[float] = []
    for _ in range(15):
        t0 = time.perf_counter()
        proc = subprocess.run(
            [str(HOST_ADMIN_BIN), "hooks", "handle", "--event", "PreToolUse"],
            input=non_gated_payload,
            text=True,
            capture_output=True,
            check=False,
        )
        elapsed_ms = (time.perf_counter() - t0) * 1000.0
        assert proc.returncode == 0
        assert json.loads(proc.stdout) == {"decision": "allow"}
        non_gated_ms.append(elapsed_ms)

    gated_ms: list[float] = []
    for _ in range(10):
        t0 = time.perf_counter()
        proc = subprocess.run(
            [str(HOST_ADMIN_BIN), "hooks", "handle", "--event", "PreToolUse"],
            input=gated_payload,
            text=True,
            capture_output=True,
            check=False,
        )
        elapsed_ms = (time.perf_counter() - t0) * 1000.0
        assert proc.returncode == 0
        out = json.loads(proc.stdout)
        assert out["decision"] in ("allow", "deny")
        gated_ms.append(elapsed_ms)

    non_gated_p95 = _p95_ms(non_gated_ms)
    gated_p95 = _p95_ms(gated_ms)
    print(f"LATENCY non-gated P95={non_gated_p95:.2f}ms gated P95={gated_p95:.2f}ms")
    assert non_gated_p95 < 100.0, f"non-gated P95 too high: {non_gated_p95:.2f}ms"
    # Includes cold-start import of pydantic, pydantic_graph, and hooks_state.
    assert gated_p95 < 600.0, f"gated P95 too high: {gated_p95:.2f}ms"
