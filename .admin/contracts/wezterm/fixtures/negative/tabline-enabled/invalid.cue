package invalid

import "dotfiles.local/admin/.admin/contracts/wezterm"

// Violates wezterm.tabline.disabled (#WeztermArtifactSet).
badTabline: wezterm.#WeztermArtifactSet & {
	artifacts: [
		{
			id:       "wezterm-config"
			owner:    "wezterm"
			relPath:  ".config/wezterm/wezterm.lua"
			kind:     "file"
			mode:     "0644"
			contents: "config.default_prog = shell.interactive_args()\nrequire(\"modules.tabline\").apply_to_config(config)\nconfig.enable_tab_bar = false\n"
		},
	]
}
