"""Validate dotfiles repository layout against .admin/contracts/tree/main.cue."""

from __future__ import annotations

import argparse
import json
from pathlib import Path
import shutil
import subprocess
import sys

HERE = Path(__file__).resolve().parent
DEFAULT_ROOT = HERE.parents[2]
PINNED_CUE = "/home/_404/.local/share/go/bin/cue"


def resolve_cue(requested: str | None) -> str:
    if requested:
        return requested
    if Path(PINNED_CUE).is_file():
        return PINNED_CUE
    found = shutil.which("cue")
    if found:
        return found
    raise ValueError("cue executable not found")


def is_excluded(rel: str, policy: dict) -> bool:
    rel_dir = f"{rel}/"
    for prefix in policy["excludedPrefixes"]:
        if rel_dir.startswith(prefix) or rel == prefix.rstrip("/"):
            return True
    parts = rel.split("/")
    return any(part in policy["cacheNames"] for part in parts)


def matching_forbidden(rel: str, policy: dict) -> list[str]:
    hits = []
    for forbidden in policy["forbiddenPaths"]:
        if rel == forbidden or rel.startswith(f"{forbidden}/"):
            hits.append(forbidden)
    return hits


def scan_working_tree(root: Path, policy: dict) -> dict:
    cue_files: list[str] = []
    forbidden_present: set[str] = set()

    def visit(folder: Path) -> None:
        for entry in sorted(folder.iterdir(), key=lambda p: p.name):
            rel = entry.relative_to(root).as_posix()
            if is_excluded(rel, policy):
                continue
            hits = matching_forbidden(rel, policy)
            if hits:
                forbidden_present.update(hits)
                continue
            if entry.is_symlink():
                if entry.name.endswith(".cue"):
                    cue_files.append(rel)
                continue
            if entry.is_dir():
                visit(entry)
            elif entry.is_file() and entry.name.endswith(".cue"):
                cue_files.append(rel)

    visit(root)
    return {
        "cueFiles": [{"path": p} for p in sorted(cue_files)],
        "forbiddenPresent": sorted(forbidden_present),
    }


def scan_git_index(root: Path, policy: dict) -> dict:
    raw = subprocess.check_output(["git", "ls-files", "--stage", "-z"], cwd=root)
    cue_files: list[str] = []
    forbidden_present: set[str] = set()
    for record in raw.decode("utf-8").split("\0"):
        if not record:
            continue
        _, rel = record.split("\t", 1)
        if is_excluded(rel, policy):
            continue
        hits = matching_forbidden(rel, policy)
        if hits:
            forbidden_present.update(hits)
            continue
        if rel.endswith(".cue"):
            cue_files.append(rel)
    return {
        "cueFiles": [{"path": p} for p in sorted(cue_files)],
        "forbiddenPresent": sorted(forbidden_present),
    }


def load_policy(cue: str) -> dict:
    out = subprocess.check_output([cue, "export", ".", "-e", "policy"], cwd=HERE)
    return json.loads(out)


def check(root: Path, *, index: bool = False, cue: str | None = None) -> int:
    cue_bin = resolve_cue(cue)
    policy = load_policy(cue_bin)
    snapshot = (scan_git_index if index else scan_working_tree)(root.resolve(), policy)
    proc = subprocess.run(
        [cue_bin, "vet", "-c", ".", "-d", "#Snapshot", "json:", "-"],
        cwd=HERE,
        input=json.dumps(snapshot, indent=2),
        text=True,
        check=False,
    )
    return proc.returncode


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=DEFAULT_ROOT, help="repository root to inspect")
    parser.add_argument("--index", action="store_true", help="validate stage-zero git index instead of working tree")
    parser.add_argument("--cue", default=None, help="CUE executable (defaults to pinned v0.18.1)")
    args = parser.parse_args()
    try:
        return check(args.root, index=args.index, cue=args.cue)
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        print(f"tree check failed: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
