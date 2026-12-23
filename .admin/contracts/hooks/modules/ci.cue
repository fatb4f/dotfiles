package modules

// Exports literal tool versions and offline stage metadata.
#CI: {
	tools: {
		cue:    "0.18.1"
		uv:     "0.14.0"
		python: ">=3.14,<3.15"
	}
	stages: ["vet", "verify-projection", "weaver-check", "replay", "negative-controls"]
	permissions: contents: "read"
	statuses: {
		allow: 0
		deny:  1
		error: 2
	}
	output: "aggregate-only"
}
