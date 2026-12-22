package tree

#CueFile: close({
	path: string & (=~"^\\.admin/contracts/[a-z0-9]+(-[a-z0-9]+)*/.+" | "cue.mod/module.cue")
})

#Snapshot: close({
	cueFiles:         [...#CueFile]
	forbiddenPresent: []
})

policy: {
	allowedContractRoot: ".admin/contracts"
	excludedPrefixes: [
		".codex/",
		".github/",
		".git/",
		".venv/",
		".pytest_cache/",
		".ruff_cache/",
		"dist/",
		"generated/",
	]
	cacheNames: ["__pycache__"]
	forbiddenPaths: [
		"contracts",
		"chezmoi/private_dot_config/private_pinnacle-desktop",
		"chezmoi/private_dot_config/wezterm",
		"chezmoi/private_dot_mullvad-browser",
	]
}
