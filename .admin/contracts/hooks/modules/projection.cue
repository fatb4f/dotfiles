@experiment(functions)

package modules

import "list"

#HookHandler: close({
	type!:    "command"
	command!: string & =~"\\S"
	timeout!: int & >=3 & <=60
})

#ToolHookGroup: close({
	matcher!: string & =~"\\S"
	hooks!:   [#HookHandler, ...#HookHandler]
})

// Closed manifest schema matching Antigravity's .agents/hooks.json shape:
// PreToolUse/PostToolUse use grouped {matcher, hooks} entries; other events
// use flat handler lists.
#HooksManifest: close({
	[string & =~"^[a-z0-9][a-z0-9-]*$"]: close({
		PreToolUse?:    [#ToolHookGroup, ...#ToolHookGroup]
		PostToolUse?:   [#ToolHookGroup, ...#ToolHookGroup]
		PreInvocation?: [#HookHandler, ...#HookHandler]
		Stop?:          [#HookHandler, ...#HookHandler]
	})
})

#CommandLineGuard: {
	field!:        "CommandLine"
	matcher!:      string & =~"run_command"
	onMissingArg!: "deny"
	onTimeout!:    "deny"
	onCrash!:      "deny"
}

// Adapter boundary and finite vocabulary exported to Python codegen.
// Input schemas stay open (extra="ignore"); output schemas stay closed
// (extra="forbid").
#Projection: {
	serialization: {
		adapter:    ".admin/contracts/hooks/scripts/project.py"
		package:    "./.admin/contracts/hooks"
		expression: "contract"
		format:     "json"
	}
	generator: ".admin/contracts/hooks/scripts/project.py"
	outputs: {
		manifest:   ".agents/hooks.json"
		swarmGuard: ".agents/hooks/swarm_guard.py"
		models:     "src/host_admin/modules/hooks_models.py"
		telemetry:  ".admin/contracts/hooks/build/telemetry"
	}
	vocabulary: {
		HookEvent:   ["PreToolUse", "PostToolUse", "PreInvocation", "Stop"]
		Decision:    ["allow", "deny"]
		Gate:        ["lint", "precommit", "pr", "review", "merge", "prune"]
		Stage:       #CI.stages
		Disposition: list.SortStrings([for key, _ in #Maintenance.on {key}])
	}
	inputPolicy:  "open"
	outputPolicy: "closed"
	adapters: {
		observe: {path: "src/host_admin/modules/hooks_state.py", output: "#Observation"}
		handle: {
			path:      "src/host_admin/modules/hooks.py"
			command:   "host-admin hooks handle"
			modes:     ["handle", "replay"]
			validates: ["#PreToolUseOutput", "#PostToolUseOutput", "#History", "#Transition", "#Assessment", "#HooksMetricProjection"]
		}
		telemetry: {
			path:     ".admin/contracts/hooks/scripts/project.py"
			registry: ["telemetry.manifest", "telemetry.model"]
			format:   "yaml"
			metric:   "#HooksMetrics"
		}
	}
}

#ValidatePreToolOutputFn: func(out: #PreToolUseOutput) -> #PreToolUseOutput

_validatePreToolOutput: func(out: #PreToolUseOutput) -> #PreToolUseOutput: out

#ValidatePreToolOutput: #ValidatePreToolOutputFn & _validatePreToolOutput
