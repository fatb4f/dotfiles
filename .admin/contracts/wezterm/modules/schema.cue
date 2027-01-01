package modules

import (
	"list"
	"strings"
	"time"

	"dotfiles.local/admin/.admin/contracts/foundation"
)

#WeztermArtifact: foundation.#Artifact & {
	owner: "wezterm"
}

_moduleDependencies: [
	{needle: "require(\"modules.shell\")", relPath: ".config/wezterm/modules/shell.lua"},
	{needle: "require(\"modules.panes\")", relPath: ".config/wezterm/modules/panes.lua"},
	{needle: "require(\"modules.workspaces.sessionizer\")", relPath: ".config/wezterm/modules/workspaces/sessionizer.lua"},
	{needle: "require(\"modules.scrollback\")", relPath: ".config/wezterm/modules/scrollback.lua"},
	{needle: "require(\"modules.tinty\")", relPath: ".config/wezterm/modules/tinty.lua"},
	{needle: "require(\"modules.projects.registry\")", relPath: ".config/wezterm/modules/projects/registry.lua"},
	{needle: "/colors/tinty.lua", relPath: ".config/wezterm/colors/tinty.lua"},
]

#WeztermArtifactSet: close({
	artifacts: [...#WeztermArtifact]

	_relPaths:       [for a in artifacts {a.relPath}]
	_ids:            [for a in artifacts {a.id}]
	_uniqueRelPaths: true & list.UniqueItems(_relPaths)
	_uniqueIds:      true & list.UniqueItems(_ids)

	_requiredModules: {
		for a in artifacts if a.kind == "file" {
			for dep in _moduleDependencies {
				if strings.Contains(a.contents, dep.needle) {
					(dep.relPath): true & list.Contains(_relPaths, dep.relPath)
				}
			}
		}
	}

	for a in artifacts {
		if a.relPath == ".config/wezterm/wezterm.lua" {
			_hasInteractiveArgs: a.contents & =~"shell\\.interactive_args\\(\\)"
			_disablesTabBar:     a.contents & =~"config\\.enable_tab_bar = false"
			_noTabline:          a.contents & !~"modules\\.tabline"
		}
		if a.relPath == ".config/wezterm/modules/shell.lua" {
			_hasFishInteractive: a.contents & =~"\"/usr/bin/fish\""
			_hasBashLogin:       a.contents & =~"\"/usr/bin/bash\""
		}
		if a.relPath == ".config/wezterm/modules/panes.lua" {
			_hasWindowTitle:   a.contents & =~"format-window-title"
			_hasFuzzelPane:    a.contents & =~"fuzzel-pane"
			_hasInputSelector: a.contents & =~"InputSelector"
			_hasPaneSelect:    a.contents & =~"PaneSelect"
		}
		if a.relPath == ".config/wezterm/modules/workspaces/sessionizer.lua" {
			_hasSessionizerShow: a.contents & =~"sessionizer\\.show"
		}
		if a.relPath == ".config/wezterm/modules/scrollback.lua" {
			_hasScrollbackEvent: a.contents & =~"open-scrollback-in-nvim"
		}
		if a.relPath == ".config/wezterm/modules/tinty.lua" {
			_hasTintyColorsPath: a.contents & =~"/colors/tinty\\.lua"
		}
		if a.relPath == ".config/wezterm/modules/projects/registry.lua" {
			_hasProjectsSeed:      a.contents & =~"projects\\.seed"
			_hasRegistryV4:        a.contents & =~"workspace\\.projects\\.v4"
			_hasWorkspaceBindings: a.contents & =~"workspace-bindings\\.json"
			_hasPcallHardening:    a.contents & =~"pcall"
			_hasReadDirCheck:      a.contents & =~"wezterm\\.read_dir"
		}
		if a.relPath == ".config/projects.seed" {
			_hasDotfilesSeed: a.contents & =~"~/src/dotfiles"
			_hasKernelSeed:   a.contents & =~"~/src/kernel"
			_hasAgyAdminSeed: a.contents & =~"~/src/agy-admin-golang"
		}
		if a.relPath == ".local/bin/term-git-mcp" {
			_termGitMcpShebang:       a.contents & =~"^#!/usr/bin/env sh\\n"
			_termGitMcpObserverGuard: a.contents & =~"TERM_PROJECT_KIND" & =~"observer-project"
			_termGitMcpExec:          a.contents & =~"exec git-mcp-go serve"
		}
	}
})

#BindSource: "config" | "default" | "compositor"

#WeztermBind: close({
	key!:        string & !="" & !~"[\r\n]"
	mods!:       string & =~"\\S" & !~"[\r\n]"
	layer?:      string & !="" & !~"[\r\n]"
	label!:      string & =~"\\S" & !~"[\r\n]"
	followUp?:   string & =~"\\S" & !~"[\r\n]"
	action!:     string & =~"\\S" & !~"[\r\n]"
	source!:     #BindSource
	module?:     foundation.#TargetRelPath
	command?:    string & =~"\\S" & !~"[\r\n]"
	argFlag?:    string & =~"\\S" & !~"[\r\n]"
	background?: bool
})

