"""Fast-path Antigravity hook dispatcher and lazy cyclopts subcommand group."""

from __future__ import annotations

import json
from pathlib import Path
import signal
import sys
from typing import Any, Literal, TextIO

from host_admin.modules.hooks_protocol import StepHandler, is_gated_command

MAX_STDIN_BYTES = 2 * 1024 * 1024
DEFAULT_TIMEOUT_S = 8.0
MAX_REASON_CHARS = 240

_cached_app: Any | None = None


class HookTimeoutError(TimeoutError):
    """Raised when the internal SIGALRM deadline fires before host timeout."""


class _OversizedInputError(ValueError):
    """Raised when stdin exceeds MAX_STDIN_BYTES."""


def _sanitize_reason(text: str) -> str:
    compact = " ".join(str(text).split())
    if not compact:
        return "hook error"
    if len(compact) > MAX_REASON_CHARS:
        return compact[: MAX_REASON_CHARS - 3] + "..."
    return compact


def _emit_json(stream: TextIO, payload: dict[str, Any]) -> None:
    stream.write(json.dumps(payload, separators=(",", ":"), sort_keys=True) + "\n")
    stream.flush()


def _parse_fast_args(argv: list[str]) -> tuple[str, float]:
    event = ""
    timeout_s = DEFAULT_TIMEOUT_S
    i = 0
    while i < len(argv):
        arg = argv[i]
        if arg == "--event" and i + 1 < len(argv):
            event = argv[i + 1]
            i += 2
        elif arg.startswith("--event="):
            event = arg.split("=", 1)[1]
            i += 1
        elif arg == "--timeout" and i + 1 < len(argv):
            timeout_s = float(argv[i + 1])
            i += 2
        elif arg.startswith("--timeout="):
            timeout_s = float(arg.split("=", 1)[1])
            i += 1
        else:
            raise ValueError(f"unexpected argument: {arg}")
    if not event:
        raise ValueError("missing required --event")
    if timeout_s <= 0:
        raise ValueError("timeout must be positive")
    return event, timeout_s


def _read_bounded(stream: TextIO) -> str:
    data = stream.read(MAX_STDIN_BYTES + 1)
    if len(data.encode("utf-8")) > MAX_STDIN_BYTES:
        raise _OversizedInputError(f"stdin exceeds {MAX_STDIN_BYTES} bytes")
    return data


def _default_handler() -> StepHandler:
    from host_admin.modules.hooks_state import HookStateHandler

    return HookStateHandler()


def _pre_filter_non_gated(event: str, raw_payload: dict[str, Any]) -> dict[str, Any] | None:
    tool_call = raw_payload.get("toolCall")
    if not isinstance(tool_call, dict):
        return None
    if tool_call.get("name") != "run_command":
        return None
    args = tool_call.get("args")
    if not isinstance(args, dict):
        return None
    command_line = args.get("CommandLine")
    if isinstance(command_line, str) and not is_gated_command(command_line):
        if event == "PreToolUse":
            return {"decision": "allow"}
        if event == "PostToolUse":
            return {}
    return None


def _dispatch_with_models(
    event: str,
    raw_payload: dict[str, Any],
    handler: StepHandler | None,
) -> dict[str, Any]:
    from host_admin.modules import hooks_models

    if event == "PreToolUse":
        validated = hooks_models.pre_tool_use_input_adapter.validate_python(raw_payload)
        active_handler = _default_handler() if handler is None else handler
        verdict = active_handler.handle_pre_tool_use(validated.model_dump())
        output_dict: dict[str, Any] = {"decision": verdict.decision}
        if verdict.reason is not None:
            output_dict["reason"] = _sanitize_reason(verdict.reason)
        output = hooks_models.pre_tool_use_output_adapter.validate_python(output_dict)
        return output.model_dump(exclude_none=True)

    if event == "PostToolUse":
        validated = hooks_models.post_tool_use_input_adapter.validate_python(raw_payload)
        active_handler = _default_handler() if handler is None else handler
        raw_out = active_handler.handle_post_tool_use(validated.model_dump())
        if raw_out is None:
            raw_out = {}
        output = hooks_models.post_tool_use_output_adapter.validate_python(raw_out)
        return output.model_dump(exclude_none=True)

    raise ValueError(f"unsupported hook event: {event}")


