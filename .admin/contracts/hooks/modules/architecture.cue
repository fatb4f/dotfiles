@experiment(functions)

package modules

import tmpl "dotfiles.local/admin/.admin/contracts/template"

// The operating envelope and its implementation layout form one policy.
// Keys are filenames relative to moduleDirectory. project.py checks actual
// membership, per-file exports, and the generated entrypoint against this map.
#Architecture: tmpl.#Module & {
	packageName: "hooks"
	modules: close({
		"architecture.cue": [
			{name: "#Architecture", kind: "schema", doc: "Registry of the hooks contract package, its exports, ownership, and validation layout."},
			{name: "contract", kind: "value", doc: "Concrete introspection catalog for the hooks contract package."},
		]
		"ci.cue": [
			{name: "#CI", kind: "schema", doc: "Literal tool pins, offline validation stages, permissions, and exit statuses."},
		]
		"evidence.cue": [
			{name: "#SHA256", kind: "schema", doc: "SHA-256 hex digest with sha256: prefix."},
			{name: "#Millis", kind: "schema", doc: "Bounded Unix timestamp in milliseconds."},
			{name: "#HookEventName", kind: "schema", doc: "Supported Antigravity lifecycle hook event names."},
			{name: "#Decision", kind: "schema", doc: "Valid PreToolUse decision values."},
			{name: "#ToolCall", kind: "schema", doc: "Open Antigravity tool call input payload."},
			{name: "#CommonInput", kind: "schema", doc: "Open Antigravity common hook input payload."},
			{name: "#PreToolUseInput", kind: "schema", doc: "Open Antigravity PreToolUse input payload."},
			{name: "#PostToolUseInput", kind: "schema", doc: "Open Antigravity PostToolUse input payload."},
			{name: "#PreToolUseOutput", kind: "schema", doc: "Closed Antigravity PreToolUse output payload."},
			{name: "#PostToolUseOutput", kind: "schema", doc: "Closed Antigravity PostToolUse output payload."},
			{name: "#Observation", kind: "schema", doc: "Witnessed repository state snapshot bound to its repoFingerprint."},
			{name: "#Sample", kind: "schema", doc: "Complete evaluation sample binding policy, tooling, timestamp, and observations."},
			{name: "#Assessment", kind: "schema", doc: "Derived workflow gate verdict computed from an input #Sample."},
		]
		"governance.cue": [
			{name: "#Governance", kind: "schema", doc: "Operational envelope restricting hook side effects and declaring required gates."},
		]
		"monotonic.cue": [
			{name: "#EvidencePolicy", kind: "schema", doc: "Append-only SHA-256 evidence ledger policy."},
			{name: "#Entry", kind: "schema", doc: "Single hash-chained entry in a workflow history ledger."},
			{name: "#History", kind: "schema", doc: "Append-only hash-chained ledger allowing HEAD to advance per repoFingerprint."},
			{name: "#Transition", kind: "schema", doc: "Valid single-entry append transition preserving all prior entries."},
		]
		"projection.cue": [
			{name: "#HookHandler", kind: "schema", doc: "Closed Antigravity command hook handler specification."},
			{name: "#ToolHookGroup", kind: "schema", doc: "Grouped matcher and handler list for PreToolUse and PostToolUse events."},
			{name: "#HooksManifest", kind: "schema", doc: "Closed .agents/hooks.json manifest schema."},
			{name: "#CommandLineGuard", kind: "schema", doc: "Invariant requiring PreToolUse handlers to enforce CommandLine gating."},
			{name: "#Projection", kind: "schema", doc: "Adapter boundary and finite vocabulary exported to Python codegen."},
			{name: "#ValidatePreToolOutputFn", kind: "signature", doc: "Validate a candidate PreToolUse output payload."},
			{name: "#ValidatePreToolOutput", kind: "function", signature: "#ValidatePreToolOutputFn", doc: "Enforce the closed #PreToolUseOutput contract on a candidate payload."},
		]
		"projects.cue": [
			{name: "#Gates", kind: "schema", doc: "Ordered workflow gate identifiers enforced by the hook FSM."},
			{name: "#Project", kind: "schema", doc: "Enrolled repository entry in the hooks project inventory."},
			{name: "#Inventory", kind: "schema", doc: "Unique list of enrolled repositories."},
			{name: "inventory", kind: "value", doc: "Active repository inventory for Phase 4 (dotfiles enrolled)."},
			{name: "manifest", kind: "value", doc: "Concrete dotfiles .agents/hooks.json manifest (workflow-gate + swarm guard)."},
		]
		"swarm.cue": [
			{name: "#SwarmGuardPolicy", kind: "schema", doc: "Closed per-repository swarm guardrail policy."},
			{name: "#DefaultSwarmGuardPolicy", kind: "schema", doc: "Default swarm guardrail policy values."},
			{name: "#SwarmGuardTarget", kind: "schema", doc: "Enrolled repository target binding a swarm policy to its projected hooks manifest."},
			{name: "#SwarmHooksManifest", kind: "schema", doc: "Reusable swarm guardrail hook entries for Antigravity hooks.json."},
			{name: "swarmTargets", kind: "value", doc: "Projected swarm-guard targets (dotfiles, pinnacle-desktop, ivac)."},
		]
		"telemetry.cue": [
			{name: "#HooksMetricAttributes", kind: "schema", doc: "Closed low-cardinality metric attributes (gate, event, decision)."},
			{name: "#HooksMetrics", kind: "schema", doc: "Bounded counter snapshot for host.hooks.evaluations."},
			{name: "#HooksMetricProjection", kind: "schema", doc: "Executable reference aggregation from raw label rows to counter points."},
			{name: "telemetry", kind: "value", doc: "Offline OpenTelemetry / Weaver definition_manifest/2.0 specification."},
		]
		"upkeep.cue": [
			{name: "#Maintenance", kind: "schema", doc: "Gate staleness TTL, disposition actions, policy change, and rollback policy."},
			{name: "#InternalTimeoutFn", kind: "signature", doc: "Derive the internal SIGALRM deadline below the host hook timeout."},
			{name: "#InternalTimeout", kind: "function", signature: "#InternalTimeoutFn", doc: "Compute hostTimeout - 2 seconds (requiring hostTimeout >= 3)."},
		]
	})
}

contract: tmpl.#Build(spec: #Architecture)
