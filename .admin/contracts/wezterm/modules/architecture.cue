@experiment(functions)

package modules

import tmpl "dotfiles.local/admin/.admin/contracts/template"

#Architecture: tmpl.#Module & {
	packageName: "wezterm"
	modules: {
		"architecture.cue": [
			{name: "#Architecture", kind: "schema", doc: "Registry of the wezterm contract package and its public declarations."},
			{name: "contract", kind: "value", doc: "Concrete introspection catalog for the wezterm contract package."},
		]
		"schema.cue": [
			{name: "#WeztermArtifact", kind: "schema", doc: "Projected artifact owned by the wezterm domain."},
			{name: "#WeztermArtifactSet", kind: "schema", doc: "Validated set of WezTerm Lua artifacts with dependency closure and invariants."},
			{name: "#BindSource", kind: "schema", doc: "Origin classification for a documented WezTerm binding."},
			{name: "#WeztermBind", kind: "schema", doc: "Structured WezTerm keybind entry allowing Space keys."},
			{name: "#WeztermBindSection", kind: "schema", doc: "Named section of WezTerm bindings and trailing notes."},
			{name: "#CommandRef", kind: "schema", doc: "Structured CLI command reference entry."},
			{name: "#WeztermCommandSection", kind: "schema", doc: "Named section of CLI command references and trailing notes."},
			{name: "#WeztermBindings", kind: "schema", doc: "Complete structured WezTerm bindings and command reference document with uniqueness checks."},
			{name: "#ProjectSpec", kind: "schema", doc: "Single curated project root entry in projects.seed."},
			{name: "#ProjectCatalog", kind: "schema", doc: "Validated catalog of curated project roots with unique IDs and paths."},
			{name: "#WorkspaceRepoBinding", kind: "schema", doc: "Local POSIX Git repository bound logically to an External Observer project."},
			{name: "#WorkspaceTopology", kind: "schema", doc: "Sessionizer topology preserving local POSIX Git roots and unmanaged overlay ownership."},
			{name: "#WorkspaceBindingEntry", kind: "schema", doc: "Single brain.workspace.v1 binding entry inside workspace-bindings.json."},
			{name: "#WorkspaceBindingsFile", kind: "schema", doc: "Schema for optional unmanaged ~/.config/workspace-bindings.json overlay."},
		]
		"render.cue": [
			{name: "#RenderBindRowFn", kind: "signature", doc: "Render one structured WezTerm binding as a Markdown table row."},
			{name: "#RenderBindRow", kind: "function", signature: "#RenderBindRowFn", doc: "Format a single WezTerm binding row including optional follow-up key."},
			{name: "#RenderBindSectionFn", kind: "signature", doc: "Render one WezTerm binding section as Markdown."},
			{name: "#RenderBindSection", kind: "function", signature: "#RenderBindSectionFn", doc: "Format a section heading, binding table, and trailing notes."},
			{name: "#RenderCommandRowFn", kind: "signature", doc: "Render one structured command reference as a Markdown table row."},
			{name: "#RenderCommandRow", kind: "function", signature: "#RenderCommandRowFn", doc: "Format a single CLI command reference row."},
			{name: "#RenderCommandSectionFn", kind: "signature", doc: "Render one command reference section as Markdown."},
			{name: "#RenderCommandSection", kind: "function", signature: "#RenderCommandSectionFn", doc: "Format a section heading, command table, and trailing notes."},
			{name: "#RenderBindsDocFn", kind: "signature", doc: "Render the full WezTerm bindings catalog as Markdown."},
			{name: "#RenderBindsDoc", kind: "function", signature: "#RenderBindsDocFn", doc: "Format the complete docs/binds.md document deterministically."},
			{name: "#RenderProjectsSeedFn", kind: "signature", doc: "Render a validated #ProjectCatalog into ~/.config/projects.seed text."},
			{name: "#RenderProjectsSeed", kind: "function", signature: "#RenderProjectsSeedFn", doc: "Format curated project roots deterministically as projects.seed."},
		]
		"artifacts.cue": [
			{name: "artifacts", kind: "value", doc: "Projected WezTerm runtime Lua configuration and module artifacts."},
			{name: "projectCatalog", kind: "value", doc: "Validated catalog of curated project roots projected into .config/projects.seed."},
			{name: "weztermBindings", kind: "value", doc: "Structured catalog of active WezTerm, default, and compositor bindings."},
			{name: "renderedBindsDoc", kind: "value", doc: "Deterministic Markdown projection matching docs/binds.md."},
		]
		"properties.cue": [
			{name: "#WeztermProperty", kind: "schema", doc: "Named WezTerm contract invariant with positive and negative fixtures."},
			{name: "#WeztermPropertyCatalog", kind: "schema", doc: "Catalog of WezTerm contract properties."},
			{name: "propertyCatalog", kind: "value", doc: "Published catalog of verified WezTerm invariants."},
		]
	}
}

contract: tmpl.#Build(spec: #Architecture)
