package invalid

import "dotfiles.local/admin/.admin/contracts/connectivity"

badDesktop: connectivity.#DesktopEntry & {
	id:            "impala-desktop"
	relPath:       ".local/share/applications/impala.desktop"
	mode:          "0644"
	name:          "Impala"
	genericName:   "Wi-Fi Manager"
	exec:          "/usr/bin/impala"
	tryExec:       "/usr/bin/impala"
	isTui:         true
	terminal:      false
	startupNotify: false
	categories:    ["System", "Network", "ConsoleOnly"]
	keywords:      ["wifi", "iwd", "wireless", "network"]
}
