@experiment(functions)

package passage

import (
	"strings"
	"dotfiles.local/admin/.admin/contracts/foundation"
)

#NonEmptyString: string & strings.MinRunes(1)
#SingleLine:     string & !~"[\r\n]"
#NonEmptyLine:   #NonEmptyString & #SingleLine
#KebabID:        foundation.#KebabID
#PropertyID:     foundation.#PropertyID
#AbsPath:        #NonEmptyString & =~"^/[^[:cntrl:]]+$"
#OctalMode:      foundation.#OctalMode

// Must parse under Fish 00-env.fish and systemd environment.d(5):
// forbids double quotes, systemd unit specifiers (%h, %u), $(...), backticks, ${(..., semicolons, and backslashes.
#EnvDAssignmentValue: foundation.#EnvDAssignmentValue

// Enforces pinentry-bemenu 0.14.0 + bemenu-renderer-wayland.so compatibility:
// forbids X11-only -m focused / --monitor=focused, unscaled -c / --center, and unknown popt flags -B / -R / -W.
#BemenuOptsValue: #EnvDAssignmentValue &
	!~"(^|[[:space:]])(-m[[:space:]]+focused|--monitor(=|[[:space:]]+)focused|-c|--center|-[BRW])([[:space:]]|$)"

#PQRecipient:      #NonEmptyLine & strings.MinRunes(100) & =~"^age1pq1[0-9a-z]+$"
#ArmoredAgeHeader: "-----BEGIN AGE ENCRYPTED FILE-----"

#StoreEntryAgePath: #NonEmptyLine &
	=~"^[a-z0-9][a-z0-9._-]*(/[a-z0-9][a-z0-9._-]*)+\\.age$" &
	!~"(^|/)\\.\\.?(/|$)"

#PasswordBearingAgePath: #StoreEntryAgePath & !~"^chrome-no-password/"

#VirtualBrowserpassGpgPath: #NonEmptyLine &
	=~"^[a-z0-9][a-z0-9._-]*(/[a-z0-9][a-z0-9._-]*)+\\.gpg$" &
	!~"^chrome-no-password/" &
	!~"(^|/)\\."

#EntryPayload: close({
	bucket:   "chrome" | "chrome-no-password"
	password: #SingleLine
	if bucket == "chrome" {
		password: #NonEmptyLine
	}
	if bucket == "chrome-no-password" {
		password: ""
	}
	username: #SingleLine
	url:      #NonEmptyLine
	name:     #NonEmptyLine
	note?:    #NonEmptyLine
})

#ManagedFile: close({
	id:              #KebabID
	livePath:        #AbsPath & !~"^/home/[^/]+/\\.config/pinnacle-desktop(/|$)"
	relPath?:        foundation.#TargetRelPath
	mode:            #OctalMode
	authority:       "secret-state" | "dotfiles-config" | "dotfiles-executable"
	containsSecrets: bool
	syncRequired:    bool

	if containsSecrets {
		authority:    "secret-state"
		mode:         "0600" | "0700"
		syncRequired: false
	}
	if syncRequired {
		containsSecrets: false
		relPath:         foundation.#TargetRelPath
	}
})

#EnvironmentContract: close({
	PASSAGE_AGE:              #EnvDAssignmentValue
	PASSAGE_DIR:              #EnvDAssignmentValue
	PASSAGE_IDENTITIES_FILE:  #EnvDAssignmentValue
	PASSAGE_EXTENSIONS_DIR:   #EnvDAssignmentValue
	PASSWORD_STORE_CLIP_TIME: #EnvDAssignmentValue
	PINENTRY_PROGRAM:         #EnvDAssignmentValue
	BEMENU_OPTS:              #BemenuOptsValue
})

#CryptographyContract: close({
	ageImplementation:      "/usr/bin/rage"
	keygenImplementation:   "/usr/bin/rage-keygen"
	keyType:                "mlkem768-x25519-hybrid-pq"
	recipientPrefix:        "age1pq1"
	identitiesPath:         #AbsPath
	identitiesAtRestHeader: #ArmoredAgeHeader
	identitiesMode:         "0600"
	recipientsFilePath:     #AbsPath
	recipientsFileMode:     "0600"
	entryFileMode:          "0600"
	storeDirMode:           "0700"
	passwordBucket:         "chrome"
	passwordlessBucket:     "chrome-no-password"
})

