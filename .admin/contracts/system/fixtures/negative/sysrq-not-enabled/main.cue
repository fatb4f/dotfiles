@experiment(functions)

package negative

import "dotfiles.local/admin/.admin/contracts/system"

// Must fail: sync-only mask 16 violates sysrq.require-full-enable.
bad: system.#SysctlDropin & {
	absPath: "/etc/sysctl.d/99-sysrq.conf"
	mode:    "0644"
	key:     "kernel.sysrq"
	value:   16
}
