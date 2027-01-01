package invalid

import "dotfiles.local/admin/.admin/contracts/wezterm"

// Violates wezterm.workspace-bindings.valid (#WorkspaceBindingsFile symlink_repos: false).
badWorkspaceBindings: wezterm.#WorkspaceBindingsFile & {
	schema_version: "brain.workspace_manifest.v1"
	updated_at:     "2027-01-01T14:15:00-05:00"
	topology: {
		symlink_repos: true
	}
	bindings: []
}
