package wezterm

import "dotfiles.local/admin/.admin/contracts/foundation"

#WeztermProperty: close({
	id:              foundation.#PropertyID
	description:     string & !=""
	positiveFixture: string & !=""
	negativeFixture: string & !=""
	enforcedBy:      string & !=""
})

#WeztermPropertyCatalog: close({
	domain:     "wezterm"
	properties: [...#WeztermProperty]
})

propertyCatalog: #WeztermPropertyCatalog & {
	domain: "wezterm"
	properties: [
		{
			id:              "wezterm.tabline.disabled"
			description:     "WezTerm must not load modules.tabline and must disable the tab bar."
			positiveFixture: "fixtures/positive/valid.cue"
			negativeFixture: "fixtures/negative/tabline-enabled/invalid.cue"
			enforcedBy:      "#WeztermArtifactSet"
		},
		{
			id:              "wezterm.shell.bash-login-pinned"
			description:     "WezTerm shell helper must pin /usr/bin/bash for login and non-interactive commands."
			positiveFixture: "fixtures/positive/valid.cue"
			negativeFixture: "fixtures/negative/no-bash-login-shell/invalid.cue"
			enforcedBy:      "#WeztermArtifactSet"
		},
		{
			id:              "wezterm.modules.complete"
			description:     "Every local WezTerm module or color file referenced by projected Lua artifacts must be projected in the artifact set."
			positiveFixture: "fixtures/positive/valid.cue"
			negativeFixture: "fixtures/negative/missing-required-module/invalid.cue"
			enforcedBy:      "#WeztermArtifactSet"
		},
		{
			id:              "wezterm.binds.valid"
			description:     "Structured WezTerm keybinds must specify non-empty keys (allowing Space for Alt+Space), non-blank modifiers/labels/actions, and unique labels."
			positiveFixture: "fixtures/positive/valid.cue"
			negativeFixture: "fixtures/negative/invalid-keybind/invalid.cue"
			enforcedBy:      "#WeztermBindings"
		},
	]
}
