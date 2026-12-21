@experiment(functions)

package passage

import (
	"encoding/json"
	"strings"
	"dotfiles.local/admin/.admin/contracts/foundation"
)

_bemenuOptsParts: strings.Split(usageContract.pinentry.bemenuOpts, " ")
_bemenuLine1:     strings.Join(_bemenuOptsParts[:8], " ")
_bemenuLine2:     strings.Join(_bemenuOptsParts[8:16], " ")
_bemenuLine3:     strings.Join(_bemenuOptsParts[16:24], " ")
_bemenuLine4:     strings.Join(_bemenuOptsParts[24:32], " ")
_bemenuLine5:     strings.Join(_bemenuOptsParts[32:], " ")

_clipFlagsPy:    strings.Join([for f in usageContract.fuzzelPicker.clipboardFlags {json.Marshal(f)}], ", ")
_excludedBucket: usageContract.fuzzelPicker.excludedTopBuckets[0]

_passageFuzzelScript: #"""
#!/usr/bin/python3 -I
"""Pick a Passage file by its public path. Decrypt only the selected entry."""
import fcntl
import json
import os
from pathlib import Path
import re
import resource
import stat
import subprocess
import time
import unicodedata

BASE = Path.home() / ".passage"
STORE = BASE / "store"
RAGE = Path(os.environ.get("PASSAGE_AGE") or "\#(usageContract.cryptography.ageImplementation)")
DEFAULT_BEMENU_OPTS = (
    "\#(_bemenuLine1) "
    "\#(_bemenuLine2) "
    "\#(_bemenuLine3) "
    "\#(_bemenuLine4) "
    "\#(_bemenuLine5)"
)
TTL = \#(usageContract.fuzzelPicker.clipboardTTLSeconds)
MENU = [
    "/usr/bin/fuzzel", "--dmenu", "--index", "--only-match", "--no-run-if-empty",
    "--no-icons", "--minimal-lines", "--lines=12", "--width=58",
    "--prompt=Passage  ", "--placeholder=Search sites and accounts",
    "--mesg=Enter   Copy password       Shift+Enter   Copy username",
    "--override=cache=\#(usageContract.fuzzelPicker.cachePath)", "--override=auto-select=no",
    "--override=key-bindings.execute-input=none",
    "--override=key-bindings.execute-or-next=none",
    "--override=key-bindings.custom-1=Shift+Return Shift+KP_Enter",
    "--log-no-syslog", "--log-level=none",
]


def notice(message):
    # Only fixed messages. Never include paths, decrypted data, or program output.
    try:
        subprocess.run(["/usr/bin/notify-send", "-a", "Passage", "-t", "3500",
                        "Passage", message], timeout=4, capture_output=True)
    except (OSError, subprocess.TimeoutExpired):
        pass


def entries():
    result = []
    for folder, dirs, files in STORE.walk(follow_symlinks=False):
        dirs[:] = [d for d in dirs if not d.startswith(".")
                   and not (folder == STORE and d == "\#(_excludedBucket)")]
        for name in files:
            path = folder / name
            if name.startswith(".") or not name.endswith(".age") or not path.is_file(follow_symlinks=False):
                continue
            label = path.relative_to(STORE).with_suffix("").as_posix()
            if any(unicodedata.category(c).startswith("C") for c in label):
                continue
            result.append((label, path))
    return sorted(result, key=lambda pair: pair[0].casefold())


def wait_for_launcher():
    # An app launched from Fuzzel can start before the parent releases its lock.
    display = os.environ["WAYLAND_DISPLAY"]
    if "/" in display:
        return
    lock = Path(os.environ["XDG_RUNTIME_DIR"]) / f"fuzzel-{display}.lock"
    try:
        with lock.open("rb") as handle:
            for _ in range(50):
                try:
                    fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
                    break
                except BlockingIOError:
                    time.sleep(0.02)
    except FileNotFoundError:
        pass


def field(clear, username):
    password, _, metadata = clear.partition(b"\n")
    if not username:
        return password
    for line in metadata.split(b"\n"):
        key, sep, value = line.partition(b": ")
        if sep and key in (b"username", b"login"):
            return value
        if sep and key == b"username-json":
            text = json.loads(value)
            return text.encode() if isinstance(text, str) else b""
    return b""


