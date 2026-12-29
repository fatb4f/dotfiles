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

ALLOWED_MODES = {"0600", "0644", "0700", "0755"}
ZSH_TOMBSTONES = (".zshenv", ".zprofile", ".config/zsh")
RETIRED_XDG_TOMBSTONES = (
    ".local/state/zsh",
    ".cache/zsh",
    ".config/role-workflow.md",
    ".cache/dotfiles-context-graph",
)
STRICT_OWNED_DIRS = (
    ".config/autostart",
    ".config/fish",
    ".config/fuzzel",
    ".config/pinentry",
    ".config/wezterm",
)
STRICT_OWNED_IGNORED_FILES = (".config/fish/fish_variables",)
STRICT_OWNED_IGNORED_EMPTY_DIRS = (".config/fish/completions",)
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
    env_cue = os.environ.get("CUE_BIN")
    if env_cue:
        return env_cue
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

    if "bindsDoc" in manifest:
        binds_doc = manifest["bindsDoc"]
        if not isinstance(binds_doc, str) or not binds_doc:
            raise ValueError("manifest.bindsDoc must be a non-empty string")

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


def render_manifest_outputs(manifest: dict, artifacts: list[dict]) -> tuple[bytes, bytes]:
    checksum_lines: list[str] = []
    for art in artifacts:
        if art.get("kind", "file") == "file":
            data = art["contents"].encode("utf-8")
            checksum_lines.append(f"{sha256_bytes(data)}  files/{art['relPath']}")

    manifest_out: dict = {"artifacts": artifacts}
    if "actionCatalog" in manifest:
        manifest_out["actionCatalog"] = manifest["actionCatalog"]
    manifest_bytes = (json.dumps(manifest_out, indent=2, sort_keys=True) + "\n").encode("utf-8")
    checksum_lines.append(f"{sha256_bytes(manifest_bytes)}  manifest.json")
    checksum_lines.sort(key=lambda line: line.split("  ", 1)[1])
    sha256sums_bytes = ("\n".join(checksum_lines) + "\n").encode("utf-8")
    return manifest_bytes, sha256sums_bytes


def build(
    projector_dir: Path,
    dist_dir: Path,
    generated_dir: Path,
    binds_doc: Path,
    cue_bin: str,
) -> dict:
    manifest = export_manifest(projector_dir, cue_bin)
    artifacts = validate_manifest(manifest)
    manifest_bytes, sha256sums_bytes = render_manifest_outputs(manifest, artifacts)

    dist_dir.parent.mkdir(parents=True, exist_ok=True)
    tmp_dist = Path(tempfile.mkdtemp(prefix=f".{dist_dir.name}.tmp.", dir=dist_dir.parent))
    try:
        files_root = tmp_dist / "files"
        files_root.mkdir(parents=True, exist_ok=True)

        for art in artifacts:
            rel = art["relPath"]
            dest = files_root / rel
            if art.get("kind", "file") == "file":
                data = art["contents"].encode("utf-8")
                mode_int = int(art["mode"], 8)
                dest.parent.mkdir(parents=True, exist_ok=True)
                dest.write_bytes(data)
                os.chmod(dest, mode_int)
            else:
                dest.parent.mkdir(parents=True, exist_ok=True)
                os.symlink(art["linkTarget"], dest)

        (tmp_dist / "manifest.json").write_bytes(manifest_bytes)
        (tmp_dist / "SHA256SUMS").write_bytes(sha256sums_bytes)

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

    extras: list[str] = []
    if "actionCatalog" in manifest:
        actions_bytes = (json.dumps(manifest["actionCatalog"], indent=2, sort_keys=True) + "\n").encode("utf-8")
        atomic_write_bytes(generated_dir / "actions.json", actions_bytes, 0o644)
        extras.append(str(generated_dir / "actions.json"))

    if "bindsDoc" in manifest:
        atomic_write_bytes(binds_doc, manifest["bindsDoc"].encode("utf-8"), 0o644)
        extras.append(str(binds_doc))

    suffix = f" and {', '.join(extras)}" if extras else ""
    print(f"built {len(artifacts)} artifacts into {dist_dir}{suffix}")
    return manifest


