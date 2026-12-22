@experiment(functions)

package negative

import "dotfiles.local/admin/.admin/contracts/session"

// Must fail: inPaneSplitCommand and rendered wrap split-pane in app2unit, violating fuzzel-pane.no-app2unit-on-split-pane.
bad: session.#FuzzelPaneWrapper & {
	inPaneSplitCommand: "app2unit -s a -- /usr/bin/wezterm cli --no-auto-start split-pane --pane-id"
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
				exec "$APP2UNIT" -s a -- "$WEZTERM" cli --no-auto-start split-pane --pane-id "$pane_id" -- "$@"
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
