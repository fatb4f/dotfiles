#!/bin/sh
# Minimal POSIX shim invoked by Antigravity with cwd=.agents/.
# Fail-closed on PreToolUse (exit 0 with deny JSON) when the venv entrypoint is absent.

set -eu

if [ -x "../.venv/bin/host-admin" ]; then
    exec ../.venv/bin/host-admin hooks handle "$@"
fi

# Secondary git worktrees do not have their own .venv; fall back to the common repo root.
if common_dir="$(git rev-parse --git-common-dir 2>/dev/null)"; then
    if [ -x "${common_dir}/../.venv/bin/host-admin" ]; then
        exec "${common_dir}/../.venv/bin/host-admin" hooks handle "$@"
    fi
fi

event=""
prev=""
for arg in "$@"; do
    if [ "$prev" = "--event" ]; then
        event="$arg"
        break
    fi
    case "$arg" in
        --event=*)
            event="${arg#--event=}"
            break
            ;;
    esac
    prev="$arg"
done

if [ "$event" = "PreToolUse" ]; then
    printf '%s\n' '{"decision":"deny","reason":"host-admin virtualenv unavailable"}'
    exit 0
fi

printf '%s\n' "warning: host-admin virtualenv unavailable (event=${event:-unknown})" >&2
printf '%s\n' '{}'
exit 0
