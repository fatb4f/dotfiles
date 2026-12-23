package invalid

import "dotfiles.local/admin/.admin/contracts/hooks"

// Must fail: CommandLine guard must deny on missing argument.
badGuard: hooks.#CommandLineGuard & {
	field:        "CommandLine"
	matcher:      "run_command"
	onMissingArg: "allow"
	onTimeout:    "deny"
	onCrash:      "deny"
}
