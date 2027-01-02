@experiment(functions)

package positive

import "dotfiles.local/admin/.admin/contracts/system"

valid: system.#SystemContract & system.systemContract
