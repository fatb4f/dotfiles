@experiment(functions)

package negative

import "dotfiles.local/admin/.admin/contracts/session"

// Must fail: WezTerm scope drop-in must set ManagedOOMPreference=avoid, not none.
bad: session.#SystemdScopeOomdDropin & {
	relPath:              ".config/systemd/user/app-wezterm-.scope.d/50-oomd.conf"
	managedOOMPreference: "none"
	rendered: """
		[Scope]
		ManagedOOMPreference=none

		"""
}
