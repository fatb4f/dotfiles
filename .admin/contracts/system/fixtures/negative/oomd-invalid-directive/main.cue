@experiment(functions)

package negative

import "dotfiles.local/admin/.admin/contracts/system"

// Must fail: ManagedOOMSwap=auto is not an allowed kill policy.
bad: system.#OomdSliceDropin & {
	absPath:   "/etc/systemd/system/-.slice.d/50-oomd.conf"
	mode:      "0644"
	directive: "ManagedOOMSwap=auto"
}
