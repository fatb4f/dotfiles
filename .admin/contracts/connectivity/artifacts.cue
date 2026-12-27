@experiment(functions)

package connectivity

import (
	"strings"
	"dotfiles.local/admin/.admin/contracts/foundation"
)

artifacts: [...foundation.#Artifact] & [
	for e in connectivityContract.desktopEntries {
		id:      e.id
		owner:   "connectivity"
		relPath: e.relPath
		kind:    "file"
		mode:    e.mode
		contents: strings.Join([
			"[Desktop Entry]",
			"Type=Application",
			"Version=1.0",
			"Name=\(e.name)",
			"GenericName=\(e.genericName)",
			"Exec=\(e.exec)",
			"TryExec=\(e.tryExec)",
			"Terminal=true",
			"StartupNotify=false",
			"Categories=\(strings.Join(e.categories, ";"));",
			"Keywords=\(strings.Join(e.keywords, ";"));",
		], "\n") + "\n"
	},
]

exportedLayers: connectivityContract.exportedLayers

exportedActions: {
	WifiMenu: foundation.#ActionExport & {
		group:       "Apps"
		capability:  "connectivity"
		description: "Wi-Fi quick menu"
		bind:        {layer: "system", mods: "none", key: "w"}
		exec:        {kind: "app2unit", slice: "a", argv: ["/usr/bin/iwmenu", "-l", "fuzzel"]}
	}
	WifiTui: foundation.#ActionExport & {
		group:       "Apps"
		capability:  "connectivity"
		description: "Wi-Fi TUI (impala)"
		bind:        {layer: "system", mods: "shift", key: "w"}
		exec:        {kind: "wezterm-tui", slice: "a", argv: ["/usr/bin/impala"]}
	}
	BluetoothMenu: foundation.#ActionExport & {
		group:       "Apps"
		capability:  "connectivity"
		description: "Bluetooth quick menu"
		bind:        {layer: "system", mods: "none", key: "b"}
		exec:        {kind: "app2unit", slice: "a", argv: ["/usr/bin/bzmenu", "-l", "fuzzel"]}
	}
	BluetoothTui: foundation.#ActionExport & {
		group:       "Apps"
		capability:  "connectivity"
		description: "Bluetooth TUI (bluetui)"
		bind:        {layer: "system", mods: "shift", key: "b"}
		exec:        {kind: "wezterm-tui", slice: "a", argv: ["/usr/bin/bluetui"]}
	}
	AudioMenu: foundation.#ActionExport & {
		group:       "Apps"
		capability:  "connectivity"
		description: "Audio quick menu"
		bind:        {layer: "system", mods: "none", key: "a"}
		exec:        {kind: "app2unit", slice: "a", argv: ["/usr/bin/pwmenu", "-l", "fuzzel"]}
	}
	AudioTui: foundation.#ActionExport & {
		group:       "Apps"
		capability:  "connectivity"
		description: "Audio mixer TUI (wiremix)"
		bind:        {layer: "system", mods: "shift", key: "a"}
		exec:        {kind: "wezterm-tui", slice: "a", argv: ["/usr/bin/wiremix"]}
	}
	VpnTui: foundation.#ActionExport & {
		group:       "Apps"
		capability:  "connectivity"
		description: "WireGuard VPN TUI"
		bind:        {layer: "system", mods: "none", key: "v"}
		exec:        {kind: "wezterm-tui", slice: "a", argv: ["/usr/bin/sudo", "/usr/bin/tui-wireguard"]}
	}
}

exportedModalEntries: [...foundation.#ModalEntry] & [
	{layer: "default", mods: "mod", key: "s", action: "EnterLayer", target: "system"},
	{layer: "system", mods: "none", key: "Escape", action: "ExitLayer"},
]
