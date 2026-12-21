package invalid

import "dotfiles.local/admin/.admin/contracts/shell"

// Violates shell.env.no-eval (#SafeEnvLoaderContents).
badEvalLoader: shell.#ShellArtifactSet & {
	artifacts: [
		{
			id:       "fish-conf-env"
			owner:    "shell"
			relPath:  ".config/fish/conf.d/00-env.fish"
			kind:     "file"
			mode:     "0644"
			contents: "eval \"set -gx $name $value\"\n"
		},
	]
}
