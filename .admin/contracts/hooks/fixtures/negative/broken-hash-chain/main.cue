package invalid

import "dotfiles.local/admin/.admin/contracts/hooks"

_policyDigest: "sha256:1111111111111111111111111111111111111111111111111111111111111111"
_fp:           "sha256:2222222222222222222222222222222222222222222222222222222222222222"
_witness1:     "sha256:4444444444444444444444444444444444444444444444444444444444444444"
_witness2:     "sha256:5555555555555555555555555555555555555555555555555555555555555555"
_digest1:      "sha256:6666666666666666666666666666666666666666666666666666666666666666"
_digest2:      "sha256:7777777777777777777777777777777777777777777777777777777777777777"
_wrongParent:  "sha256:9999999999999999999999999999999999999999999999999999999999999999"

// Must fail: broken parent hash link and non-monotonic evaluatedAt.
badHistory: hooks.#History & {
	entries: [
		{
			sequence: 1
			parent:   null
			digest:   _digest1
			sample: {
				conversationId: "conv-1"
				policyDigest:   _policyDigest
				tooling:        {cue: "0.18.1", uv: "0.14.0", python: "3.14.10"}
				evaluatedAt:    1766400005000
				observation: {
					gate:            "lint"
					event:           "PostToolUse"
					decision:        "allow"
					repoFingerprint: _fp
					observedAt:      1766400005000
					witness:         _witness1
				}
			}
		},
		{
			sequence: 2
			parent:   _wrongParent
			digest:   _digest2
			sample: {
				conversationId: "conv-1"
				policyDigest:   _policyDigest
				tooling:        {cue: "0.18.1", uv: "0.14.0", python: "3.14.10"}
				evaluatedAt:    1766400001000
				observation: {
					gate:            "precommit"
					event:           "PostToolUse"
					decision:        "allow"
					repoFingerprint: _fp
					observedAt:      1766400001000
					witness:         _witness2
				}
			}
		},
	]
}
