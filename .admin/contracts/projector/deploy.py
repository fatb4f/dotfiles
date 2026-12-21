"""Export, verify, and atomically deploy CUE-projected dotfiles artifacts."""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
REPO_ROOT = HERE.parents[2]
PINNED_CUE = "/home/_404/.local/share/go/bin/cue"

ALLOWED_MODES = {"0600", "0644", "0700", "0755"}
ZSH_TOMBSTONES = (".zshenv", ".zprofile", ".config/zsh")
FORBIDDEN_PREFIXES = (
    ".config/nvim",
    ".config/helix",
    ".config/hypr",
    ".config/pinnacle-desktop",
    ".passage",
    ".mullvad-browser/native-messaging-hosts",
    ".zshenv",
    ".zprofile",
    ".zshrc",
    ".config/zsh",
)


def resolve_cue(requested: str | None) -> str:
    if requested:
        return requested
    if Path(PINNED_CUE).is_file():
        return PINNED_CUE
    found = shutil.which("cue")
    if found:
        return found
    raise ValueError("cue executable not found")


def validate_rel_path(rel_path: str) -> None:
    if not rel_path or "\n" in rel_path or "\r" in rel_path or "\x00" in rel_path:
        raise ValueError(f"invalid relPath: {rel_path!r}")
    if rel_path.startswith("/") or rel_path.endswith("/") or "//" in rel_path:
        raise ValueError(f"non-normalized relPath: {rel_path!r}")
    parts = rel_path.split("/")
    if any(p in ("", ".", "..") for p in parts):
        raise ValueError(f"traversal or empty segment in relPath: {rel_path!r}")
    if parts[-1] == "fish_variables":
        raise ValueError(f"forbidden fish_variables target: {rel_path!r}")
    for prefix in FORBIDDEN_PREFIXES:
        if rel_path == prefix or rel_path.startswith(f"{prefix}/"):
            raise ValueError(f"forbidden unmanaged target path: {rel_path!r}")


def validate_manifest(manifest: dict) -> list[dict]:
    artifacts = manifest.get("artifacts")
    if not isinstance(artifacts, list):
        raise ValueError("manifest.artifacts must be a list")
    seen_ids: set[str] = set()
    seen_paths: set[str] = set()
    normalized: list[dict] = []
    for art in artifacts:
        if not isinstance(art, dict):
            raise ValueError(f"artifact must be an object: {art!r}")
        art_id = art.get("id")
        rel_path = art.get("relPath")
        kind = art.get("kind", "file")
        if not isinstance(art_id, str) or not art_id:
            raise ValueError(f"invalid artifact id: {art!r}")
        if art_id in seen_ids:
            raise ValueError(f"duplicate artifact id: {art_id!r}")
        if not isinstance(rel_path, str):
            raise ValueError(f"invalid artifact relPath: {art!r}")
        validate_rel_path(rel_path)
        if rel_path in seen_paths:
            raise ValueError(f"duplicate artifact relPath: {rel_path!r}")
        seen_ids.add(art_id)
        seen_paths.add(rel_path)

        if kind == "file":
            mode = art.get("mode")
            contents = art.get("contents")
            if mode not in ALLOWED_MODES:
                raise ValueError(f"invalid mode {mode!r} for {rel_path!r}")
            if not isinstance(contents, str):
                raise ValueError(f"invalid contents for {rel_path!r}")
        elif kind == "symlink":
            link_target = art.get("linkTarget")
            if not isinstance(link_target, str) or not link_target:
                raise ValueError(f"invalid linkTarget for {rel_path!r}")
        else:
            raise ValueError(f"unsupported artifact kind {kind!r} for {rel_path!r}")
        normalized.append(art)

    if "actionCatalog" in manifest:
        catalog = manifest["actionCatalog"]
        if not isinstance(catalog, dict) or catalog.get("schema") != "desktop.external-actions/v1":
            raise ValueError("manifest.actionCatalog must use schema desktop.external-actions/v1")

    return sorted(normalized, key=lambda item: item["relPath"])


def export_manifest(projector_dir: Path, cue_bin: str) -> dict:
    raw = subprocess.check_output(
        [cue_bin, "export", ".", "-e", "manifest"],
        cwd=projector_dir,
    )
    return json.loads(raw)


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def atomic_write_bytes(dest: Path, data: bytes, mode: int) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".tmp.{dest.name}.", dir=dest.parent)
    tmp_path = Path(tmp_name)
    try:
        with os.fdopen(fd, "wb") as fh:
            fh.write(data)
            fh.flush()
            os.fsync(fh.fileno())
        os.chmod(tmp_path, mode)
        os.replace(tmp_path, dest)
    except Exception:
        tmp_path.unlink(missing_ok=True)
        raise


def atomic_write_symlink(dest: Path, link_target: str) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    tmp_link = dest.parent / f".tmp.{dest.name}.{os.getpid()}"
    if tmp_link.exists() or tmp_link.is_symlink():
        tmp_link.unlink()
    try:
        os.symlink(link_target, tmp_link)
        os.replace(tmp_link, dest)
    except Exception:
        tmp_link.unlink(missing_ok=True)
        raise


