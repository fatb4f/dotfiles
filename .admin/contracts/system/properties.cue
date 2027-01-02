@experiment(functions)

package system

import "dotfiles.local/admin/.admin/contracts/foundation"

#MutationClass:
	"oomd-invalid-directive" |
		"sysrq-not-enabled" |
		"scx-unsupported-scheduler"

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
	schema: "dotfiles.system.properties.v1"
	properties: [foundation.#PropertyID]~(ID,_): #ContractProperty & {id: ID}
})

assertionCatalog: #ContractPropertyCatalog & {
	schema: "dotfiles.system.properties.v1"
	properties: {
		"oomd.require-slice-kill-dropin": {
			description:      "systemd-oomd slice drop-ins must set ManagedOOMSwap=kill or ManagedOOMMemoryPressure=kill rather than auto or invalid policies."
			targetDefinition: "#OomdSliceDropin"
			preconditions:    ["A systemd slice drop-in configures systemd-oomd monitoring."]
			mutationClass:    "oomd-invalid-directive"
			preservedTerms:   ["absPath", "mode"]
			changedTerms:     ["directive", "contents"]
			expectedResult:   "reject"
			rejectionCode:    "oomd.directive-invalid"
			negativeFixture:  "fixtures/negative/oomd-invalid-directive"
		}
		"sysrq.require-full-enable": {
			description:      "Magic SysRq sysctl drop-in must persist kernel.sysrq = 1 rather than restricted sync-only masks."
			targetDefinition: "#SysctlDropin"
			preconditions:    ["A sysctl.d drop-in configures kernel.sysrq."]
			mutationClass:    "sysrq-not-enabled"
			preservedTerms:   ["absPath", "mode", "key"]
			changedTerms:     ["value", "contents"]
			expectedResult:   "reject"
			rejectionCode:    "sysrq.value-must-be-one"
			negativeFixture:  "fixtures/negative/sysrq-not-enabled"
		}
		"scx.require-supported-desktop-scheduler": {
			description:      "/etc/default/scx must select a vetted interactive sched_ext scheduler (scx_lavd or scx_bpfland) matching its opsPrefix."
			targetDefinition: "#ScxConfig"
			preconditions:    ["scx.service reads SCX_SCHEDULER from /etc/default/scx."]
			mutationClass:    "scx-unsupported-scheduler"
			preservedTerms:   ["absPath", "mode"]
			changedTerms:     ["scheduler", "opsPrefix", "contents"]
			expectedResult:   "reject"
			rejectionCode:    "scx.scheduler-unsupported"
			negativeFixture:  "fixtures/negative/scx-unsupported-scheduler"
		}
	}
}
