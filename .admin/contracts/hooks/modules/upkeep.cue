@experiment(functions)

package modules

// Recommendations and timeout margins remain local and fail-closed.
#Maintenance: {
	maxAgeSeconds: 3600
	on: {
		allow:          "allow"
		deny:           "deny"
		reacquire:      "reacquire"
		"regress-lint": "regress-lint"
	}
	onPolicyChange: "review-and-start-new-series"
	scheduling:     "hook-event"
	rollback:       "replay-previous-reviewed-inputs"
}

#InternalTimeoutFn: func(hostTimeout: int & >=3) -> int & >=1

_internalTimeout: func(hostTimeout: int & >=3) -> int & >=1: hostTimeout - 2

#InternalTimeout: #InternalTimeoutFn & _internalTimeout
