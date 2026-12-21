@experiment(functions)

package negative

import "dotfiles.local/admin/.admin/contracts/session"

// Must fail: missing MemoryHigh violates slice.require-memory-high.
bad: session.#SystemdSliceDropin & {
	unit:             "background-graphical.slice"
	memoryAccounting: "yes"
	rendered: """
		[Slice]
		MemoryAccounting=yes

		"""
}
