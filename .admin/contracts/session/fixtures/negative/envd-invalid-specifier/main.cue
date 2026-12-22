@experiment(functions)

package negative

import "dotfiles.local/admin/.admin/contracts/session"

// Must fail: value contains %h specifier violating envd.no-invalid-specifier.
bad: session.#EnvDSliceFile & {
	variable: "APP2UNIT_SLICES"
	value:    "a=app-graphical.slice b=background-graphical.slice s=%h-graphical.slice"
}
