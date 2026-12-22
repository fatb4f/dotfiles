@experiment(functions)

package foundation

#DomainID: "session" | "shell" | "wezterm" | "passage" | "connectivity"

#OctalMode: "0600" | "0644" | "0700" | "0755"

#KebabID: =~"^[a-z0-9]+(-[a-z0-9]+)*$"

#PropertyID: =~"^[a-z0-9]+(-[a-z0-9]+)*(\\.[a-z0-9]+(-[a-z0-9]+)*)+$"

#NonEmptyLine: string & !="" & !~"[\r\n]"

#TargetRelPath: string &
	!="" &
	!~"[\r\n]" &
	!~"^/" &
	!~"/$" &
	!~"//" &
	!~"(^|/)\\.\\.(/|$)" &
	!~"^\\.config/pinnacle-desktop(/|$)" &
	!~"^\\.passage(/|$)" &
	!~"^\\.mullvad-browser/native-messaging-hosts(/|$)" &
	!~"(^|/)fish_variables$" &
	!~"^(\\.zshenv|\\.zprofile|\\.zshrc|\\.config/zsh(/|$))"

#EnvDAssignmentValue: string &
	!="" &
	!~"[\r\n]" &
	!~"\"" &
	!~"%[hu]" &
	!~"\\$\\(" &
	!~"`" &
	!~"\\$\\{\\(" &
	!~";" &
	!~"\\\\"

#Artifact: close({
	id:      #KebabID
	owner:   #DomainID
	relPath: #TargetRelPath
	kind:    *"file" | "symlink"
	if kind == "file" {
		mode:     #OctalMode
		contents: string
	}
	if kind == "symlink" {
		linkTarget: string & !=""
	}
})
