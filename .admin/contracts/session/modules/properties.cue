package modules

import "dotfiles.local/admin/.admin/contracts/foundation"

#MutationClass:
	"fuzzel-uwsm-app-launch-prefix" |
		"envd-invalid-specifier" |
		"slice-missing-memory-high" |
		"fuzzel-pane-split-wrapped-in-app2unit" |
		"pinnacle-session-devnull-stdout" |
		"pinnacle-launch-rust-log-error"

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
		"pinnacle-session.no-devnull-stdio": {
			description:      "UWSM Pinnacle session wrapper inherits journald stdout/stderr instead of silencing child stdio with sp.DEVNULL."
			targetDefinition: "#PinnacleSessionWrapper"
			preconditions:    ["Session wrapper renders .local/share/pinnacle-desktop/opt/session/pinnacledesktop."]
			mutationClass:    "pinnacle-session-devnull-stdout"
			preservedTerms:   ["relPath"]
			changedTerms:     ["rendered"]
			expectedResult:   "reject"
			rejectionCode:    "pinnacle-session.devnull-forbidden"
			negativeFixture:  "fixtures/negative/pinnacle-session-devnull-forbidden"
		}
		"pinnacle-launch.require-warn-log": {
			description:      "Pinnacle compositor launcher sets RUST_LOG to warn or more verbose so Smithay/DRM warnings reach journald."
			targetDefinition: "#PinnacleSessionLaunch"
			preconditions:    ["Session launcher renders .local/share/pinnacle-desktop/opt/session/launch."]
			mutationClass:    "pinnacle-launch-rust-log-error"
			preservedTerms:   ["relPath"]
			changedTerms:     ["rustLog", "rendered"]
			expectedResult:   "reject"
			rejectionCode:    "pinnacle-launch.rust-log-too-quiet"
			negativeFixture:  "fixtures/negative/pinnacle-launch-rust-log-error"
		}
	}
}
