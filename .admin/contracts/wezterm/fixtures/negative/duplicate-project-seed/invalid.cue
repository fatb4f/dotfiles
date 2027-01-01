package invalid

import "dotfiles.local/admin/.admin/contracts/wezterm"

// Violates wezterm.projects.seed-valid (#ProjectCatalog unique IDs).
badDuplicateProjectSeed: wezterm.#ProjectCatalog & {
	header: "Invalid duplicate project seed"
	projects: [
		{id: "kernel", path: "~/src/kernel"},
		{id: "kernel", path: "~/src/kernel-alt"},
	]
}
