@experiment(functions)

package negative

import "dotfiles.local/admin/.admin/contracts/system"

// Must fail: unvetted scheduler violates scx.require-supported-desktop-scheduler.
bad: system.#ScxConfig & {
	absPath:   "/etc/default/scx"
	mode:      "0644"
	scheduler: "scx_cosmos"
	opsPrefix: "cosmos_"
	contents:  "SCX_SCHEDULER=scx_cosmos\n"
}
