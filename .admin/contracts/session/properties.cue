@experiment(functions)

package session

import "dotfiles.local/admin/.admin/contracts/foundation"

#MutationClass:
	"fuzzel-uwsm-app-launch-prefix" |
		"envd-invalid-specifier" |
		"slice-missing-memory-high" |
		"fuzzel-pane-split-wrapped-in-app2unit"

assertionCatalog: foundation.#ContractPropertyCatalog & {
	schema: "dotfiles.session.properties.v1"
	properties: {
		"fuzzel.no-uwsm-app-launch-prefix": {
			description:      "Fuzzel launch-prefix uses app2unit slice dispatch and never delegates to uwsm-app."
			targetDefinition: "#FuzzelConfig"
			preconditions:    ["Session launcher config renders .config/fuzzel/fuzzel.ini."]
			mutationClass:    "fuzzel-uwsm-app-launch-prefix"
			preservedTerms:   ["terminal", "listExecutablesInPath", "executeInput"]
			changedTerms:     ["launchPrefix", "rendered"]
			expectedResult:   "reject"
			rejectionCode:    "fuzzel.uwsm-app-forbidden"
			negativeFixture:  "fixtures/negative/fuzzel-uwsm-app-forbidden"
		}
		"envd.no-invalid-specifier": {
			description:      "environment.d slice declarations reject %h/%u systemd specifiers, double quotes, command substitutions, backticks, ${(, semicolons, and backslashes."
			targetDefinition: "#EnvDSliceFile"
			preconditions:    ["Session env.d renders .config/environment.d/10_session_slices.conf."]
			mutationClass:    "envd-invalid-specifier"
			preservedTerms:   ["variable"]
			changedTerms:     ["value"]
			expectedResult:   "reject"
			rejectionCode:    "envd.invalid-specifier"
			negativeFixture:  "fixtures/negative/envd-invalid-specifier"
		}
		"slice.require-memory-high": {
			description:      "Graphical systemd slice drop-ins must declare MemoryAccounting=yes and a bounded MemoryHigh limit."
			targetDefinition: "#SystemdSliceDropin"
			preconditions:    ["Slice drop-in targets app-graphical.slice or background-graphical.slice."]
			mutationClass:    "slice-missing-memory-high"
			preservedTerms:   ["unit", "memoryAccounting"]
			changedTerms:     ["memoryHigh", "rendered"]
			expectedResult:   "reject"
			rejectionCode:    "slice.missing-memory-high"
			negativeFixture:  "fixtures/negative/slice-missing-memory-high"
		}
		"fuzzel-pane.no-app2unit-on-split-pane": {
			description:      "fuzzel-pane invokes wezterm cli --no-auto-start split-pane directly for existing pane IDs (inheriting WezTerm's slice) and reserves app2unit -s a -- for --detach GUI launches and the no-pane-ID wezterm start fallback."
			targetDefinition: "#FuzzelPaneWrapper"
			preconditions:    ["Session launcher renders .local/bin/fuzzel-pane."]
			mutationClass:    "fuzzel-pane-split-wrapped-in-app2unit"
			preservedTerms:   ["detachPrefix", "fallbackTerminal"]
			changedTerms:     ["inPaneSplitCommand", "rendered"]
			expectedResult:   "reject"
			rejectionCode:    "fuzzel-pane.split-app2unit-forbidden"
			negativeFixture:  "fixtures/negative/fuzzel-pane-split-wrapped-in-app2unit"
		}
	}
}
