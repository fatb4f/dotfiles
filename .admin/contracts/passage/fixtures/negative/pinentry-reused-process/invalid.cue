package invalid

import "dotfiles.local/admin/.admin/contracts/passage"

badPinentry: passage.#PinentryAdapterContract & {
	wrapperPath:         "/home/_404/.local/bin/pinentry-bemenu-wrap"
	waylandBackend:      "/usr/bin/pinentry-bemenu"
	waylandBackendEnv:   "wayland"
	sshTtyFallback:      "/usr/bin/pinentry-curses"
	dumbTermFallback:    "/usr/bin/pinentry-tty"
	dialogSpawnPolicy:   "reuse-single-process"
	emptyPinPolicy:      "reject-with-err-83886179"
	sshTriggerEnvVars:   ["SSH_CONNECTION", "SSH_TTY"]
	interceptedCommands: ["SETTIMEOUT", "SETREPEAT", "SETREPEATERROR", "OPTION"]
	bemenuOpts:          "-n -x indicator -H 32"
}