#PinentryAdapterContract: close({
	wrapperPath:         #AbsPath
	waylandBackend:      "/usr/bin/pinentry-bemenu"
	waylandBackendEnv:   "wayland"
	sshTtyFallback:      "/usr/bin/pinentry-curses"
	dumbTermFallback:    "/usr/bin/pinentry-tty"
	dialogSpawnPolicy:   "fresh-process-per-dialog"
	emptyPinPolicy:      "reject-with-err-83886179"
	sshTriggerEnvVars:   ["SSH_CONNECTION", "SSH_TTY"] & [...#NonEmptyLine]
	interceptedCommands: ["SETTIMEOUT", "SETREPEAT", "SETREPEATERROR", "OPTION"] & [...#NonEmptyLine]
	bemenuOpts:          #BemenuOptsValue
})

#FuzzelPickerContract: close({
	executablePath:      #AbsPath
	compositor:          "hyprland" | "pinnacle" | "generic"
	keybinding:          "Super + p"
	reloadBinding?:      #NonEmptyLine
	copyPasswordKey:     "Return"
	copyUsernameKey:     "Shift+Return"
	clipboardCommand:    "/usr/bin/wl-copy"
	clipboardFlags:      ["--foreground", "--sensitive", "--type", "text/plain;charset=utf-8"]
	clipboardTTLSeconds: int & >=5 & <=60
	cachePath:           "/dev/null"
	excludedTopBuckets:  ["chrome-no-password"]
	decryptTransport:    "o-nofollow-stdin"
	argvSecretLeakage:   "forbidden"
})

#BrowserpassHostContract: close({
	browser:                 "mullvad-browser"
	extensionID:             "browserpass@maximbaz.com"
	hostExecutablePath:      #AbsPath
	manifestLivePath:        #AbsPath & =~"^/home/[^/]+/\\.mozilla/native-messaging-hosts/com\\.github\\.browserpass\\.native\\.json$"
	manifestRelPath:         foundation.#TargetRelPath & =~"^\\.mozilla/native-messaging-hosts/com\\.github\\.browserpass\\.native\\.json$"
	forbiddenManifestDirs:   [...#AbsPath] & [_, ...]
	minProtocolVersion:      3001000
	implementedVersion:      int & >=3001000
	framing:                 "u32le-length-prefixed-utf8-json"
	supportedActions:        ["echo", "configure", "list", "tree", "fetch", "save", "delete"]
	virtualWireSuffix:       ".gpg"
	physicalDiskSuffix:      ".age"
	excludedTopBuckets:      ["chrome-no-password"]
	decryptTransport:        "o-nofollow-stdin"
	pathTraversalProtection: "strict-store-root-containment-no-symlinks-no-dotfiles"
})

#FishCompletionContract: close({
	fishConfigLivePath: #AbsPath
	primarySourcePath:  "/usr/share/fish/vendor_completions.d/passage.fish"
	envLoaderLivePath:  #AbsPath
})

#UsageWorkflow: close({
	id:                  #KebabID
	surface:             "cli" | "wayland-fuzzel" | "browserpass" | "maintenance"
	summary:             #NonEmptyLine
	preconditions:       [...#NonEmptyLine] & [_, ...]
	command?:            #NonEmptyLine
	keybinding?:         #NonEmptyLine
	browserAction?:      #NonEmptyLine
	inputs:              [...#NonEmptyLine] & [_, ...]
	expectedOutcome:     #NonEmptyLine
	preservedInvariants: [...#PropertyID] & [_, ...]
	prohibitedPatterns:  [...#NonEmptyLine] & [_, ...]
})

#UsageContract: close({
	schema:             "dotfiles.passage.usage.v1"
	cueLanguageVersion: "v0.18.1"
	authorityOrder:     [...#NonEmptyLine] & [_, ...]
	cryptography:       #CryptographyContract
	environment:        #EnvironmentContract
	pinentry:           #PinentryAdapterContract
	fuzzelPicker:       #FuzzelPickerContract
	browserpass:        #BrowserpassHostContract
	fishCompletion:     #FishCompletionContract
	files: [#KebabID]~(ID,_):     #ManagedFile & {id: ID}
	workflows: [#KebabID]~(ID,_): #UsageWorkflow & {id: ID}
	prohibitions: [...#NonEmptyLine] & [_, ...]
})
