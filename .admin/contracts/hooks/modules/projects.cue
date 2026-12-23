package modules

import "list"

#Gates: "lint" | "precommit" | "pr" | "review" | "merge" | "prune"

#Project: {
	id!:             string & =~"^[a-z0-9][a-z0-9-]*$"
	repository!:     string & =~"^[a-zA-Z0-9._-]+/[a-zA-Z0-9._-]+$"
	hooksPath!:      ".agents/hooks.json"
	commandGuard!:   #CommandLineGuard
	hostTimeout!:    int & >=3 & <=60
	internalTimeout: #InternalTimeout(hostTimeout)
	gates!:          [#Gates, ...#Gates]
}

#Inventory: {
	projects!:    [#Project, ...#Project]
	_uniqueIDs:   true & list.UniqueItems([for p in projects {p.id}])
	_uniqueRepos: true & list.UniqueItems([for p in projects {p.repository}])
}

// Phase 4 enrolls dotfiles only. pinnacle-desktop can enroll later without
// duplicating any schema definitions:
// { id: "pinnacle-desktop", repository: "fatb4f/pinnacle-desktop", ... }
inventory: #Inventory & {
	projects: [{
		id:         "dotfiles"
		repository: "fatb4f/dotfiles"
		hooksPath:  ".agents/hooks.json"
		commandGuard: {
			field:        "CommandLine"
			matcher:      "run_command"
			onMissingArg: "deny"
			onTimeout:    "deny"
			onCrash:      "deny"
		}
		hostTimeout: 10
		gates:       ["lint", "precommit", "pr", "review", "merge", "prune"]
	}]
}

manifest: #HooksManifest & swarmTargets.dotfiles.manifest
