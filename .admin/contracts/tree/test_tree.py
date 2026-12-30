"""Unit tests for .admin/contracts/tree/check.py."""

from __future__ import annotations

from pathlib import Path
import subprocess
import tempfile
import unittest

import check


def touch(path: Path, contents: str = "") -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(contents, encoding="utf-8")


class TreeCheckTest(unittest.TestCase):
    def test_clean_tree_passes_and_excluded_dirs_ignored(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            touch(root / "cue.mod" / "module.cue", 'module: "dotfiles.local/admin@v0"\n')
            touch(root / ".admin" / "contracts" / "session" / "main.cue", "package session\n")
            touch(root / ".admin" / "contracts" / "session" / "fixtures" / "negative" / "x" / "a.cue", "package x\n")
            touch(root / ".venv" / "lib" / "ignored.cue", "package ignored\n")
            touch(root / "dist" / "ignored.cue", "package ignored\n")
            self.assertEqual(check.check(root), 0)

    def test_top_level_contracts_dir_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            touch(root / "contracts" / "passage-rage" / "schema.cue", "package p\n")
            self.assertNotEqual(check.check(root), 0)

    def test_stray_cue_outside_admin_contracts_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            touch(root / "misc" / "bad.cue", "package bad\n")
            self.assertNotEqual(check.check(root), 0)

    def test_stray_cue_in_github_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            touch(root / ".github" / "contracts" / "ci.cue", "package ci\n")
            self.assertNotEqual(check.check(root), 0)

    def test_cue_directly_under_admin_contracts_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            touch(root / ".admin" / "contracts" / "loose.cue", "package loose\n")
            self.assertNotEqual(check.check(root), 0)

    def test_extra_cue_in_cue_mod_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            touch(root / "cue.mod" / "module.cue", 'module: "dotfiles.local/admin@v0"\n')
            touch(root / "cue.mod" / "extra.cue", "package extra\n")
            self.assertNotEqual(check.check(root), 0)

    def test_forbidden_top_level_retired_dirs_rejected(self) -> None:
        for rel in (
            Path("chezmoi") / "dot_bashrc",
            Path("shell-wrap") / "README.md",
            Path(".codex") / "legacy" / "schema.cue",
        ):
            with self.subTest(rel=str(rel)), tempfile.TemporaryDirectory() as tmp:
                root = Path(tmp)
                touch(root / rel, "")
                self.assertNotEqual(check.check(root), 0)

    def test_git_index_mode_detects_forbidden_and_allows_clean(self) -> None:
        for rel in (
            Path("chezmoi") / "dot_bashrc",
            Path("shell-wrap") / "README.md",
            Path(".codex") / "old.cue",
        ):
            with self.subTest(rel=str(rel)), tempfile.TemporaryDirectory() as tmp:
                root = Path(tmp)
                subprocess.check_call(["git", "init", "-q"], cwd=root)
                touch(root / "cue.mod" / "module.cue", 'module: "dotfiles.local/admin@v0"\n')
                touch(root / ".admin" / "contracts" / "foundation" / "types.cue", "package foundation\n")
                touch(root / "dist" / "ignored.cue", "package ignored\n")
                subprocess.check_call(["git", "add", "."], cwd=root)
                self.assertEqual(check.check(root, index=True), 0)

                touch(root / rel, "")
                subprocess.check_call(["git", "add", "."], cwd=root)
                self.assertNotEqual(check.check(root, index=True), 0)


if __name__ == "__main__":
    unittest.main()
