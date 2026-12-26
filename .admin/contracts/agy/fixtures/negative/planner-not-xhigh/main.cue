@experiment(functions)

package negative

import "dotfiles.local/admin/.admin/contracts/agy"

invalid: agy.#PolicySettings & {
	orchestrator: {
		planner:  "gemini-helium-medium"
		executor: "gemini-helium-medium"
	}
}
