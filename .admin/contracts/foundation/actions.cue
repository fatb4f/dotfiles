@experiment(functions)

package foundation

import (
	"list"
	"strings"
)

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

	_uniqueLayers:   true & list.UniqueItems(layers)
	_noDefaultLayer: false & list.Contains(layers, "default")
	_allowedLayers:  list.Concat([["default"], layers])

	_actionLayerChecks: {
		for k, a in actions {
			(k): true & list.Contains(_allowedLayers, a.bind.layer)
		}
	}
	_modalLayerChecks: [
		for m in modalEntries {
			layerValid: true & list.Contains(_allowedLayers, m.layer)
			if m.action == "EnterLayer" {
				targetValid: true & list.Contains(_allowedLayers, m.target)
			}
		},
	]
	_bindTuples: list.Concat([
		[for _, a in actions {"\(a.bind.layer)|\(a.bind.mods)|\(strings.ToLower(a.bind.key))"}],
		[for m in modalEntries {"\(m.layer)|\(m.mods)|\(strings.ToLower(m.key))"}],
	])
	_uniqueBinds: true & list.UniqueItems(_bindTuples)
})
