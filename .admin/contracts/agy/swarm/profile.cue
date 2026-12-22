@experiment(functions)

package swarm

#SwarmProfile: {
	apiVersion: "agy.swarm/v1"
	repository: "dotfiles"
	toolchain: {
		cue: {
			track:    "release"
			language: "v0.18.1"
		}
		python: {
			track:    "host-local"
			version:  "3.14.10"
			requires: ">=3.14,<3.15"
		}
	}
	authority: {
		contractRoot:        ".admin/contracts"
		foundation:          ".admin/contracts/foundation"
		projector:           ".admin/contracts/projector"
		tree:                ".admin/contracts/tree"
		domains:             ["session", "shell", "wezterm", "passage", "connectivity"]
		compositors:         ["hyprland", "pinnacle"]
		actionCatalogSchema: "desktop.external-actions/v1"
	}
	execution: {
		deploymentMode:                  "cue-projector-atomic"
		chezmoiRole:                     "legacy-migration-only"
		dryRunDefault:                   true
		requireBackupOnApply:            true
		automaticDeletion:               false
		promotionDefault:                "hold"
		maxConcurrentWritersPerWorktree: 1
		forbiddenTargets: [
			".passage",
			".mullvad-browser/native-messaging-hosts",
			"fish_variables",
		]
	}
	roles: {
		implementer: {
			sandbox: "workspace-write"
			owns:    ["domain-contracts", "wezterm-projection", "compositor-projection", "projector-adapter"]
			forbid:  ["direct-home-mutation-without-backup", "secret-in-git", "chezmoi-secret-sync"]
		}
		verifier: {
			sandbox: "read-only"
			checks:  ["cue-fmt", "cue-vet", "positive-fixtures", "negative-fixtures", "tree-check", "projector-check"]
		}
		reviewer: {
			sandbox:               "read-only"
			independentFrom:       ["implementer"]
			requireSeverityReport: true
		}
		integrator: {
			sandbox:               "workspace-write"
			requireCleanDistBuild: true
			requireSha256Sums:     true
		}
	}
	plugins: {
		marketplace:     ".agents/plugins/marketplace.json"
		active:          ["agent-context-resolver", "code-intel"]
		profilerSubtree: ".codex/codex-profile"
	}
	privacy: {
		forbidInGit: ["passage-secrets", "local-state", "rollout-transcripts", "hardcoded-user-home-paths"]
	}
}

profile: #SwarmProfile
