package modules

import (
	"list"
	"strings"

	"dotfiles.local/admin/.admin/contracts/foundation"
)

#WeztermArtifact: foundation.#Artifact & {
	owner: "wezterm"
}

_moduleDependencies: [
	{needle: "require(\"modules.shell\")", relPath: ".config/wezterm/modules/shell.lua"},
	{needle: "require(\"modules.panes\")", relPath: ".config/wezterm/modules/panes.lua"},
	{needle: "require(\"modules.python_learning\")", relPath: ".config/wezterm/modules/python_learning.lua"},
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
		if a.relPath == ".config/wezterm/modules/python_learning.lua" {
			_hasPythonWorkspace: a.contents & =~"python-learning"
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
			_hasProjectsSeed: a.contents & =~"projects\\.seed"
		}
		if a.relPath == ".config/projects.seed" {
			_nonEmptyProjectsSeed: a.contents & =~"~/src/dotfiles"
		}
		if a.relPath == ".local/bin/term-git-mcp" {
			_termGitMcpShebang: a.contents & =~"^#!/usr/bin/env sh\\n"
			_termGitMcpExec:    a.contents & =~"exec git-mcp-go serve"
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