def main():
    os.umask(0o077)
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    if not os.environ.get("WAYLAND_DISPLAY") or not os.environ.get("XDG_RUNTIME_DIR"):
        return 1
    choices = entries()
    if not choices:
        notice("No password entries found.")
        return 1
    wait_for_launcher()
    result = subprocess.run(MENU, capture_output=True,
                            input="".join(label + "\n" for label, _ in choices).encode())
    index = result.stdout.strip()
    if result.returncode == 2:
        return 0
    if result.returncode not in (0, 10) or not re.fullmatch(rb"[0-9]{1,9}", index):
        return 1
    if int(index) >= len(choices):
        return 1

    # Keep the selected site and all credential fields out of command arguments.
    path = choices[int(index)][1]
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    with os.fdopen(fd, "rb") as entry:
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid():
            return 1
        decrypted = subprocess.run(
            [RAGE, "-d", "-i", BASE / "identities"], stdin=entry, capture_output=True,
            env=dict(
                os.environ,
                PINENTRY_PROGRAM=os.environ.get("PINENTRY_PROGRAM") or str(Path.home() / ".local/bin/pinentry-bemenu-wrap"),
                BEMENU_OPTS=os.environ.get("BEMENU_OPTS") or DEFAULT_BEMENU_OPTS,
            ),
            timeout=120,
        )
    if decrypted.returncode or not decrypted.stdout:
        notice("Unlock cancelled or entry unavailable.")
        return 1
    username = result.returncode == 10
    value = field(decrypted.stdout, username)
    del decrypted
    if not value:
        notice("No username saved." if username else "No password saved.")
        return 1
    # End only our own clipboard owner. Never read, restore, or clear a newer copy.
    try:
        subprocess.run(
            ["\#(usageContract.fuzzelPicker.clipboardCommand)", \#(_clipFlagsPy)],
            input=value, capture_output=True, check=True, timeout=TTL,
        )
    except subprocess.TimeoutExpired:
        pass
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (OSError, ValueError, subprocess.SubprocessError):
        notice("Could not complete the selection. Try again.")
        raise SystemExit(1)

"""#

_pinentryWrapScript: #"""
#!/usr/bin/python3 -I
"""Assuan pinentry adapter spawning a fresh pinentry-bemenu per dialog (fixes SETREPEAT, SETTIMEOUT, and Wayland re-open)."""
import os
import resource
import subprocess
import sys

DEFAULT_BEMENU_OPTS = (
    "\#(_bemenuLine1) "
    "\#(_bemenuLine2) "
    "\#(_bemenuLine3) "
    "\#(_bemenuLine4) "
    "\#(_bemenuLine5)"
)


def extract_pin(lines: list[bytes]) -> bytes:
    parts: list[bytes] = []
    for ln in lines:
        if ln.startswith(b"D "):
            parts.append(ln[2:].rstrip(b"\r\n"))
        elif ln in (b"D\n", b"D\r\n"):
            parts.append(b"")
    return b"".join(parts)


def main() -> int:
    os.umask(0o077)
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    env = dict(os.environ)
    if not env.get("PINENTRY_BEMENU_BIN") and (
        not env.get("WAYLAND_DISPLAY") or env.get("SSH_CONNECTION") or env.get("SSH_TTY")
    ):
        tty_bin = "\#(usageContract.pinentry.dumbTermFallback)" if env.get("TERM") in (None, "", "dumb") else "\#(usageContract.pinentry.sshTtyFallback)"
        os.execv(tty_bin, [tty_bin, *sys.argv[1:]])

    env.setdefault("BEMENU_OPTS", DEFAULT_BEMENU_OPTS)
    env.setdefault("BEMENU_BACKEND", "\#(usageContract.pinentry.waylandBackendEnv)")
    backend = env.get("PINENTRY_BEMENU_BIN") or "\#(usageContract.pinentry.waylandBackend)"
    cli_args = sys.argv[1:]

    u_in = sys.stdin.buffer
    u_out = sys.stdout.buffer
    u_out.write(f"OK pinentry-bemenu-wrap, process {os.getpid()}\n".encode("ascii"))
    u_out.flush()

    state: dict[bytes, bytes | None] = {
        b"SETTITLE": None,
        b"SETDESC": None,
        b"SETPROMPT": None,
        b"SETOK": None,
        b"SETCANCEL": None,
        b"SETNOTOK": None,
        b"SETERROR": None,
    }
    options: list[bytes] = []
    want_repeat = False
    repeat_prompt = b"Confirm passphrase"
    repeat_error = b"Inputs do not match"

    def run_dialog(
        action_line: bytes,
        prompt_override: bytes | None = None,
        error_override: bytes | None = None,
    ) -> tuple[list[bytes], bytes]:
        child = subprocess.Popen(
            [backend, *cli_args],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            env=env,
        )
        assert child.stdin is not None and child.stdout is not None
        c_in = child.stdin
        c_out = child.stdout

        def ask(cmd_line: bytes) -> tuple[list[bytes], bytes]:
            c_in.write(cmd_line)
            c_in.flush()
            inter: list[bytes] = []
            while True:
                resp = c_out.readline()
                if not resp:
                    return inter, b"ERR 83886179 Pinentry EOF\n"
                if resp.startswith(b"OK") or resp.startswith(b"ERR "):
                    return inter, resp
                inter.append(resp)

        try:
            greeting = c_out.readline()
            if not greeting or not greeting.startswith(b"OK"):
                return [], greeting or b"ERR 83886179 Pinentry failed to start\n"
            for opt in options:
                ask(b"OPTION " + opt + b"\n")
            for key in (b"SETTITLE", b"SETDESC", b"SETOK", b"SETCANCEL", b"SETNOTOK"):
                val = state[key]
                if val is not None:
                    ask(key + b" " + val + b"\n")
            eff_prompt = prompt_override if prompt_override is not None else state[b"SETPROMPT"]
            if eff_prompt is not None:
                ask(b"SETPROMPT " + eff_prompt + b"\n")
            eff_err = error_override if error_override is not None else state[b"SETERROR"]
            if eff_err:
                ask(b"SETERROR " + eff_err + b"\n")
            inter, final = ask(action_line)
            try:
                ask(b"BYE\n")
            except OSError:
                pass
            return inter, final
        finally:
            try:
                c_in.close()
            except OSError:
                pass
            try:
                child.wait(timeout=3)
            except subprocess.TimeoutExpired:
                child.kill()
                child.wait()

    def send_lines(inter: list[bytes], final: bytes) -> None:
        for ln in inter:
            u_out.write(ln)
        u_out.write(final)
        u_out.flush()

    while True:
        raw = u_in.readline()
        if not raw:
            break
        stripped = raw.rstrip(b"\r\n")
        if not stripped or stripped.startswith(b"#"):
            continue
        verb, _, arg = stripped.partition(b" ")
        uverb = verb.upper()

        if uverb in state:
            state[uverb] = arg if arg else None
            u_out.write(b"OK\n")
            u_out.flush()
        elif uverb in (b"SETTIMEOUT", b"NOP"):
            u_out.write(b"OK\n")
            u_out.flush()
        elif uverb == b"SETREPEAT":
            want_repeat = True
            if arg.strip():
                repeat_prompt = arg.strip()
            u_out.write(b"OK\n")
            u_out.flush()
        elif uverb == b"SETREPEATERROR":
            if arg.strip():
                repeat_error = arg.strip()
            u_out.write(b"OK\n")
            u_out.flush()
        elif uverb == b"OPTION":
            if arg and not arg.lower().startswith(b"display="):
                options.append(arg)
            u_out.write(b"OK\n")
            u_out.flush()
        elif uverb == b"RESET":
            for k in state:
                state[k] = None
            options.clear()
            want_repeat = False
            u_out.write(b"OK\n")
            u_out.flush()
        elif uverb == b"GETINFO":
            sub = arg.strip().lower()
            if sub == b"pid":
                u_out.write(f"D {os.getpid()}\nOK\n".encode("ascii"))
            elif sub == b"version":
                u_out.write(b"D 0.14.0\nOK\n")
            else:
                u_out.write(b"OK\n")
            u_out.flush()
        elif uverb == b"GETPIN":
            if not want_repeat:
                inter, final = run_dialog(b"GETPIN\n")
                state[b"SETERROR"] = None
                if final.startswith(b"OK") and not extract_pin(inter):
                    u_out.write(b"ERR 83886179 Empty passphrase cancelled\n")
                    u_out.flush()
                else:
                    send_lines(inter, final)
            else:
                cur_err = state[b"SETERROR"]
                state[b"SETERROR"] = None
                while True:
                    inter1, final1 = run_dialog(b"GETPIN\n", error_override=cur_err)
                    if not final1.startswith(b"OK"):
                        want_repeat = False
                        send_lines(inter1, final1)
                        break
                    if not extract_pin(inter1):
                        want_repeat = False
                        u_out.write(b"ERR 83886179 Empty passphrase cancelled\n")
                        u_out.flush()
                        break
                    inter2, final2 = run_dialog(
                        b"GETPIN\n",
                        prompt_override=repeat_prompt,
                        error_override=b"",
                    )
                    if not final2.startswith(b"OK"):
                        want_repeat = False
                        send_lines(inter2, final2)
                        break
                    if extract_pin(inter1) == extract_pin(inter2):
                        want_repeat = False
                        u_out.write(b"S PIN_REPEATED\n")
                        send_lines(inter1, final1)
                        break
                    cur_err = repeat_error
        elif uverb in (b"CONFIRM", b"MESSAGE"):
            inter, final = run_dialog(uverb + (b" " + arg if arg else b"") + b"\n")
            state[b"SETERROR"] = None
            send_lines(inter, final)
        elif uverb == b"BYE":
            u_out.write(b"OK closing connection\n")
            u_out.flush()
            break
        else:
            u_out.write(b"OK\n")
            u_out.flush()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

"""#

_browserpassScript: #"""
#!/usr/bin/python3 -I
"""Browserpass v3 native-messaging host backed by Passage (.age) + rage."""
import json
import os
from pathlib import Path
import resource
import shutil
import stat
import struct
import subprocess
import sys

VERSION = \#(usageContract.browserpass.implementedVersion)
MAX_FRAME = 4 * 1024 * 1024
DEFAULT_BEMENU_OPTS = (
    "\#(_bemenuLine1) "
    "\#(_bemenuLine2) "
    "\#(_bemenuLine3) "
    "\#(_bemenuLine4) "
    "\#(_bemenuLine5)"
)


def resolve_bin(env_key: str, default: str) -> str:
    val = os.environ.get(env_key) or default
    if "/" in val:
        return val
    return shutil.which(val) or default


RAGE = resolve_bin("PASSAGE_AGE", "\#(usageContract.cryptography.ageImplementation)")
RAGE_KEYGEN = shutil.which("rage-keygen") or "\#(usageContract.cryptography.keygenImplementation)"
PINENTRY = resolve_bin("PINENTRY_PROGRAM", str(Path.home() / ".local/bin/pinentry-bemenu-wrap"))
DEFAULT_STORE = Path(os.environ.get("PASSAGE_DIR") or (Path.home() / ".passage/store"))
IDENTITIES = Path(os.environ.get("PASSAGE_IDENTITIES_FILE") or (Path.home() / ".passage/identities"))


def rage_env() -> dict[str, str]:
    env = dict(os.environ)
    env["PINENTRY_PROGRAM"] = PINENTRY
    env.setdefault("BEMENU_OPTS", DEFAULT_BEMENU_OPTS)
    return env


def err_resp(code: int, action: str, message: str, error: str = "", **extra: str) -> dict:
    params = {"action": action, "message": message, "error": error}
    params.update(extra)
    return {"status": "error", "code": code, "version": VERSION, "params": params}


def resolve_store_dir(raw_path: str) -> Path:
    p = Path(raw_path).expanduser().resolve(strict=True)
    if not p.is_dir():
        raise NotADirectoryError(f"Not a directory: {p}")
    return p


def read_store_settings(store_dir: Path) -> str:
    cfg = store_dir / ".browserpass.json"
    if cfg.is_file(follow_symlinks=False):
        parsed = json.loads(cfg.read_text(encoding="utf-8"))
        if isinstance(parsed, dict):
            return json.dumps(parsed)
    return "{}"


def get_stores(settings: dict) -> dict[str, dict]:
    raw = (settings or {}).get("stores") or {}
    if isinstance(raw, dict) and raw:
        return raw
    return {"default": {"id": "default", "name": "passage", "path": str(DEFAULT_STORE)}}


def resolve_entry_age(store_dir: Path, rel_file: str, must_exist: bool) -> Path:
    if not isinstance(rel_file, str) or not rel_file or "\x00" in rel_file:
        raise ValueError("Invalid entry path")
    norm = rel_file.lstrip("/")
    if norm.endswith("\#(usageContract.browserpass.virtualWireSuffix)"):
        stem = norm[:-4]
    elif norm.endswith("\#(usageContract.browserpass.physicalDiskSuffix)"):
        stem = norm[:-4]
    else:
        stem = norm
    parts = [seg for seg in stem.split("/") if seg]
    if not parts or any(seg in (".", "..") or seg.startswith(".") for seg in parts):
        raise ValueError("Disallowed path segment")
    if parts[0] == "\#(usageContract.browserpass.excludedTopBuckets[0])" and must_exist:
        raise ValueError("Passwordless bucket excluded")
    cur = store_dir
    for seg in parts[:-1]:
        nxt = cur / seg
        if nxt.is_symlink():
            raise ValueError("Symlink directory disallowed")
        cur = nxt
    candidate = cur / f"{parts[-1]}\#(usageContract.browserpass.physicalDiskSuffix)"
    if candidate.is_symlink():
        raise ValueError("Symlink file disallowed")
    resolved_parent = candidate.parent.resolve(strict=False)
    if resolved_parent != store_dir and store_dir not in resolved_parent.parents:
        raise ValueError("Path escapes store root")
    if must_exist and not candidate.is_file(follow_symlinks=False):
        raise FileNotFoundError("Entry does not exist")
    return candidate


def find_recipients_file(store_dir: Path, target_dir: Path) -> Path | None:
    cur = target_dir
    while True:
        rec = cur / ".age-recipients"
        if rec.is_file(follow_symlinks=False):
            return rec
        if cur == store_dir or store_dir not in cur.parents:
            break
        cur = cur.parent
    rec = store_dir / ".age-recipients"
    return rec if rec.is_file(follow_symlinks=False) else None


def handle_configure(req: dict) -> dict:
    settings = req.get("settings") or {}
    raw_stores = settings.get("stores") or {}
    if isinstance(raw_stores, dict) and raw_stores:
        store_settings: dict[str, str] = {}
        for sid, sinfo in raw_stores.items():
            spath = (sinfo or {}).get("path") or ""
            try:
                sdir = resolve_store_dir(spath)
                store_settings[sid] = read_store_settings(sdir)
            except Exception as exc:
                return err_resp(13, "configure", "Password store is not accessible", str(exc), storeId=str(sid), storePath=str(spath))
        return {
            "status": "ok",
            "version": VERSION,
            "data": {"defaultStore": {"path": "", "settings": ""}, "storeSettings": store_settings},
        }
    try:
        sdir = resolve_store_dir(str(DEFAULT_STORE))
        return {
            "status": "ok",
            "version": VERSION,
            "data": {"defaultStore": {"path": str(sdir), "settings": read_store_settings(sdir)}, "storeSettings": {}},
        }
    except Exception as exc:
        return err_resp(14, "configure", "The default password store is not accessible", str(exc), storePath=str(DEFAULT_STORE))


def handle_list(req: dict) -> dict:
    stores = get_stores(req.get("settings") or {})
    files_by_store: dict[str, list[str]] = {}
    for sid, sinfo in stores.items():
        spath = (sinfo or {}).get("path") or str(DEFAULT_STORE)
        try:
            sdir = resolve_store_dir(spath)
        except Exception as exc:
            return err_resp(16, "list", "Unable to access password store", str(exc), storeId=str(sid), storePath=str(spath))
        entries: list[str] = []
        for folder, dirs, files in sdir.walk(follow_symlinks=False):
            dirs[:] = [
                d for d in dirs
                if not d.startswith(".")
                and not (folder == sdir and d == "\#(usageContract.browserpass.excludedTopBuckets[0])")
                and not (folder / d).is_symlink()
            ]
            for fname in files:
                if fname.startswith(".") or not fname.endswith("\#(usageContract.browserpass.physicalDiskSuffix)"):
                    continue
                fpath = folder / fname
                if not fpath.is_file(follow_symlinks=False):
                    continue
                rel = fpath.relative_to(sdir).with_suffix("\#(usageContract.browserpass.virtualWireSuffix)").as_posix()
                entries.append(rel)
        entries.sort(key=str.casefold)
        files_by_store[sid] = entries
    return {"status": "ok", "version": VERSION, "data": {"files": files_by_store}}


def handle_tree(req: dict) -> dict:
    stores = get_stores(req.get("settings") or {})
    dirs_by_store: dict[str, list[str]] = {}
    for sid, sinfo in stores.items():
        spath = (sinfo or {}).get("path") or str(DEFAULT_STORE)
        try:
            sdir = resolve_store_dir(spath)
        except Exception as exc:
            return err_resp(17, "tree", "Unable to enumerate password store directories", str(exc), storeId=str(sid), storePath=str(spath))
        found: list[str] = []
        for folder, dirs, _ in sdir.walk(follow_symlinks=False):
            dirs[:] = [
                d for d in dirs
                if not d.startswith(".")
                and not (folder == sdir and d == "\#(usageContract.browserpass.excludedTopBuckets[0])")
                and not (folder / d).is_symlink()
            ]
            for d in dirs:
                found.append(((folder / d).relative_to(sdir)).as_posix())
        found.sort(key=str.casefold)
        dirs_by_store[sid] = found
    return {"status": "ok", "version": VERSION, "data": {"directories": dirs_by_store}}


def resolve_req_store(req: dict) -> tuple[str, str, Path]:
    stores = get_stores(req.get("settings") or {})
    sid = str(req.get("storeId") or "default")
    sinfo = stores.get(sid) or {"id": sid, "name": sid, "path": str(DEFAULT_STORE)}
    sname = str(sinfo.get("name") or sid)
    sdir = resolve_store_dir(str(sinfo.get("path") or DEFAULT_STORE))
    return sid, sname, sdir


def handle_fetch(req: dict) -> dict:
    rel_file = str(req.get("file") or "")
    try:
        sid, sname, sdir = resolve_req_store(req)
        age_path = resolve_entry_age(sdir, rel_file, must_exist=True)
    except Exception as exc:
        return err_resp(24, "fetch", "Unable to decrypt the password file", str(exc), file=rel_file)
    fd = os.open(age_path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    try:
        with os.fdopen(fd, "rb") as entry:
            st = os.fstat(entry.fileno())
            if not stat.S_ISREG(st.st_mode) or st.st_uid != os.getuid():
                return err_resp(24, "fetch", "Refusing non-regular or foreign file", "", file=rel_file, storeId=sid, storeName=sname, storePath=str(sdir))
            proc = subprocess.run(
                [RAGE, "-d", "-i", str(IDENTITIES)],
                stdin=entry,
                capture_output=True,
                env=rage_env(),
                timeout=120,
                check=False,
            )
    except Exception as exc:
        return err_resp(24, "fetch", "Decryption timed out or failed", str(exc), file=rel_file, storeId=sid, storeName=sname, storePath=str(sdir))
    if proc.returncode != 0:
        return err_resp(24, "fetch", "Unable to decrypt the password file", "decrypt exited non-zero", file=rel_file, storeId=sid, storeName=sname, storePath=str(sdir))
    return {"status": "ok", "version": VERSION, "data": {"contents": proc.stdout.decode("utf-8", errors="replace")}}


def handle_save(req: dict) -> dict:
    rel_file = str(req.get("file") or "")
    contents = req.get("contents")
    if not isinstance(contents, str):
        return err_resp(25, "save", "Missing contents", "", file=rel_file)
    try:
        sid, sname, sdir = resolve_req_store(req)
        age_path = resolve_entry_age(sdir, rel_file, must_exist=False)
    except Exception as exc:
        return err_resp(25, "save", "Invalid destination path", str(exc), file=rel_file)
    age_path.parent.mkdir(parents=True, exist_ok=True)
    os.chmod(age_path.parent, 0o700)
    rec_file = find_recipients_file(sdir, age_path.parent)
    tmp_path = age_path.parent / f".tmp-{os.getpid()}-{age_path.name}"
    try:
        if rec_file is not None:
            cmd = [RAGE, "-R", str(rec_file), "-o", str(tmp_path)]
        else:
            pub = subprocess.run(
                [RAGE_KEYGEN, "-y", str(IDENTITIES)],
                capture_output=True,
                env=rage_env(),
                timeout=120,
                check=True,
            ).stdout.decode("utf-8").strip()
            cmd = [RAGE, "-r", pub, "-o", str(tmp_path)]
        payload = contents.encode("utf-8")
        if not payload.endswith(b"\n"):
            payload += b"\n"
        proc = subprocess.run(cmd, input=payload, capture_output=True, env=rage_env(), timeout=120, check=False)
        if proc.returncode != 0:
            tmp_path.unlink(missing_ok=True)
            return err_resp(25, "save", "Unable to encrypt password file", "rage exited non-zero", file=rel_file, storeId=sid, storeName=sname, storePath=str(sdir))
        os.chmod(tmp_path, 0o600)
        os.replace(tmp_path, age_path)
    except Exception as exc:
        tmp_path.unlink(missing_ok=True)
        return err_resp(25, "save", "Unable to save password file", str(exc), file=rel_file)
    return {"status": "ok", "version": VERSION}


def handle_delete(req: dict) -> dict:
    rel_file = str(req.get("file") or "")
    try:
        sid, sname, sdir = resolve_req_store(req)
        age_path = resolve_entry_age(sdir, rel_file, must_exist=True)
        age_path.unlink()
        cur = age_path.parent
        while cur != sdir and sdir in cur.parents:
            if any(cur.iterdir()):
                break
            cur.rmdir()
            cur = cur.parent
    except Exception as exc:
        return err_resp(26, "delete", "Unable to delete password file", str(exc), file=rel_file)
    return {"status": "ok", "version": VERSION}


def dispatch(req: dict):
    action = req.get("action")
    if action == "echo":
        return req.get("echoResponse")
    if action == "configure":
        return handle_configure(req)
    if action == "list":
        return handle_list(req)
    if action == "tree":
        return handle_tree(req)
    if action == "fetch":
        return handle_fetch(req)
    if action == "save":
        return handle_save(req)
    if action == "delete":
        return handle_delete(req)
    return err_resp(10, str(action or ""), f"Unsupported action: {action}")


def main() -> int:
    os.umask(0o077)
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    stdin = sys.stdin.buffer
    stdout = sys.stdout.buffer
    while True:
        hdr = stdin.read(4)
        if not hdr:
            return 0
        if len(hdr) < 4:
            return 1
        (length,) = struct.unpack("<I", hdr)
        if length == 0 or length > MAX_FRAME:
            return 1
        body = stdin.read(length)
        if len(body) < length:
            return 1
        try:
            req = json.loads(body.decode("utf-8"))
            resp = dispatch(req if isinstance(req, dict) else {})
        except Exception as exc:
            resp = err_resp(11, "parse", "Invalid request payload", str(exc))
        encoded = json.dumps(resp, separators=(",", ":")).encode("utf-8")
        stdout.write(struct.pack("<I", len(encoded)))
        stdout.write(encoded)
        stdout.flush()


if __name__ == "__main__":
    raise SystemExit(main())

"""#

_envdPassageContents: strings.Join([
	"PASSAGE_AGE=\(usageContract.environment.PASSAGE_AGE)",
	"PASSAGE_DIR=\(usageContract.environment.PASSAGE_DIR)",
	"PASSAGE_IDENTITIES_FILE=\(usageContract.environment.PASSAGE_IDENTITIES_FILE)",
	"PASSAGE_EXTENSIONS_DIR=\(usageContract.environment.PASSAGE_EXTENSIONS_DIR)",
	"PASSWORD_STORE_CLIP_TIME=\(usageContract.environment.PASSWORD_STORE_CLIP_TIME)",
], "\n") + "\n"

_envdPinentryContents: strings.Join([
	"PINENTRY_PROGRAM=\(usageContract.environment.PINENTRY_PROGRAM)",
	"BEMENU_OPTS=\(usageContract.environment.BEMENU_OPTS)",
], "\n") + "\n"

_pinentryPreexecContents: strings.Join([
	"if [[ -z \"${SSH_CONNECTION:-}\" && -z \"${SSH_TTY:-}\" && -n \"${WAYLAND_DISPLAY:-}\" && -x \"${HOME}/.local/bin/pinentry-bemenu-wrap\" ]]; then",
	"  export BEMENU_OPTS=\"${BEMENU_OPTS:-\(usageContract.pinentry.bemenuOpts)}\"",
	"  exec \"${HOME}/.local/bin/pinentry-bemenu-wrap\" \"$@\"",
	"fi",
	"exec \(usageContract.pinentry.sshTtyFallback) \"$@\"",
], "\n") + "\n"

_browserpassManifestContents: strings.Join([
	"{",
	"    \"name\": \"com.github.browserpass.native\",",
	"    \"description\": \"Browserpass native component for Passage (.age) + rage\",",
	"    \"path\": \(json.Marshal(usageContract.browserpass.hostExecutablePath)),",
	"    \"type\": \"stdio\",",
	"    \"allowed_extensions\": [\(json.Marshal(usageContract.browserpass.extensionID))]",
	"}",
], "\n") + "\n"

_passageDesktopContents: strings.Join([
	"[Desktop Entry]",
	"Type=Application",
	"Version=1.0",
	"Name=Passage",
	"GenericName=Password Manager",
	"Comment=Find a login and copy its password or username for \(usageContract.fuzzelPicker.clipboardTTLSeconds) seconds",
	"Exec=\(usageContract.fuzzelPicker.executablePath)",
	"TryExec=\(usageContract.fuzzelPicker.executablePath)",
	"Icon=dialog-password-symbolic",
	"Terminal=false",
	"StartupNotify=false",
	"Categories=Utility;",
	"Keywords=Password;Login;Username;Credentials;Rage;",
], "\n") + "\n"

artifacts: [...foundation.#Artifact] & [
	{
		id:       "envd-passage"
		owner:    "passage"
		relPath:  ".config/environment.d/20_passage.conf"
		kind:     "file"
		mode:     "0644"
		contents: _envdPassageContents
	},
	{
		id:       "envd-pinentry"
		owner:    "passage"
		relPath:  ".config/environment.d/pinentry.conf"
		kind:     "file"
		mode:     "0644"
		contents: _envdPinentryContents
	},
	{
		id:       "pinentry-preexec"
		owner:    "passage"
		relPath:  ".config/pinentry/preexec"
		kind:     "file"
		mode:     "0644"
		contents: _pinentryPreexecContents
	},
	{
		id:       "pinentry-bemenu-wrap"
		owner:    "passage"
		relPath:  ".local/bin/pinentry-bemenu-wrap"
		kind:     "file"
		mode:     "0700"
		contents: _pinentryWrapScript
	},
	{
		id:       "passage-fuzzel"
		owner:    "passage"
		relPath:  ".local/bin/passage-fuzzel"
		kind:     "file"
		mode:     "0700"
		contents: _passageFuzzelScript
	},
	{
		id:       "browserpass-passage"
		owner:    "passage"
		relPath:  ".local/bin/browserpass-passage"
		kind:     "file"
		mode:     "0700"
		contents: _browserpassScript
	},
	{
		id:       "browserpass-manifest"
		owner:    "passage"
		relPath:  ".mozilla/native-messaging-hosts/com.github.browserpass.native.json"
		kind:     "file"
		mode:     "0644"
		contents: _browserpassManifestContents
	},
	{
		id:       "passage-desktop-entry"
		owner:    "passage"
		relPath:  ".local/share/applications/passage-fuzzel.desktop"
		kind:     "file"
		mode:     "0600"
		contents: _passageDesktopContents
	},
]

exportedActions: {
	Passage: foundation.#ActionExport & {
		group:       "Apps"
		capability:  "credentials"
		description: "Pick a password from Passage"
		bind: {
			layer: "default"
			mods:  "mod"
			key:   "p"
		}
		exec: {
			kind:         "app2unit"
			slice:        "a"
			homeRelative: ".local/bin/passage-fuzzel"
			args:         []
		}
	}
}
