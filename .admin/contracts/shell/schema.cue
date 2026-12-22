package shell

import (
	"list"

	"dotfiles.local/admin/.admin/contracts/foundation"
)

#SafeEnvLoaderContents: string & !~"(?m)(^|[^A-Za-z0-9_])eval([^A-Za-z0-9_]|$)"

#ShellArtifact: foundation.#Artifact & {
	owner: "shell"
}

#ShellArtifactSet: close({
	artifacts: [...#ShellArtifact]

	_relPaths:       [for a in artifacts {a.relPath}]
	_ids:            [for a in artifacts {a.id}]
	_uniqueRelPaths: true & list.UniqueItems(_relPaths)
	_uniqueIds:      true & list.UniqueItems(_ids)

	_envChecks: [
		for a in artifacts
		if a.relPath == ".bash_profile" || a.relPath == ".bashrc" || a.relPath == ".config/fish/conf.d/00-env.fish" {
			id:       a.id
			contents: a.contents & #SafeEnvLoaderContents
		},
	]
})
