package positive

import "dotfiles.local/admin/.admin/contracts/wezterm"

validWezterm: wezterm.#WeztermArtifactSet & {
	artifacts: wezterm.artifacts
}

validProperties: wezterm.#WeztermPropertyCatalog & wezterm.propertyCatalog
