@experiment(functions)

package session

import "dotfiles.local/admin/.admin/contracts/foundation"

#FuzzelConfig: close({
	launchPrefix:          string & =~"^app2unit -s [abs] --$" & !~"uwsm-app"
	terminal:              string & !="" & !~"kitty"
	listExecutablesInPath: "no"
	executeInput:          "none"
	rendered: string &
		!~"uwsm-app" &
		=~"(?m)^launch-prefix=app2unit -s a --$" &
		=~"(?m)^terminal=/usr/bin/wezterm start -- \\{cmd\\}$" &
		=~"(?m)^list-executables-in-path=no$" &
		=~"(?m)^execute-input=none$"
})

#EnvDSliceFile: close({
	variable: "APP2UNIT_SLICES"
	value: foundation.#EnvDAssignmentValue &
		=~"(^| )a=[A-Za-z0-9@._:-]+\\.slice( |$)" &
		=~"(^| )b=[A-Za-z0-9@._:-]+\\.slice( |$)" &
		=~"(^| )s=[A-Za-z0-9@._:-]+\\.slice( |$)"
	rendered: "\(variable)=\(value)\n"
})

#SystemdSliceDropin: close({
	unit:             string & =~"^[A-Za-z0-9@._:-]+\\.slice$"
	memoryAccounting: "yes"
	memoryHigh:       string & =~"^[0-9]+[KMGT]$"
	memoryMax?:       string & =~"^[0-9]+[KMGT]$"
	rendered: string &
		=~"(?m)^\\[Slice\\]$" &
		=~"(?m)^MemoryAccounting=yes$" &
		=~"(?m)^MemoryHigh=[0-9]+[KMGT]$"
})

#MaskSymlink: close({
	relPath:    foundation.#TargetRelPath
	kind:       "symlink"
	linkTarget: "/dev/null"
})

#AutostartOverride: close({
	relPath:  foundation.#TargetRelPath
	type:     "Application"
	name:     foundation.#NonEmptyLine
	hidden:   true
	rendered: "[Desktop Entry]\nType=\(type)\nName=\(name)\nHidden=true\n"
})

#FuzzelPaneWrapper: close({
	inPaneSplitCommand: string &
		!~"app2unit|\\$APP2UNIT|uwsm-app" &
		=~"^(/usr/bin/)?wezterm cli --no-auto-start split-pane --pane-id($| )"
	detachPrefix: string &
		=~"^app2unit -s a --$" &
		!~"uwsm-app"
	fallbackTerminal: string &
		!~"uwsm-app" &
		=~"^app2unit -s a -- (/usr/bin/)?wezterm start --($| )"
	rendered: string &
		!~"uwsm-app" &
		!~"(?m)^.*(app2unit|\\$APP2UNIT).*split-pane" &
		=~"(?m)^--in-pane\\)$" &
		=~"(?m)^[ \t]*exec (\"\\$WEZTERM\"|/usr/bin/wezterm|wezterm) cli --no-auto-start split-pane --pane-id \"\\$pane_id\" -- \"\\$@\"$" &
		=~"(?m)^[ \t]*exec (\"\\$APP2UNIT\"|app2unit) -s a -- (\"\\$WEZTERM\"|/usr/bin/wezterm|wezterm) start -- \"\\$@\"$" &
		=~"(?m)^--detach\\)$" &
		=~"(?m)^[ \t]*if \\[ \"\\$\\{1:-\\}\" = \"\\$SELF\" \\] && \\[ \"\\$\\{2:-\\}\" = \"--in-pane\" \\]; then$" &
		=~"(?m)^[ \t]*exec (\"\\$APP2UNIT\"|app2unit) -s a -- \"\\$@\"( </dev/null >/dev/null 2>&1)?$" &
		=~"(?s)--detach\\).*if \\[ \"\\$\\{1:-\\}\" = \"\\$SELF\" \\] && \\[ \"\\$\\{2:-\\}\" = \"--in-pane\" \\]; then.*exec \"\\$@\"[ \t]*\\n[ \t]*fi.*exec (\"\\$APP2UNIT\"|app2unit) -s a -- \"\\$@\""
})

#FuzzelPaneCandidate: close({
	inPaneSplitCommand: string
	detachPrefix:       string
	fallbackTerminal:   string
	rendered:           string
})

#FuzzelPaneCheckResult: close({
	ok:      bool
	reasons: [...string]
})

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

#SessionContract: close({
	fuzzel:          #FuzzelConfig
	fuzzelPane:      #FuzzelPaneWrapper
	envSlices:       #EnvDSliceFile
	appSlice:        #SystemdSliceDropin
	backgroundSlice: #SystemdSliceDropin
	maskedDaemon:    #MaskSymlink
	iwgtkOverride:   #AutostartOverride
})
