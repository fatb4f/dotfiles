"""Offline positive and adversarial validation for .admin/contracts/implementation/schema."""

from __future__ import annotations

import copy
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
from typing import Any

HERE = Path(__file__).resolve().parent


def check(ok: bool, message: str) -> None:
    if not ok:
        raise ValueError(message)


def resolve_cue() -> str:
    env_cue = os.environ.get("CUE_BIN")
    if env_cue:
        return env_cue
    found = shutil.which("cue")
    if found:
        return found
    raise ValueError("cue executable not found (set CUE_BIN or add cue to PATH)")


def run_cue(cue_bin: str, *args: str, stdin: str | None = None) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [cue_bin, *args],
        cwd=HERE,
        input=stdin,
        text=True,
        capture_output=True,
        check=False,
    )


def require_ok(cue_bin: str, *args: str, stdin: str | None = None) -> str:
    proc = run_cue(cue_bin, *args, stdin=stdin)
    check(proc.returncode == 0, f"cue {' '.join(args)} failed:\n{proc.stderr or proc.stdout}")
    return proc.stdout


def synthetic_proposal() -> dict[str, Any]:
    return {
        "topic": "host-unification",
        "umbrella": 1,
        "milestone": {
            "number": 3,
            "title": "phase-3-contracts",
        },
        "baseline": "de2c45d044675d566f51dbb61fa0c9df6e7c4fc7",
        "status": "proposed-source",
        "main": {
            "issue": 10,
            "title": "Host unification contract migration",
            "obligation": "Migrate dotfiles domain contracts to host.function-module/v1.",
            "source": ".admin/contracts/wezterm/main.cue",
            "ci": {
                "profile": "offline",
                "checks": ["cue-fmt", "cue-vet", "tree-check"],
            },
        },
        "order": ["wezterm", "session"],
        "fragments": {
            "wezterm": {
                "issue": 11,
                "title": "WezTerm contract module",
                "obligation": "Project all WezTerm runtime modules and docs/binds.md from CUE.",
                "source": ".admin/contracts/host-unification/modules/wezterm.cue",
                "ci": {
                    "profile": "offline",
                    "checks": ["cue-vet", "wezterm-fixtures", "binds-parity"],
                },
                "reject": "Missing required module or invalid keybind fails cue vet -c.",
                "needs": [],
                "owns": [
                    ".admin/contracts/host-unification/modules/wezterm.cue",
                    "docs/binds.md",
                ],
            },
            "session": {
                "issue": 12,
                "title": "Session launcher dispatch contract",
                "obligation": "Enforce direct split-pane IPC and app2unit slice dispatch boundaries.",
                "source": ".admin/contracts/session/modules/launcher.cue",
                "ci": {
                    "profile": "offline",
                    "checks": ["cue-vet", "session-fixtures"],
                },
                "reject": "Wrapping split-pane in app2unit fails cue vet -c.",
                "needs": ["wezterm"],
                "owns": [
                    ".admin/contracts/session/modules/launcher.cue",
                ],
            },
        },
    }


def validate_proposal(cue_bin: str, proposal: dict[str, Any]) -> subprocess.CompletedProcess[str]:
    return run_cue(
        cue_bin,
        "vet",
        "-c",
        ".",
        "-d",
        "#Proposal",
        "json:",
        "-",
        stdin=json.dumps(proposal),
    )


def verify_requests(cue_bin: str, proposal: dict[str, Any]) -> dict[str, Any]:
    snippet = (
        "@experiment(functions)\n"
        "package check\n"
        'import "dotfiles.local/admin/.admin/contracts/implementation/schema"\n'
        f"_syntheticProposal: schema.#Proposal & {json.dumps(proposal)}\n"
        "requests: schema.#Requests(p: _syntheticProposal)\n"
    )
    out = require_ok(cue_bin, "export", "cue:", "-", "-e", "requests", stdin=snippet)
    requests = json.loads(out)
    expected = {
        "main": {
            "topic": proposal["topic"],
            "unit": "main",
            "profile": proposal["main"]["ci"]["profile"],
            "checks": proposal["main"]["ci"]["checks"],
        },
        **{
            name: {
                "topic": proposal["topic"],
                "unit": name,
                "profile": proposal["fragments"][name]["ci"]["profile"],
                "checks": proposal["fragments"][name]["ci"]["checks"],
            }
            for name in proposal["order"]
        },
    }
    check(requests == expected, f"#Requests output mismatch: {requests!r} != {expected!r}")
    return requests


def adversarial_cases(base: dict[str, Any]) -> list[tuple[str, dict[str, Any]]]:
    cases: list[tuple[str, dict[str, Any]]] = []

    def add(label: str, mutate) -> None:
        sample = copy.deepcopy(base)
        mutate(sample)
        cases.append((label, sample))

    add("self dependency", lambda p: p["fragments"]["session"].update({"needs": ["session"]}))

    def make_cycle(p: dict[str, Any]) -> None:
        p["fragments"]["wezterm"]["needs"] = ["session"]
        p["fragments"]["session"]["needs"] = ["wezterm"]

    add("cyclic dependency (a -> b -> a)", make_cycle)
    add("unknown prerequisite", lambda p: p["fragments"]["session"].update({"needs": ["missing"]}))
    add("duplicate issue matching umbrella", lambda p: p["fragments"]["session"].update({"issue": p["umbrella"]}))
    add("duplicate issue matching main.issue", lambda p: p["fragments"]["session"].update({"issue": p["main"]["issue"]}))
    add(
        "overlapping owns paths across fragments",
        lambda p: p["fragments"]["session"].update({"owns": list(p["fragments"]["wezterm"]["owns"])}),
    )
    add(
        "absent checks",
        lambda p: p["fragments"]["session"].update({"ci": {"profile": "offline", "checks": []}}),
    )
    add(
        "unrecognized CI profile",
        lambda p: p["fragments"]["session"].update({"ci": {"profile": "production", "checks": ["cue-vet"]}}),
    )
    add("all-zero baseline", lambda p: p.update({"baseline": "0" * 40}))
    add(
        "invalid underscore contract directory in source",
        lambda p: p["fragments"]["wezterm"].update({"source": ".admin/contracts/host_unification/main.cue"}),
    )

    return cases


def main() -> int:
    try:
        cue_bin = resolve_cue()
        require_ok(cue_bin, "fmt", "--check", "--files", ".")
        require_ok(cue_bin, "vet", "-c", ".")

        proposal = synthetic_proposal()
        pos = validate_proposal(cue_bin, proposal)
        check(
            pos.returncode == 0,
            f"synthetic positive #Proposal failed validation:\n{pos.stderr or pos.stdout}",
        )
        requests = verify_requests(cue_bin, proposal)

        cases = adversarial_cases(proposal)
        for label, sample in cases:
            proc = validate_proposal(cue_bin, sample)
            check(proc.returncode != 0, f"adversarial case unexpectedly accepted: {label}")

        print(
            f"PASS: schema fmt/vet, positive #Proposal + #Requests ({len(requests)} units), "
            f"and {len(cases)}/{len(cases)} adversarial negative mutations rejected."
        )
        return 0
    except (OSError, ValueError, json.JSONDecodeError) as exc:
        print(f"implementation schema check failed: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
