package positive

import "dotfiles.local/admin/.admin/contracts/shell"

validShell: shell.#ShellArtifactSet & {
	artifacts: shell.artifacts
}

validProperties: shell.#ShellPropertyCatalog & shell.propertyCatalog
