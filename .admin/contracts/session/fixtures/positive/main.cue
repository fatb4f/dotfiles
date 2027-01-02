@experiment(functions)

package positive

import "dotfiles.local/admin/.admin/contracts/session"

valid: session.#SessionContract & {
	fuzzel: {
		launchPrefix:          "app2unit -s a --"
		terminal:              "/usr/bin/wezterm start -- {cmd}"
		listExecutablesInPath: "no"
		executeInput:          "none"
		rendered: """
			[main]
			list-executables-in-path=no
			launch-prefix=app2unit -s a --
			terminal=/usr/bin/wezterm start -- {cmd}

			[key-bindings]
			execute-input=none

			"""
	}
	fuzzelPane: {
		inPaneSplitCommand: "/usr/bin/wezterm cli --no-auto-start split-pane --pane-id"
		detachPrefix:       "app2unit -s a --"
		fallbackTerminal:   "app2unit -s a -- /usr/bin/wezterm start --"
		rendered: """
			#!/usr/bin/bash
			set -euo pipefail

			SELF="$(readlink -f -- "${BASH_SOURCE[0]}")"
			APP2UNIT="${HOME}/.local/bin/app2unit"
			WEZTERM="/usr/bin/wezterm"

			case "${1:-}" in
			--in-pane)
				shift
				pane_id="$1"
				shift
				if [ -n "$pane_id" ] && [ "$pane_id" != "-" ]; then
					exec "$WEZTERM" cli --no-auto-start split-pane --pane-id "$pane_id" -- "$@"
				fi
				exec "$APP2UNIT" -s a -- "$WEZTERM" start -- "$@"
				;;
			--detach)
				shift
				if [ "${1:-}" = "$SELF" ] && [ "${2:-}" = "--in-pane" ]; then
					exec "$@"
				fi
				exec "$APP2UNIT" -s a -- "$@" </dev/null >/dev/null 2>&1
				;;
			esac

			"""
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
			MemoryHigh=1024M
			MemoryMax=1536M

			"""
	}
	appSlice: {
		unit:             "app-graphical.slice"
		memoryAccounting: "yes"
		memoryHigh:       "5120M"
		rendered: """
			[Slice]
			MemoryAccounting=yes
			MemoryHigh=5120M

			"""
	}
	appSliceOomd: {
		unit:                          "app-graphical.slice"
		managedOOMMemoryPressure:      "kill"
		managedOOMMemoryPressureLimit: "50%"
		rendered: """
			[Slice]
			ManagedOOMMemoryPressure=kill
			ManagedOOMMemoryPressureLimit=50%

			"""
	}
	weztermScopeOomd: {
		relPath:              ".config/systemd/user/app-wezterm-.scope.d/50-oomd.conf"
		managedOOMPreference: "avoid"
		rendered: """
			[Scope]
			ManagedOOMPreference=avoid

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
		rendered: """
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
	}
	pinnacleSessionWrapper: {
		relPath: ".local/share/pinnacle-desktop/opt/session/pinnacledesktop"
		rendered: #"""
			#!/usr/bin/python -I
			import subprocess as sp
			from pathlib import Path
			P = Path(__file__).resolve().parents[2]
			run = Path("/run/user/1000/pinnacle-desktop")
			child = sp.Popen([P / "opt/session/launch", run])

			"""#
	}
	pinnacleSessionLaunch: {
		relPath: ".local/share/pinnacle-desktop/opt/session/launch"
		rustLog: "warn"
		rendered: #"""
			#!/usr/bin/bash
			set -euo pipefail
			export PINNACLE_CONFIG_DIR="$HOME/.config/pinnacle-desktop"
			export XDG_STATE_HOME="$run/state" RUST_LOG=warn
			exec "$p/bin/pinnacle" --socket-dir "$run" --no-xwayland

			"""#
	}
}

validDispatchCheck: session.#VerifyFuzzelPaneDispatch(candidate: valid.fuzzelPane) & {
	ok:      true
	reasons: []
}

failClosedDispatchCheck: session.#VerifyFuzzelPaneDispatch(candidate: {
	inPaneSplitCommand: "app2unit -s a -- /usr/bin/wezterm cli --no-auto-start split-pane --pane-id"
	detachPrefix:       "app2unit -s a --"
	fallbackTerminal:   "app2unit -s a -- /usr/bin/wezterm start --"
	rendered: """
		#!/usr/bin/bash
		case "${1:-}" in
		--in-pane)
			exec "$APP2UNIT" -s a -- "$WEZTERM" cli --no-auto-start split-pane --pane-id "$pane_id" -- "$@"
			exec "$APP2UNIT" -s a -- "$WEZTERM" start -- "$@"
			;;
		--detach)
			if [ "${1:-}" = "$SELF" ] && [ "${2:-}" = "--in-pane" ]; then
				exec "$@"
			fi
			exec "$APP2UNIT" -s a -- "$@" </dev/null >/dev/null 2>&1
			;;
		esac
		"""
}) & {
	ok: false
	reasons: [
		"fuzzel-pane.split-app2unit-forbidden: split-pane IPC must invoke wezterm cli directly without app2unit",
		"fuzzel-pane.split-command-invalid: in-pane split must run wezterm cli --no-auto-start split-pane --pane-id",
	]
}
