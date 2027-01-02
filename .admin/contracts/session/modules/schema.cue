package modules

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

#SystemdSliceOomdDropin: close({
	unit:                          string & =~"^[A-Za-z0-9@._:-]+\\.slice$"
	managedOOMMemoryPressure:      "kill"
	managedOOMMemoryPressureLimit: string & =~"^([1-4][0-9]|5[0-5])%$"
	rendered: string &
		=~"(?m)^\\[Slice\\]$" &
		=~"(?m)^ManagedOOMMemoryPressure=kill$" &
		=~"(?m)^ManagedOOMMemoryPressureLimit=([1-4][0-9]|5[0-5])%$"
})

#SystemdScopeOomdDropin: close({
	relPath:              foundation.#TargetRelPath & =~"^\\.config/systemd/user/[A-Za-z0-9@._-]+-\\.scope\\.d/[0-9]{2}-[a-z0-9-]+\\.conf$"
	managedOOMPreference: "avoid"
	rendered: string &
		=~"(?m)^\\[Scope\\]$" &
		=~"(?m)^ManagedOOMPreference=avoid$"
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

#SystemdUserService: close({
	relPath:     foundation.#TargetRelPath & =~"^\\.config/systemd/user/[A-Za-z0-9@._-]+\\.service$"
	description: foundation.#NonEmptyLine
	execStart:   foundation.#NonEmptyLine
	wantedBy:    string & =~"^[A-Za-z0-9@._-]+\\.target$"
	rendered: string &
		=~"(?m)^\\[Unit\\]$" &
		=~"(?m)^Description=.+$" &
		=~"(?m)^\\[Service\\]$" &
		=~"(?m)^ExecStart=/usr/bin/" &
		=~"(?m)^\\[Install\\]$" &
		=~"(?m)^WantedBy=[A-Za-z0-9@._-]+\\.target$"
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

#PinnacleSessionWrapper: close({
	relPath: ".local/share/pinnacle-desktop/opt/session/pinnacledesktop"
	rendered: string &
		=~"^#!/usr/bin/python -I\n" &
		!~"/home/" &
		!~"stdout=sp\\.DEVNULL" &
		!~"stderr=sp\\.DEVNULL" &
		=~"\\[P / \"opt/session/launch\", run\\]"
})

#PinnacleSessionLaunch: close({
	relPath: ".local/share/pinnacle-desktop/opt/session/launch"
	rustLog: "warn" | "info" | "debug"
	rendered: string &
		=~"^#!/usr/bin/bash\n" &
		!~"/home/" &
		=~"(?m)^export PINNACLE_CONFIG_DIR=\"\\$HOME/\\.config/pinnacle-desktop\"$" &
		=~"(?m)^export XDG_STATE_HOME=\"\\$run/state\" RUST_LOG=\(rustLog)$" &
		=~"(?m)^exec \"\\$p/bin/pinnacle\" --socket-dir \"\\$run\" --no-xwayland$"
})

#SessionContract: close({
	fuzzel:                 #FuzzelConfig
	fuzzelPane:             #FuzzelPaneWrapper
	envSlices:              #EnvDSliceFile
	appSlice:               #SystemdSliceDropin
	appSliceOomd:           #SystemdSliceOomdDropin
	weztermScopeOomd:       #SystemdScopeOomdDropin
	backgroundSlice:        #SystemdSliceDropin
	maskedDaemon:           #MaskSymlink
	iwgtkOverride:          #AutostartOverride
	ignoreLidSwitch:        #SystemdUserService
	pinnacleSessionWrapper: #PinnacleSessionWrapper
	pinnacleSessionLaunch:  #PinnacleSessionLaunch
})
