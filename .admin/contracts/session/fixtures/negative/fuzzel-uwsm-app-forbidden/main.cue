@experiment(functions)

package negative

import "dotfiles.local/admin/.admin/contracts/session"

// Must fail: launchPrefix and rendered violate fuzzel.no-uwsm-app-launch-prefix.
bad: session.#FuzzelConfig & {
	launchPrefix:          "uwsm-app --"
	terminal:              "/usr/bin/wezterm start -- {cmd}"
	listExecutablesInPath: "no"
	executeInput:          "none"
	rendered: """
		[main]
		list-executables-in-path=no
		launch-prefix=uwsm-app --
		terminal=/usr/bin/wezterm start -- {cmd}

		[key-bindings]
		execute-input=none

		"""
}
