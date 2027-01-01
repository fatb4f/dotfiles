@experiment(functions)

package positive

import "dotfiles.local/admin/.admin/contracts/agy"

valid: agy.#PolicySettings & {
	model: "Orchestrator (Neon)"
	orchestrator: {
		planner:  "gemini-4-neon-high"
		executor: "gemini-helium-medium"
	}
	permissions: {
		allow: [
			"command(git status)",
			"command(agy)",
		]
	}
}

validXHigh: agy.#PolicySettings & {
	model: "Gemini Helium (XHigh)"
	orchestrator: {
		planner:  "gemini-helium-xhigh"
		executor: "gemini-helium-medium"
	}
	permissions: {
		allow: [
			"command(git status)",
			"command(agy)",
		]
	}
}
