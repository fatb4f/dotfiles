package modules

import "dotfiles.local/admin/.admin/contracts/foundation"

_app2unitScript: """
	#!/usr/bin/dash
	set -eu

	DEFAULT_SLICES='a=app-graphical.slice b=background-graphical.slice s=session-graphical.slice'
	slices_env="${APP2UNIT_SLICES:-$DEFAULT_SLICES}"
	slice_key='a'
	unit_type="${APP2UNIT_TYPE:-scope}"
	app_name=''
	unit_override=''
	unit_desc=''

	usage() {
		printf 'usage: %s [-s a|b|s|<slice>] [-t scope|service] [-a name] [-u unit] [-d desc] [--] <cmd|desktop-id> [args...]\\n' "$0"
	}

	resolve_slice() {
		target="$1"
		set -f
		for entry in $slices_env; do
			case "$entry" in
			"${target}="*)
				val="${entry#"${target}="}"
				set +f
				printf '%s\\n' "$val"
				return 0
				;;
			esac
		done
		set +f
		case "$target" in
		*.slice)
			printf '%s\\n' "$target"
			return 0
			;;
		esac
		return 1
	}

	sanitize_fragment() {
		raw="${1##*/}"
		raw="${raw%.desktop}"
		cleaned="$(printf '%s' "$raw" | LC_ALL=C tr -c 'A-Za-z0-9._-' '-' | sed 's/^-*//;s/-*$//' | cut -c1-64)"
		if [ -z "$cleaned" ]; then
			cleaned='app'
		fi
		printf '%s\\n' "$cleaned"
	}

	find_desktop_file() {
		id="$1"
		case "$id" in
		*/*)
			if [ -f "$id" ]; then
				printf '%s\\n' "$id"
				return 0
			fi
			return 1
			;;
		esac
		data_home="${XDG_DATA_HOME:-${HOME}/.local/share}"
		if [ -f "${data_home}/applications/${id}" ]; then
			printf '%s\\n' "${data_home}/applications/${id}"
			return 0
		fi
		old_ifs="$IFS"
		IFS=':'
		set -f
		for dir in ${XDG_DATA_DIRS:-/usr/local/share:/usr/share}; do
			if [ -n "$dir" ] && [ -f "${dir}/applications/${id}" ]; then
				set +f
				IFS="$old_ifs"
				printf '%s\\n' "${dir}/applications/${id}"
				return 0
			fi
		done
		set +f
		IFS="$old_ifs"
		return 1
	}

	seen_ddash=0
	while [ "$#" -gt 0 ]; do
		case "$1" in
		-s)
			if [ "$#" -lt 2 ]; then
				printf 'app2unit: -s requires an argument\\n' >&2
				exit 2
			fi
			slice_key="$2"
			shift 2
			;;
		-s=*)
			slice_key="${1#-s=}"
			shift
			;;
		-t)
			if [ "$#" -lt 2 ]; then
				printf 'app2unit: -t requires an argument\\n' >&2
				exit 2
			fi
			unit_type="$2"
			shift 2
			;;
		-t=*)
			unit_type="${1#-t=}"
			shift
			;;
		-a)
			if [ "$#" -lt 2 ]; then
				printf 'app2unit: -a requires an argument\\n' >&2
				exit 2
			fi
			app_name="$2"
			shift 2
			;;
		-a=*)
			app_name="${1#-a=}"
			shift
			;;
		-u)
			if [ "$#" -lt 2 ]; then
				printf 'app2unit: -u requires an argument\\n' >&2
				exit 2
			fi
			unit_override="$2"
			shift 2
			;;
		-u=*)
			unit_override="${1#-u=}"
			shift
			;;
		-d)
			if [ "$#" -lt 2 ]; then
				printf 'app2unit: -d requires an argument\\n' >&2
				exit 2
			fi
			unit_desc="$2"
			shift 2
			;;
		-d=*)
			unit_desc="${1#-d=}"
			shift
			;;
		-h | --help)
			usage
			exit 0
			;;
		--)
			seen_ddash=1
			shift
			break
			;;
		-*)
			printf 'app2unit: unknown option: %s\\n' "$1" >&2
			exit 2
			;;
		*)
			break
			;;
		esac
	done

	if [ "$#" -lt 1 ]; then
		usage >&2
		exit 2
	fi

	case "$unit_type" in
	scope | service) ;;
	*)
		printf 'app2unit: unsupported unit type: %s\\n' "$unit_type" >&2
		exit 2
		;;
	esac

	if ! slice="$(resolve_slice "$slice_key")"; then
		printf 'app2unit: unknown slice key: %s\\n' "$slice_key" >&2
		exit 2
	fi

	case "$slice" in
	'' | *[!A-Za-z0-9@._:-]*)
		printf 'app2unit: invalid slice name: %s\\n' "$slice" >&2
		exit 2
		;;
	*.slice) ;;
	*)
		printf 'app2unit: resolved slice does not end in .slice: %s\\n' "$slice" >&2
		exit 2
		;;
	esac

	if [ -r /proc/sys/kernel/random/uuid ]; then
		IFS=- read -r suffix _ </proc/sys/kernel/random/uuid
	else
		suffix="$$"
	fi

	if [ -n "$unit_override" ]; then
		case "$unit_override" in
		*.scope | *.service) unit_name="$unit_override" ;;
		*) unit_name="${unit_override}.${unit_type}" ;;
		esac
	else
		if [ -n "$app_name" ]; then
			frag="$(sanitize_fragment "$app_name")"
		else
			frag="$(sanitize_fragment "$1")"
		fi
		unit_name="app-${frag}-${suffix}.${unit_type}"
	fi

	case "$unit_name" in
	'' | *[!A-Za-z0-9@._:-]*)
		printf 'app2unit: invalid unit name: %s\\n' "$unit_name" >&2
		exit 2
		;;
	esac

	if [ -z "$unit_desc" ]; then
		unit_desc="${1##*/}"
	fi

	if [ "$seen_ddash" -eq 0 ]; then
		case "$1" in
		*.desktop)
			if ! desktop_path="$(find_desktop_file "$1")"; then
				printf 'app2unit: desktop entry not found: %s\\n' "$1" >&2
				exit 1
			fi
			shift
			exec /usr/bin/python3 -I - "$desktop_path" "$slice" "$unit_type" "$unit_name" "$unit_desc" "$@" <<'PY'
	import os
	import shlex
	import sys

	desktop_path, slice_name, unit_type, unit_name, unit_desc = sys.argv[1:6]
	extra_args = sys.argv[6:]

	in_main = False
	fields = {}
	with open(desktop_path, "r", encoding="utf-8") as fh:
	    for raw in fh:
	        line = raw.strip()
	        if not line or line.startswith("#"):
	            continue
	        if line.startswith("[") and line.endswith("]"):
	            in_main = line == "[Desktop Entry]"
	            continue
	        if not in_main or "=" not in line:
	            continue
	        key, value = line.split("=", 1)
	        if "[" in key:
	            continue
	        fields[key.strip()] = value.strip()

	if fields.get("Hidden", "").lower() == "true":
	    sys.exit(f"app2unit: desktop entry is hidden: {desktop_path}")

	exec_line = fields.get("Exec", "")
	if not exec_line:
	    sys.exit(f"app2unit: missing Exec= in {desktop_path}")

	tokens = shlex.split(exec_line, posix=True)
	cmd = []
	name = fields.get("Name", "")
	icon = fields.get("Icon", "")
	for tok in tokens:
	    if tok in ("%f", "%u"):
	        if extra_args:
	            cmd.append(extra_args[0])
	    elif tok in ("%F", "%U"):
	        cmd.extend(extra_args)
	    elif tok == "%i":
	        if icon:
	            cmd.extend(["--icon", icon])
	    elif tok == "%c":
	        if name:
	            cmd.append(name)
	    elif tok == "%k":
	        cmd.append(desktop_path)
	    elif tok in ("%d", "%D", "%n", "%N", "%v", "%m"):
	        continue
	    else:
	        expanded = []
	        i = 0
	        while i < len(tok):
	            if tok[i] == "%" and i + 1 < len(tok):
	                nxt = tok[i + 1]
	                if nxt == "%":
	                    expanded.append("%")
	                elif nxt == "c":
	                    expanded.append(name)
	                elif nxt == "k":
	                    expanded.append(desktop_path)
	                elif nxt in ("f", "u") and extra_args:
	                    expanded.append(extra_args[0])
	                i += 2
	                continue
	            expanded.append(tok[i])
	            i += 1
	        piece = "".join(expanded)
	        if piece:
	            cmd.append(piece)

	if not cmd:
	    sys.exit(f"app2unit: empty command parsed from {desktop_path}")

	if fields.get("Terminal", "").lower() == "true":
	    cmd = ["/usr/bin/wezterm", "start", "--", *cmd]

	run = [
	    "systemd-run",
	    "--user",
	    "--quiet",
	    "--collect",
	    "--same-dir",
	    f"--slice={slice_name}",
	    f"--unit={unit_name}",
	    f"--description={fields.get('Name') or unit_desc}",
	]
	desk_path = fields.get("Path", "")
	if desk_path:
	    run.remove("--same-dir")
	    run.append(f"--working-directory={desk_path}")
	if unit_type == "scope":
	    run.append("--scope")
	else:
	    run.append("--property=Type=exec")
	run.extend(["--", *cmd])
	os.execvp("systemd-run", run)
	PY
			;;
		esac
	fi

	if [ "$unit_type" = 'scope' ]; then
		exec systemd-run \
			--user \
			--quiet \
			--collect \
			--same-dir \
			--scope \
			--slice="$slice" \
			--unit="$unit_name" \
			--description="$unit_desc" \
			-- "$@"
	fi

	exec systemd-run \
		--user \
		--quiet \
		--collect \
		--same-dir \
		--slice="$slice" \
		--unit="$unit_name" \
		--property=Type=exec \
		--description="$unit_desc" \
		-- "$@"
	"""

