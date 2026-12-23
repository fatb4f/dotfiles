package modules

#SHA256: string & =~"^sha256:[0-9a-f]{64}$"

#Millis: int & >=0 & <253402300800000

#HookEventName: "PreToolUse" | "PostToolUse" | "PreInvocation" | "Stop"

#Decision: "allow" | "deny"

// Open input schemas: undocumented future Antigravity fields must never cause
// self-DoS during deserialization.
#ToolCall: {
	name?: string
	args?: {...}
	...
}

#CommonInput: {
	conversationId?:        string
	artifactDirectoryPath?: string
	workspacePaths?:        [...string]
	...
}

#PreToolUseInput: {
	#CommonInput
	toolCall?: #ToolCall
	...
}

#PostToolUseInput: {
	#CommonInput
	toolCall?: #ToolCall
	error?:    null | string
	...
}

// Closed output schemas: Antigravity strictly parses stdout protojson.
#PreToolUseOutput: close({
	decision!: #Decision
	reason?:   string
})

#PostToolUseOutput: close({
	overwriteResult?: string
})

#Observation: {
	gate!:            #Gates
	event!:           "PreToolUse" | "PostToolUse"
	decision!:        #Decision
	repoFingerprint!: #SHA256
	headRevision?:    null | (string & =~"^[0-9a-f]{40}$")
	lintOk?:          null | bool
	precommitOk?:     null | bool
	prNumber?:        null | (int & >0)
	reviewApproved?:  null | bool
	merged?:          null | bool
	pruned?:          null | bool
	observedAt!:      #Millis
	witness!:         #SHA256
}

#Sample: {
	let S = self
	conversationId!: string & =~"\\S"
	policyDigest!:   #SHA256
	tooling!: {
		cue!:    #CI.tools.cue
		uv!:     #CI.tools.uv
		python!: =~"^3\\.(1[4-9]|[2-9][0-9]+)\\.[0-9]+$"
	}
	evaluatedAt!: #Millis
	observation!: #Observation
	_timely: {
		let age = S.evaluatedAt - S.observation.observedAt
		ok: true & (age >= 0 && age < #Maintenance.maxAgeSeconds*1000)
	}
}

#Assessment: {
	input!: #Sample
	gate:   input.observation.gate
	event:  input.observation.event
	disposition: [
		if input.observation.decision == "allow" {"allow"},
		if input.observation.decision == "deny" {"deny"},
	][0]
	status: [
		if input.observation.decision == "allow" {"allow"},
		if input.observation.decision == "deny" {"deny"},
	][0]
	action:          #Maintenance.on[disposition]
	repoFingerprint: input.observation.repoFingerprint
	prNumber:        *null | (int & >0)
	if input.observation.prNumber != _|_ {
		prNumber: input.observation.prNumber
	}
}
