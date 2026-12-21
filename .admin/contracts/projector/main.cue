@experiment(functions)

package projector

import (
	"dotfiles.local/admin/.admin/contracts/foundation"
	"dotfiles.local/admin/.admin/contracts/session"
	// Integrator uncomments these imports after merging swarm/dotfiles-shell and swarm/dotfiles-apps:
	// "dotfiles.local/admin/.admin/contracts/shell"
	// "dotfiles.local/admin/.admin/contracts/wezterm"
	// "dotfiles.local/admin/.admin/contracts/passage"
	// "dotfiles.local/admin/.admin/contracts/connectivity"
)

_artifacts: [
	for a in session.artifacts {a},
	// Integrator uncomments these domains after merging their branches:
	// for a in shell.artifacts {a},
	// for a in wezterm.artifacts {a},
	// for a in passage.artifacts {a},
	// for a in connectivity.artifacts {a},
]

manifest: foundation.BuildManifest(_artifacts) & {
	// Integrator uncomments actionCatalog after merging passage and connectivity:
	// actionCatalog: foundation.#ActionCatalog & {
	//     schema: "desktop.external-actions/v1"
	//     layers: [...connectivity.exportedLayers]
	//     actions: {
	//         for k, v in passage.exportedActions {(k): v}
	//         for k, v in connectivity.exportedActions {(k): v}
	//     }
	//     modalEntries: [...connectivity.exportedModalEntries]
	// }
}
