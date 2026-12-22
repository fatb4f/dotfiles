package invalid

import "dotfiles.local/admin/.admin/contracts/wezterm"

// Violates wezterm.modules.complete (#WeztermArtifactSet).
badMissingModule: wezterm.#WeztermArtifactSet & {
	artifacts: [
		{
			id:       "wezterm-config"
			owner:    "wezterm"
			relPath:  ".config/wezterm/wezterm.lua"
			kind:     "file"
			mode:     "0644"
			contents: "config.default_prog = shell.interactive_args()\nrequire(\"modules.python_learning\").apply_to_config(config)\nconfig.enable_tab_bar = false\n"
		},
	]
}
