@experiment(functions)

package connectivity

import (
	"strings"
	"dotfiles.local/admin/.admin/contracts/foundation"
)

#NonEmptyLine: string & strings.MinRunes(1) & !~"[\r\n]"
#AbsExecPath:  #NonEmptyLine & =~"^/usr/bin/[A-Za-z0-9._+-]+$"

#NetworkdMatchType: "ether" | "wlan" | "wwan"

#NetworkdMatch: close({
	type:  #NetworkdMatchType
	kind?: #NonEmptyLine
	name?: #NonEmptyLine & !~"^(\\*|wg.*|.*\\*.*)$"
})

#NetworkdUnit: close({
	fileName:    #NonEmptyLine & =~"\\.network$"
	match:       #NetworkdMatch
	routeMetric: int & >=1
})

#WireguardRegistry: close({
	networkdInterfaces: [...#NonEmptyLine]
	wgQuickInterfaces:  [...#NonEmptyLine]
	_overlap: [
		for n in networkdInterfaces
		for w in wgQuickInterfaces
		if n == w {n},
	]
	_overlap: []
})

#SystemServiceCheck: close({
	scope: "system" | "user"
	unit:  #NonEmptyLine
})

#DesktopEntry: close({
	id:            foundation.#KebabID
	relPath:       foundation.#TargetRelPath & =~"^\\.local/share/applications/[a-z0-9-]+\\.desktop$"
	mode:          "0644"
	name:          #NonEmptyLine
	genericName:   #NonEmptyLine
	exec:          #NonEmptyLine
	tryExec:       #AbsExecPath
	isTui:         bool
	terminal:      bool
	startupNotify: false
	categories:    [...#NonEmptyLine] & [_, ...]
	keywords:      [...#NonEmptyLine] & [_, ...]
	if isTui {
		terminal: true
	}
})

#ConnectivityContract: close({
	schema:             "dotfiles.connectivity.v1"
	cueLanguageVersion: "v0.18.1"
	resolvConfTarget:   "/run/systemd/resolve/stub-resolv.conf"
	networkdUnits:      [...#NetworkdUnit] & [_, ...]
	wireguardRegistry:  #WireguardRegistry
	requiredServices:   [...#SystemServiceCheck] & [_, ...]
	requiredBinaries:   [...#AbsExecPath] & [_, ...]
	desktopEntries:     [...#DesktopEntry] & [_, ...]
	shadowedUpstream:   [...#NonEmptyLine]
	exportedLayers:     ["system"]
})
