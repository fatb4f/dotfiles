package invalid

import "dotfiles.local/admin/.admin/contracts/hooks"

// Must fail: PreToolUse requires grouped {matcher, hooks} entries, not a flat handler list.
badManifest: hooks.#HooksManifest & {
	"workflow-gate": {
		PreToolUse: [{
			type:    "command"
			command: "./hooks/run-hook.sh --event PreToolUse"
			timeout: 10
		}]
	}
}
