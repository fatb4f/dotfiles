package positive

import (
	"dotfiles.local/admin/.admin/contracts/connectivity"
	"dotfiles.local/admin/.admin/contracts/foundation"
)

contractCheck: connectivity.#ConnectivityContract & connectivity.connectivityContract

artifactsCheck: [...foundation.#Artifact] & connectivity.artifacts

actionsCheck: {[string]: foundation.#ActionExport} & connectivity.exportedActions

modalsCheck: [...foundation.#ModalEntry] & connectivity.exportedModalEntries

layersCheck: ["system"] & connectivity.exportedLayers
