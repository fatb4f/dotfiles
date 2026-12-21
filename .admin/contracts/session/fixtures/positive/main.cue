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
}
