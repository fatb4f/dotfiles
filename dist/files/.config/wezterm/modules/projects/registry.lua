local wezterm = require("wezterm")

local DEFAULT_LEDGER_ROOT = "~/.local/share/external-observer/ledger"
local DEFAULT_WORKSPACE_PREFIX = "obs:"

local function config_home()
	return os.getenv("XDG_CONFIG_HOME") or wezterm.home_dir .. "/.config"
end

local function trim(value)
	return value:match("^%s*(.-)%s*$")
end

local function expand_home(path)
	if type(path) ~= "string" or path == "" then
		return nil
	end

	if path == "~" then
		return wezterm.home_dir
	end

	if path:sub(1, 2) == "~/" then
		return wezterm.home_dir .. path:sub(2)
	end

	if path:sub(1, 1) == "/" then
		return path
	end

	wezterm.log_error("projects.registry: invalid path " .. tostring(path) .. "; expected ~, ~/..., or an absolute path")
	return nil
end

local function normalize_path(path)
	if path and path ~= "/" then
		path = path:gsub("/+$", "")
	end

	return path
end

local function basename(path)
	if type(path) ~= "string" then
		return nil
	end
	return path:match("([^/]+)$")
end

local function dir_exists(path)
	if type(path) ~= "string" or path == "" then
		return false
	end
	local ok = pcall(wezterm.read_dir, path)
	return ok
end

local function read_file(path)
	local ok, content = pcall(function()
		local file, err = io.open(path, "r")
		if not file then
			return nil, err
		end
		local data = file:read("*a")
		file:close()
		return data
	end)
	if not ok then
		wezterm.log_error("projects.registry: error reading " .. tostring(path) .. ": " .. tostring(content))
		return nil
	end
	return content
end

local function seed_paths()
	local seed_path = config_home() .. "/projects.seed"
	local content = read_file(seed_path)
	if not content then
		wezterm.log_error("projects.registry: unable to read project seed " .. seed_path)
		return {}
	end

	local paths = {}
	for line in (content .. "\n"):gmatch("([^\r\n]*)\r?\n") do
		local raw = trim(line)
		if raw ~= "" and raw:sub(1, 1) ~= "#" then
			local expanded = normalize_path(expand_home(raw))
			if expanded then
				table.insert(paths, expanded)
			end
		end
	end

	return paths
end

local function session_for_path(path)
	local is_home = path == wezterm.home_dir
	local id = is_home and "home" or basename(path)

	if not id or id == "" then
		wezterm.log_error("projects.registry: invalid project seed path: " .. tostring(path))
		return nil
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
			TERM_PROJECT_KIND = "project",
			TERM_PROJECT_ROOT = path,
			TERM_PROJECT_CWD = path,
			TERM_EDITOR = "nvim",
		},
	}
end

local function resolve_repo_path(repo_path, repo_root_base)
	if type(repo_path) ~= "string" or repo_path == "" then
		return nil
	end
	if repo_path:sub(1, 2) == "~/" or repo_path:sub(1, 1) == "/" then
		return normalize_path(expand_home(repo_path))
	end
	local base = normalize_path(expand_home(repo_root_base or "~/src"))
	if not base then
		return nil
	end
	if repo_path:sub(1, 4) == "src/" and basename(base) == "src" then
		return normalize_path(wezterm.home_dir .. "/" .. repo_path)
	end
	return normalize_path(base .. "/" .. repo_path)
end

local function load_workspace_bindings()
	local bindings_path = config_home() .. "/workspace-bindings.json"
	local content = read_file(bindings_path)
	if not content or content == "" then
		return nil
	end

	local ok, parsed = pcall(wezterm.json_parse, content)
	if not ok or type(parsed) ~= "table" then
		wezterm.log_error("projects.registry: invalid JSON in " .. bindings_path .. ": " .. tostring(parsed))
		return nil
	end
	if parsed.schema_version ~= "brain.workspace_manifest.v1" then
		wezterm.log_error("projects.registry: ignoring " .. bindings_path .. " with unexpected schema_version: " .. tostring(parsed.schema_version))
		return nil
	end
	return parsed
