package positive

import "dotfiles.local/admin/.admin/contracts/wezterm"

validWezterm: wezterm.#WeztermArtifactSet & {
	artifacts: wezterm.artifacts
}

validBindings: wezterm.#WeztermBindings & wezterm.weztermBindings

validRenderedBindsDoc: string & !="" & wezterm.renderedBindsDoc

validProperties: wezterm.#WeztermPropertyCatalog & wezterm.propertyCatalog

validProjectCatalog: wezterm.#ProjectCatalog & wezterm.projectCatalog

validWorkspaceBindingsFile: wezterm.#WorkspaceBindingsFile & {
	schema_version: "brain.workspace_manifest.v1"
	updated_at:     "2027-01-01T14:15:00-05:00"
	topology:       {}
	bindings: [
		{
			schema_version:   "brain.workspace.v1"
			project:          "example-workspace"
			title:            "Example Observer Workspace"
			category:         "engineering"
			status:           "active"
			updated_at:       "2027-01-01T14:15:00-05:00"
			shared_brain_uri: "brain://kernel/c_example0001"
			repos: [
				{
					path:   "src/kernel"
					remote: "example-org/kernel"
					role:   "contracts-source-of-truth"
				},
			]
			surfaces: ["cli", "ide"]
		},
	]
}
