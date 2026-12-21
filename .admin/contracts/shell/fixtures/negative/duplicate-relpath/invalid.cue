package invalid

import "dotfiles.local/admin/.admin/contracts/shell"

// Violates shell.artifact.unique-relpath (#ShellArtifactSet).
duplicateRelPath: shell.#ShellArtifactSet & {
	artifacts: [
		{
			id:       "bashrc-a"
			owner:    "shell"
			relPath:  ".bashrc"
			kind:     "file"
			mode:     "0644"
			contents: "[ -z \"${PS1:-}\" ] && return\n"
		},
		{
			id:       "bashrc-b"
			owner:    "shell"
			relPath:  ".bashrc"
			kind:     "file"
			mode:     "0644"
			contents: "[ -z \"${PS1:-}\" ] && return\n"
		},
	]
}
