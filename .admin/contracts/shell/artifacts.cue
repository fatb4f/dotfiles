package shell

import "dotfiles.local/admin/.admin/contracts/foundation"

_bashProfileContents: """
	# shellcheck shell=bash
	# ~/.bash_profile

	if [ -r "$HOME/.bashrc" ]; then
		# shellcheck source=/dev/null
		. "$HOME/.bashrc"
	fi

	_dotfiles_path_prepend() {
		local _xdg_data _gobin _entry _prefix=""
		_xdg_data="${XDG_DATA_HOME:-$HOME/.local/share}"
		_gobin="${GOBIN:-${_xdg_data}/go/bin}"
		GOBIN="$_gobin"
		export GOBIN

		for _entry in \\
			"${XDG_DATA_BIN:-$HOME/.local/bin}" \\
			"${TOOL_PATH_HOME:-${_xdg_data}/path}" \\
			"${CARGO_HOME:-${_xdg_data}/cargo}/bin" \\
			"$_gobin" \\
			"${BUN_INSTALL:-$HOME/.cache/.bun}/bin" \\
			"${npm_config_prefix:-${_xdg_data}/npm}/bin"; do
			[ -n "$_entry" ] || continue
			case ":${_prefix}:" in
				*":${_entry}:"*) continue ;;
			esac
			case ":${PATH-}:" in
				*":${_entry}:"*) continue ;;
			esac
			_prefix="${_prefix:+${_prefix}:}${_entry}"
		done

		if [ -n "$_prefix" ]; then
			PATH="${_prefix}${PATH:+:${PATH}}"
		fi
		export PATH
	}

	_dotfiles_env_expand() {
		local _src="$1"
		local _stop="$2"
		local _len=${#_src}
		local _out="" _ch _next _rest _var _op _vval _sub

		while [ "$_DOTFILES_ENV_POS" -lt "$_len" ]; do
			_ch="${_src:_DOTFILES_ENV_POS:1}"
			if [ "$_stop" = "1" ] && [ "$_ch" = "}" ]; then
				_DOTFILES_ENV_POS=$((_DOTFILES_ENV_POS + 1))
				_DOTFILES_ENV_OUT="$_out"
				return 0
			fi
			if [ "$_ch" != '$' ]; then
				_out="${_out}${_ch}"
				_DOTFILES_ENV_POS=$((_DOTFILES_ENV_POS + 1))
				continue
			fi

			_next="${_src:$((_DOTFILES_ENV_POS + 1)):1}"
			if [ "$_next" = "{" ]; then
				_DOTFILES_ENV_POS=$((_DOTFILES_ENV_POS + 2))
				_rest="${_src:_DOTFILES_ENV_POS}"
				if [[ ! "$_rest" =~ ^([A-Za-z_][A-Za-z0-9_]*) ]]; then
					return 2
				fi
				_var="${BASH_REMATCH[1]}"
				_DOTFILES_ENV_POS=$((_DOTFILES_ENV_POS + ${#_var}))
				_vval="${!_var-}"
				_op="${_src:_DOTFILES_ENV_POS:1}"
				if [ "$_op" = "}" ]; then
					_DOTFILES_ENV_POS=$((_DOTFILES_ENV_POS + 1))
					_out="${_out}${_vval}"
					continue
				fi
				_op="${_src:_DOTFILES_ENV_POS:2}"
				if [ "$_op" = ":-" ] || [ "$_op" = ":+" ]; then
					_DOTFILES_ENV_POS=$((_DOTFILES_ENV_POS + 2))
					_dotfiles_env_expand "$_src" 1 || return $?
					_sub="$_DOTFILES_ENV_OUT"
					if [ "$_op" = ":-" ]; then
						if [ -n "$_vval" ]; then
							_out="${_out}${_vval}"
						else
							_out="${_out}${_sub}"
						fi
					else
						if [ -n "$_vval" ]; then
							_out="${_out}${_sub}"
						fi
					fi
					continue
				fi
				return 2
			fi

			_rest="${_src:$((_DOTFILES_ENV_POS + 1))}"
			if [[ "$_rest" =~ ^([A-Za-z_][A-Za-z0-9_]*) ]]; then
				_var="${BASH_REMATCH[1]}"
				_DOTFILES_ENV_POS=$((_DOTFILES_ENV_POS + 1 + ${#_var}))
				_out="${_out}${!_var-}"
			else
				_out="${_out}\\$"
				_DOTFILES_ENV_POS=$((_DOTFILES_ENV_POS + 1))
			fi
		done

		if [ "$_stop" = "1" ]; then
			return 2
		fi
		_DOTFILES_ENV_OUT="$_out"
		return 0
	}

	_dotfiles_env_load_fallback() {
		local _env_dir _env_file _line _name _raw _val
		_env_dir="${XDG_CONFIG_HOME:-$HOME/.config}/environment.d"
		[ -d "$_env_dir" ] || return 0

		for _env_file in "$_env_dir"/*.conf; do
			[ -f "$_env_file" ] || continue
			while IFS= read -r _line || [ -n "$_line" ]; do
				_line="${_line%$'\\r'}"
				[[ "$_line" =~ ^[[:space:]]*($|#) ]] && continue
				case "$_line" in
					*=*) ;;
					*)
						if [[ $- == *i* ]]; then
							printf 'env-load: invalid line in %s\\n' "$_env_file" >&2
						fi
						continue
						;;
				esac
				_name="${_line%%=*}"
				_raw="${_line#*=}"
				if [[ ! "$_name" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]; then
					if [[ $- == *i* ]]; then
						printf 'env-load: invalid variable name in %s\\n' "$_env_file" >&2
					fi
					continue
				fi
				# shellcheck disable=SC2016
				case "$_raw" in
					*'$('*|*'`'*|*'${('*|*';'*|*"\\\\"*|*'"'*|*'%h'*|*'%u'*)
						if [[ $- == *i* ]]; then
							printf 'env-load: skipped unsafe assignment %s in %s\\n' "$_name" "$_env_file" >&2
						fi
						continue
						;;
				esac
				_DOTFILES_ENV_POS=0
				_DOTFILES_ENV_OUT=""
				if _dotfiles_env_expand "$_raw" 0; then
					_val="$_DOTFILES_ENV_OUT"
					export "${_name}=${_val}"
				elif [[ $- == *i* ]]; then
					printf 'env-load: skipped unsupported expansion %s in %s\\n' "$_name" "$_env_file" >&2
				fi
			done < "$_env_file"
		done
		unset _DOTFILES_ENV_POS _DOTFILES_ENV_OUT
	}

	if [ -z "${PASSAGE_AGE:-}" ] || [ -z "${APP2UNIT_SLICES:-}" ]; then
		_dotfiles_env_load_fallback
	fi

	_dotfiles_path_prepend
	unset -f _dotfiles_path_prepend _dotfiles_env_expand _dotfiles_env_load_fallback

	"""

