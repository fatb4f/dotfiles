package wezterm

import (
	"list"

	"dotfiles.local/admin/.admin/contracts/foundation"
)

#WeztermArtifact: foundation.#Artifact & {
	owner: "wezterm"
}

#WeztermArtifactSet: close({
	artifacts: [...#WeztermArtifact]

	_relPaths:       [for a in artifacts {a.relPath}]
	_ids:            [for a in artifacts {a.id}]
	_uniqueRelPaths: true & list.UniqueItems(_relPaths)
	_uniqueIds:      true & list.UniqueItems(_ids)

	for a in artifacts {
		if a.relPath == ".config/wezterm/wezterm.lua" {
			_hasInteractiveArgs: a.contents & =~"shell\\.interactive_args\\(\\)"
			_disablesTabBar:     a.contents & =~"config\\.enable_tab_bar = false"
			_noTabline:          a.contents & !~"modules\\.tabline"
		}
		if a.relPath == ".config/wezterm/modules/shell.lua" {
			_hasFishInteractive: a.contents & =~"\"/usr/bin/fish\""
			_hasBashLogin:       a.contents & =~"\"/usr/bin/bash\""
		}
		if a.relPath == ".config/wezterm/modules/panes.lua" {
			_hasWindowTitle:   a.contents & =~"format-window-title"
			_hasFuzzelPane:    a.contents & =~"fuzzel-pane"
			_hasInputSelector: a.contents & =~"InputSelector"
			_hasPaneSelect:    a.contents & =~"PaneSelect"
		}
	}
})