_fuzzelPaneScript: """
	#!/usr/bin/bash
	set -euo pipefail

	SELF="$(readlink -f -- "${BASH_SOURCE[0]}")"
	APP2UNIT="${HOME}/.local/bin/app2unit"
	WEZTERM="/usr/bin/wezterm"
	FUZZEL="/usr/bin/fuzzel"

	case "${1:-}" in
	--in-pane)
		shift
		if [ "$#" -lt 2 ]; then
			printf 'usage: %s --in-pane <pane_id|-> <cmd> [args...]\\n' "$SELF" >&2
			exit 2
		fi
		pane_id="$1"
		shift
		if [ -n "$pane_id" ] && [ "$pane_id" != "-" ]; then
			exec "$WEZTERM" cli --no-auto-start split-pane --pane-id "$pane_id" -- "$@"
		fi
		exec "$APP2UNIT" -s a -- "$WEZTERM" start -- "$@"
		;;
	--detach)
		shift
		if [ "$#" -lt 1 ]; then
			printf 'usage: %s --detach <cmd> [args...]\\n' "$SELF" >&2
			exit 2
		fi
		# Prevent double-wrapping when Fuzzel prefixes --terminal with --launch-prefix.
		if [ "${1:-}" = "$SELF" ] && [ "${2:-}" = "--in-pane" ]; then
			exec "$@"
		fi
		exec "$APP2UNIT" -s a -- "$@" </dev/null >/dev/null 2>&1
		;;
	esac

	pane_id="${WEZTERM_PANE:-}"
	while [ "$#" -gt 0 ]; do
		case "$1" in
		--pane-id)
			if [ "$#" -lt 2 ]; then
				printf 'fuzzel-pane: --pane-id requires an argument\\n' >&2
				exit 2
			fi
			pane_id="$2"
			shift 2
			;;
		--pane-id=*)
			pane_id="${1#--pane-id=}"
			shift
			;;
		--)
			shift
			break
			;;
		-h | --help)
			printf 'usage: %s [--pane-id <id>]\\n' "$SELF"
			exit 0
			;;
		*)
			printf 'fuzzel-pane: unexpected argument: %s\\n' "$1" >&2
			exit 2
			;;
		esac
	done

	if [ -n "$pane_id" ] && [[ ! "$pane_id" =~ ^[0-9]+$ ]]; then
		printf 'fuzzel-pane: invalid pane id: %s\\n' "$pane_id" >&2
		exit 2
	fi

	terminal_pane="${pane_id:--}"
	exec "$FUZZEL" \\
		--launch-prefix="${SELF} --detach" \\
		--terminal="${SELF} --in-pane ${terminal_pane}" \\
		"$@"
	"""

