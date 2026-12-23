package invalid

import "dotfiles.local/admin/.admin/contracts/hooks"

// Must fail: PostToolUseOutput is closed and must reject decision.
badPostToolOutput: hooks.#PostToolUseOutput & {
	decision: "allow"
}
