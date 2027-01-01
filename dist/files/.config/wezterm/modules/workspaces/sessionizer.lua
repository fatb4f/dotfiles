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

local function dir_exists(path)
	if type(path) ~= "string" or path == "" then
		return false
	end
	local ok = pcall(wezterm.read_dir, path)
	return ok
end

local function load_sessions()
	local ok, model = pcall(projects.load)
	if not ok or type(model) ~= "table" then
		wezterm.log_error("sessionizer: failed to load project registry: " .. tostring(model))
		return {
			version = "workspace.projects.v4",
			sessions = {},
			sessions_by_workspace = {},
			order = {},
		}
	end
	return model
end

local function session_entries()
	local model = load_sessions()
	local entries = {}
	local seen_workspaces = {}

	for _, id in ipairs(model.order) do
		local session = model.sessions[id]
		if session and session.workspace then
			seen_workspaces[session.workspace] = true
			table.insert(entries, {
				id = session.workspace,
				label = string.format("Workspace: '%s'", home_relative(session.workspace)),
			})
		end
	end

	local ok, live_names = pcall(wezterm.mux.get_workspace_names)
	if ok and type(live_names) == "table" then
		for _, name in ipairs(live_names) do
			if not seen_workspaces[name] then
				seen_workspaces[name] = true
				table.insert(entries, {
					id = name,
					label = string.format("Live: '%s'", home_relative(name)),
				})
			end
		end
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

	local cwd = session.cwd
	if not dir_exists(cwd) then
		wezterm.log_error("sessionizer: missing cwd for " .. tostring(session.workspace) .. ": " .. tostring(cwd) .. "; falling back to ~")
		cwd = wezterm.home_dir
	end

	window:perform_action(
		wezterm.action.SwitchToWorkspace({
			name = session.workspace,
			spawn = {
				cwd = cwd,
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