#WeztermBindSection: close({
	id!:      string & =~"^[a-z0-9/_-]+$"
	heading!: string & =~"\\S" & !~"[\r\n]"
	binds!:   [...#WeztermBind] & [_, ...]
	notes:    *[] | [...foundation.#NonEmptyLine]
})

#CommandRef: close({
	command!:     string & !="" & =~"\\S" & !~"[\r\n]"
	description!: string & =~"\\S" & !~"[\r\n]"
	scope?:       string & !="" & !~"[\r\n]"
})

#WeztermCommandSection: close({
	id!:       string & =~"^[a-z0-9/_-]+$"
	heading!:  string & =~"\\S" & !~"[\r\n]"
	commands!: [...#CommandRef] & [_, ...]
	notes:     *[] | [...foundation.#NonEmptyLine]
})

#WeztermBindings: close({
	title!:          string & =~"\\S" & !~"[\r\n]"
	intro!:          foundation.#NonEmptyLine
	sections!:       [...#WeztermBindSection] & [_, ...]
	commandSections: *[] | [...#WeztermCommandSection]

	_sectionIDs:       [for s in sections {s.id}]
	_uniqueSectionIDs: true & list.UniqueItems(_sectionIDs)
	_bindLabels:       [for s in sections for b in s.binds {b.label}]
	_uniqueBindLabels: true & list.UniqueItems(_bindLabels)
	_bindTuples: [
		for s in sections for b in s.binds {
			strings.Join([
				if b.layer != _|_ {b.layer},
				if b.layer == _|_ {"wezterm"},
				strings.ToLower(b.mods),
				strings.ToLower(b.key),
				if b.followUp != _|_ {b.followUp},
				if b.followUp == _|_ {""},
			], "|")
		},
	]
	_uniqueBindTuples:        true & list.UniqueItems(_bindTuples)
	_commandSectionIDs:       [for s in commandSections {s.id}]
	_uniqueCommandSectionIDs: true & list.UniqueItems(_commandSectionIDs)
	_commands:                [for s in commandSections for c in s.commands {c.command}]
	_uniqueCommands:          true & list.UniqueItems(_commands)
})

#ProjectSpec: close({
	id!:   string & =~"^[a-z0-9]+([._-][a-z0-9]+)*$"
	path!: string & =~"^(~|~?/[^\\s]+)$"
})

#ProjectCatalog: close({
	header!:   foundation.#NonEmptyLine
	projects!: [...#ProjectSpec] & [_, ...]

	_projectIDs:       [for p in projects {p.id}]
	_projectPaths:     [for p in projects {p.path}]
	_uniqueProjectIDs: true & list.UniqueItems(_projectIDs)
	_uniquePaths:      true & list.UniqueItems(_projectPaths)
})

#WorkspaceRepoBinding: close({
	path!:           string & =~"^(~/)?src/[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)*$"
	remote!:         string & =~"^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$"
	role!:           string & =~"^[a-z0-9]+(-[a-z0-9]+)*$"
	id?:             string & =~"^[a-z0-9]+([._-][a-z0-9]+)*$"
	default_branch?: string & =~"^[A-Za-z0-9._/-]+$"
})

#WorkspaceTopology: close({
	repo_root_base:             "~/src"
	ledger_stage_root:          *"~/.local/share/external-observer/ledger" | "~/work/external-observer/ledger"
	symlink_repos:              false
	workspace_prefix:           "obs:"
	bindings_overlay_path:      *"~/.config/workspace-bindings.json" | string & =~"^~/\\.config/[A-Za-z0-9._-]+\\.json$"
	managed_by_dotfiles_deploy: false
	term_git_mcp_observer_mode: "fail_closed"
	code_workspace_fs:          "local_posix"
	hot_path_touches_mount:     false
})

#WorkspaceBindingEntry: close({
	schema_version!:   "brain.workspace.v1"
	project!:          string & =~"^[a-z0-9]+(-[a-z0-9]+)*$"
	title!:            string & !=""
	category!:         "engineering" | "business" | "health" | "personal" | "research" | "unrelated"
	status!:           "active" | "handoff" | "blocked" | "done" | "archived"
	created_at?:       time.Time
	updated_at!:       time.Time
	shared_brain_uri?: string & =~"^brain://kernel/[A-Za-z0-9._/:-]+$"
	repos:             *[] | [...#WorkspaceRepoBinding]
	layout_note?:      string
	artifacts?:        [...string]
	topology?:         #WorkspaceTopology
	surfaces?:         [...("cli" | "ide" | "desktop" | "web" | "cloud")]
})

#WorkspaceBindingsFile: close({
	schema_version!: "brain.workspace_manifest.v1"
	updated_at!:     time.Time
	topology!:       #WorkspaceTopology
	bindings!:       [...#WorkspaceBindingEntry]

	_bindingProjects:       [for b in bindings {b.project}]
	_uniqueBindingProjects: true & list.UniqueItems(_bindingProjects)
})
