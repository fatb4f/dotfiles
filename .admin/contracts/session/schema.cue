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

#SessionContract: close({
	fuzzel:          #FuzzelConfig
	envSlices:       #EnvDSliceFile
	appSlice:        #SystemdSliceDropin
	backgroundSlice: #SystemdSliceDropin
	maskedDaemon:    #MaskSymlink
	iwgtkOverride:   #AutostartOverride
})
