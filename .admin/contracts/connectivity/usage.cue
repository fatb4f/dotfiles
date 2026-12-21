@experiment(functions)

package connectivity

connectivityContract: #ConnectivityContract & {
	schema:             "dotfiles.connectivity.v1"
	cueLanguageVersion: "v0.18.1"
	resolvConfTarget:   "/run/systemd/resolve/stub-resolv.conf"

	networkdUnits: [
		{
			fileName: "20-ethernet.network"
			match: {
				type: "ether"
				kind: "!*"
			}
			routeMetric: 100
		},
		{
			fileName: "20-wlan.network"
			match: {
				type: "wlan"
			}
			routeMetric: 600
		},
		{
			fileName: "20-wwan.network"
			match: {
				type: "wwan"
			}
			routeMetric: 700
		},
	]

	wireguardRegistry: {
		networkdInterfaces: []
		wgQuickInterfaces:  []
	}

	requiredServices: [
		{scope: "system", unit: "systemd-networkd"},
		{scope: "system", unit: "systemd-resolved"},
		{scope: "system", unit: "iwd"},
		{scope: "system", unit: "bluetooth"},
		{scope: "user", unit: "pipewire"},
		{scope: "user", unit: "wireplumber"},
	]

	requiredBinaries: [
		"/usr/bin/iwmenu",
		"/usr/bin/bzmenu",
		"/usr/bin/pwmenu",
		"/usr/bin/impala",
		"/usr/bin/bluetui",
		"/usr/bin/wiremix",
		"/usr/bin/tui-wireguard",
	]

	desktopEntries: [
		{
			id:            "impala-desktop"
			relPath:       ".local/share/applications/impala.desktop"
			mode:          "0644"
			name:          "Impala"
			genericName:   "Wi-Fi Manager"
			exec:          "/usr/bin/impala"
			tryExec:       "/usr/bin/impala"
			isTui:         true
			terminal:      true
			startupNotify: false
			categories:    ["System", "Network", "ConsoleOnly"]
			keywords:      ["wifi", "iwd", "wireless", "network"]
		},
		{
			id:            "bluetui-desktop"
			relPath:       ".local/share/applications/bluetui.desktop"
			mode:          "0644"
			name:          "Bluetui"
			genericName:   "Bluetooth Manager"
			exec:          "/usr/bin/bluetui"
			tryExec:       "/usr/bin/bluetui"
			isTui:         true
			terminal:      true
			startupNotify: false
			categories:    ["System", "Settings", "ConsoleOnly"]
			keywords:      ["bluetooth", "bluez", "audio", "earbuds"]
		},
		{
			id:            "tui-wireguard-desktop"
			relPath:       ".local/share/applications/tui-wireguard.desktop"
			mode:          "0644"
			name:          "WireGuard TUI"
			genericName:   "VPN Tunnel Manager"
			exec:          "/usr/bin/sudo /usr/bin/tui-wireguard"
			tryExec:       "/usr/bin/tui-wireguard"
			isTui:         true
			terminal:      true
			startupNotify: false
			categories:    ["System", "Network", "Security", "ConsoleOnly"]
			keywords:      ["vpn", "wireguard", "wg", "tunnel"]
		},
	]

	// /usr/share/applications/wiremix.desktop already exists with Terminal=true; do not shadow it.
	shadowedUpstream: []
	exportedLayers:   ["system"]
}
