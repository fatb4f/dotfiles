@experiment(functions)

package passage

#MutationClass:
	"secret-sync-leakage" |
		"unsupported-envd-expansion" |
		"invalid-wayland-bemenu-flag" |
		"reused-pinentry-dialog-process" |
		"empty-password-in-password-bucket" |
		"browserpass-path-or-manifest-drift" |
		"compositor-config-mutation"

#ContractProperty: close({
	id:               #PropertyID
	description:      #NonEmptyLine
	targetDefinition: #NonEmptyLine
	preconditions:    [...#NonEmptyLine] & [_, ...]
	mutationClass:    #MutationClass
	preservedTerms:   [...#NonEmptyLine] & [_, ...]
	changedTerms:     [...#NonEmptyLine] & [_, ...]
	expectedResult:   "reject"
	rejectionCode:    #PropertyID
	negativeFixture:  #NonEmptyLine
})

#ContractPropertyCatalog: close({
	schema: "dotfiles.passage.properties.v1"
	properties: [#PropertyID]~(ID,_): #ContractProperty & {id: ID}
})

assertionCatalog: #ContractPropertyCatalog & {
	schema: "dotfiles.passage.properties.v1"
	properties: {
		"secret-boundary.no-managed-secret-sync": {
			description:      "Secret-bearing store and identity artifacts remain local at 0600/0700 and never sync into managed dotfiles artifacts."
			targetDefinition: "#ManagedFile"
			preconditions:    ["Artifact has containsSecrets == true."]
			mutationClass:    "secret-sync-leakage"
			preservedTerms:   ["livePath", "containsSecrets"]
			changedTerms:     ["syncRequired", "mode"]
			expectedResult:   "reject"
			rejectionCode:    "secret-boundary.artifact-sync-forbidden"
			negativeFixture:  "fixtures/negative/secret-synced-to-managed"
		}
		"env-d.no-unsupported-shell-or-unit-syntax": {
			description:      "environment.d assignments obey Fish 00-env.fish and environment.d(5): no double quotes, command substitutions, or %h/%u unit specifiers."
			targetDefinition: "#EnvDAssignmentValue"
			preconditions:    ["Variable is loaded by ~/.config/fish/conf.d/00-env.fish and systemd environment.d."]
			mutationClass:    "unsupported-envd-expansion"
			preservedTerms:   ["variable.name"]
			changedTerms:     ["variable.rawValue"]
			expectedResult:   "reject"
			rejectionCode:    "env-d.invalid-expansion"
			negativeFixture:  "fixtures/negative/envd-systemd-specifier"
		}
		"bemenu.no-invalid-wayland-flags": {
			description:      "BEMENU_OPTS forbids -m focused (matches 0 wl_outputs on Wayland), -c (unexposed width_factor), and -B/-R/-W (rejected by pinentry-bemenu popt)."
			targetDefinition: "#BemenuOptsValue"
			preconditions:    ["pinentry-bemenu 0.14.0 renders via bemenu-renderer-wayland.so on a Wayland compositor."]
			mutationClass:    "invalid-wayland-bemenu-flag"
			preservedTerms:   ["waylandBackend"]
			changedTerms:     ["bemenuOpts"]
			expectedResult:   "reject"
			rejectionCode:    "bemenu.unsupported-wayland-option"
			negativeFixture:  "fixtures/negative/bemenu-wayland-focused-flag"
		}
		"pinentry.per-dialog-spawn-and-empty-guard": {
			description:      "pinentry-bemenu-wrap spawns a fresh pinentry-bemenu subprocess per dialog and rejects empty GETPIN responses with ERR 83886179."
			targetDefinition: "#PinentryAdapterContract"
			preconditions:    ["rage requests SETREPEAT or GETPIN over Assuan IPC."]
			mutationClass:    "reused-pinentry-dialog-process"
			preservedTerms:   ["wrapperPath", "waylandBackend"]
			changedTerms:     ["dialogSpawnPolicy", "emptyPinPolicy"]
			expectedResult:   "reject"
			rejectionCode:    "pinentry.unsafe-dialog-lifecycle"
			negativeFixture:  "fixtures/negative/pinentry-reused-process"
		}
		"store.passwordless-bucket-isolation": {
			description:      "Entries under chrome/ carry a non-empty line-1 password; passwordless entries stay isolated in chrome-no-password/."
			targetDefinition: "#EntryPayload"
			preconditions:    ["A migrated or newly saved credential payload is validated."]
			mutationClass:    "empty-password-in-password-bucket"
			preservedTerms:   ["bucket", "url", "name"]
			changedTerms:     ["password"]
			expectedResult:   "reject"
			rejectionCode:    "store.empty-password-in-chrome-bucket"
			negativeFixture:  "fixtures/negative/chrome-empty-password"
		}
		"browserpass.mozilla-manifest-and-traversal-guard": {
			description:      "Browserpass registers under ~/.mozilla/native-messaging-hosts/ and exposes only clean virtual .gpg paths outside chrome-no-password/ and dotfiles."
			targetDefinition: "#VirtualBrowserpassGpgPath"
			preconditions:    ["Mullvad Browser invokes browserpass-passage over native messaging."]
			mutationClass:    "browserpass-path-or-manifest-drift"
			preservedTerms:   ["extensionID"]
			changedTerms:     ["virtualPath"]
			expectedResult:   "reject"
			rejectionCode:    "browserpass.disallowed-entry-path"
			negativeFixture:  "fixtures/negative/browserpass-traversal-path"
		}
		"boundary.no-compositor-config-mutation": {
			description:      "Passage never manages or mutates compositor configuration under ~/.config/pinnacle-desktop/."
			targetDefinition: "#ManagedFile / foundation.#Artifact"
			preconditions:    ["A managed file or rendered artifact targets .config/pinnacle-desktop/desktop.lua."]
			mutationClass:    "compositor-config-mutation"
			preservedTerms:   ["owner", "mode"]
			changedTerms:     ["livePath", "relPath"]
			expectedResult:   "reject"
			rejectionCode:    "boundary.compositor-config-forbidden"
			negativeFixture:  "fixtures/negative/compositor-config-mutation"
		}
	}
}
