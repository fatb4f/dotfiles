package invalid

import "dotfiles.local/admin/.admin/contracts/wezterm"

// Violates wezterm.binds.valid (#WeztermBindings): empty key must be rejected.
badKeybind: wezterm.#WeztermBindings & {
	title: "WezTerm Bindings"
	intro: "Invalid keybind fixture."
	sections: [
		{
			id:      "pane"
			heading: "pane"
			binds: [
				{
					key:    ""
					mods:   "ALT"
					label:  "Alt+Empty"
					action: "Invalid binding with empty key."
					source: "config"
				},
			]
		},
	]
}
