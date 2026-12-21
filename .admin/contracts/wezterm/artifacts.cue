package wezterm

import "dotfiles.local/admin/.admin/contracts/foundation"

_weztermConfigContents: #"""
	local wezterm = require("wezterm") ---@type Wezterm
	local shell = require("modules.shell")
	local act = wezterm.action

	local config = wezterm.config_builder() ---@type Config

	config.font = wezterm.font("JetBrainsMono Nerd Font Mono")
	config.enable_wayland = true
	config.default_prog = shell.interactive_args()
	config.default_workspace = wezterm.home_dir

	config.use_fancy_tab_bar = false
	config.hide_tab_bar_if_only_one_tab = false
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
		return M.shell_cmd(
			"wezterm cli set-tab-title " .. string.format("%q", title) .. " >/dev/null 2>&1; exec " .. cmd
		)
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
		return string.format(
			"%s [w%d t%d p%d] %s%s",
			marker,
			win_id,
			tab_idx,
			mux_pane:pane_id(),
			summary,
			suffix
		)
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
	]
}

artifacts: [...foundation.#Artifact] & _weztermSet.artifacts
