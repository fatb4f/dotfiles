@experiment(functions)

package modules

#VerifyFuzzelPaneDispatchFn: func(candidate: #FuzzelPaneCandidate) -> #FuzzelPaneCheckResult

#VerifyFuzzelPaneDispatch: #VerifyFuzzelPaneDispatchFn & _verifyFuzzelPaneDispatch

_verifyFuzzelPaneDispatch: func(candidate: #FuzzelPaneCandidate) -> #FuzzelPaneCheckResult: {
	let r1 = [if (candidate.inPaneSplitCommand =~ "app2unit|\\$APP2UNIT") || (candidate.rendered =~ "(?m)^.*(app2unit|\\$APP2UNIT).*split-pane") {
		"fuzzel-pane.split-app2unit-forbidden: split-pane IPC must invoke wezterm cli directly without app2unit"
	}]
	let r2 = [if (candidate.inPaneSplitCommand !~ "^(/usr/bin/)?wezterm cli --no-auto-start split-pane --pane-id($| )") || (candidate.rendered !~ "(?m)^[ \t]*exec (\"\\$WEZTERM\"|/usr/bin/wezterm|wezterm) cli --no-auto-start split-pane --pane-id \"\\$pane_id\" -- \"\\$@\"$") {
		"fuzzel-pane.split-command-invalid: in-pane split must run wezterm cli --no-auto-start split-pane --pane-id"
	}]
	let r3 = [if (candidate.detachPrefix !~ "^app2unit -s a --$") || (candidate.rendered !~ "(?m)^[ \t]*exec (\"\\$APP2UNIT\"|app2unit) -s a -- \"\\$@\"( </dev/null >/dev/null 2>&1)?$") {
		"fuzzel-pane.detach-prefix-invalid: --detach launches must use app2unit -s a --"
	}]
	let r4 = [if (candidate.fallbackTerminal !~ "^app2unit -s a -- (/usr/bin/)?wezterm start --($| )") || (candidate.rendered !~ "(?m)^[ \t]*exec (\"\\$APP2UNIT\"|app2unit) -s a -- (\"\\$WEZTERM\"|/usr/bin/wezterm|wezterm) start -- \"\\$@\"$") {
		"fuzzel-pane.fallback-terminal-invalid: no-pane-ID fallback must use app2unit -s a -- wezterm start --"
	}]
	let r5 = [if candidate.rendered !~ "(?s)--detach\\).*if \\[ \"\\$\\{1:-\\}\" = \"\\$SELF\" \\] && \\[ \"\\$\\{2:-\\}\" = \"--in-pane\" \\]; then.*exec \"\\$@\"[ \t]*\\n[ \t]*fi.*exec (\"\\$APP2UNIT\"|app2unit) -s a -- \"\\$@\"" {
		"fuzzel-pane.double-wrap-guard-missing: --detach must guard against double-wrapping $SELF --in-pane"
	}]
	let all = [for x in r1 {x}, for x in r2 {x}, for x in r3 {x}, for x in r4 {x}, for x in r5 {x}]
	ok:      len(all) == 0
	reasons: all
}
