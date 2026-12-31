@experiment(functions)

package modules

import (
	"list"
	"strings"

	"dotfiles.local/admin/.admin/contracts/connectivity"
	"dotfiles.local/admin/.admin/contracts/foundation"
	"dotfiles.local/admin/.admin/contracts/passage"
)

_weztermConfigContents: #"""
	local wezterm = require("wezterm") ---@type Wezterm
	local shell = require("modules.shell")
	local act = wezterm.action

	local config = wezterm.config_builder() ---@type Config

	config.font = wezterm.font("JetBrainsMono Nerd Font Mono")
	config.enable_wayland = true
	config.default_prog = shell.interactive_args()
	config.default_workspace = wezterm.home_dir

	config.window_close_confirmation = "NeverPrompt"

	config.scrollback_lines = 10000
	config.keys = config.keys or {}
	table.insert(config.keys, {
		key = "Enter",
		mods = "SHIFT",
		action = act.SendKey({ key = "j", mods = "CTRL" }),
	})

	require("modules.panes").apply_to_config(config)
	require("modules.python_learning").apply_to_config(config)
	require("modules.workspaces.sessionizer").apply_to_config(config)
	require("modules.scrollback").apply_to_config(config)
	require("modules.tinty").apply_to_config(config)

	config.enable_tab_bar = false

	return config

	"""#

_weztermModuleShellContents: #"""
	local M = {}

	function M.login_shell()
		return "/usr/bin/bash"
	end

	function M.interactive_args()
		return {
			"/usr/bin/fish",
		}
	end

	function M.login_args()
		return {
			M.login_shell(),
			"-l",
		}
	end

	function M.shell_cmd(cmd)
		return {
			M.login_shell(),
			"-lc",
			cmd,
		}
	end

	function M.login_shell_cmd()
		return string.format("%q", M.login_shell()) .. " -l"
	end

	function M.titled_cmd(title, cmd)
		return M.shell_cmd("wezterm cli set-tab-title " .. string.format("%q", title) .. " >/dev/null 2>&1; exec " .. cmd)
	end

	return M

	"""#

_weztermModulePanesContents: #"""
	local wezterm = require("wezterm")
	local act = wezterm.action

	local M = {}

	local direction_keys = {
		h = "Left",
		j = "Down",
		k = "Up",
		l = "Right",
	}

	local function resize_by_percentage(direction, percentage)
		return wezterm.action_callback(function(window, pane)
			local dimensions = pane:get_dimensions()
			local horizontal = direction == "Left" or direction == "Right"
			local dimension = horizontal and dimensions.cols or dimensions.viewport_rows
			local cells = math.max(1, math.floor(dimension * percentage / 100 + 0.5))

			window:perform_action(act.AdjustPaneSize({ direction, cells }), pane)
		end)
	end

	local function resize_key_table(direction)
		local keys = {}

		for digit = 1, 9 do
			table.insert(keys, {
				key = tostring(digit),
				action = resize_by_percentage(direction, digit * 10),
			})
		end

		return keys
	end

	local function shorten_home(path)
		local home = wezterm.home_dir
		if home and home ~= "" then
			if path == home then
				return "~"
			end
			if path:sub(1, #home + 1) == home .. "/" then
				return "~" .. path:sub(#home + 1)
			end
		end
		return path
	end

	local function pane_cwd(mux_pane)
		local cwd = mux_pane:get_current_working_dir()
		if not cwd then
			return ""
		end
		local path = ""
		if type(cwd) == "string" then
			path = cwd:gsub("^file://[^/]*", "")
		elseif cwd.file_path then
			path = cwd.file_path
		end
		return shorten_home(path)
	end

	local function pane_choice_label(win_id, tab_idx, mux_pane, is_active)
		local proc = mux_pane:get_foreground_process_name() or ""
		proc = proc:match("([^/]+)$") or proc
		local title = mux_pane:get_title() or ""
		local summary = title
		if summary ~= "" and proc ~= "" and summary ~= proc then
			summary = summary .. " (" .. proc .. ")"
		elseif summary == "" then
			summary = proc ~= "" and proc or "shell"
		end

		local cwd = pane_cwd(mux_pane)
		local marker = is_active and "*" or " "
		local suffix = cwd ~= "" and ("  " .. cwd) or ""
		return string.format("%s [w%d t%d p%d] %s%s", marker, win_id, tab_idx, mux_pane:pane_id(), summary, suffix)
	end

	local function fuzzy_select_pane()
		return wezterm.action_callback(function(window, pane)
			local current_win_id = window:window_id()
			local current_pane_id = pane:pane_id()
			local choices = {}
			local targets = {}

			for _, mux_win in ipairs(wezterm.mux.all_windows()) do
				local win_id = mux_win:window_id()
				for tab_idx, mux_tab in ipairs(mux_win:tabs()) do
					for _, mux_pane in ipairs(mux_tab:panes()) do
						local pid = mux_pane:pane_id()
						local id = tostring(pid)
						table.insert(choices, {
							id = id,
							label = pane_choice_label(win_id, tab_idx, mux_pane, pid == current_pane_id),
						})
						targets[id] = {
							window = mux_win,
							tab = mux_tab,
							pane = mux_pane,
						}
					end
				end
			end

			window:perform_action(
				act.InputSelector({
					title = "Select pane",
					fuzzy = true,
					choices = choices,
					action = wezterm.action_callback(function(_inner_window, _inner_pane, id, _label)
						if not id then
							return
						end
						local target = targets[id]
						if not target then
							return
						end
						target.tab:activate()
						target.pane:activate()
						if target.window:window_id() ~= current_win_id then
							local gui_win = target.window:gui_window()
							if gui_win then
								gui_win:focus()
							end
						end
					end),
				}),
				pane
			)
		end)
	end

	function M.apply_to_config(config)
		config.keys = config.keys or {}
		config.key_tables = config.key_tables or {}

		wezterm.on("format-window-title", function(tab, pane, tabs, panes, _config)
			local title = tab.tab_title
			if not title or #title == 0 then
				title = pane.title
			end
			if not title or #title == 0 then
				title = "wezterm"
			end
			local count_flag = (#tabs == 1 and #panes == 1) and "1" or "n"
			return string.format("%s [wez:%d:%d:%s]", title, tab.window_id, pane.pane_id, count_flag)
		end)

		table.insert(config.keys, {
			key = "s",
			mods = "CTRL|SHIFT",
			action = act.SplitPane({ direction = "Right" }),
		})
		table.insert(config.keys, {
			key = "d",
			mods = "CTRL|SHIFT",
			action = act.SplitPane({ direction = "Down" }),
		})
		table.insert(config.keys, {
			key = "z",
			mods = "CTRL|SHIFT",
			action = act.TogglePaneZoomState,
		})
		table.insert(config.keys, {
			key = "w",
			mods = "CTRL|SHIFT",
			action = act.CloseCurrentPane({ confirm = true }),
		})
		table.insert(config.keys, {
			key = "o",
			mods = "CTRL|SHIFT",
			action = act.PaneSelect({
				mode = "Activate",
				show_pane_ids = true,
			}),
		})
		table.insert(config.keys, {
			key = "o",
			mods = "ALT",
			action = fuzzy_select_pane(),
		})
		table.insert(config.keys, {
			key = " ",
			mods = "ALT",
			action = wezterm.action_callback(function(_window, pane)
				wezterm.background_child_process({
					wezterm.home_dir .. "/.local/bin/fuzzel-pane",
					"--pane-id",
					tostring(pane:pane_id()),
				})
			end),
		})

		for key, direction in pairs(direction_keys) do
			local table_name = "resize_pane_" .. direction:lower()
			config.key_tables[table_name] = resize_key_table(direction)

			table.insert(config.keys, {
				key = key,
				mods = "CTRL|SHIFT",
				action = act.ActivatePaneDirection(direction),
			})
			table.insert(config.keys, {
				key = key,
				mods = "CTRL|SHIFT|ALT",
				action = act.ActivateKeyTable({
					name = table_name,
					one_shot = true,
					timeout_milliseconds = 2000,
					until_unknown = true,
				}),
			})
		end
	end

	return M

	"""#

_weztermModulePythonLearningContents: #"""
	local wezterm = require("wezterm")
	local act = wezterm.action

	local M = {}

	local workspace = "python-learning"
	local root = wezterm.home_dir .. "/src/python"

	local function workspace_exists()
		for _, name in ipairs(wezterm.mux.get_workspace_names()) do
			if name == workspace then
				return true
			end
		end

		return false
	end

	local function environment()
		return {
			EDITOR = "helix",
			VISUAL = "helix",
			TERM_EDITOR = "helix",
			TERM_PROJECT_ID = "python",
			TERM_PROJECT_ROOT = root,
			TERM_PROJECT_CWD = root,
		}
	end

	local function open_workspace()
		return wezterm.action_callback(function(window, pane)
			if workspace_exists() then
				window:perform_action(act.SwitchToWorkspace({ name = workspace }), pane)
				return
			end

			window:perform_action(
				act.SwitchToWorkspace({
					name = workspace,
					spawn = {
						cwd = root,
						set_environment_variables = environment(),
					},
				}),
				pane
			)

			local terminal = window:active_pane()
			window:perform_action(
				act.SplitPane({
					direction = "Left",
					size = { Percent = 50 },
					command = {
						args = { "helix", "." },
						cwd = root,
						set_environment_variables = environment(),
					},
				}),
				terminal
			)
		end)
	end

	function M.apply_to_config(config)
		config.keys = config.keys or {}

		table.insert(config.keys, {
			key = "p",
			mods = "ALT",
			action = open_workspace(),
		})

		wezterm.on("augment-command-palette", function()
			return {
				{
					brief = "Open Python learning workspace",
					doc = "Open Helix and a terminal in ~/src/python",
					action = open_workspace(),
				},
			}
		end)
	end

	return M

	"""#

_weztermModuleSessionizerContents: #"""
	local wezterm = require("wezterm")

	local sessionizer = wezterm.plugin.require("https://github.com/mikkasendke/sessionizer.wezterm")
	local projects = require("modules.projects.registry")

	local M = {}

	local function home_relative(path)
		if type(path) ~= "string" then
			return path
		end

		if path == wezterm.home_dir then
			return "~"
		end

		if path:sub(1, #wezterm.home_dir + 1) == wezterm.home_dir .. "/" then
			return "~" .. path:sub(#wezterm.home_dir + 1)
		end

		return path
	end

	local function workspace_exists(name)
		for _, workspace in ipairs(wezterm.mux.get_workspace_names()) do
			if workspace == name then
				return true
			end
		end

		return false
	end

	local function load_sessions()
		return projects.load()
	end

	local function session_entries()
		local model = load_sessions()
		local entries = {}

		for _, id in ipairs(model.order) do
			local session = model.sessions[id]

			table.insert(entries, {
				id = session.workspace,
				label = string.format("Workspace: '%s'", home_relative(session.workspace)),
			})
		end

		return entries
	end

	local function switch_to_session(window, pane, session)
		if workspace_exists(session.workspace) then
			window:perform_action(
				wezterm.action.SwitchToWorkspace({
					name = session.workspace,
				}),
				pane
			)
			return
		end

		window:perform_action(
			wezterm.action.SwitchToWorkspace({
				name = session.workspace,
				spawn = {
					cwd = session.cwd,
					set_environment_variables = session.env,
				},
			}),
			pane
		)
	end

	local function normalized_callback(window, pane, id, label)
		if type(id) ~= "string" then
			return sessionizer.DefaultCallback(window, pane, id, label)
		end

		local model = load_sessions()
		local session = model.sessions[id] or model.sessions_by_workspace[id]

		if session then
			switch_to_session(window, pane, session)
			return
		end

		if workspace_exists(id) then
			window:perform_action(
				wezterm.action.SwitchToWorkspace({
					name = id,
				}),
				pane
			)
			return
		end

		return sessionizer.DefaultCallback(window, pane, id, label)
	end

	local function schema()
		return {
			options = {
				title = "Session",
				prompt = "Session: ",
				callback = normalized_callback,
			},

			session_entries,
		}
	end

	function M.apply_to_config(config)
		config.keys = config.keys or {}

		table.insert(config.keys, {
			key = "s",
			mods = "ALT",
			action = sessionizer.show(schema()),
		})

		table.insert(config.keys, {
			key = "9",
			mods = "ALT",
			action = wezterm.action.ShowLauncherArgs({
				flags = "FUZZY|WORKSPACES",
			}),
		})
	end

	return M

	"""#

_weztermModuleScrollbackContents: #"""
	local wezterm = require("wezterm")
	local act = wezterm.action

	local M = {}

	wezterm.on("open-scrollback-in-nvim", function(window, pane)
		local dims = pane:get_dimensions()
		local text = pane:get_lines_as_text(dims.scrollback_rows)

		local name = os.tmpname() .. ".wezterm-scrollback.txt"
		local file = assert(io.open(name, "w+"))

		file:write(text)
		file:flush()
		file:close()

		window:perform_action(
			act.SpawnCommandInNewWindow({
				args = {
					"nvim",
					name,
					"-c",
					"setlocal buftype=nofile bufhidden=wipe noswapfile",
					"-c",
					"setfiletype wezterm-scrollback",
				},
			}),
			pane
		)
	end)

	function M.apply_to_config(config)
		config.keys = config.keys or {}

		table.insert(config.keys, {
			key = "E",
			mods = "CTRL|SHIFT",
			action = act.EmitEvent("open-scrollback-in-nvim"),
		})
	end

	return M

	"""#

_weztermModuleTintyContents: #"""
	local wezterm = require("wezterm")

	local M = {}

	function M.apply_to_config(config)
		local path = wezterm.config_dir .. "/colors/tinty.lua"
		local ok, colors = pcall(dofile, path)
		if ok and type(colors) == "table" then
			config.colors = colors
		end
	end

	return M

	"""#

_weztermColorsTintyContents: #"""
	return {
		foreground = "#a9b1d6",
		background = "#24283b",
		cursor_bg = "#a9b1d6",
		cursor_fg = "#24283b",
		cursor_border = "#a9b1d6",
		selection_bg = "#343a52",
		selection_fg = "#a9b1d6",
		ansi = {
			"#24283b",
			"#c0caf5",
			"#9ece6a",
			"#0db9d7",
			"#2ac3de",
			"#bb9af7",
			"#b4f9f8",
			"#a9b1d6",
		},
		brights = {
			"#444b6a",
			"#c0caf5",
			"#9ece6a",
			"#0db9d7",
			"#2ac3de",
			"#bb9af7",
			"#b4f9f8",
			"#d5d6db",
		},
	}

	"""#

_weztermModuleProjectsRegistryContents: #"""
	local wezterm = require("wezterm")

	local function config_home()
		return os.getenv("XDG_CONFIG_HOME") or wezterm.home_dir .. "/.config"
	end

	local function trim(value)
		return value:match("^%s*(.-)%s*$")
	end

	local function expand_home(path)
		if path == "~" then
			return wezterm.home_dir
		end

		if path:sub(1, 2) == "~/" then
			return wezterm.home_dir .. path:sub(2)
		end

		if path:sub(1, 1) == "/" then
			return path
		end

		error("Invalid project seed path: " .. path .. "; expected ~, ~/..., or an absolute path")
	end

	local function normalize_path(path)
		if path ~= "/" then
			path = path:gsub("/+$", "")
		end

		return path
	end

	local function basename(path)
		return path:match("([^/]+)$")
	end

	local function seed_paths()
		local seed_path = config_home() .. "/projects.seed"
		local file, err = io.open(seed_path, "r")

		if not file then
			error("Unable to read project seed " .. seed_path .. ": " .. tostring(err))
		end

		local paths = {}

		for line in file:lines() do
			local path = trim(line)

			if path ~= "" and path:sub(1, 1) ~= "#" then
				table.insert(paths, normalize_path(expand_home(path)))
			end
		end

		file:close()

		return paths
	end

	local function session_for_path(path)
		local is_home = path == wezterm.home_dir
		local id = is_home and "home" or basename(path)

		if not id or id == "" then
			error("Invalid project seed path: " .. path)
		end

		return {
			id = id,
			label = is_home and "~" or id,
			kind = "project",
			root = path,
			workspace = is_home and wezterm.home_dir or id,
			cwd = path,
			editor = "nvim",
			env = {
				TERM_PROJECT_ID = id,
				TERM_PROJECT_ROOT = path,
				TERM_PROJECT_CWD = path,
				TERM_EDITOR = "nvim",
			},
		}
	end

	local function load()
		local model = {
			version = "workspace.projects.v3",
			sessions = {},
			sessions_by_workspace = {},
			order = {},
		}
		local roots = {}

		for _, path in ipairs(seed_paths()) do
			local session = session_for_path(path)

			if roots[path] then
				error("Duplicate project seed path: " .. path)
			end

			if model.sessions[session.id] then
				error("Duplicate project seed id: " .. session.id)
			end

			if model.sessions_by_workspace[session.workspace] then
				error("Duplicate project seed workspace: " .. session.workspace)
			end

			roots[path] = true
			model.sessions[session.id] = session
			model.sessions_by_workspace[session.workspace] = session
			table.insert(model.order, session.id)
		end

		return model
	end

	return { load = load }

	"""#

_projectsSeedContents: #"""
	# Curated project roots shared by WezTerm and Neovim.
	~
	~/src/dotfiles
	~/src/git-katas-progit
	~/src/ppf
	~/src/python
	~/src/uvt
	~/src/pipe
	~/src/tdd-agent-skills-seed
	~/src/sdk-feedback
	~/src/epistemic-plant-bootstrap
	~/src/ctrl
	~/src/uvt-workbench
	~/src/factory

	"""#

_termGitMcpContents: #"""
	#!/usr/bin/env sh
	set -eu

	die() {
		printf 'term-git-mcp: %s\n' "$*" >&2
		exit 1
	}

	[ -n "${TERM_PROJECT_ID:-}" ] || die "TERM_PROJECT_ID missing"
	[ -n "${TERM_PROJECT_ROOT:-}" ] || die "TERM_PROJECT_ROOT missing"
	[ -d "${TERM_PROJECT_ROOT:-}" ] || die "TERM_PROJECT_ROOT is not a directory"

	cd "$TERM_PROJECT_ROOT"

	[ -n "${SSH_AUTH_SOCK:-}" ] || die "SSH_AUTH_SOCK missing"
	[ -S "$SSH_AUTH_SOCK" ] || die "SSH_AUTH_SOCK is not a live socket: $SSH_AUTH_SOCK"

	if ssh_add_output=$(ssh-add -l 2>&1); then
		:
	else
		ssh_add_status=$?
		case "$ssh_add_status" in
			1) die "ssh-agent reachable but no loaded identity" ;;
			*) die "ssh-agent preflight failed: $ssh_add_output" ;;
		esac
	fi

	exec git-mcp-go serve \
		--mode shell \
		--write-access \
		-r "$TERM_PROJECT_ROOT" \
		"$@"

	"""#

_weztermSet: #WeztermArtifactSet & {
	artifacts: [
		{
			id:       "wezterm-config"
			owner:    "wezterm"
			relPath:  ".config/wezterm/wezterm.lua"
			kind:     "file"
			mode:     "0644"
			contents: _weztermConfigContents
		},
		{
			id:       "wezterm-module-shell"
			owner:    "wezterm"
			relPath:  ".config/wezterm/modules/shell.lua"
			kind:     "file"
			mode:     "0644"
			contents: _weztermModuleShellContents
		},
		{
			id:       "wezterm-module-panes"
			owner:    "wezterm"
			relPath:  ".config/wezterm/modules/panes.lua"
			kind:     "file"
			mode:     "0644"
			contents: _weztermModulePanesContents
		},
		{
			id:       "wezterm-module-python-learning"
			owner:    "wezterm"
			relPath:  ".config/wezterm/modules/python_learning.lua"
			kind:     "file"
			mode:     "0644"
			contents: _weztermModulePythonLearningContents
		},
		{
			id:       "wezterm-module-sessionizer"
			owner:    "wezterm"
			relPath:  ".config/wezterm/modules/workspaces/sessionizer.lua"
			kind:     "file"
			mode:     "0644"
			contents: _weztermModuleSessionizerContents
		},
		{
			id:       "wezterm-module-scrollback"
			owner:    "wezterm"
			relPath:  ".config/wezterm/modules/scrollback.lua"
			kind:     "file"
			mode:     "0644"
			contents: _weztermModuleScrollbackContents
		},
		{
			id:       "wezterm-module-tinty"
			owner:    "wezterm"
			relPath:  ".config/wezterm/modules/tinty.lua"
			kind:     "file"
			mode:     "0644"
			contents: _weztermModuleTintyContents
		},
		{
			id:       "wezterm-colors-tinty"
			owner:    "wezterm"
			relPath:  ".config/wezterm/colors/tinty.lua"
			kind:     "file"
			mode:     "0644"
			contents: _weztermColorsTintyContents
		},
		{
			id:       "wezterm-module-projects-registry"
			owner:    "wezterm"
			relPath:  ".config/wezterm/modules/projects/registry.lua"
			kind:     "file"
			mode:     "0644"
			contents: _weztermModuleProjectsRegistryContents
		},
		{
			id:       "wezterm-projects-seed"
			owner:    "wezterm"
			relPath:  ".config/projects.seed"
			kind:     "file"
			mode:     "0644"
			contents: _projectsSeedContents
		},
		{
			id:       "wezterm-term-git-mcp"
			owner:    "wezterm"
			relPath:  ".local/bin/term-git-mcp"
			kind:     "file"
			mode:     "0700"
			contents: _termGitMcpContents
		},
	]
}

artifacts: [...foundation.#Artifact] & _weztermSet.artifacts

weztermBindings: #WeztermBindings & {
	title: "WezTerm & Pinnacle Bindings"
	intro: "This is the effective WezTerm and Pinnacle compositor binding set for workspace, window, tab, pane, and system-layer management, plus `rclone` and Google Shared Drive CLI references. It includes configured bindings, active WezTerm defaults, and CUE-derived compositor external actions."
	sections: [
		{
			id:      "sessionizer/window"
			heading: "sessionizer/window"
			binds: [
				{
					key:    "s"
					mods:   "ALT"
					label:  "Alt+s"
					action: "Open the sessionizer."
					source: "config"
					module: ".config/wezterm/modules/workspaces/sessionizer.lua"
				},
				{
					key:    "p"
					mods:   "ALT"
					label:  "Alt+p"
					action: "Open the Python learning workspace (Helix and a terminal in `~/src/python`)."
					source: "config"
					module: ".config/wezterm/modules/python_learning.lua"
				},
				{
					key:    "9"
					mods:   "ALT"
					label:  "Alt+9"
					action: "Open the fuzzy workspace launcher."
					source: "config"
					module: ".config/wezterm/modules/workspaces/sessionizer.lua"
				},
				{
					key:    "N"
					mods:   "CTRL|SHIFT"
					label:  "Ctrl+Shift+N"
					action: "Open a new window."
					source: "default"
				},
				{
					key:    "Enter"
					mods:   "ALT"
					label:  "Alt+Enter"
					action: "Toggle full screen."
					source: "default"
				},
				{
					key:    "P"
					mods:   "CTRL|SHIFT"
					label:  "Ctrl+Shift+P"
					action: "Open the command palette."
					source: "default"
				},
				{
					key:    "R"
					mods:   "CTRL|SHIFT"
					label:  "Ctrl+Shift+R"
					action: "Reload the WezTerm configuration."
					source: "default"
				},
				{
					key:    "E"
					mods:   "CTRL|SHIFT"
					label:  "Ctrl+Shift+E"
					action: "Open the active pane's scrollback in Neovim."
					source: "config"
					module: ".config/wezterm/modules/scrollback.lua"
				},
			]
		},
		{
			id:      "tab"
			heading: "tab"
			binds: [
				{
					key:    "T"
					mods:   "CTRL|SHIFT"
					label:  "Ctrl+Shift+T"
					action: "Open a new tab."
					source: "default"
				},
				{
					key:    "Tab"
					mods:   "CTRL"
					label:  "Ctrl+Tab"
					action: "Activate the next tab."
					source: "default"
				},
				{
					key:    "Tab"
					mods:   "CTRL|SHIFT"
					label:  "Ctrl+Shift+Tab"
					action: "Activate the previous tab."
					source: "default"
				},
				{
					key:    "PageDown"
					mods:   "CTRL"
					label:  "Ctrl+PageDown"
					action: "Activate the next tab."
					source: "default"
				},
				{
					key:    "PageUp"
					mods:   "CTRL"
					label:  "Ctrl+PageUp"
					action: "Activate the previous tab."
					source: "default"
				},
				{
					key:    "PageDown"
					mods:   "CTRL|SHIFT"
					label:  "Ctrl+Shift+PageDown"
					action: "Move the active tab right."
					source: "default"
				},
				{
					key:    "PageUp"
					mods:   "CTRL|SHIFT"
					label:  "Ctrl+Shift+PageUp"
					action: "Move the active tab left."
					source: "default"
				},
				{
					key:    "1…8"
					mods:   "CTRL|SHIFT"
					label:  "Ctrl+Shift+1…8"
					action: "Activate tab 1…8."
					source: "default"
				},
				{
					key:    "9"
					mods:   "CTRL|SHIFT"
					label:  "Ctrl+Shift+9"
					action: "Activate the last tab."
					source: "default"
				},
			]
			notes: [
				"`Ctrl+Shift+W` is intentionally assigned to pane close rather than tab close. Closing the last pane in a tab also closes that tab.",
			]
		},
		{
			id:      "pane"
			heading: "pane"
			binds: [
				{
					key:    "Enter"
					mods:   "SHIFT"
					label:  "Shift+Enter"
					action: "Send `Ctrl+j` to the active pane."
					source: "config"
					module: ".config/wezterm/wezterm.lua"
				},
				{
					key:    "s"
					mods:   "CTRL|SHIFT"
					label:  "Ctrl+Shift+S"
					action: "Split right, launching the configured shell."
					source: "config"
					module: ".config/wezterm/modules/panes.lua"
				},
				{
					key:    "d"
					mods:   "CTRL|SHIFT"
					label:  "Ctrl+Shift+D"
					action: "Split down, launching the configured shell."
					source: "config"
					module: ".config/wezterm/modules/panes.lua"
				},
				{
					key:    "z"
					mods:   "CTRL|SHIFT"
					label:  "Ctrl+Shift+Z"
					action: "Toggle zoom for the active pane."
					source: "config"
					module: ".config/wezterm/modules/panes.lua"
				},
				{
					key:    "w"
					mods:   "CTRL|SHIFT"
					label:  "Ctrl+Shift+W"
					action: "Close the active pane after confirmation."
					source: "config"
					module: ".config/wezterm/modules/panes.lua"
				},
				{
					key:    "o"
					mods:   "CTRL|SHIFT"
					label:  "Ctrl+Shift+O"
					action: "Open visual in-tab pane selection with pane IDs."
					source: "config"
					module: ".config/wezterm/modules/panes.lua"
				},
				{
					key:    "o"
					mods:   "ALT"
					label:  "Alt+o"
					action: "Fuzzy-select any pane across all WezTerm windows and tabs."
					source: "config"
					module: ".config/wezterm/modules/panes.lua"
				},
				{
					key:        " "
					mods:       "ALT"
					label:      "Alt+Space"
					action:     "Launch `fuzzel-pane` for the active WezTerm pane."
					source:     "config"
					module:     ".config/wezterm/modules/panes.lua"
					command:    ".local/bin/fuzzel-pane"
					argFlag:    "--pane-id"
					background: true
				},
				{
					key:    "h/j/k/l"
					mods:   "CTRL|SHIFT"
					label:  "Ctrl+Shift+h/j/k/l"
					action: "Activate the pane left/down/up/right."
					source: "config"
					module: ".config/wezterm/modules/panes.lua"
				},
				{
					key:    "Left/Down/Up/Right"
					mods:   "CTRL|SHIFT"
					label:  "Ctrl+Shift+Left/Down/Up/Right"
					action: "Activate the pane in the arrow direction."
					source: "default"
				},
				{
					key:      "h/j/k/l"
					mods:     "CTRL|SHIFT|ALT"
					label:    "Ctrl+Shift+Alt+h/j/k/l"
					followUp: "1…9"
					action:   "Resize left/down/up/right by 10%…90% of the active pane's current width or height."
					source:   "config"
					module:   ".config/wezterm/modules/panes.lua"
				},
			]
			notes: [
				"The percentage resize prefix is active for two seconds. Horizontal directions use the pane's column count; vertical directions use its visible row count. An unrecognized follow-up key cancels the pending resize.",
			]
		},
		{
			id:      "desktop/compositor"
			heading: "desktop/compositor (Pinnacle)"
			binds: [
				{
					key:    passage.exportedActions.Passage.bind.key
					mods:   strings.ToUpper(passage.exportedActions.Passage.bind.mods)
					layer:  passage.exportedActions.Passage.bind.layer
					label:  "Mod+\(passage.exportedActions.Passage.bind.key)"
					action: "\(passage.exportedActions.Passage.description) (`passage-fuzzel`)."
					source: "compositor"
				},
				{
					key:    connectivity.exportedModalEntries[0].key
					mods:   strings.ToUpper(connectivity.exportedModalEntries[0].mods)
					layer:  connectivity.exportedModalEntries[0].layer
					label:  "Mod+\(connectivity.exportedModalEntries[0].key)"
					action: "Enter the `\(connectivity.exportedModalEntries[0].target)` modal layer (connectivity and audio menus/TUIs; `\(connectivity.exportedModalEntries[1].key)` exits)."
					source: "compositor"
				},
				{
					key:    "h"
					mods:   "MOD"
					layer:  "default"
					label:  "Mod+h"
					action: "Focus `eDP-1` (internal display) and move the pointer to it."
					source: "compositor"
				},
				{
					key:    "l"
					mods:   "MOD"
					layer:  "default"
					label:  "Mod+l"
					action: "Focus `HDMI-A-1` (external display) and move the pointer to it."
					source: "compositor"
				},
				{
					key:    "h"
					mods:   "MOD|SHIFT"
					layer:  "default"
					label:  "Mod+Shift+h"
					action: "Send the active WezTerm pane or window to `eDP-1` (internal display), following focus and moving the pointer."
					source: "compositor"
				},
				{
					key:    "l"
					mods:   "MOD|SHIFT"
					layer:  "default"
					label:  "Mod+Shift+l"
					action: "Send the active WezTerm pane or window to `HDMI-A-1` (external display), following focus and moving the pointer."
					source: "compositor"
				},
				{
					key:    "space"
					mods:   "MOD"
					layer:  "default"
					label:  "Mod+Space"
					action: "Open the `fuzzel` window switcher across all tags and outputs, switching to the selected window's tag, focusing its output, and raising it."
					source: "compositor"
				},
				{
					key:    "1"
					mods:   "MOD"
					layer:  "default"
					label:  "Mod+1"
					action: "Switch to the `terminal` tag on the focused output."
					source: "compositor"
				},
				{
					key:    "2"
					mods:   "MOD"
					layer:  "default"
					label:  "Mod+2"
					action: "Switch to the `browser` tag on the focused output."
					source: "compositor"
				},
				{
					key:    "1"
					mods:   "MOD|CTRL"
					layer:  "default"
					label:  "Mod+Ctrl+1"
					action: "Toggle the `terminal` tag on the focused output to view tags together."
					source: "compositor"
				},
				{
					key:    "2"
					mods:   "MOD|CTRL"
					layer:  "default"
					label:  "Mod+Ctrl+2"
					action: "Toggle the `browser` tag on the focused output to view tags together."
					source: "compositor"
				},
				{
					key:    "1"
					mods:   "MOD|SHIFT"
					layer:  "default"
					label:  "Mod+Shift+1"
					action: "Move the focused window to the `terminal` tag."
					source: "compositor"
				},
				{
					key:    "2"
					mods:   "MOD|SHIFT"
					layer:  "default"
					label:  "Mod+Shift+2"
					action: "Move the focused window to the `browser` tag."
					source: "compositor"
				},
				{
					key:    "Tab"
					mods:   "MOD"
					layer:  "default"
					label:  "Mod+Tab"
					action: "Switch to the previous tag on the focused output."
					source: "compositor"
				},
			]
		},
		{
			id:      "compositor/system"
			heading: "compositor/system (Pinnacle `system` layer)"
			binds: [
				for act in [
					connectivity.exportedActions.WifiMenu,
					connectivity.exportedActions.WifiTui,
					connectivity.exportedActions.BluetoothMenu,
					connectivity.exportedActions.BluetoothTui,
					connectivity.exportedActions.AudioMenu,
					connectivity.exportedActions.AudioTui,
					connectivity.exportedActions.VpnTui,
				] {
					key:   act.bind.key
					mods:  strings.ToUpper(act.bind.mods)
					layer: act.bind.layer
					if act.bind.mods == "none" {
						label: act.bind.key
					}
					if act.bind.mods == "shift" {
						label: "Shift+\(act.bind.key)"
					}
					action: "\(act.description)."
					source: "compositor"
				},
				{
					key:    connectivity.exportedModalEntries[1].key
					mods:   strings.ToUpper(connectivity.exportedModalEntries[1].mods)
					layer:  connectivity.exportedModalEntries[1].layer
					label:  connectivity.exportedModalEntries[1].key
					action: "Exit the `\(connectivity.exportedModalEntries[1].layer)` modal layer."
					source: "compositor"
				},
			]
			notes: [
				"Press `Mod+s` to enter the Pinnacle `system` layer, then press one of the keys above.",
			]
		},
	]
	commandSections: [
		{
			id:      "rclone"
			heading: "rclone (one-way Drive mirror)"
			commands: [
				{
					command:     "rclone listremotes"
					description: "List configured rclone remotes (expected: `gdrive-kernel:`)."
					scope:       "host"
				},
				{
					command:     "rclone lsd gdrive-kernel:"
					description: "List top-level pillars on the scoped Drive remote (`kernel/`, `brains/`, `projects/`)."
					scope:       "host"
				},
				{
					command:     "rclone lsf gdrive-kernel:kernel/ --recursive"
					description: "List mirrored plain-text files under `kernel/` on Drive."
					scope:       "host"
				},
				{
					command:     "rclone cat --drive-skip-gdocs gdrive-kernel:kernel/CONTRACTS.sha256"
					description: "Read the mirrored `CONTRACTS.sha256` manifest from Drive."
					scope:       "host"
				},
				{
					command:     "just sync-drive-dry"
					description: "Preview the one-way Git -> Drive `rclone` mirror from `~/src/kernel` without modifying Drive."
					scope:       "kernel"
				},
				{
					command:     "just sync-drive"
					description: "Run `ci` and apply the fail-closed, rate-limited one-way Git -> Drive mirror from `~/src/kernel`."
					scope:       "kernel"
				},
				{
					command:     "just verify-drive-parity"
					description: "Verify SHA-256 parity between `CONTRACTS.sha256` and Drive mirrors from `~/src/kernel`."
					scope:       "kernel"
				},
			]
			notes: [
				"Mirror guardrails in `~/src/kernel/scripts/sync_drive.sh`: `--tpslimit 4 --tpslimit-burst 8 --drive-pacer-min-sleep 100ms --drive-pacer-burst 50 --fast-list --drive-skip-gdocs`. Drive-only pillars (`brains/`, `projects/`) are never modified.",
			]
		},
		{
			id:      "shared-drive"
			heading: "shared drive (`gdrive readonly`)"
			commands: [
				{
					command:     "gdrive readonly shared-drives"
					description: "List Google Shared Drives accessible to the signed-in account."
					scope:       "gdrive"
				},
				{
					command:     "gdrive readonly ls --max 50"
					description: "List root Drive files (bounded to 50 items; omit `--max` for unlimited)."
					scope:       "gdrive"
				},
				{
					command:     "gdrive readonly ls FOLDER_ID --max 50"
					description: "List items inside a Drive folder (bounded to 50 items)."
					scope:       "gdrive"
				},
				{
					command:     "gdrive readonly tree FOLDER_ID"
					description: "Display the recursive folder tree for a Drive folder."
					scope:       "gdrive"
				},
				{
					command:     "gdrive readonly search --name-contains \"QUERY\""
					description: "Search Drive files by name."
					scope:       "gdrive"
				},
				{
					command:     "gdrive readonly info FILE_ID"
					description: "Show metadata for a Drive file or folder."
					scope:       "gdrive"
				},
				{
					command:     "gdrive readonly url FILE_ID"
					description: "Print the web URL for a Drive file or folder."
					scope:       "gdrive"
				},
				{
					command:     "gdrive readonly export FILE_ID out.md --format md"
					description: "Export a Google Doc to Markdown (`pdf`, `docx`, `txt`, `md`, `html`)."
					scope:       "gdrive"
				},
				{
					command:     "gdrive readonly download FILE_ID --out path"
					description: "Download a file without converting it."
					scope:       "gdrive"
				},
				{
					command:     "gdrive readonly audit-permissions FOLDER_ID"
					description: "Recursively audit sharing permissions under a folder."
					scope:       "gdrive"
				},
				{
					command:     "gdrive readonly quota"
					description: "Show Drive storage quota usage."
					scope:       "gdrive"
				},
			]
			notes: [
				"Under `gdriveMode: \"readonly-only\"` (enforced by `agy-admin`), use `gdrive readonly` exclusively and do not run `gdrive mutate`.",
			]
		},
	]
}

_bindingModulesPresent: {
	for s in weztermBindings.sections {
		for b in s.binds if b.source == "config" && b.module != _|_ {
			(b.module): true & list.Contains(_weztermSet._relPaths, b.module)
		}
	}
}

renderedBindsDoc: string & #RenderBindsDoc(weztermBindings)
