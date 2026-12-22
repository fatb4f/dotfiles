package invalid

import (
	"dotfiles.local/admin/.admin/contracts/foundation"
	"dotfiles.local/admin/.admin/contracts/passage"
)

badManagedFile: passage.#ManagedFile & {
	id:              "pinnacle-desktop-lua"
	livePath:        "/home/_404/.config/pinnacle-desktop/desktop.lua"
	relPath:         ".config/pinnacle-desktop/desktop.lua"
	mode:            "0600"
	authority:       "dotfiles-config"
	containsSecrets: false
	syncRequired:    true
}

badArtifact: foundation.#Artifact & {
	id:       "pinnacle-desktop-lua"
	owner:    "passage"
	relPath:  ".config/pinnacle-desktop/desktop.lua"
	kind:     "file"
	mode:     "0600"
	contents: ""
}
