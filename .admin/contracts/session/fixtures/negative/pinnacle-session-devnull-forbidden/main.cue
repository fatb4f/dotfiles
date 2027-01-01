@experiment(functions)

package negative

import "dotfiles.local/admin/.admin/contracts/session"

// Must fail: silencing stdout/stderr with sp.DEVNULL blocks journald inheritance.
bad: session.#PinnacleSessionWrapper & {
	relPath: ".local/share/pinnacle-desktop/opt/session/pinnacledesktop"
	rendered: #"""
		#!/usr/bin/python -I
		import subprocess as sp
		from pathlib import Path
		P = Path(__file__).resolve().parents[2]
		run = Path("/run/user/1000/pinnacle-desktop")
		child = sp.Popen([P / "opt/session/launch", run], stdout=sp.DEVNULL, stderr=sp.DEVNULL)

		"""#
}
