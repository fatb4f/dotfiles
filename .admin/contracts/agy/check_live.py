"""Read-only drift check between .admin/contracts/agy settings and live ~/.gemini/antigravity-cli/settings.json."""

from __future__ import annotations

import argparse
import json
from pathlib import Path
import shutil
import subprocess
import sys

HERE = Path(__file__).resolve().parent
DEFAULT_LIVE = Path.home() / ".gemini" / "antigravity-cli" / "settings.json"
RUNTIME_MUTATED_KEYS = ("trustedWorkspaces",)


def resolve_cue(requested: str | None) -> str:
    if requested:
        return requested
    found = shutil.which("cue")
    if found:
        return found
    raise ValueError("cue executable not found")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cue", default=None, help="CUE executable")
    parser.add_argument("--live", type=Path, default=DEFAULT_LIVE, help="live agy settings.json path")
    args = parser.parse_args()

    cue_bin = resolve_cue(args.cue)
    raw = subprocess.check_output([cue_bin, "export", ".", "-e", "settings"], cwd=HERE)
    want = json.loads(raw)

    if not args.live.is_file():
        print(f"DRIFT missing live settings file: {args.live}")
        return 1

    live = json.loads(args.live.read_text(encoding="utf-8"))
    drifts = 0
    for key in sorted(want):
        if key in RUNTIME_MUTATED_KEYS:
            continue
        if key not in live:
            print(f"DRIFT {key}: missing (want {want[key]!r})")
            drifts += 1
        elif live[key] != want[key]:
            print(f"DRIFT {key}: live={live[key]!r} want={want[key]!r}")
            drifts += 1
        else:
            print(f"OK {key}")

    preserved = [k for k in RUNTIME_MUTATED_KEYS if k in live]
    if preserved:
        print(f"INFO preserved runtime-mutated keys: {', '.join(preserved)}")
    print(f"agy-check summary: {len(want) - drifts} ok, {drifts} drift")
    return 1 if drifts else 0


if __name__ == "__main__":
    raise SystemExit(main())
