@experiment(functions)

package modules

import tmpl "dotfiles.local/admin/.admin/contracts/template"

#Architecture: tmpl.#Module & {
	packageName: "session"
	modules: {
		"architecture.cue": [
			{name: "#Architecture", kind: "schema", doc: "Registry of this package and its public declarations."},
			{name: "contract", kind: "value", doc: "Concrete introspection catalog for adapters."},
		]
		"schema.cue": [
			{name: "#FuzzelConfig", kind: "schema", doc: "Validated Fuzzel launcher INI configuration contract."},
			{name: "#EnvDSliceFile", kind: "schema", doc: "Validated environment.d APP2UNIT_SLICES declaration."},
			{name: "#SystemdSliceDropin", kind: "schema", doc: "Validated systemd graphical slice memory drop-in."},
			{name: "#SystemdSliceOomdDropin", kind: "schema", doc: "Validated UID-owned systemd slice memory-pressure oomd drop-in strictly below root user-slice threshold."},
			{name: "#SystemdScopeOomdDropin", kind: "schema", doc: "Validated systemd user scope prefix drop-in deprioritizing OOM kills."},
			{name: "#MaskSymlink", kind: "schema", doc: "Validated systemd user unit mask symlink to /dev/null."},
			{name: "#AutostartOverride", kind: "schema", doc: "Validated hidden XDG autostart desktop override."},
			{name: "#SystemdUserService", kind: "schema", doc: "Validated systemd user service unit file."},
			{name: "#FuzzelPaneWrapper", kind: "schema", doc: "Strict fuzzel-pane split-pane IPC and app2unit dispatch contract."},
			{name: "#FuzzelPaneCandidate", kind: "schema", doc: "Permissive fuzzel-pane candidate input for fail-closed verification."},
			{name: "#FuzzelPaneCheckResult", kind: "schema", doc: "Structured verification result for fuzzel-pane dispatch checks."},
			{name: "#PinnacleSessionWrapper", kind: "schema", doc: "Validated UWSM Pinnacle session wrapper preserving journald stdio inheritance."},
			{name: "#PinnacleSessionLaunch", kind: "schema", doc: "Validated Pinnacle compositor launcher with non-error RUST_LOG and portable config dir."},
			{name: "#SessionContract", kind: "schema", doc: "Aggregate session launcher and slice contract."},
		]
		"verify.cue": [
			{name: "#VerifyFuzzelPaneDispatchFn", kind: "signature", doc: "Validate fuzzel-pane split-pane IPC and app2unit dispatch invariants."},
			{name: "#VerifyFuzzelPaneDispatch", kind: "function", signature: "#VerifyFuzzelPaneDispatchFn", doc: "Return fail-closed check results for a candidate fuzzel-pane wrapper."},
		]
		"artifacts.cue": [
			{name: "sessionContract", kind: "value", doc: "Concrete validated session launcher and slice configuration."},
			{name: "artifacts", kind: "value", doc: "Projected session domain artifacts for the host projector."},
		]
		"properties.cue": [
			{name: "#MutationClass", kind: "schema", doc: "Enumerated adversarial mutation classes for session contracts."},
			{name: "assertionCatalog", kind: "value", doc: "Contract property catalog mapping invariants to negative fixtures."},
		]
	}
}

contract: tmpl.#Build(spec: #Architecture)