_bashrcContents: """
	# shellcheck shell=bash
	# ~/.bashrc

	_dotfiles_path_prepend() {
		local _xdg_data _gobin _entry _prefix=""
		_xdg_data="${XDG_DATA_HOME:-$HOME/.local/share}"
		_gobin="${GOBIN:-${_xdg_data}/go/bin}"
		GOBIN="$_gobin"
		export GOBIN

		for _entry in \\
			"${XDG_DATA_BIN:-$HOME/.local/bin}" \\
			"${TOOL_PATH_HOME:-${_xdg_data}/path}" \\
			"${CARGO_HOME:-${_xdg_data}/cargo}/bin" \\
			"$_gobin" \\
			"${BUN_INSTALL:-$HOME/.cache/.bun}/bin" \\
			"${npm_config_prefix:-${_xdg_data}/npm}/bin"; do
			[ -n "$_entry" ] || continue
			case ":${_prefix}:" in
				*":${_entry}:"*) continue ;;
			esac
			case ":${PATH-}:" in
				*":${_entry}:"*) continue ;;
			esac
			_prefix="${_prefix:+${_prefix}:}${_entry}"
		done

		if [ -n "$_prefix" ]; then
			PATH="${_prefix}${PATH:+:${PATH}}"
		fi
		export PATH
	}

	_dotfiles_path_prepend
	unset -f _dotfiles_path_prepend

	[ -z "${PS1:-}" ] && return

	alias ls='ls --color=auto'
	alias grep='grep --color=auto'
	PS1='[\\u@\\h \\W]\\$ '

	"""