_fuzzelIni: """
	# ~/.config/fuzzel/fuzzel.ini

	[main]
	# Identity / layer-shell behavior.
	namespace=launcher
	layer=overlay
	keyboard-focus=exclusive
	exit-on-keyboard-focus-loss=yes

	# Typography.
	font=monospace:size=11
	dpi-aware=auto
	use-bold=yes
	line-height=18

	# Prompt.
	prompt="> "
	placeholder=Launch...
	hide-before-typing=no
	match-counter=yes

	# Icons.
	icons-enabled=yes
	# icon-theme=Papirus-Dark
	image-size-ratio=1

	# App matching.
	# Keep app-only. Do not include PATH executables.
	list-executables-in-path=no

	# Match desktop metadata, not arbitrary shell commands.
	fields=filename,name,generic,categories,keywords
	match-mode=fzf
	sort-result=yes

	# Desktop-file actions: “new window”, “private window”, etc.
	show-actions=yes

	# Performance tuning.
	delayed-filter-ms=150
	delayed-filter-limit=10000
	match-workers=0
	render-workers=0

	# Critical app2unit boundary.
	launch-prefix=app2unit -s a --

	# Literal terminal command. No $TERMINAL expansion.
	terminal=/usr/bin/wezterm start -- {cmd}

	# Geometry.
	anchor=center
	lines=15
	width=38
	tabs=4
	horizontal-pad=36
	vertical-pad=10
	inner-pad=4

	[border]
	width=1
	radius=10
	selection-radius=6

	[key-bindings]
	# Hard app-launcher boundary: never execute raw typed input.
	execute-input=none

	# Vim-ish movement.
	prev=Up Control+p Control+k
	next=Down Control+n Control+j
	first=Control+g
	last=Control+Shift+g

	# Editing.
	delete-line-backward=Control+u
	delete-line-forward=Control+Shift+k
	delete-prev-word=Control+w Control+BackSpace
	clipboard-paste=Control+v

	# Cache hygiene: remove bad/stale selected entry from frecency cache.
	expunge=Shift+Delete

	# Normal execute/cancel.
	execute=Return KP_Enter
	cancel=Escape Control+c Control+bracketleft
	"""

