package modules

#EvidencePolicy: {
	algorithm:          "sha256"
	externalCheckpoint: false
	order:              "append-only"
}

// Evidence is monotonic while the derived assessment may regress when files
// change during review. Unlike factory's read-only sameRevision invariant,
// workflow hooks allow HEAD to advance across commits and merges while binding
// each #Observation to its own repoFingerprint.
#Entry: {
	sequence!: int & >=1
	parent!:   null | #SHA256
	sample!:   #Sample
	digest!:   #SHA256
}

#History: {
	let H = self
	entries!: [#Entry, ...#Entry]
	_first:   true & (entries[0].parent == null)
	_bound: [for i, e in entries {
		ordinal:          true & (e.sequence == i+1)
		samePolicy:       true & (e.sample.policyDigest == H.entries[0].sample.policyDigest)
		sameConversation: true & (e.sample.conversationId == H.entries[0].sample.conversationId)
		if i > 0 {
			let last = H.entries[i-1]
			linked:     true & (e.parent == last.digest)
			increasing: true & (last.sample.evaluatedAt < e.sample.evaluatedAt)
		}
	}]
}

#Transition: {
	before!:    #History
	after!:     #History
	_appendOne: true & (len(after.entries) == len(before.entries)+1)
	_preserved: [for i, e in before.entries {true & (e == after.entries[i])}]
}
