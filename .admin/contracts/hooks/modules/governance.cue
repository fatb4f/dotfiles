package modules

// Fixed operational envelope. Joining a later observation cannot grant a right.
// Hook evaluations inspect and gate commands; they never commit, push, merge,
// or prune on the user's behalf.
#Governance: {
	architecture: #Architecture
	resources: {
		manifest:  "generated-hooks-json"
		models:    "generated-pydantic"
		telemetry: "generated-yaml"
		history:   "private-artifact-ledger"
		lock:      "private-flock"
	}
	operations: {
		observe: {
			reads:             ["history"]
			writes:            []
			creates:           []
			requiresGates:     ["confined", "offline"]
			requiresWitnesses: ["digests", "fingerprint"]
		}
		handle: {
			reads:             ["history", "lock"]
			writes:            ["history"]
			creates:           []
			requiresGates:     ["lint", "precommit", "pr", "review", "merge", "prune"]
			requiresWitnesses: ["digests", "fingerprint", "comparison"]
		}
		replay: {
			reads:             ["history"]
			writes:            []
			creates:           []
			requiresGates:     ["complete", "offline"]
			requiresWitnesses: ["digests", "comparison"]
		}
	}
	gates: {
		confined:  "artifact-directory-only"
		offline:   "no-network"
		complete:  "all-entries"
		lint:      "lint-ok"
		precommit: "precommit-ok"
		pr:        "pr-number-recorded"
		review:    "review-approved"
		merge:     "merge-allowed"
		prune:     "branch-pruned"
	}
	witnesses: {
		digests:     "sha256"
		fingerprint: "git-head-and-status-sha256"
		comparison:  "gate-assessment"
	}
	outputs: {
		preToolUse:  "closed-decision-json"
		postToolUse: "closed-empty-or-overwrite-json"
		diagnostics: "stderr-only"
	}
	effects: {
		commit: false
		push:   false
		merge:  false
		prune:  false
	}
	ownership: {
		semantics:  ".admin/contracts/hooks/modules"
		types:      "src/host_admin/modules/hooks_models.py"
		runtime:    "src/host_admin/modules/hooks.py"
		manifest:   ".agents/hooks.json"
		shim:       ".agents/hooks/run-hook.sh"
		swarmGuard: ".agents/hooks/swarm_guard.py"
		telemetry:  ".admin/contracts/hooks/build/telemetry"
		projector:  ".admin/contracts/hooks/scripts/project.py"
		lockOwner:  "uv"
	}
	reconciliation: {
		desired:           "manifest"
		observation:       "#Sample"
		comparison:        "#Assessment"
		feedback:          "#Maintenance.on"
		history:           "#Transition"
		proof:             #EvidencePolicy
		historyVisibility: "private"
		onPolicyChange:    #Maintenance.onPolicyChange
	}
	validation: {
		script:      ".admin/contracts/hooks/scripts/project.py"
		tests:       "tests/hooks"
		permissions: #CI.permissions
		output:      #CI.output
	}
}
