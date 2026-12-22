package positive

import "dotfiles.local/admin/.admin/contracts/wezterm"

validWezterm: wezterm.#WeztermArtifactSet & {
	artifacts: wezterm.artifacts
}

validBindings: wezterm.#WeztermBindings & wezterm.weztermBindings

validRenderedBindsDoc: string & !="" & wezterm.renderedBindsDoc

validProperties: wezterm.#WeztermPropertyCatalog & wezterm.propertyCatalog