def build(projector_dir: Path, dist_dir: Path, generated_dir: Path, cue_bin: str) -> dict:
    manifest = export_manifest(projector_dir, cue_bin)
    artifacts = validate_manifest(manifest)

    dist_dir.parent.mkdir(parents=True, exist_ok=True)
    tmp_dist = Path(tempfile.mkdtemp(prefix=f".{dist_dir.name}.tmp.", dir=dist_dir.parent))
    try:
        files_root = tmp_dist / "files"
        files_root.mkdir(parents=True, exist_ok=True)
        checksum_lines: list[str] = []

        for art in artifacts:
            rel = art["relPath"]
            dest = files_root / rel
            if art.get("kind", "file") == "file":
                data = art["contents"].encode("utf-8")
                mode_int = int(art["mode"], 8)
                dest.parent.mkdir(parents=True, exist_ok=True)
                dest.write_bytes(data)
                os.chmod(dest, mode_int)
                checksum_lines.append(f"{sha256_bytes(data)}  files/{rel}")
            else:
                dest.parent.mkdir(parents=True, exist_ok=True)
                os.symlink(art["linkTarget"], dest)

        manifest_out = {
            "artifacts": artifacts,
        }
        if "actionCatalog" in manifest:
            manifest_out["actionCatalog"] = manifest["actionCatalog"]
        manifest_bytes = (json.dumps(manifest_out, indent=2, sort_keys=True) + "\n").encode("utf-8")
        (tmp_dist / "manifest.json").write_bytes(manifest_bytes)
        checksum_lines.append(f"{sha256_bytes(manifest_bytes)}  manifest.json")

        checksum_lines.sort(key=lambda line: line.split("  ", 1)[1])
        (tmp_dist / "SHA256SUMS").write_text("\n".join(checksum_lines) + "\n", encoding="utf-8")

        if dist_dir.exists() or dist_dir.is_symlink():
            if dist_dir.is_dir() and not dist_dir.is_symlink():
                old_dist = dist_dir.with_name(f".{dist_dir.name}.old.{os.getpid()}")
                if old_dist.exists():
                    shutil.rmtree(old_dist)
                os.replace(dist_dir, old_dist)
                os.replace(tmp_dist, dist_dir)
                shutil.rmtree(old_dist)
            else:
                dist_dir.unlink()
                os.replace(tmp_dist, dist_dir)
        else:
            os.replace(tmp_dist, dist_dir)
    except Exception:
        shutil.rmtree(tmp_dist, ignore_errors=True)
        raise

    actions_written = False
    if "actionCatalog" in manifest:
        actions_bytes = (json.dumps(manifest["actionCatalog"], indent=2, sort_keys=True) + "\n").encode("utf-8")
        atomic_write_bytes(generated_dir / "actions.json", actions_bytes, 0o644)
        actions_written = True

    print(
        f"built {len(artifacts)} artifacts into {dist_dir}"
        + (f" and {generated_dir / 'actions.json'}" if actions_written else "")
    )
    return manifest


def load_dist_manifest(dist_dir: Path) -> list[dict]:
    manifest_path = dist_dir / "manifest.json"
    if not manifest_path.is_file():
        raise ValueError(f"missing {manifest_path}; run with --build first")
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    return validate_manifest(manifest)


def resolve_under_home(home: Path, rel_path: str) -> Path:
    validate_rel_path(rel_path)
    target = home / rel_path
    resolved_home = home.resolve()
    resolved_parent = target.parent.resolve()
    if resolved_parent != resolved_home and resolved_home not in resolved_parent.parents:
        raise ValueError(f"resolved parent escapes home: {target}")
    return target


def inspect_artifact(home: Path, dist_dir: Path, art: dict) -> str | None:
    rel = art["relPath"]
    target = home / rel
    try:
        st = os.lstat(target)
    except FileNotFoundError:
        return "missing"

    if art.get("kind", "file") == "file":
        if not stat.S_ISREG(st.st_mode):
            return "expected regular file"
        staged = dist_dir / "files" / rel
        if not staged.is_file() or staged.is_symlink():
            return "missing staged artifact"
        if target.read_bytes() != staged.read_bytes():
            return "content mismatch"
        live_mode = stat.S_IMODE(st.st_mode)
        want_mode = int(art["mode"], 8)
        if live_mode != want_mode:
            return f"mode mismatch (live {live_mode:04o}, want {want_mode:04o})"
        return None

    if not stat.S_ISLNK(st.st_mode):
        return "expected symlink"
    live_link = os.readlink(target)
    want_link = art["linkTarget"]
    if live_link != want_link:
        return f"symlink mismatch (live {live_link!r}, want {want_link!r})"
    return None


