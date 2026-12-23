package invalid

import "dotfiles.local/admin/.admin/contracts/hooks"

// Must fail: invalid PreToolUse decision.
badDecision: hooks.#Decision & "maybe"
