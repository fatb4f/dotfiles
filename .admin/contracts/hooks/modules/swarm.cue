package modules

#SwarmGuardPolicy: close({
	blockedModels!:      [string, ...string]
	maxTurnInvocations!: int & >=1 & <=200
	maxSwarmSteps!:      int & >=1 & <=500
	maxSubagents!:       int & >=1 & <=32
	maxReadLines!:       int & >=50 & <=800
	largeFileBytes!:     int & >=4096 & <=1048576
	blockedRoles!:       [string, ...string]
	timeout!:            int & >=3 & <=60
	enableWorkflowGate!: bool
})

#DefaultSwarmGuardPolicy: #SwarmGuardPolicy & {
	blockedModels:      ["claude-opus", "claude-sonnet"]
	maxTurnInvocations: 25
	maxSwarmSteps:      80
	maxSubagents:       3
	maxReadLines:       300
	largeFileBytes:     32768
	blockedRoles:       ["monitor", "poller", "watcher"]
	timeout:            5
	enableWorkflowGate: false
}

#SwarmGuardTarget: close({
	id!:         string & =~"^[a-z0-9][a-z0-9-]*$"
	repository!: string & =~"^[a-zA-Z0-9._-]+/[a-zA-Z0-9._-]+$"
	policy!:     #SwarmGuardPolicy
	manifest!:   #HooksManifest
})

#SwarmHooksManifest: {
	_timeout: int & >=3 & <=60
	"swarm-model-and-step-gate": {
		PreInvocation: [{
			type:    "command"
			command: "python3 ./hooks/swarm_guard.py pre-invocation"
			timeout: _timeout
		}]
	}
	"swarm-fanout-and-read-gate": {
		PreToolUse: [
			{
				matcher: "invoke_subagent|define_subagent|swarm"
				hooks: [{
					type:    "command"
					command: "python3 ./hooks/swarm_guard.py pre-subagent"
					timeout: _timeout
				}]
			},
			{
				matcher: "read_file"
				hooks: [{
					type:    "command"
					command: "python3 ./hooks/swarm_guard.py pre-read"
					timeout: _timeout
				}]
			},
		]
	}
	"swarm-ledger-stop": {
		Stop: [{
			type:    "command"
			command: "python3 ./hooks/swarm_guard.py stop"
			timeout: _timeout
		}]
	}
	...
}

_workflowGateManifest: {
	"workflow-gate": {
		PreToolUse: [{
			matcher: "run_command"
			hooks: [{
				type:    "command"
				command: "./hooks/run-hook.sh --event PreToolUse"
				timeout: 10
			}]
		}]
		PostToolUse: [{
			matcher: "write_file|edit_file|run_command"
			hooks: [{
				type:    "command"
				command: "./hooks/run-hook.sh --event PostToolUse"
				timeout: 10
			}]
		}]
	}
}

swarmTargets: close({
	dotfiles: #SwarmGuardTarget & {
		id:         "dotfiles"
		repository: "fatb4f/dotfiles"
		policy: {
			blockedModels:      #DefaultSwarmGuardPolicy.blockedModels
			maxTurnInvocations: #DefaultSwarmGuardPolicy.maxTurnInvocations
			maxSwarmSteps:      #DefaultSwarmGuardPolicy.maxSwarmSteps
			maxSubagents:       #DefaultSwarmGuardPolicy.maxSubagents
			maxReadLines:       #DefaultSwarmGuardPolicy.maxReadLines
			largeFileBytes:     #DefaultSwarmGuardPolicy.largeFileBytes
			blockedRoles:       #DefaultSwarmGuardPolicy.blockedRoles
			timeout:            #DefaultSwarmGuardPolicy.timeout
			enableWorkflowGate: true
		}
		manifest: _workflowGateManifest & (#SwarmHooksManifest & {_timeout: policy.timeout})
	}
	"pinnacle-desktop": #SwarmGuardTarget & {
		id:         "pinnacle-desktop"
		repository: "fatb4f/pinnacle-desktop"
		policy:     #DefaultSwarmGuardPolicy
		manifest:   #SwarmHooksManifest & {_timeout: policy.timeout}
	}
	ivac: #SwarmGuardTarget & {
		id:         "ivac"
		repository: "fatb4f/ivac"
		policy:     #DefaultSwarmGuardPolicy
		manifest:   #SwarmHooksManifest & {_timeout: policy.timeout}
	}
})
