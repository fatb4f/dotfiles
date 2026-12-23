package positive

import "dotfiles.local/admin/.admin/contracts/hooks"

_policyDigest: "sha256:1111111111111111111111111111111111111111111111111111111111111111"
_fp1:          "sha256:2222222222222222222222222222222222222222222222222222222222222222"
_fp2:          "sha256:3333333333333333333333333333333333333333333333333333333333333333"
_witness1:     "sha256:4444444444444444444444444444444444444444444444444444444444444444"
_witness2:     "sha256:5555555555555555555555555555555555555555555555555555555555555555"
_digest1:      "sha256:6666666666666666666666666666666666666666666666666666666666666666"
_digest2:      "sha256:7777777777777777777777777777777777777777777777777777777777777777"

// Open inputs accept undocumented future Antigravity fields.
validPreToolInput: hooks.#PreToolUseInput & {
	conversationId: "conv-1"
	toolCall: {
		name:           "run_command"
		args:           {CommandLine: "git status"}
		extraToolField: "future-ok"
	}
	futureTopLevel: true
}

validPostToolInput: hooks.#PostToolUseInput & {
	conversationId: "conv-1"
	toolCall: {
		name: "run_command"
		args: {CommandLine: "gh pr create"}
	}
	error:        null
	toolResponse: "ok"
}

validPreToolOutput: hooks.#PreToolUseOutput & {
	decision: "allow"
}

validPostToolOutput: hooks.#PostToolUseOutput & {}

validEntry1: hooks.#Entry & {
	sequence: 1
	parent:   null
	digest:   _digest1
	sample: {
		conversationId: "conv-1"
		policyDigest:   _policyDigest
		tooling:        {cue: "0.18.1", uv: "0.14.0", python: "3.14.10"}
		evaluatedAt:    1766400000000
		observation: {
			gate:            "lint"
			event:           "PostToolUse"
			decision:        "allow"
			repoFingerprint: _fp1
			headRevision:    "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
			lintOk:          true
			observedAt:      1766400000000
			witness:         _witness1
		}
	}
}

validEntry2: hooks.#Entry & {
	sequence: 2
	parent:   _digest1
	digest:   _digest2
	sample: {
		conversationId: "conv-1"
		policyDigest:   _policyDigest
		tooling:        {cue: "0.18.1", uv: "0.14.0", python: "3.14.10"}
		evaluatedAt:    1766400005000
		observation: {
			gate:            "pr"
			event:           "PostToolUse"
			decision:        "allow"
			repoFingerprint: _fp2
			headRevision:    "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
			lintOk:          true
			precommitOk:     true
			prNumber:        90
			observedAt:      1766400005000
			witness:         _witness2
		}
	}
}

validHistoryBefore: hooks.#History & {
	entries: [validEntry1]
}

validHistoryAfter: hooks.#History & {
	entries: [validEntry1, validEntry2]
}

validTransition: hooks.#Transition & {
	before: validHistoryBefore
	after:  validHistoryAfter
}

validAssessment: hooks.#Assessment & {
	input: validEntry2.sample
}

validMetricProjection: hooks.#HooksMetricProjection & {
	labels: [
		{"host.hooks.gate": "lint", "host.hooks.event": "PostToolUse", "host.hooks.decision": "allow"},
		{"host.hooks.gate": "pr", "host.hooks.event": "PostToolUse", "host.hooks.decision": "allow"},
	]
}

validInternalTimeout: 8 & hooks.#InternalTimeout(10)

validSwarmTargets: hooks.swarmTargets
