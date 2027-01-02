@experiment(functions)

package negative

import "dotfiles.local/admin/.admin/contracts/session"

// Must fail: 60% equals root-owned user-1000.slice default, allowing root oomd kills to ignore UID-1000 avoid preference.
bad: session.#SystemdSliceOomdDropin & {
	unit:                          "app-graphical.slice"
	managedOOMMemoryPressure:      "kill"
	managedOOMMemoryPressureLimit: "60%"
	rendered: """
		[Slice]
		ManagedOOMMemoryPressure=kill
		ManagedOOMMemoryPressureLimit=60%

		"""
}
