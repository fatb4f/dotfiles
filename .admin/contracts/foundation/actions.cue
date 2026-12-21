@experiment(functions)

package foundation

#ExecSpec:
	close({
		kind:         "app2unit"
		slice:        "a" | "b" | "s"
		homeRelative: string & !=""
		args:         [...string]
	}) |
		close({
			kind:  "app2unit"
			slice: "a" | "b" | "s"
			argv:  [string & !="", ...string]
		}) |
		close({
			kind:  "wezterm-tui"
			slice: "a" | "b" | "s"
			argv:  [string & !="", ...string]
		})

#ActionBind: close({
	layer: string & !=""
	mods:  "mod" | "mod+shift" | "mod+ctrl" | "shift" | "none"
	key:   string & !=""
})

#ActionExport: close({
	group:       string & !=""
	capability:  string & !=""
	description: string & !=""
	bind:        #ActionBind
	exec:        #ExecSpec
})

#ModalEntry:
	close({
		layer:  string & !=""
		mods:   "mod" | "mod+shift" | "mod+ctrl" | "none"
		key:    string & !=""
		action: "EnterLayer"
		target: string & !=""
	}) |
		close({
			layer:  string & !=""
			mods:   "none"
			key:    "Escape"
			action: "ExitLayer"
		})

#ActionCatalog: close({
	schema:       "desktop.external-actions/v1"
	layers:       [...string]
	actions:      {[string]: #ActionExport}
	modalEntries: [...#ModalEntry]
})