_fishEnvContents: #"""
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

		set -l entries \
			"$xdg_bin" \
			"$tool_path" \
			"$cargo_home/bin" \
			"$gobin" \
			"$bun_install/bin" \
			"$npm_prefix/bin"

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

	"""#

_fishNamedDirsContents: """
	# ~/.config/fish/conf.d/10-named-dirs.fish
	status is-interactive; or return

	set -g dl /tmp
	set -g work "$HOME/src"

	if set -q DOTS_SOURCE_DIR; and test -n "$DOTS_SOURCE_DIR"
		set -g dots "$DOTS_SOURCE_DIR"
	else
		set -g dots "$HOME/src/dotfiles"
	end

	set -g contracts "$dots/.admin/contracts"
	set -g editors "$dots/editors"
	set -g nvim "$dots/editors/nvim"
	set -g lvim "$dots/editors/nvim/lua"
	set -g helix "$dots/editors/helix"

	"""

_envSshAgentContents: """
	SSH_AUTH_SOCK=${SSH_AUTH_SOCK:-${XDG_RUNTIME_DIR}/ssh-agent.socket}

	"""

_envGoMemoryContents: """
	GOTMPDIR=${GOTMPDIR:-${XDG_CACHE_HOME}/go-tmp}
	GOMEMLIMIT=${GOMEMLIMIT:-2GiB}

	"""

_fishSshAgentContents: """
	# Ensure fish inherits the systemd --user ssh-agent socket even before a fresh login.
	if not set -q SSH_AUTH_SOCK; or test -z "$SSH_AUTH_SOCK"
		if set -q XDG_RUNTIME_DIR; and test -S "$XDG_RUNTIME_DIR/ssh-agent.socket"
			set -gx SSH_AUTH_SOCK "$XDG_RUNTIME_DIR/ssh-agent.socket"
		end
	end

	"""

_fishConfigContents: """
	# ~/.config/fish/config.fish
	status is-interactive; or return

	fish_vi_key_bindings

	if command -q direnv
		direnv hook fish | source
	end

	if command -q zoxide
		if not set -q _ZO_DATA_DIR; or test -z "$_ZO_DATA_DIR"
			set -l xdg_state "$HOME/.local/state"
			if set -q XDG_STATE_HOME; and test -n "$XDG_STATE_HOME"
				set xdg_state "$XDG_STATE_HOME"
			end
			set -gx _ZO_DATA_DIR "$xdg_state/zoxide"
		end
		set -gx _ZO_FZF_OPTS "--height=45% --min-height=15 --layout=reverse --border=rounded --info=inline --prompt=zi❯ --pointer=▶ --marker=✓ --scheme=path"
		zoxide init fish | source
	end

	"""

_fishBrContents: """
	# ~/.config/fish/functions/br.fish
	function br --wraps=broot --description "Launch broot and apply its output command"
		set -l cmd_file (mktemp); or return 1
		if command broot --outcmd "$cmd_file" $argv
			source "$cmd_file"
			command rm -f -- "$cmd_file"
		else
			set -l code $status
			command rm -f -- "$cmd_file"
			return $code
		end
	end

	"""

_fishLaContents: """
	# ~/.config/fish/functions/la.fish
	function la --description "List directory tree with eza"
		set -l level 1
		set -l target .
		if test (count $argv) -ge 1
			set level $argv[1]
		end
		if test (count $argv) -ge 2
			set target $argv[2]
		end

		if not string match -qr '^[0-9]+$' -- "$level"
			echo "usage: la [depth] [path]" >&2
			return 2
		end

		if command -q eza
			command eza -T -a -L "$level" --group-directories-first --icons=auto -- "$target"
		else
			echo "la: eza not found" >&2
			return 127
		end
	end

	"""

_fishUpContents: """
	# ~/.config/fish/functions/up.fish
	function up --description "Move up N parent directories"
		set -l n 1
		if test (count $argv) -ge 1
			set n $argv[1]
		end

		if not string match -qr '^[0-9]+$' -- "$n"
			echo "usage: up [levels]" >&2
			return 2
		end

		set -l dest .
		for _i in (seq 1 $n)
			set dest "../$dest"
		end

		builtin cd -- "$dest"
	end

	"""

_fishYContents: """
	# ~/.config/fish/functions/y.fish
	function y --description "Run yazi and cd to its last directory"
		set -l tmp (mktemp -t "yazi-cwd.XXXXXX"); or return 1
		command yazi $argv --cwd-file="$tmp"
		set -l code $status
		if test -f "$tmp"
			set -l cwd (command cat -- "$tmp" | string collect)
			set cwd (string replace -r '\\n$' '' -- "$cwd")
			if test -n "$cwd"; and test "$cwd" != "$PWD"; and test -d "$cwd"
				builtin cd -- "$cwd"
			end
		end
		command rm -f -- "$tmp"
		return $code
	end

	"""

_fishPromptContents: """
	# ~/.config/fish/functions/fish_prompt.fish
	function fish_prompt --description "Minimal prompt with VCS status"
		set -l last_status $status
		set -l suffix '❯'
		if functions -q fish_is_root_user; and fish_is_root_user
			set suffix '#'
		end

		set_color blue
		printf '%s' (prompt_pwd)
		set_color normal

		set -l vcs (fish_vcs_prompt)
		if test -n "$vcs"
			set_color brblack
			printf '%s' "$vcs"
			set_color normal
		end

		if test $last_status -ne 0
			set_color red
		else
			set_color green
		end
		printf ' %s ' "$suffix"
		set_color normal
	end

	"""

_fishRightPromptContents: """
	# ~/.config/fish/functions/fish_right_prompt.fish
	function fish_right_prompt --description "Minimal command duration prompt"
		if set -q CMD_DURATION; and test "$CMD_DURATION" -ge 1000
			set -l total_s (math -s0 "$CMD_DURATION / 1000")
			set -l mins (math -s0 "$total_s / 60")
			set -l secs (math -s0 "$total_s % 60")
			set_color brblack
			if test $mins -gt 0
				printf '%dm %ds' $mins $secs
			else
				set -l dur (math -s2 "$CMD_DURATION / 1000")
				printf '%ss' $dur
			end
			set_color normal
		end
	end

	"""

_shellSet: #ShellArtifactSet & {
	artifacts: [
		{
			id:       "bash-profile"
			owner:    "shell"
			relPath:  ".bash_profile"
			kind:     "file"
			mode:     "0644"
			contents: _bashProfileContents
		},
		{
			id:       "bashrc"
			owner:    "shell"
			relPath:  ".bashrc"
			kind:     "file"
			mode:     "0644"
			contents: _bashrcContents
		},
		{
			id:       "fish-conf-env"
			owner:    "shell"
			relPath:  ".config/fish/conf.d/00-env.fish"
			kind:     "file"
			mode:     "0644"
			contents: _fishEnvContents
		},
		{
			id:       "fish-conf-named-dirs"
			owner:    "shell"
			relPath:  ".config/fish/conf.d/10-named-dirs.fish"
			kind:     "file"
			mode:     "0644"
			contents: _fishNamedDirsContents
		},
		{
			id:       "env-ssh-agent"
			owner:    "shell"
			relPath:  ".config/environment.d/15_ssh_agent.conf"
			kind:     "file"
			mode:     "0644"
			contents: _envSshAgentContents
		},
		{
			id:       "env-go-memory"
			owner:    "shell"
			relPath:  ".config/environment.d/25_go_memory.conf"
			kind:     "file"
			mode:     "0644"
			contents: _envGoMemoryContents
		},
		{
			id:       "fish-conf-ssh-agent"
			owner:    "shell"
			relPath:  ".config/fish/conf.d/15-ssh-agent.fish"
			kind:     "file"
			mode:     "0644"
			contents: _fishSshAgentContents
		},
		{
			id:       "fish-config"
			owner:    "shell"
			relPath:  ".config/fish/config.fish"
			kind:     "file"
			mode:     "0644"
			contents: _fishConfigContents
		},
		{
			id:       "fish-fn-br"
			owner:    "shell"
			relPath:  ".config/fish/functions/br.fish"
			kind:     "file"
			mode:     "0644"
			contents: _fishBrContents
		},
		{
			id:       "fish-fn-la"
			owner:    "shell"
			relPath:  ".config/fish/functions/la.fish"
			kind:     "file"
			mode:     "0644"
			contents: _fishLaContents
		},
		{
			id:       "fish-fn-up"
			owner:    "shell"
			relPath:  ".config/fish/functions/up.fish"
			kind:     "file"
			mode:     "0644"
			contents: _fishUpContents
		},
		{
			id:       "fish-fn-y"
			owner:    "shell"
			relPath:  ".config/fish/functions/y.fish"
			kind:     "file"
			mode:     "0644"
			contents: _fishYContents
		},
		{
			id:       "fish-fn-prompt"
			owner:    "shell"
			relPath:  ".config/fish/functions/fish_prompt.fish"
			kind:     "file"
			mode:     "0644"
			contents: _fishPromptContents
		},
		{
			id:       "fish-fn-right-prompt"
			owner:    "shell"
			relPath:  ".config/fish/functions/fish_right_prompt.fish"
			kind:     "file"
			mode:     "0644"
			contents: _fishRightPromptContents
		},
	]
}

artifacts: [...foundation.#Artifact] & _shellSet.artifacts
