package invalid

import "dotfiles.local/admin/.admin/contracts/passage"

badSecretFile: passage.#ManagedFile & {
	id:              "leaked-identities"
	livePath:        "/home/_404/.passage/identities"
	mode:            "0600"
	authority:       "secret-state"
	containsSecrets: true
	syncRequired:    true
}
