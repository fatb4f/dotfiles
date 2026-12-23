package invalid

import "dotfiles.local/admin/.admin/contracts/hooks"

// Must fail: unlisted extra field on #Architecture.modules rejected by closed #Module.
badArchitecture: hooks.#Architecture & {
	modules: {
		"unlisted.cue": [{name: "#Unlisted", kind: "schema", doc: "Not allowed."}]
	}
}
