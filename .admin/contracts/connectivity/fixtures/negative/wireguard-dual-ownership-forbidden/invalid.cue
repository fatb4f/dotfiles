package invalid

import "dotfiles.local/admin/.admin/contracts/connectivity"

badRegistry: connectivity.#WireguardRegistry & {
	networkdInterfaces: ["wg0"]
	wgQuickInterfaces:  ["wg0"]
}
