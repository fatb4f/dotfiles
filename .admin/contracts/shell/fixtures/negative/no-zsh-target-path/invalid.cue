package invalid

import "dotfiles.local/admin/.admin/contracts/shell"

// Violates shell.target.no-zsh-path (foundation.#TargetRelPath).
badZshPath: shell.#ShellArtifactSet & {
	artifacts: [
		{
			id:       "retired-zshrc"
			owner:    "shell"
			relPath:  ".config/zsh/dot_zshrc"
			kind:     "file"
			mode:     "0644"
			contents: "# retired\n"
		},
	]
}
