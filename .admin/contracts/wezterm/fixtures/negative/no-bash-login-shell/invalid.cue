package invalid

import "dotfiles.local/admin/.admin/contracts/wezterm"

// Violates wezterm.shell.bash-login-pinned (#WeztermArtifactSet).
badShell: wezterm.#WeztermArtifactSet & {
	artifacts: [
		{
			id:       "wezterm-module-shell"
			owner:    "wezterm"
			relPath:  ".config/wezterm/modules/shell.lua"
			kind:     "file"
			mode:     "0644"
			contents: "local M = {}\nfunction M.interactive_args() return { \"/usr/bin/fish\" } end\nreturn M\n"
		},
	]
}