end

local function register_session(model, session)
	if not session then
		return false
	end
	if model.sessions[session.id] then
		wezterm.log_error("projects.registry: duplicate session id: " .. tostring(session.id))
		return false
	end
	if model.sessions_by_workspace[session.workspace] then
		wezterm.log_error("projects.registry: duplicate workspace name: " .. tostring(session.workspace))
		return false
	end
	model.sessions[session.id] = session
	model.sessions_by_workspace[session.workspace] = session
	table.insert(model.order, session.id)
	return true
end

local function apply_workspace_bindings(model, sessions_by_root)
	local manifest = load_workspace_bindings()
	if not manifest or type(manifest.bindings) ~= "table" then
		return
	end

	local topo = type(manifest.topology) == "table" and manifest.topology or {}
	local default_prefix = type(topo.workspace_prefix) == "string" and topo.workspace_prefix or DEFAULT_WORKSPACE_PREFIX
	local default_ledger = normalize_path(expand_home(topo.ledger_stage_root or DEFAULT_LEDGER_ROOT))
	local repo_root_base = type(topo.repo_root_base) == "string" and topo.repo_root_base or "~/src"

	for _, binding in ipairs(manifest.bindings) do
		if type(binding) == "table" and type(binding.project) == "string" and binding.project ~= "" then
			local btopo = type(binding.topology) == "table" and binding.topology or {}
			local prefix = type(btopo.workspace_prefix) == "string" and btopo.workspace_prefix or default_prefix
			local ledger_root = normalize_path(expand_home(btopo.ledger_stage_root or topo.ledger_stage_root or DEFAULT_LEDGER_ROOT)) or default_ledger
			local brain_uri = type(binding.shared_brain_uri) == "string" and binding.shared_brain_uri or nil

			if type(binding.repos) == "table" then
				for _, repo in ipairs(binding.repos) do
					if type(repo) == "table" then
						local repo_path = resolve_repo_path(repo.path, repo_root_base)
						local session = repo_path and sessions_by_root[repo_path] or nil
						if session then
							session.env.TERM_OBSERVER_PROJECT = binding.project
							if brain_uri then
								session.env.TERM_SHARED_BRAIN_URI = brain_uri
							end
							if ledger_root then
								session.env.TERM_BRAIN_LEDGER = ledger_root
							end
						end
					end
				end
			end

			if ledger_root then
				local obs_ws = prefix .. binding.project
				local obs_cwd = dir_exists(ledger_root) and ledger_root or wezterm.home_dir
				local env = {
					TERM_PROJECT_ID = obs_ws,
					TERM_PROJECT_KIND = "observer-project",
					TERM_PROJECT_ROOT = ledger_root,
					TERM_PROJECT_CWD = obs_cwd,
					TERM_OBSERVER_PROJECT = binding.project,
					TERM_BRAIN_LEDGER = ledger_root,
					TERM_EDITOR = "nvim",
				}
				if brain_uri then
					env.TERM_SHARED_BRAIN_URI = brain_uri
				end
				register_session(model, {
					id = obs_ws,
					label = obs_ws,
					kind = "observer-project",
					root = ledger_root,
					workspace = obs_ws,
					cwd = obs_cwd,
					editor = "nvim",
					env = env,
				})
			end
		end
	end
end

local function load()
	local model = {
		version = "workspace.projects.v4",
		sessions = {},
		sessions_by_workspace = {},
		order = {},
	}
	local roots = {}
	local sessions_by_root = {}

	for _, path in ipairs(seed_paths()) do
		if roots[path] then
			wezterm.log_error("projects.registry: duplicate project seed path: " .. path)
		else
			local session = session_for_path(path)
			if register_session(model, session) then
				roots[path] = true
				sessions_by_root[path] = session
			end
		end
	end

	apply_workspace_bindings(model, sessions_by_root)
	return model
end

return { load = load }
