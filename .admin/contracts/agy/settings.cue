@experiment(functions)

package agy

// Validated against `agy models` on agy CLI 1.6.1.
#XHighModel:
	"gemini-4-neon-xhigh" |
		"Gemini Neon (XHigh)" |
		"gemini-helium-xhigh" |
		"Gemini Helium (XHigh)" |
		"gemini-4-hydrogen-xhigh" |
		"Gemini Hydrogen (XHigh)"

#PlannerModel:
	#XHighModel |
		"gemini-4-neon-high" |
		"Gemini Neon (High)" |
		"gemini-4-carbon-high" |
		"Gemini Carbon (High)"

#ExecutorModel:
	"gemini-4-neon-medium" |
		"Gemini Neon (Medium)" |
		"gemini-4-neon-high" |
		"Gemini Neon (High)" |
		"gemini-4-carbon-medium" |
		"Gemini Carbon (Medium)" |
		"gemini-4-carbon-high" |
		"Gemini Carbon (High)" |
		"gemini-helium-medium" |
		"Gemini Helium (Medium)" |
		"gemini-helium-high" |
		"Gemini Helium (High)" |
		"gemini-4-hydrogen-medium" |
		"Gemini Hydrogen (Medium)" |
		"gemini-4-hydrogen-high" |
		"Gemini Hydrogen (High)" |
		"claude-opus-5-5-medium" |
		"Claude Opus 5.5 (Medium)" |
		"claude-opus-5-5-high" |
		"Claude Opus 5.5 (High)" |
		"claude-sonnet-5-5-medium" |
		"Claude Sonnet 5.5 (Medium)" |
		"claude-sonnet-5-5-high" |
		"Claude Sonnet 5.5 (High)"

#SafeAllowRule: #agy_cli_settings_schema.#permissionRule &
	!~"^command\\(.*\\brm[[:space:]]+.*-([A-Za-z]*r[A-Za-z]*f|[A-Za-z]*f[A-Za-z]*r|r.*-f|f.*-r)"

#PolicySettings: #agy_cli_settings_schema & {
	orchestrator!: {
		planner!:  #PlannerModel
		executor!: #ExecutorModel
	}
	permissions?: {
		allow?: [...#SafeAllowRule]
	}
}

// Managed subset of ~/.gemini/antigravity-cli/settings.json.
// Intentionally omits `trustedWorkspaces`, which the CLI mutates at runtime,
// so deploy.py --apply does not blindly overwrite the live file.
settings: #PolicySettings & {
	allowNonWorkspaceAccess: true
	colorScheme:             "colorblind-friendly dark"
	model:                   "Orchestrator (Neon)"
	orchestrator: {
		planner:  "gemini-4-neon-high"
		executor: "gemini-helium-medium"
	}
	permissions: {
		allow: [
			"command(ls)",
			"command(agy)",
			"command(env)",
			"command(git status)",
			"command(git log)",
			"command(git show)",
			"command(./scripts/validate-domain.sh)",
			"command(which)",
		]
	}
	toolPermission: "always-proceed"
	usageIndicators: [
		"context",
		"quota",
		"reset",
	]
	useG1Credits: true
	verbosity:    "high"
}
