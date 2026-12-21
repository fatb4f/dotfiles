package invalid

import "dotfiles.local/admin/.admin/contracts/passage"

badEntry: passage.#EntryPayload & {
	bucket:   "chrome"
	password: ""
	username: "alice"
	url:      "https://example.com"
	name:     "example.com"
}
