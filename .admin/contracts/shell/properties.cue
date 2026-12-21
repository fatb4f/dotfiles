package shell

import "dotfiles.local/admin/.admin/contracts/foundation"

#ShellProperty: close({
	id:              foundation.#PropertyID
	description:     string & !=""
	positiveFixture: string & !=""
	negativeFixture: string & !=""
	enforcedBy:      string & !=""
})

#ShellPropertyCatalog: close({
	domain:     "shell"
	properties: [...#ShellProperty]
})

propertyCatalog: #ShellPropertyCatalog & {
	domain: "shell"
	properties: [
		{
			id:              "shell.env.no-eval"
			description:     "Environment loaders (.bash_profile, .bashrc, 00-env.fish) must never invoke eval."
			positiveFixture: "fixtures/positive/valid.cue"
			negativeFixture: "fixtures/negative/no-eval-in-env-loader/invalid.cue"
			enforcedBy:      "#SafeEnvLoaderContents"
		},
		{
			id:              "shell.target.no-zsh-path"
			description:     "Shell artifacts must never target retired zsh startup or config paths."
			positiveFixture: "fixtures/positive/valid.cue"
			negativeFixture: "fixtures/negative/no-zsh-target-path/invalid.cue"
			enforcedBy:      "foundation.#TargetRelPath"
		},
		{
			id:              "shell.target.no-fish-variables"
			description:     "Shell artifacts must never manage mutable fish_variables."
			positiveFixture: "fixtures/positive/valid.cue"
			negativeFixture: "fixtures/negative/no-fish-variables-sync/invalid.cue"
			enforcedBy:      "foundation.#TargetRelPath"
		},
		{
			id:              "shell.owner.pinned"
			description:     "All artifacts in the shell package must declare owner == \"shell\"."
			positiveFixture: "fixtures/positive/valid.cue"
			negativeFixture: "fixtures/negative/wrong-owner/invalid.cue"
			enforcedBy:      "#ShellArtifact"
		},
		{
			id:              "shell.artifact.unique-relpath"
			description:     "Shell artifact relPaths and IDs must be unique."
			positiveFixture: "fixtures/positive/valid.cue"
			negativeFixture: "fixtures/negative/duplicate-relpath/invalid.cue"
			enforcedBy:      "#ShellArtifactSet"
		},
	]
}
