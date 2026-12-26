@experiment(functions)

package negative

import "dotfiles.local/admin/.admin/contracts/agy"

invalid: agy.#PolicySettings & {
	orchestrator: {
		planner:  "gemini-4-neon-xhigh"
		executor: "gemini-4-neon-high"
	}
	permissions: {
		allow: [
			"command(rm -rf /some/repo/.agents)",
		]
	}
}