def check(home: Path, dist_dir: Path, *, retire_zsh: bool = False) -> int:
    artifacts = load_dist_manifest(dist_dir)
    drifts = 0
    for art in artifacts:
        reason = inspect_artifact(home, dist_dir, art)
        if reason is not None:
            print(f"DRIFT {art['relPath']}: {reason}")
            drifts += 1
        else:
            print(f"OK {art['relPath']}")

    if retire_zsh:
        for rel in ZSH_TOMBSTONES:
            target = home / rel
            try:
                os.lstat(target)
            except FileNotFoundError:
                continue
            print(f"DRIFT {rel}: retired zsh tombstone present")
            drifts += 1

    print(f"check summary: {len(artifacts) - min(drifts, len(artifacts))} ok, {drifts} drift")
    return 1 if drifts else 0


def backup_path(src: Path, backup_root: Path, rel_path: str) -> Path:
    backup_root.mkdir(parents=True, exist_ok=True)
    os.chmod(backup_root, 0o700)
    dst = backup_root / rel_path
    dst.parent.mkdir(parents=True, exist_ok=True)
    st = os.lstat(src)
    if stat.S_ISDIR(st.st_mode) and not stat.S_ISLNK(st.st_mode):
        shutil.copytree(src, dst, symlinks=True)
    elif stat.S_ISLNK(st.st_mode):
        os.symlink(os.readlink(src), dst)
    else:
        shutil.copy2(src, dst, follow_symlinks=False)
    return dst


def apply(
    projector_dir: Path,
    home: Path,
    dist_dir: Path,
    generated_dir: Path,
    state_dir: Path,
    cue_bin: str,
    *,
    retire_zsh: bool = False,
) -> int:
    build(projector_dir, dist_dir, generated_dir, cue_bin)
    artifacts = load_dist_manifest(dist_dir)

    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    backup_root = state_dir / "backups" / stamp
    backed_up = 0
    changed = 0
    retired = 0

    for art in artifacts:
        rel = art["relPath"]
        reason = inspect_artifact(home, dist_dir, art)
        if reason is None:
            continue
        target = resolve_under_home(home, rel)
        try:
            st = os.lstat(target)
        except FileNotFoundError:
            st = None

        if st is not None:
            if stat.S_ISDIR(st.st_mode) and not stat.S_ISLNK(st.st_mode):
                backup_path(target, backup_root, rel)
                raise RuntimeError(f"refusing to replace directory at {target} (backed up to {backup_root / rel})")
            backup_path(target, backup_root, rel)
            backed_up += 1

        if art.get("kind", "file") == "file":
            data = (dist_dir / "files" / rel).read_bytes()
            atomic_write_bytes(target, data, int(art["mode"], 8))
        else:
            atomic_write_symlink(target, art["linkTarget"])
        print(f"APPLIED {rel} ({reason})")
        changed += 1

    if retire_zsh:
        for rel in ZSH_TOMBSTONES:
            target = home / rel
            try:
                st = os.lstat(target)
            except FileNotFoundError:
                continue
            dst = backup_path(target, backup_root, rel)
            if not (dst.exists() or dst.is_symlink()):
                raise RuntimeError(f"backup verification failed for {dst}")
            backed_up += 1
            if stat.S_ISDIR(st.st_mode) and not stat.S_ISLNK(st.st_mode):
                shutil.rmtree(target)
            else:
                target.unlink()
            print(f"RETIRED {rel} -> {dst}")
            retired += 1

    summary = f"apply summary: {changed} applied, {retired} retired, {backed_up} backed up"
    if backed_up:
        summary += f" (backup: {backup_root})"
    print(summary)
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--build", action="store_true", help="export manifest to dist/ and generated/actions.json")
    mode.add_argument("--check", action="store_true", help="compare live $HOME targets against dist/")
    mode.add_argument("--apply", action="store_true", help="build, back up drift, and atomically install to $HOME")
    parser.add_argument("--retire-zsh", action="store_true", help="back up and remove retired zsh tombstones")
    parser.add_argument("--cue", default=None, help="CUE executable (defaults to pinned v0.18.1)")
    parser.add_argument("--projector", type=Path, default=HERE, help="projector contract directory")
    parser.add_argument("--home", type=Path, default=Path.home(), help="target home directory")
    parser.add_argument("--dist", type=Path, default=REPO_ROOT / "dist", help="staging directory")
    parser.add_argument("--generated", type=Path, default=REPO_ROOT / "generated", help="generated outputs directory")
    parser.add_argument(
        "--state",
        type=Path,
        default=Path.home() / ".local" / "state" / "dotfiles",
        help="local state directory for backups",
    )
    args = parser.parse_args()

    try:
        if args.build:
            build(args.projector, args.dist, args.generated, resolve_cue(args.cue))
            return 0
        if args.check:
            return check(args.home, args.dist, retire_zsh=args.retire_zsh)
        return apply(
            args.projector,
            args.home,
            args.dist,
            args.generated,
            args.state,
            resolve_cue(args.cue),
            retire_zsh=args.retire_zsh,
        )
    except (OSError, ValueError, RuntimeError, subprocess.CalledProcessError) as exc:
        print(f"deploy failed: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
