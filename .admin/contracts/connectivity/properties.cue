@experiment(functions)

package connectivity

import "dotfiles.local/admin/.admin/contracts/foundation"

#MutationClass:
	"networkd-catchall-wildcard" |
		"wireguard-dual-ownership" |
		"tui-missing-terminal"

#ContractProperty: close({
	id:               foundation.#PropertyID
	description:      #NonEmptyLine
	targetDefinition: #NonEmptyLine
	preconditions:    [...#NonEmptyLine] & [_, ...]
	mutationClass:    #MutationClass
	preservedTerms:   [...#NonEmptyLine] & [_, ...]
	changedTerms:     [...#NonEmptyLine] & [_, ...]
	expectedResult:   "reject"
	rejectionCode:    foundation.#PropertyID
	negativeFixture:  #NonEmptyLine
})

#ContractPropertyCatalog: close({
	schema: "dotfiles.connectivity.properties.v1"
	properties: [foundation.#PropertyID]~(ID,_): #ContractProperty & {id: ID}
})

assertionCatalog: #ContractPropertyCatalog & {
	schema: "dotfiles.connectivity.properties.v1"
	properties: {
		"networkd.catchall-wildcard-forbidden": {
			description:      "systemd-networkd [Match] sections use explicit Type=ether|wlan|wwan and forbid Name=* or wg* catch-all wildcards."
			targetDefinition: "#NetworkdMatch"
			preconditions:    ["A networkd unit declares a [Match] section."]
			mutationClass:    "networkd-catchall-wildcard"
			preservedTerms:   ["type"]
			changedTerms:     ["name"]
			expectedResult:   "reject"
			rejectionCode:    "networkd.wildcard-match-forbidden"
			negativeFixture:  "fixtures/negative/networkd-catchall-wildcard-forbidden"
		}
		"wireguard.dual-ownership-forbidden": {
			description:      "No WireGuard interface may be owned simultaneously by systemd-networkd (*.netdev) and wg-quick (/etc/wireguard/*.conf)."
			targetDefinition: "#WireguardRegistry"
			preconditions:    ["WireGuard interface registries from networkd and wg-quick are compared."]
			mutationClass:    "wireguard-dual-ownership"
			preservedTerms:   ["networkdInterfaces"]
			changedTerms:     ["wgQuickInterfaces"]
			expectedResult:   "reject"
			rejectionCode:    "wireguard.overlapping-owner-forbidden"
			negativeFixture:  "fixtures/negative/wireguard-dual-ownership-forbidden"
		}
		"desktop.tui-missing-terminal-flag": {
			description:      "Console TUI desktop entries for Fuzzel must declare Terminal=true so they launch inside a terminal."
			targetDefinition: "#DesktopEntry"
			preconditions:    ["Desktop entry has isTui == true."]
			mutationClass:    "tui-missing-terminal"
			preservedTerms:   ["id", "exec", "isTui"]
			changedTerms:     ["terminal"]
			expectedResult:   "reject"
			rejectionCode:    "desktop.terminal-required-for-tui"
			negativeFixture:  "fixtures/negative/tui-missing-terminal-flag"
		}
	}
}
