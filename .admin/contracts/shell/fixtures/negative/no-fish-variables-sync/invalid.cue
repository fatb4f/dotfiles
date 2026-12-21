package invalid

import "dotfiles.local/admin/.admin/contracts/shell"

// Violates shell.target.no-fish-variables (foundation.#TargetRelPath).
badFishVariables: shell.#ShellArtifactSet & {
	artifacts: [
		{
			id:       "mutable-fish-vars"
			owner:    "shell"
			relPath:  ".config/fish/fish_variables"
			kind:     "file"
			mode:     "0644"
			contents: "# must never be synced\n"
		},
	]
}
