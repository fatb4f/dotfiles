"""Unit tests for deploy.py read-only orphan and tombstone auditing."""

from __future__ import annotations

import contextlib
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import deploy


class CheckOrphansTests(unittest.TestCase):
    def _write_manifest(self, dist_dir: Path, rel_paths: list[str]) -> None:
        dist_dir.mkdir(parents=True, exist_ok=True)
        artifacts = [
            {
                "id": f"art-{idx}",
                "relPath": rel,
                "kind": "file",
                "mode": "0644",
                "contents": "ok\n",
            }
            for idx, rel in enumerate(rel_paths)
        ]
        (dist_dir / "manifest.json").write_text(
            json.dumps({"artifacts": artifacts}, indent=2) + "\n",
            encoding="utf-8",
        )

    def _run_check_orphans(self, home: Path, dist_dir: Path) -> tuple[int, str]:
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            rc = deploy.check_orphans(home, dist_dir)
        return rc, buf.getvalue()

    def test_clean_strict_dirs_and_allowed_runtime_entries_pass(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            home = root / "home"
            dist_dir = root / "dist"
            managed = [
                ".config/wezterm/wezterm.lua",
                ".config/wezterm/modules/shell.lua",
                ".config/fish/config.fish",
                ".config/fish/conf.d/00-env.fish",
                ".config/fuzzel/fuzzel.ini",
                ".config/pinentry/preexec",
                ".config/autostart/iwgtk-indicator.desktop",
                ".config/environment.d/10_session_slices.conf",
                ".config/systemd/user/ignore-lid-switch.service",
            ]
            self._write_manifest(dist_dir, managed)
            for rel in managed:
                target = home / rel
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_text("ok\n", encoding="utf-8")

            # Allowed fish runtime artifacts
            (home / ".config/fish/fish_variables").write_text("# runtime\n", encoding="utf-8")
            (home / ".config/fish/completions").mkdir(parents=True, exist_ok=True)

            # Shared directories and forbidden directories must not be flagged
            (home / ".config/environment.d/00_init.conf").write_text("X=1\n", encoding="utf-8")
            (home / ".config/systemd/user/custom.service").write_text("[Unit]\n", encoding="utf-8")
            (home / ".config/nvim").mkdir(parents=True, exist_ok=True)
            (home / ".config/nvim/init.lua").write_text("-- unmanaged\n", encoding="utf-8")

            rc, out = self._run_check_orphans(home, dist_dir)
            self.assertEqual(rc, 0, out)
            self.assertIn("0 orphan", out)

    def test_detects_stray_files_dirs_symlinks_and_tombstones(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            home = root / "home"
            dist_dir = root / "dist"
            managed = [
                ".config/wezterm/wezterm.lua",
                ".config/fish/config.fish",
            ]
            self._write_manifest(dist_dir, managed)
            for rel in managed:
                target = home / rel
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_text("ok\n", encoding="utf-8")

            # Stray file, stray subdir, stray symlink inside strict managed dir
            (home / ".config/wezterm/wezterm.sh").write_text("old\n", encoding="utf-8")
            (home / ".config/wezterm/legacy").mkdir(parents=True, exist_ok=True)
            (home / ".config/wezterm/legacy/dead.lua").write_text("old\n", encoding="utf-8")
            (home / ".config/wezterm/dangling.lua").symlink_to("/nonexistent")

            # Non-empty fish completions dir should be flagged
            (home / ".config/fish/completions").mkdir(parents=True, exist_ok=True)
            (home / ".config/fish/completions/old.fish").write_text("old\n", encoding="utf-8")

            # Retired XDG tombstone
            (home / ".local/state/zsh").mkdir(parents=True, exist_ok=True)
            (home / ".config/role-workflow.md").write_text("old\n", encoding="utf-8")

            rc, out = self._run_check_orphans(home, dist_dir)
            self.assertEqual(rc, 1, out)
            self.assertIn("ORPHAN .config/wezterm/wezterm.sh: unmanaged file", out)
            self.assertIn("ORPHAN .config/wezterm/legacy: unmanaged directory", out)
            self.assertNotIn("dead.lua", out)
            self.assertIn("ORPHAN .config/wezterm/dangling.lua: unmanaged symlink", out)
            self.assertIn("ORPHAN .config/fish/completions: unmanaged directory", out)
            self.assertIn("ORPHAN .local/state/zsh: retired tombstone present", out)
            self.assertIn("ORPHAN .config/role-workflow.md: retired tombstone present", out)


if __name__ == "__main__":
    unittest.main()
