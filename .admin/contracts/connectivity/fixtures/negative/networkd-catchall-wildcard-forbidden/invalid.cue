package invalid

import "dotfiles.local/admin/.admin/contracts/connectivity"

badMatch: connectivity.#NetworkdMatch & {
	type: "ether"
	name: "wg*"
}
