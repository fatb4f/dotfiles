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
	]
}
