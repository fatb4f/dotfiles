package invalid

import "dotfiles.local/admin/.admin/contracts/shell"

// Violates shell.owner.pinned (#ShellArtifact).
badOwner: shell.#ShellArtifactSet & {
	artifacts: [
		{
			id:       "bashrc"
			owner:    "session"
			relPath:  ".bashrc"
			kind:     "file"
			mode:     "0644"
			contents: "[ -z \"${PS1:-}\" ] && return\n"
		},
	]
}
