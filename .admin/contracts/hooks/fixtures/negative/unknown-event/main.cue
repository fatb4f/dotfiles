package invalid

import "dotfiles.local/admin/.admin/contracts/hooks"

// Must fail: unknown event name.
badEvent: hooks.#HookEventName & "BeforeShutdown"
