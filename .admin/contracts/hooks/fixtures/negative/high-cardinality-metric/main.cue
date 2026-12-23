package invalid

import "dotfiles.local/admin/.admin/contracts/hooks"

// Must fail: high-cardinality label rejected by closed #HooksMetricAttributes.
badMetricAttrs: hooks.#HooksMetricAttributes & {
	"host.hooks.gate":           "lint"
	"host.hooks.event":          "PreToolUse"
	"host.hooks.decision":       "allow"
	"host.hooks.conversationId": "conv-123"
}
