# ~/.config/fish/conf.d/00-env.fish
# Pure-Fish environment resolver without dynamic code execution.

function __dotfiles_env_hotpath
	set -l xdg_state "$HOME/.local/state"
	if set -q XDG_STATE_HOME; and test -n "$XDG_STATE_HOME"
		set xdg_state "$XDG_STATE_HOME"
	end
	set -l expected_root "$xdg_state/dotfiles/env"
	set -q DOTFILES_ENV_SBOM_ROOT; and test "$DOTFILES_ENV_SBOM_ROOT" = "$expected_root"
end

function __dotfiles_env_var_value --argument-names var_name
	if set -q $var_name
		string join -- : $$var_name
	else
		printf '%s' ""
	end
end

function __dotfiles_env_expand_expr --argument-names src stop_at_brace
	set -l len (string length -- "$src")
	set -l out ""

	while test $__dotfiles_env_pos -le $len
		set -l rest (string sub -s $__dotfiles_env_pos -- "$src")
		set -l ch (string sub -l 1 -- "$rest")

		if test "$stop_at_brace" = 1; and test "$ch" = "}"
			set -g __dotfiles_env_pos (math $__dotfiles_env_pos + 1)
			set -g __dotfiles_env_val "$out"
			return 0
		end

		if test "$ch" = '$'
			set -l next (string sub -s 2 -l 1 -- "$rest")
			if test "$next" = "{"
				set -g __dotfiles_env_pos (math $__dotfiles_env_pos + 2)
				set -l expr_rest (string sub -s $__dotfiles_env_pos -- "$src")
				set -l var_match (string match -r '^[A-Za-z_][A-Za-z0-9_]*' -- "$expr_rest")
				if test -z "$var_match"
					return 2
				end
				set -l var_name $var_match[1]
				set -l var_len (string length -- "$var_name")
				set -g __dotfiles_env_pos (math $__dotfiles_env_pos + $var_len)
				set -l vval (__dotfiles_env_var_value "$var_name")

				set -l op1 (string sub -s $__dotfiles_env_pos -l 1 -- "$src")
				if test "$op1" = "}"
					set -g __dotfiles_env_pos (math $__dotfiles_env_pos + 1)
					set out "$out$vval"
					continue
				end

				set -l op2 (string sub -s $__dotfiles_env_pos -l 2 -- "$src")
				if test "$op2" = ":-"; or test "$op2" = ":+"
					set -g __dotfiles_env_pos (math $__dotfiles_env_pos + 2)
					__dotfiles_env_expand_expr "$src" 1; or return $status
					set -l sub "$__dotfiles_env_val"
					if test "$op2" = ":-"
						if test -n "$vval"
							set out "$out$vval"
						else
							set out "$out$sub"
						end
					else
						if test -n "$vval"
							set out "$out$sub"
						end
					end
					continue
				end
				return 2
			end

			set -l bare_rest (string sub -s 2 -- "$rest")
			set -l bare_match (string match -r '^[A-Za-z_][A-Za-z0-9_]*' -- "$bare_rest")
			if test -n "$bare_match"
				set -l var_name $bare_match[1]
				set -l var_len (string length -- "$var_name")
				set -g __dotfiles_env_pos (math $__dotfiles_env_pos + 1 + $var_len)
				set -l vval (__dotfiles_env_var_value "$var_name")
				set out "$out$vval"
			else
				set out "$out"'$'
				set -g __dotfiles_env_pos (math $__dotfiles_env_pos + 1)
			end
			continue
		end

		set -l chunk
		if test "$stop_at_brace" = 1
			set chunk (string match -r '^[^$}]+' -- "$rest")
		else
			set chunk (string match -r '^[^$]+' -- "$rest")
		end
		if test -n "$chunk"
			set out "$out$chunk[1]"
			set -l chunk_len (string length -- "$chunk[1]")
			set -g __dotfiles_env_pos (math $__dotfiles_env_pos + $chunk_len)
		else
			set out "$out$ch"
			set -g __dotfiles_env_pos (math $__dotfiles_env_pos + 1)
		end
	end

	if test "$stop_at_brace" = 1
		return 2
	end
	set -g __dotfiles_env_val "$out"
	return 0
end

