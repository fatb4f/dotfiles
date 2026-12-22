package positive

import (
	"dotfiles.local/admin/.admin/contracts/foundation"
	"dotfiles.local/admin/.admin/contracts/passage"
)

contractCheck: passage.#UsageContract & passage.usageContract

artifactsCheck: [...foundation.#Artifact] & passage.artifacts

actionCheck: foundation.#ActionExport & passage.exportedActions.Passage

sampleChromeEntry: passage.#EntryPayload & {
	bucket:   "chrome"
	password: "example-synthetic-nonsecret-token"
	username: "alice@example.com"
	url:      "https://example.com/login"
	name:     "example.com"
}

samplePasswordlessEntry: passage.#EntryPayload & {
	bucket:   "chrome-no-password"
	password: ""
	username: "alice@example.com"
	url:      "https://example.com"
	name:     "example.com"
}

sampleAgePath:         passage.#PasswordBearingAgePath & "chrome/example.com/alice.age"
sampleBrowserpassPath: passage.#VirtualBrowserpassGpgPath & "chrome/example.com/alice.gpg"
