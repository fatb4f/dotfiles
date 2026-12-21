@experiment(functions)

package passage

usageContract: #UsageContract & {
	schema:             "dotfiles.passage.usage.v1"
	cueLanguageVersion: "v0.18.1"

	authorityOrder: [
		".admin/contracts/passage/*.cue (closed CUE v0.18.1 schema, property catalog, and rendered artifacts)",
		"projector manifest generated via .admin/contracts/projector/main.cue",
		"live materialized runtime files under /home/_404 (.config, .local/bin, .local/share/applications, .mozilla)",
		"local encrypted store state under /home/_404/.passage (never synced to git or managed artifacts)",
	]

	cryptography: {
		ageImplementation:      "/usr/bin/rage"
		keygenImplementation:   "/usr/bin/rage-keygen"
		keyType:                "mlkem768-x25519-hybrid-pq"
		recipientPrefix:        "age1pq1"
		identitiesPath:         "/home/_404/.passage/identities"
		identitiesAtRestHeader: "-----BEGIN AGE ENCRYPTED FILE-----"
		identitiesMode:         "0600"
		recipientsFilePath:     "/home/_404/.passage/store/.age-recipients"
		recipientsFileMode:     "0600"
		entryFileMode:          "0600"
		storeDirMode:           "0700"
		passwordBucket:         "chrome"
		passwordlessBucket:     "chrome-no-password"
	}

	environment: {
		PASSAGE_AGE:              "${PASSAGE_AGE:-/usr/bin/rage}"
		PASSAGE_DIR:              "${PASSAGE_DIR:-${HOME}/.passage/store}"
		PASSAGE_IDENTITIES_FILE:  "${PASSAGE_IDENTITIES_FILE:-${HOME}/.passage/identities}"
		PASSAGE_EXTENSIONS_DIR:   "${PASSAGE_EXTENSIONS_DIR:-${HOME}/.passage/extensions}"
		PASSWORD_STORE_CLIP_TIME: "${PASSWORD_STORE_CLIP_TIME:-15}"
		PINENTRY_PROGRAM:         "${PINENTRY_PROGRAM:-${HOME}/.local/bin/pinentry-bemenu-wrap}"
		BEMENU_OPTS:              "${BEMENU_OPTS:--n -x indicator -H 32 --fn 'monospace 11' --tb #24283b --tf #2ac3de --fb #24283b --ff #a9b1d6 --nb #24283b --nf #a9b1d6 --hb #343a52 --hf #c0caf5 --cb #a9b1d6 --cf #24283b --fbb #24283b --fbf #bb9af7 --sb #343a52 --sf #c0caf5}"
	}

	pinentry: {
		wrapperPath:         "/home/_404/.local/bin/pinentry-bemenu-wrap"
		waylandBackend:      "/usr/bin/pinentry-bemenu"
		waylandBackendEnv:   "wayland"
		sshTtyFallback:      "/usr/bin/pinentry-curses"
		dumbTermFallback:    "/usr/bin/pinentry-tty"
		dialogSpawnPolicy:   "fresh-process-per-dialog"
		emptyPinPolicy:      "reject-with-err-83886179"
		sshTriggerEnvVars:   ["SSH_CONNECTION", "SSH_TTY"]
		interceptedCommands: ["SETTIMEOUT", "SETREPEAT", "SETREPEATERROR", "OPTION"]
		bemenuOpts:          "-n -x indicator -H 32 --fn 'monospace 11' --tb #24283b --tf #2ac3de --fb #24283b --ff #a9b1d6 --nb #24283b --nf #a9b1d6 --hb #343a52 --hf #c0caf5 --cb #a9b1d6 --cf #24283b --fbb #24283b --fbf #bb9af7 --sb #343a52 --sf #c0caf5"
	}

	fuzzelPicker: {
		executablePath:      "/home/_404/.local/bin/passage-fuzzel"
		compositor:          "pinnacle"
		keybinding:          "Super + p"
		reloadBinding:       "Super + Ctrl + r"
		copyPasswordKey:     "Return"
		copyUsernameKey:     "Shift+Return"
		clipboardCommand:    "/usr/bin/wl-copy"
		clipboardFlags:      ["--foreground", "--sensitive", "--type", "text/plain;charset=utf-8"]
		clipboardTTLSeconds: 15
		cachePath:           "/dev/null"
		excludedTopBuckets:  ["chrome-no-password"]
		decryptTransport:    "o-nofollow-stdin"
		argvSecretLeakage:   "forbidden"
	}

	browserpass: {
		browser:                 "mullvad-browser"
		extensionID:             "browserpass@maximbaz.com"
		hostExecutablePath:      "/home/_404/.local/bin/browserpass-passage"
		manifestLivePath:        "/home/_404/.mozilla/native-messaging-hosts/com.github.browserpass.native.json"
		manifestRelPath:         ".mozilla/native-messaging-hosts/com.github.browserpass.native.json"
		forbiddenManifestDirs:   ["/home/_404/.mullvad-browser/native-messaging-hosts"]
		minProtocolVersion:      3001000
		implementedVersion:      3001002
		framing:                 "u32le-length-prefixed-utf8-json"
		supportedActions:        ["echo", "configure", "list", "tree", "fetch", "save", "delete"]
		virtualWireSuffix:       ".gpg"
		physicalDiskSuffix:      ".age"
		excludedTopBuckets:      ["chrome-no-password"]
		decryptTransport:        "o-nofollow-stdin"
		pathTraversalProtection: "strict-store-root-containment-no-symlinks-no-dotfiles"
	}

	fishCompletion: {
		fishConfigLivePath: "/home/_404/.config/fish/config.fish"
		primarySourcePath:  "/usr/share/fish/vendor_completions.d/passage.fish"
		envLoaderLivePath:  "/home/_404/.config/fish/conf.d/00-env.fish"
	}

	files: {
		"passage-root": {
			id:              "passage-root"
			livePath:        "/home/_404/.passage"
			mode:            "0700"
			authority:       "secret-state"
			containsSecrets: true
			syncRequired:    false
		}
		"passage-identities": {
			id:              "passage-identities"
			livePath:        "/home/_404/.passage/identities"
			mode:            "0600"
			authority:       "secret-state"
			containsSecrets: true
			syncRequired:    false
		}
		"passage-store": {
			id:              "passage-store"
			livePath:        "/home/_404/.passage/store"
			mode:            "0700"
			authority:       "secret-state"
			containsSecrets: true
			syncRequired:    false
		}
		"passage-recipients": {
			id:              "passage-recipients"
			livePath:        "/home/_404/.passage/store/.age-recipients"
			mode:            "0600"
			authority:       "secret-state"
			containsSecrets: true
			syncRequired:    false
		}
		"envd-passage": {
			id:              "envd-passage"
			livePath:        "/home/_404/.config/environment.d/20_passage.conf"
			relPath:         ".config/environment.d/20_passage.conf"
			mode:            "0644"
			authority:       "dotfiles-config"
			containsSecrets: false
			syncRequired:    true
		}
		"envd-pinentry": {
			id:              "envd-pinentry"
			livePath:        "/home/_404/.config/environment.d/pinentry.conf"
			relPath:         ".config/environment.d/pinentry.conf"
			mode:            "0644"
			authority:       "dotfiles-config"
			containsSecrets: false
			syncRequired:    true
		}
		"pinentry-preexec": {
			id:              "pinentry-preexec"
			livePath:        "/home/_404/.config/pinentry/preexec"
			relPath:         ".config/pinentry/preexec"
			mode:            "0644"
			authority:       "dotfiles-config"
			containsSecrets: false
			syncRequired:    true
		}
		"pinentry-bemenu-wrap": {
			id:              "pinentry-bemenu-wrap"
			livePath:        "/home/_404/.local/bin/pinentry-bemenu-wrap"
			relPath:         ".local/bin/pinentry-bemenu-wrap"
			mode:            "0700"
			authority:       "dotfiles-executable"
			containsSecrets: false
			syncRequired:    true
		}
		"passage-fuzzel": {
			id:              "passage-fuzzel"
			livePath:        "/home/_404/.local/bin/passage-fuzzel"
			relPath:         ".local/bin/passage-fuzzel"
			mode:            "0700"
			authority:       "dotfiles-executable"
			containsSecrets: false
			syncRequired:    true
		}
		"browserpass-passage": {
			id:              "browserpass-passage"
			livePath:        "/home/_404/.local/bin/browserpass-passage"
			relPath:         ".local/bin/browserpass-passage"
			mode:            "0700"
			authority:       "dotfiles-executable"
			containsSecrets: false
			syncRequired:    true
		}
		"browserpass-manifest": {
			id:              "browserpass-manifest"
			livePath:        "/home/_404/.mozilla/native-messaging-hosts/com.github.browserpass.native.json"
			relPath:         ".mozilla/native-messaging-hosts/com.github.browserpass.native.json"
			mode:            "0644"
			authority:       "dotfiles-config"
			containsSecrets: false
			syncRequired:    true
		}
		"passage-desktop-entry": {
			id:              "passage-desktop-entry"
			livePath:        "/home/_404/.local/share/applications/passage-fuzzel.desktop"
			relPath:         ".local/share/applications/passage-fuzzel.desktop"
			mode:            "0600"
			authority:       "dotfiles-config"
			containsSecrets: false
			syncRequired:    true
		}
	}

	workflows: {
		"cli-copy-password": {
			id:      "cli-copy-password"
			surface: "cli"
			summary: "Decrypt a single entry via rage and copy line-1 password to Wayland clipboard for 15 seconds."
			preconditions: [
				"~/.passage/identities begins with -----BEGIN AGE ENCRYPTED FILE-----",
				"WAYLAND_DISPLAY is active or SSH session provides a TTY for pinentry-curses fallback",
			]
			command:         "passage -c chrome/<site>/<account>"
			inputs:          ["entry relative path without .age suffix", "identity passphrase via pinentry-bemenu-wrap (or pinentry-curses over SSH)"]
			expectedOutcome: "Line-1 password copied to clipboard and cleared after PASSWORD_STORE_CLIP_TIME=15s without stdout plaintext."
			preservedInvariants: [
				"secret-boundary.no-chezmoi-secret-sync",
				"pinentry.per-dialog-spawn-and-empty-guard",
			]
			prohibitedPatterns: [
				"echoing decrypted passwords to shared logs or agent transcripts",
				"passing secrets on process argv",
			]
		}
		"cli-show-entry": {
			id:      "cli-show-entry"
			surface: "cli"
			summary: "Inspect full entry payload (password + username/url/name metadata) in an interactive private terminal."
			preconditions: [
				"Running inside a private local or SSH terminal",
			]
			command:         "passage show chrome/<site>/<account>"
			inputs:          ["entry relative path", "identity passphrase"]
			expectedOutcome: "Prints 4-line entry payload (line 1 password, username:, url:, name:) to the terminal."
			preservedInvariants: [
				"pinentry.per-dialog-spawn-and-empty-guard",
				"store.passwordless-bucket-isolation",
			]
			prohibitedPatterns: [
				"running passage show inside unredacted agent tool runners",
			]
		}
		"cli-insert-or-generate": {
			id:      "cli-insert-or-generate"
			surface: "cli"
			summary: "Add or generate a new password encrypted to ~/.passage/store/.age-recipients (post-quantum age1pq1...) without needing to unlock identities."
			preconditions: [
				"~/.passage/store/.age-recipients contains the valid age1pq1... public recipient",
			]
			command:         "passage insert -m chrome/<site>/<account>  # or: passage generate -c chrome/<site>/<account> 32"
			inputs:          ["target entry path under chrome/<site>/<account>", "4-line payload (password, username:, url:, name:)"]
			expectedOutcome: "Creates 0600 .age ciphertext encrypted to the PQ public recipient without writing plaintext temp files."
			preservedInvariants: [
				"secret-boundary.no-chezmoi-secret-sync",
				"store.passwordless-bucket-isolation",
			]
			prohibitedPatterns: [
				"storing empty passwords under chrome/ instead of chrome-no-password/",
			]
		}
		"fuzzel-wayland-pick": {
			id:      "fuzzel-wayland-pick"
			surface: "wayland-fuzzel"
			summary: "Pick an entry by public path in Fuzzel (Super + p), unlock via pinentry-bemenu, and copy password or username via wl-copy --sensitive."
			preconditions: [
				"Pinnacle config reloaded (Super + Ctrl + r) and WAYLAND_DISPLAY is active",
			]
			keybinding:      "Super + p (Return = password, Shift+Return = username)"
			command:         "/home/_404/.local/bin/passage-fuzzel"
			inputs:          ["fuzzy site/account selection in Fuzzel", "identity passphrase in pinentry-bemenu top bar"]
			expectedOutcome: "Selected field copied to Wayland clipboard with --sensitive for 15s; Fuzzel frecency cache disabled (/dev/null); entry path passed via O_NOFOLLOW stdin."
			preservedInvariants: [
				"bemenu.no-invalid-wayland-flags",
				"pinentry.per-dialog-spawn-and-empty-guard",
				"store.passwordless-bucket-isolation",
				"boundary.no-compositor-config-mutation",
			]
			prohibitedPatterns: [
				"using wtype on Pinnacle (zwp_virtual_keyboard_v1 unsupported)",
				"passing selected site or secret values on argv",
			]
		}
		"browserpass-mullvad-autofill": {
			id:      "browserpass-mullvad-autofill"
			surface: "browserpass"
			summary: "Match, autofill, save, or delete .age credentials from Browserpass inside Mullvad Browser."
			preconditions: [
				"Manifest present at ~/.mozilla/native-messaging-hosts/com.github.browserpass.native.json",
				"Browserpass extension (browserpass@maximbaz.com) enabled with custom gpg binary left empty",
			]
			browserAction:   "Open Browserpass popup in Mullvad Browser -> select matching site login -> enter passphrase in pinentry-bemenu top bar"
			inputs:          ["active tab origin", "identity passphrase via pinentry-bemenu-wrap"]
			expectedOutcome: "browserpass-passage translates virtual .gpg paths to physical .age files, excludes chrome-no-password/, decrypts via O_NOFOLLOW stdin, and fills login/secret fields."
			preservedInvariants: [
				"browserpass.mozilla-manifest-and-traversal-guard",
				"pinentry.per-dialog-spawn-and-empty-guard",
				"store.passwordless-bucket-isolation",
			]
			prohibitedPatterns: [
				"setting Browserpass custom gpg binary to /usr/bin/passage",
				"placing native manifest under ~/.mullvad-browser/native-messaging-hosts/",
			]
		}
		"maintenance-rotate-passphrase": {
			id:      "maintenance-rotate-passphrase"
			surface: "maintenance"
			summary: "Rotate the passphrase protecting ~/.passage/identities without re-encrypting store entries."
			preconditions: [
				"Run directly in an interactive terminal (single line, no trailing backslash whitespace)",
			]
			command:         "/usr/bin/rage -d ~/.passage/identities | /usr/bin/rage -p -a -o ~/.passage/identities.new && command chmod 600 ~/.passage/identities.new && mv ~/.passage/identities.new ~/.passage/identities && head -n 1 ~/.passage/identities"
			inputs:          ["current passphrase (1 dialog)", "new passphrase + confirmation (2 fresh pinentry-bemenu dialogs)"]
			expectedOutcome: "Atomically replaces ~/.passage/identities at 0600 with new scrypt-armored ciphertext while keeping the underlying PQ identity and store ciphertexts intact."
			preservedInvariants: [
				"secret-boundary.no-chezmoi-secret-sync",
				"pinentry.per-dialog-spawn-and-empty-guard",
			]
			prohibitedPatterns: [
				"typing passphrases in AI chat or non-private logs",
				"submitting an empty passphrase",
			]
		}
		"maintenance-verify-contract": {
			id:      "maintenance-verify-contract"
			surface: "maintenance"
			summary: "Validate CUE v0.18.1 schemas, positive/negative fixtures, and live non-secret system state against CUE-rendered artifacts."
			preconditions: [
				"/home/_404/.local/share/go/bin/cue (v0.18.1) is installed",
			]
			command:         "/home/_404/.local/share/go/bin/cue -C /home/_404/src/dotfiles/.admin/contracts/passage cmd verify"
			inputs:          ["closed CUE schemas", "CUE-rendered artifact bytes", "live filesystem metadata and dry Assuan/Browserpass probes"]
			expectedOutcome: "Verifies modes, CUE-rendered artifact byte parity, secret-state modes, encrypted header, PQ recipient prefix, Fish 00-env.fish loading, Assuan BYE handshakes, and Browserpass protocol + traversal guards."
			preservedInvariants: [
				"secret-boundary.no-chezmoi-secret-sync",
				"env-d.no-unsupported-shell-or-unit-syntax",
				"bemenu.no-invalid-wayland-flags",
				"pinentry.per-dialog-spawn-and-empty-guard",
				"store.passwordless-bucket-isolation",
				"browserpass.mozilla-manifest-and-traversal-guard",
				"boundary.no-compositor-config-mutation",
			]
			prohibitedPatterns: [
				"reading beyond line 1 of ~/.passage/identities",
				"decrypting real password entries during automated checks",
			]
		}
	}

	prohibitions: [
		"Never commit or manage ~/.passage/** or plaintext CSV exports as dotfiles artifacts",
		"Never target ~/.config/pinnacle-desktop/** from Passage artifacts",
		"Never pass -m focused, -c, -B, -R, or -W to pinentry-bemenu 0.14.0 on Wayland",
		"Never reuse a single pinentry-bemenu subprocess across multiple GETPIN dialogs",
		"Never allow empty GETPIN output to reach rage -p and silently autogenerate a passphrase",
		"Never use %h/%u systemd unit specifiers or double quotes in ~/.config/environment.d/*.conf",
		"Never use /usr/bin/pinentry-gtk on Pinnacle (--no-xwayland)",
		"Never expose passwords or selected entry paths on process argv",
	]
}

validationPlan: close({
	cueBinary: "/home/_404/.local/share/go/bin/cue"
	moduleDir: "/home/_404/src/dotfiles/.admin/contracts/passage"
	commands: [
		["/home/_404/.local/share/go/bin/cue", "fmt", "--check", "."],
		["/home/_404/.local/share/go/bin/cue", "vet", "-c", "."],
		["/home/_404/.local/share/go/bin/cue", "vet", "-c", "./fixtures/positive"],
		["/home/_404/.local/share/go/bin/cue", "cmd", "verify"],
	]
	negativeFixturesMustFail: [for _, p in assertionCatalog.properties {p.negativeFixture}]
})