def _run_hook(
    event: str,
    raw_text: str,
    handler: StepHandler | None = None,
) -> dict[str, Any]:
    parsed = json.loads(raw_text)
    if not isinstance(parsed, dict):
        raise ValueError("hook input must be a JSON object")

    fast_result = _pre_filter_non_gated(event, parsed)
    if fast_result is not None:
        return fast_result

    return _dispatch_with_models(event, parsed, handler)


def _handle_alarm(_signum: int, _frame: Any) -> None:
    raise HookTimeoutError("internal hook deadline exceeded")


def fast_main(
    argv: list[str],
    *,
    stdin: TextIO | None = None,
    stdout: TextIO | None = None,
    stderr: TextIO | None = None,
    handler: StepHandler | None = None,
    timeout_s: float | None = None,
) -> int:
    """Pure-stdlib fast-path hook dispatcher with SIGALRM fail-closed envelope."""
    in_stream = sys.stdin if stdin is None else stdin
    out_stream = sys.stdout if stdout is None else stdout
    err_stream = sys.stderr if stderr is None else stderr

    event = ""
    old_alarm_handler: Any = None
    alarm_installed = False

    try:
        event, parsed_timeout = _parse_fast_args(argv)
        effective_timeout = parsed_timeout if timeout_s is None else timeout_s
        if effective_timeout <= 0:
            raise ValueError("timeout must be positive")

        if hasattr(signal, "SIGALRM") and hasattr(signal, "setitimer"):
            old_alarm_handler = signal.signal(signal.SIGALRM, _handle_alarm)
            signal.setitimer(signal.ITIMER_REAL, effective_timeout)
            alarm_installed = True

        raw_text = _read_bounded(in_stream)
        result = _run_hook(event, raw_text, handler=handler)
        _emit_json(out_stream, result)
        return 0
    except HookTimeoutError as exc:
        reason = _sanitize_reason(str(exc))
        err_stream.write(f"host-admin hooks timeout (event={event or 'unknown'}): {reason}\n")
        if event == "PreToolUse":
            _emit_json(out_stream, {"decision": "deny", "reason": reason})
        else:
            _emit_json(out_stream, {})
        return 0
    except Exception as exc:  # noqa: BLE001 — fail-closed boundary
        reason = _sanitize_reason(f"{type(exc).__name__}: {exc}")
        err_stream.write(f"host-admin hooks error (event={event or 'unknown'}): {reason}\n")
        if event == "PreToolUse":
            _emit_json(out_stream, {"decision": "deny", "reason": reason})
        else:
            _emit_json(out_stream, {})
        return 0
    finally:
        if alarm_installed:
            signal.setitimer(signal.ITIMER_REAL, 0.0)
            signal.signal(signal.SIGALRM, old_alarm_handler)


def get_app() -> Any:
    """Lazily construct the cyclopts hooks subcommand app."""
    global _cached_app
    if _cached_app is not None:
        return _cached_app

    import cyclopts

    app = cyclopts.App(name="hooks", help="Antigravity lifecycle hook commands.")

    @app.command
    def handle(event: str, timeout: float = DEFAULT_TIMEOUT_S) -> None:
        """Handle a single Antigravity hook invocation over stdin/stdout."""
        raise SystemExit(fast_main(["--event", event, "--timeout", str(timeout)]))

    @app.command
    def replay(
        mode: Literal["check", "record", "replay"] = "check",
        history: Path | None = None,
    ) -> None:
        """Inspect, record, or replay an append-only workflow history ledger."""
        if history is None:
            _emit_json(sys.stdout, {"mode": mode, "status": "no-history"})
            return
        if not history.is_file():
            sys.stderr.write(f"history file not found: {history}\n")
            raise SystemExit(1)
        data = json.loads(history.read_text(encoding="utf-8"))
        entries = data.get("entries", []) if isinstance(data, dict) else []
        _emit_json(sys.stdout, {"mode": mode, "history": str(history), "entries": len(entries)})

    _cached_app = app
    return app


def __getattr__(name: str) -> Any:
    if name == "app":
        return get_app()
    raise AttributeError(f"module {__name__!r} has no attribute {name!r}")