def _check_regular_file(
    path: Path,
    expected_bytes: bytes,
    *,
    expected_executable: bool | None = None,
) -> str | None:
    try:
        st = os.lstat(path)
    except FileNotFoundError:
        return "missing"
    if not stat.S_ISREG(st.st_mode):
        return "expected regular file"
    if path.read_bytes() != expected_bytes:
        return "content mismatch"
    if expected_executable is not None:
        live_exec = bool(stat.S_IMODE(st.st_mode) & 0o111)
        if live_exec != expected_executable:
            want_desc = "executable" if expected_executable else "non-executable"
            got_desc = "executable" if live_exec else "non-executable"
            return f"mode mismatch (actual {got_desc}, want {want_desc})"
    return None


def check_generated(
    projector_dir: Path,
    dist_dir: Path,
    generated_dir: Path,
    binds_doc: Path,
    cue_bin: str,
) -> int:
    manifest = export_manifest(projector_dir, cue_bin)
    artifacts = validate_manifest(manifest)
    manifest_bytes, sha256sums_bytes = render_manifest_outputs(manifest, artifacts)

    drifts = 0

    def report(label: str, reason: str | None) -> None:
        nonlocal drifts
        if reason is not None:
            print(f"DRIFT {label}: {reason}")
            drifts += 1

    allowed_dist_top = {"files", "manifest.json", "SHA256SUMS"}
    if dist_dir.is_dir() and not dist_dir.is_symlink():
        for entry in sorted(dist_dir.iterdir(), key=lambda p: p.name):
            if entry.name not in allowed_dist_top:
                report(f"dist/{entry.name}", "stray top-level entry in dist/")
    else:
        report("dist", "missing directory")

    report("dist/manifest.json", _check_regular_file(dist_dir / "manifest.json", manifest_bytes))
    report("dist/SHA256SUMS", _check_regular_file(dist_dir / "SHA256SUMS", sha256sums_bytes))

    files_root = dist_dir / "files"
    expected_rels: set[str] = set()
    for art in artifacts:
        rel = art["relPath"]
        expected_rels.add(rel)
        staged = files_root / rel
        if art.get("kind", "file") == "file":
            expected_exec = bool(int(art["mode"], 8) & 0o111)
            reason = _check_regular_file(
                staged,
                art["contents"].encode("utf-8"),
                expected_executable=expected_exec,
            )
            report(f"dist/files/{rel}", reason)
        else:
            try:
                st = os.lstat(staged)
            except FileNotFoundError:
                report(f"dist/files/{rel}", "missing")
            else:
                if not stat.S_ISLNK(st.st_mode):
                    report(f"dist/files/{rel}", "expected symlink")
                else:
                    live_link = os.readlink(staged)
                    want_link = art["linkTarget"]
                    if live_link != want_link:
                        report(f"dist/files/{rel}", f"symlink mismatch (actual {live_link!r}, want {want_link!r})")

    expected_dirs: set[str] = set()
    for rel in expected_rels:
        parent = Path(rel).parent
        while parent != Path("."):
            expected_dirs.add(parent.as_posix())
            parent = parent.parent

    if files_root.is_dir() and not files_root.is_symlink():
        for root, dirs, files in os.walk(files_root, followlinks=False):
            root_path = Path(root)
            for d in list(dirs):
                dp = root_path / d
                rel = dp.relative_to(files_root).as_posix()
                if dp.is_symlink():
                    if rel not in expected_rels:
                        report(f"dist/files/{rel}", "stray extra symlink")
                    dirs.remove(d)
                elif rel not in expected_dirs:
                    report(f"dist/files/{rel}", "stray extra directory")
            for f in files:
                fp = root_path / f
                rel = fp.relative_to(files_root).as_posix()
                if rel not in expected_rels:
                    report(f"dist/files/{rel}", "stray extra file")
    else:
        report("dist/files", "missing directory")

    if "actionCatalog" in manifest:
        actions_bytes = (json.dumps(manifest["actionCatalog"], indent=2, sort_keys=True) + "\n").encode("utf-8")
        report("generated/actions.json", _check_regular_file(generated_dir / "actions.json", actions_bytes))

    if "bindsDoc" in manifest:
        report("docs/binds.md", _check_regular_file(binds_doc, manifest["bindsDoc"].encode("utf-8")))

    print(f"check-generated summary: {len(artifacts)} artifacts checked, {drifts} drift")
    return 1 if drifts else 0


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


