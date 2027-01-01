@experiment(functions)

package negative

import "dotfiles.local/admin/.admin/contracts/session"

// Must fail: RUST_LOG=error drops Smithay/DRM warnings from journald.
bad: session.#PinnacleSessionLaunch & {
	relPath: ".local/share/pinnacle-desktop/opt/session/launch"
	rustLog: "error"
	rendered: #"""
		#!/usr/bin/bash
		set -euo pipefail
		export PINNACLE_CONFIG_DIR="$HOME/.config/pinnacle-desktop"
		export XDG_STATE_HOME="$run/state" RUST_LOG=error
		exec "$p/bin/pinnacle" --socket-dir "$run" --no-xwayland

		"""#
}