_ignoreLidSwitchService: """
	[Unit]
	Description=Ignore laptop lid switch
	Documentation=man:systemd-inhibit(1)

	[Service]
	Type=simple
	ExecStart=/usr/bin/systemd-inhibit --what=handle-lid-switch --who=ignore-lid-switch.service --why="Keep operations running while the lid is closed" --mode=block /usr/bin/sleep infinity
	Restart=on-failure

	[Install]
	WantedBy=default.target
	"""

_pinnacleSessionWrapperScript: #"""
	#!/usr/bin/python -I
	"""Dedicated UWSM session. Never run this path to start a nested compositor."""

	import os, re, signal, socket, struct, subprocess as sp, sys, time
	from pathlib import Path

	P = Path(__file__).resolve().parents[2]
	R = Path(os.environ["XDG_RUNTIME_DIR"])
	run = R / "pinnacle-desktop"
	wm = "wayland-wm@pinnacledesktop.service"
	collector = "desktop-collector.service"
	signals = "desktop-signals.service"
	envfile = run / "signals.env"
	os.umask(0o077)
	os.environ["PATH"] = "/usr/bin"


	def require(ok, reason):
	    if not ok:
	        raise SystemExit(reason)


	def value(unit, prop):
	    return sp.check_output(
	        ["systemctl", "--user", "show", unit, "-p", prop, "--value"], text=True
	    ).strip()


	def act(action, unit):
	    sp.run(["systemctl", "--user", action, unit], check=True, timeout=15)


	def check_env(allow_signal_pythonpath=False):
	    unsafe = re.compile(
	        r"^(OTEL|GRPC|LD_|PINNACLE|PYTHON(PATH|HOME)|[a-z]+_PROXY)", re.I
	    )
	    manager = sp.check_output(
	        ["systemctl", "--user", "show-environment"], text=True
	    ).splitlines()
	    require(
	        not any(unsafe.match(line.partition("=")[0]) for line in manager),
	        "Unexpected user manager override. Refusing desktop telemetry.",
	    )
	    expected_pythonpath = f"{P / 'src'}:{P / 'generated'}"
	    for key, val in os.environ.items():
	        if key == "PINNACLE_GRPC_SOCKET":
	            continue
	        if allow_signal_pythonpath and key == "PYTHONPATH" and val == expected_pythonpath:
	            continue
	        require(
	            not unsafe.match(key),
	            "Unexpected process override. Refusing desktop telemetry.",
	        )


	def preflight():
	    check_env()
	    require(
	        not any(
	            os.getenv(k)
	            for k in (
	                "WAYLAND_DISPLAY",
	                "WAYLAND_SOCKET",
	                "DISPLAY",
	                "PINNACLE_GRPC_SOCKET",
	            )
	        ),
	        "A display or socket is already present.",
	    )
	    for unit in (signals, collector, "desktop-notify.service"):
	        require(
	            value(unit, "ActiveState") == "inactive",
	            "A desktop service is already in use.",
	        )
	        path = Path.home() / ".config/systemd/user" / unit
	        require(
	            value(unit, "FragmentPath") == str(path)
	            and path.read_bytes() == (P / "generated" / unit).read_bytes(),
	            "Unexpected service definition.",
	        )
	    require(not value(collector, "DropInPaths"), "Unexpected Collector drop-in.")
	    require(
	        not sp.check_output(["ss", "-Hlnpt", "( sport = :4317 or sport = :8888 )"]),
	        "Collector port occupied.",
	    )
	    sp.run(
	        ["sha256sum", "--quiet", "-c", "opt/session/runtime.sha256"], cwd=P, check=True
	    )
	    sp.run(
	        [P / "bin/otelcol", "validate", "--config=generated/collector.yaml"],
	        cwd=P,
	        check=True,
	    )


	def peer(path):
	    require(
	        path.is_socket()
	        and path.resolve() == path
	        and path.stat().st_uid == os.getuid(),
	        "Not a local, user-owned socket.",
	    )
	    with socket.socket(socket.AF_UNIX) as sock:
	        sock.settimeout(1)
	        sock.connect(str(path))
	        pid, uid, _ = struct.unpack(
	            "3i", sock.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, 12)
	        )
	    proc = Path("/proc") / str(pid)
	    require(
	        uid == os.getuid() and (proc / "exe").resolve() == P / "bin/pinnacle",
	        "Unexpected compositor peer.",
	    )
	    return proc


	def verify(path):
	    require(
	        path.parent == run and re.fullmatch(r"pinnacle-grpc-[0-9]+\.sock", path.name),
	        "Socket outside the managed session.",
	    )
	    proc = peer(path)
	    require(
	        path.name == f"pinnacle-grpc-{proc.name}.sock"
	        and (proc / "cgroup").read_text().strip().endswith("/" + wm),
	        "Wrong compositor session.",
	    )
	    return proc


	def ready(child):
	    for _ in range(100):
	        require(child.poll() is None, "Pinnacle exited during startup.")
	        for path in run.glob("pinnacle-grpc-*.sock"):
	            try:
	                proc = verify(path)
	                for thread in (proc / "task").iterdir():
	                    for pid in (thread / "children").read_text().split():
	                        cfg = Path("/proc") / pid
	                        if (cfg / "exe").resolve() != P / "bin/pinnacle-config":
	                            continue
	                        if (
	                            cfg / "cwd"
	                        ).resolve() != Path.home() / ".config/pinnacle-desktop":
	                            continue
	                        data = (cfg / "environ").read_bytes().split(b"\0")
	                        require(
	                            os.fsencode("PINNACLE_GRPC_SOCKET=" + str(path)) in data,
	                            "pinnacle-config socket mismatch.",
	                        )
	                        require(
	                            os.fsencode(
	                                "PINNACLE_DESKTOP_PROFILE="
	                                + str(P / "generated/desktop.json")
	                            )
	                            in data,
	                            "pinnacle-config profile mismatch.",
	                        )
	                        display = next(
	                            os.fsdecode(v.split(b"=", 1)[1])
	                            for v in data
	                            if v.startswith(b"WAYLAND_DISPLAY=")
	                        )
	                        require(
	                            re.fullmatch("wayland-[0-9]+", display)
	                            and peer(R / display) == proc,
	                            "Wrong Wayland peer.",
	                        )
	                        return path, display
	            except (FileNotFoundError, ConnectionRefusedError, ProcessLookupError):
	                continue
	        time.sleep(0.1)
	    raise SystemExit("No verified compositor and pinnacle-config child.")


	def session():
	    require(
	        value(wm, "MainPID") == str(os.getpid())
	        and value(wm, "ActiveState") == "activating",
	        "Only UWSM can open this session.",
	    )
	    require(
	        run.is_dir()
	        and run.resolve() == run
	        and run.stat().st_uid == os.getuid()
	        and run.stat().st_mode & 0o777 == 0o700
	        and not any(run.iterdir()),
	        "Invalid runtime directory.",
	    )
	    preflight()
	    env = os.environ.copy()
	    for key in (
	        "NOTIFY_SOCKET",
	        "NOTIFY_FD",
	        "WATCHDOG_PID",
	        "WATCHDOG_USEC",
	        "UWSM_FINALIZE_VARNAMES",
	    ):
	        env.pop(key, None)
	    child = sp.Popen(
	        [P / "opt/session/launch", run], env=env
	    )
	    started = []

	    def terminate(*_):
	        raise SystemExit(0)

	    signal.signal(signal.SIGTERM, terminate)
	    try:
	        path, display = ready(child)
	        with envfile.open("x") as out:
	            out.write(f"PINNACLE_GRPC_SOCKET={path}\n")
	        # Only the dedicated login's Wayland display is finalized. Never export the RPC socket.
	        final = dict(os.environ, WAYLAND_DISPLAY=display, UWSM_FINALIZE_VARNAMES="")
	        sp.run(["uwsm", "finalize"], env=final, check=True, timeout=8)
	        preflight()
	        started.append(collector)
	        act("start", collector)
	        for _ in range(40):
	            if sp.run([P / "opt/session/check-receiver"]).returncode == 0:
	                break
	            time.sleep(0.1)
	        else:
	            raise SystemExit("Collector unavailable.")
	        verify(path)
	        started.append(signals)
	        act("start", signals)
	        raise SystemExit(child.wait())
	    finally:
	        signal.signal(signal.SIGTERM, signal.SIG_IGN)
	        envfile.unlink(missing_ok=True)
	        for unit in reversed(started):
	            sp.run(["systemctl", "--user", "--no-block", "stop", unit], timeout=3)
	        if child.poll() is None:
	            child.terminate()


	if __name__ == "__main__":
	    if sys.argv[1:] == ["preflight"]:
	        preflight()
	    elif sys.argv[1:] == ["check-signal"]:
	        check_env(allow_signal_pythonpath=True)
	        verify(Path(os.environ["PINNACLE_GRPC_SOCKET"]))
	        sp.run([P / "opt/session/check-receiver"], check=True)
	    elif len(sys.argv) == 1:
	        session()
	    else:
	        raise SystemExit(2)
	"""#

_pinnacleSessionLaunchScript: #"""
	#!/usr/bin/bash
	set -euo pipefail
	umask 077
	p=$(cd -- "$(dirname -- "$0")/../.." && pwd -P)
	export PINNACLE_CONFIG_DIR="$HOME/.config/pinnacle-desktop"
	export PATH="$p/bin:/usr/bin"
	unset LUA_INIT LUA_INIT_5_4 LUA_PATH LUA_CPATH PINNACLE_GRPC_SOCKET SNOWCAP_GRPC_SOCKET WAYLAND_SOCKET
	export XDG_DATA_DIRS="$p/opt/share:/usr/local/share:/usr/share"
	[[ ! -e "${XDG_DATA_HOME:-$HOME/.local/share}/pinnacle/protobuf" ]] || { echo "Another Pinnacle API would shadow the pinned version." >&2; exit 1; }
	[[ -O "$1" && -d "$1" && ! -L "$1" && $(stat -c '%a' "$1") = 700 ]]
	(cd "$p" && sha256sum --quiet -c opt/session/runtime.sha256)
	cmp "$PINNACLE_CONFIG_DIR/pinnacle.toml" "$p/generated/pinnacle.toml"
	[[ -x "$p/bin/pinnacle-config" && -f "$p/generated/desktop.json" ]]
	# Keep only Pinnacle's logs/state in the private runtime directory.
	run=$1
	[[ $run =~ ^/run/user/$UID/pinnacle[-.a-zA-Z0-9]+$ ]]
	mkdir -p "$run/state/pinnacle"
	# Pass the real user state directory and pinned desktop profile to pinnacle-config.
	export PINNACLE_APP_STATE="${XDG_STATE_HOME:-$HOME/.local/state}"
	export PINNACLE_DESKTOP_PROFILE="$p/generated/desktop.json"
	export XDG_STATE_HOME="$run/state" RUST_LOG=warn
	exec "$p/bin/pinnacle" --socket-dir "$run" --no-xwayland
	"""#

sessionContract: #SessionContract & {
	fuzzel: {
		launchPrefix:          "app2unit -s a --"
		terminal:              "/usr/bin/wezterm start -- {cmd}"
		listExecutablesInPath: "no"
		executeInput:          "none"
		rendered:              _fuzzelIni + "\n"
	}
	fuzzelPane: {
		inPaneSplitCommand: "/usr/bin/wezterm cli --no-auto-start split-pane --pane-id"
		detachPrefix:       "app2unit -s a --"
		fallbackTerminal:   "app2unit -s a -- /usr/bin/wezterm start --"
		rendered:           _fuzzelPaneScript + "\n"
	}
	envSlices: {
		variable: "APP2UNIT_SLICES"
		value:    "a=app-graphical.slice b=background-graphical.slice s=session-graphical.slice"
	}
	backgroundSlice: {
		unit:             "background-graphical.slice"
		memoryAccounting: "yes"
		memoryHigh:       "1024M"
		memoryMax:        "1536M"
		rendered: """
			[Slice]
			MemoryAccounting=yes
			MemoryHigh=\(memoryHigh)
			MemoryMax=\(memoryMax)

			"""
	}
	appSlice: {
		unit:             "app-graphical.slice"
		memoryAccounting: "yes"
		memoryHigh:       "5120M"
		rendered: """
			[Slice]
			MemoryAccounting=yes
			MemoryHigh=\(memoryHigh)

			"""
	}
	appSliceOomd: {
		unit:                          "app-graphical.slice"
		managedOOMMemoryPressure:      "kill"
		managedOOMMemoryPressureLimit: "50%"
		rendered: """
			[Slice]
			ManagedOOMMemoryPressure=\(managedOOMMemoryPressure)
			ManagedOOMMemoryPressureLimit=\(managedOOMMemoryPressureLimit)

			"""
	}
	weztermScopeOomd: {
		relPath:              ".config/systemd/user/app-wezterm-.scope.d/50-oomd.conf"
		managedOOMPreference: "avoid"
		rendered: """
			[Scope]
			ManagedOOMPreference=\(managedOOMPreference)

			"""
	}
	maskedDaemon: {
		relPath:    ".config/systemd/user/wayland-wm-app-daemon.service"
		kind:       "symlink"
		linkTarget: "/dev/null"
	}
	iwgtkOverride: {
		relPath: ".config/autostart/iwgtk-indicator.desktop"
		type:    "Application"
		name:    "iwgtk-indicator"
		hidden:  true
	}
	ignoreLidSwitch: {
		relPath:     ".config/systemd/user/ignore-lid-switch.service"
		description: "Ignore laptop lid switch"
		execStart:   "/usr/bin/systemd-inhibit --what=handle-lid-switch --who=ignore-lid-switch.service --why=\"Keep operations running while the lid is closed\" --mode=block /usr/bin/sleep infinity"
		wantedBy:    "default.target"
		rendered:    _ignoreLidSwitchService + "\n"
	}
	pinnacleSessionWrapper: {
		relPath:  ".local/share/pinnacle-desktop/opt/session/pinnacledesktop"
		rendered: _pinnacleSessionWrapperScript + "\n"
	}
	pinnacleSessionLaunch: {
		relPath:  ".local/share/pinnacle-desktop/opt/session/launch"
		rustLog:  "warn"
		rendered: _pinnacleSessionLaunchScript + "\n"
	}
}

artifacts: [...foundation.#Artifact] & [
	{
		id:       "session-app2unit"
		owner:    "session"
		relPath:  ".local/bin/app2unit"
		kind:     "file"
		mode:     "0755"
		contents: _app2unitScript + "\n"
	},
	{
		id:       "session-fuzzel-pane"
		owner:    "session"
		relPath:  ".local/bin/fuzzel-pane"
		kind:     "file"
		mode:     "0755"
		contents: sessionContract.fuzzelPane.rendered
	},
	{
		id:       "session-fuzzel-ini"
		owner:    "session"
		relPath:  ".config/fuzzel/fuzzel.ini"
		kind:     "file"
		mode:     "0644"
		contents: sessionContract.fuzzel.rendered
	},
	{
		id:       "session-envd-slices"
		owner:    "session"
		relPath:  ".config/environment.d/10_session_slices.conf"
		kind:     "file"
		mode:     "0644"
		contents: sessionContract.envSlices.rendered
	},
	{
		id:         "session-mask-wayland-wm-app-daemon"
		owner:      "session"
		relPath:    sessionContract.maskedDaemon.relPath
		kind:       sessionContract.maskedDaemon.kind
		linkTarget: sessionContract.maskedDaemon.linkTarget
	},
	{
		id:       "session-background-slice-memory"
		owner:    "session"
		relPath:  ".config/systemd/user/background-graphical.slice.d/50-memory.conf"
		kind:     "file"
		mode:     "0644"
		contents: sessionContract.backgroundSlice.rendered
	},
	{
		id:       "session-app-slice-memory"
		owner:    "session"
		relPath:  ".config/systemd/user/app-graphical.slice.d/50-memory.conf"
		kind:     "file"
		mode:     "0644"
		contents: sessionContract.appSlice.rendered
	},
	{
		id:       "session-app-slice-oomd"
		owner:    "session"
		relPath:  ".config/systemd/user/app-graphical.slice.d/60-oomd.conf"
		kind:     "file"
		mode:     "0644"
		contents: sessionContract.appSliceOomd.rendered
	},
	{
		id:       "session-wezterm-scope-oomd"
		owner:    "session"
		relPath:  sessionContract.weztermScopeOomd.relPath
		kind:     "file"
		mode:     "0644"
		contents: sessionContract.weztermScopeOomd.rendered
	},
	{
		id:       "session-autostart-iwgtk-hidden"
		owner:    "session"
		relPath:  sessionContract.iwgtkOverride.relPath
		kind:     "file"
		mode:     "0644"
		contents: sessionContract.iwgtkOverride.rendered
	},
	{
		id:       "session-ignore-lid-switch"
		owner:    "session"
		relPath:  sessionContract.ignoreLidSwitch.relPath
		kind:     "file"
		mode:     "0644"
		contents: sessionContract.ignoreLidSwitch.rendered
	},
	{
		id:       "session-pinnacle-desktop-wrapper"
		owner:    "session"
		relPath:  sessionContract.pinnacleSessionWrapper.relPath
		kind:     "file"
		mode:     "0700"
		contents: sessionContract.pinnacleSessionWrapper.rendered
	},
	{
		id:       "session-pinnacle-session-launch"
		owner:    "session"
		relPath:  sessionContract.pinnacleSessionLaunch.relPath
		kind:     "file"
		mode:     "0700"
		contents: sessionContract.pinnacleSessionLaunch.rendered
	},
]