def check_orphans(home: Path, dist_dir: Path) -> int:
    artifacts = load_dist_manifest(dist_dir)
    expected_rels = {art["relPath"] for art in artifacts}
    expected_dirs: set[str] = set()
    for rel in expected_rels:
        parent = Path(rel).parent
        while parent != Path("."):
            expected_dirs.add(parent.as_posix())
            parent = parent.parent

    orphans = 0

    def report(rel: str, reason: str) -> None:
        nonlocal orphans
        print(f"ORPHAN {rel}: {reason}")
        orphans += 1

    for owned_dir in STRICT_OWNED_DIRS:
        root_dir = home / owned_dir
        try:
            root_st = os.lstat(root_dir)
        except FileNotFoundError:
            continue
        if stat.S_ISLNK(root_st.st_mode) or not stat.S_ISDIR(root_st.st_mode):
            report(owned_dir, "expected managed directory")
            continue

        for root, dirs, files in os.walk(root_dir, followlinks=False):
            dirs.sort()
            files.sort()
            root_path = Path(root)
            for d in list(dirs):
                dp = root_path / d
                rel = dp.relative_to(home).as_posix()
                if dp.is_symlink():
                    if rel not in expected_rels:
                        report(rel, "unmanaged symlink in managed directory")
                    dirs.remove(d)
                elif rel not in expected_dirs:
                    if rel in STRICT_OWNED_IGNORED_EMPTY_DIRS and not any(dp.iterdir()):
                        dirs.remove(d)
                        continue
                    report(rel, "unmanaged directory in managed directory")
                    dirs.remove(d)
            for f in files:
                fp = root_path / f
                rel = fp.relative_to(home).as_posix()
                if rel in expected_rels or rel in STRICT_OWNED_IGNORED_FILES:
                    continue
                kind = "unmanaged symlink" if fp.is_symlink() else "unmanaged file"
                report(rel, f"{kind} in managed directory")

    for rel in ZSH_TOMBSTONES + RETIRED_XDG_TOMBSTONES:
        try:
            os.lstat(home / rel)
        except FileNotFoundError:
            continue
        report(rel, "retired tombstone present")

    print(f"check-orphans summary: {len(STRICT_OWNED_DIRS)} strict dirs audited, {orphans} orphan")
    return 1 if orphans else 0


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
    binds_doc: Path,
    state_dir: Path,
    cue_bin: str,
    *,
    retire_zsh: bool = False,
) -> int:
    build(projector_dir, dist_dir, generated_dir, binds_doc, cue_bin)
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
    mode.add_argument(
        "--build",
        action="store_true",
        help="export manifest to dist/, generated/actions.json, and docs/binds.md",
    )
    mode.add_argument(
        "--check-generated",
        action="store_true",
        help="verify dist/, generated/actions.json, and docs/binds.md match fresh CUE export (read-only)",
    )
    mode.add_argument("--check", action="store_true", help="compare live $HOME targets against dist/")
    mode.add_argument(
        "--check-orphans",
        action="store_true",
        help="audit strictly-owned managed directories and retired tombstones for stale leftovers (read-only)",
    )
    mode.add_argument("--apply", action="store_true", help="build, back up drift, and atomically install to $HOME")
    parser.add_argument("--retire-zsh", action="store_true", help="back up and remove retired zsh tombstones")
    parser.add_argument("--cue", default=None, help="CUE executable (defaults to $CUE_BIN or cue on PATH)")
    parser.add_argument("--projector", type=Path, default=HERE, help="projector contract directory")
    parser.add_argument("--home", type=Path, default=Path.home(), help="target home directory")
    parser.add_argument("--dist", type=Path, default=REPO_ROOT / "dist", help="staging directory")
    parser.add_argument("--generated", type=Path, default=REPO_ROOT / "generated", help="generated outputs directory")
    parser.add_argument(
        "--binds-doc",
        type=Path,
        default=REPO_ROOT / "docs" / "binds.md",
        help="generated bindings Markdown document path",
    )
    parser.add_argument(
        "--state",
        type=Path,
        default=Path.home() / ".local" / "state" / "dotfiles",
        help="local state directory for backups",
    )
    args = parser.parse_args()

    try:
        if args.build:
            build(args.projector, args.dist, args.generated, args.binds_doc, resolve_cue(args.cue))
            return 0
        if args.check_generated:
            return check_generated(args.projector, args.dist, args.generated, args.binds_doc, resolve_cue(args.cue))
        if args.check:
            return check(args.home, args.dist, retire_zsh=args.retire_zsh)
        if args.check_orphans:
            return check_orphans(args.home, args.dist)
        return apply(
            args.projector,
            args.home,
            args.dist,
            args.generated,
            args.binds_doc,
            args.state,
            resolve_cue(args.cue),
            retire_zsh=args.retire_zsh,
        )
    except (OSError, ValueError, RuntimeError, subprocess.CalledProcessError) as exc:
        print(f"deploy failed: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