function __dotfiles_env_parse
	set -l xdg_config "$HOME/.config"
	if set -q XDG_CONFIG_HOME; and test -n "$XDG_CONFIG_HOME"
		set xdg_config "$XDG_CONFIG_HOME"
	end
	set -l env_dir "$xdg_config/environment.d"
	test -d "$env_dir"; or return 1

	set -l env_files (path filter -f -- "$env_dir"/*.conf)
	if test (count $env_files) -eq 0
		return 1
	end
	set env_files (path sort -- $env_files)

	for env_file in $env_files
		set -l line ""
		while read -l -L line; or test -n "$line"
			set line (string replace -r '\r$' '' -- "$line")
			if string match -qr '^[[:space:]]*($|#)' -- "$line"
				set line ""
				continue
			end

			if not string match -q '*=*' -- "$line"
				echo "env_parse: invalid line in $env_file: $line" >&2
				return 2
			end

			set -l name (string replace -r '=.*$' '' -- "$line")
			set -l raw (string replace -r '^[^=]*=' '' -- "$line")

			if not string match -qr '^[A-Za-z_][A-Za-z0-9_]*$' -- "$name"
				echo "env_parse: invalid variable name in $env_file: $name" >&2
				return 2
			end

			if string match -q '*$(*' -- "$raw"
				or string match -q '*`*' -- "$raw"
				or string match -q '*${(*' -- "$raw"
				or string match -q '*;*' -- "$raw"
				or string match -qr '\\\\' -- "$raw"
				or string match -q '*"*' -- "$raw"
				or string match -q '*%h*' -- "$raw"
				or string match -q '*%u*' -- "$raw"
				echo "env_parse: unsupported syntax for $name in $env_file" >&2
				return 2
			end

			set -g __dotfiles_env_pos 1
			set -g __dotfiles_env_val ""
			if not __dotfiles_env_expand_expr "$raw" 0
				set -e __dotfiles_env_pos __dotfiles_env_val
				echo "env_parse: unsupported expansion for $name in $env_file" >&2
				return 2
			end
			set -l value "$__dotfiles_env_val"
			set -e __dotfiles_env_pos __dotfiles_env_val

			if test "$name" = PATH
				set -gx PATH (string split -- : "$value")
			else
				set -gx -- "$name" "$value"
			end

			if not contains -- "$name" $__dotfiles_env_import_vars
				set -ga __dotfiles_env_import_vars "$name"
			end
			set line ""
		end <"$env_file"
	end

	return 0
end

function __dotfiles_env_path
	set -l xdg_data "$HOME/.local/share"
	if set -q XDG_DATA_HOME; and test -n "$XDG_DATA_HOME"
		set xdg_data "$XDG_DATA_HOME"
	end

	set -l gobin "$xdg_data/go/bin"
	if set -q GOBIN; and test -n "$GOBIN"
		set gobin "$GOBIN"
	end
	set -gx GOBIN "$gobin"

	set -l xdg_bin "$HOME/.local/bin"
	if set -q XDG_DATA_BIN; and test -n "$XDG_DATA_BIN"
		set xdg_bin "$XDG_DATA_BIN"
	end
	set -l tool_path "$xdg_data/path"
	if set -q TOOL_PATH_HOME; and test -n "$TOOL_PATH_HOME"
		set tool_path "$TOOL_PATH_HOME"
	end
	set -l cargo_home "$xdg_data/cargo"
	if set -q CARGO_HOME; and test -n "$CARGO_HOME"
		set cargo_home "$CARGO_HOME"
	end
	set -l bun_install "$HOME/.cache/.bun"
	if set -q BUN_INSTALL; and test -n "$BUN_INSTALL"
		set bun_install "$BUN_INSTALL"
	end
	set -l npm_prefix "$xdg_data/npm"
	if set -q npm_config_prefix; and test -n "$npm_config_prefix"
		set npm_prefix "$npm_config_prefix"
	end
	set -l codex_bin "$xdg_data/codex/bin"
	if set -q CODEX_BIN; and test -n "$CODEX_BIN"
		set codex_bin "$CODEX_BIN"
	end

	set -l entries \
		"$xdg_bin" \
		"$tool_path" \
		"$cargo_home/bin" \
		"$gobin" \
		"$bun_install/bin" \
		"$npm_prefix/bin" \
		"$codex_bin"

	set -l prefix
	for entry in $entries
		test -n "$entry"; or continue
		if contains -- "$entry" $prefix
			continue
		end
		if contains -- "$entry" $PATH
			continue
		end
		set -a prefix "$entry"
	end

	if test (count $prefix) -gt 0
		set -gx PATH $prefix $PATH
	end

	if not contains -- PATH $__dotfiles_env_import_vars
		set -ga __dotfiles_env_import_vars PATH
	end
	if not contains -- GOBIN $__dotfiles_env_import_vars
		set -ga __dotfiles_env_import_vars GOBIN
	end
end

function __dotfiles_env_import
	test (count $__dotfiles_env_import_vars) -gt 0; or return 0
	command -q dbus-update-activation-environment; or return 0
	set -q DBUS_SESSION_BUS_ADDRESS; and test -n "$DBUS_SESSION_BUS_ADDRESS"; or return 0
	dbus-update-activation-environment --systemd $__dotfiles_env_import_vars >/dev/null 2>&1; or true
end

function __dotfiles_env_load
	set -g __dotfiles_env_import_vars

	if __dotfiles_env_hotpath
		__dotfiles_env_path
		set -e __dotfiles_env_import_vars
		return 0
	end

	__dotfiles_env_parse
	set -l rc $status
	if test $rc -eq 0
		__dotfiles_env_path
		__dotfiles_env_import
		set -e __dotfiles_env_import_vars
		return 0
	end

	set -e __dotfiles_env_import_vars
	return $rc
end

__dotfiles_env_load
set -l __dotfiles_env_rc $status
functions -e \
	__dotfiles_env_hotpath \
	__dotfiles_env_var_value \
	__dotfiles_env_expand_expr \
	__dotfiles_env_parse \
	__dotfiles_env_path \
	__dotfiles_env_import \
	__dotfiles_env_load
if test $__dotfiles_env_rc -ne 0
	set -e __dotfiles_env_rc
	false
else
	set -e __dotfiles_env_rc
end
