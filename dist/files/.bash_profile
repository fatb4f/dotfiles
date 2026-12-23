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

	for _entry in \
		"${XDG_DATA_BIN:-$HOME/.local/bin}" \
		"${TOOL_PATH_HOME:-${_xdg_data}/path}" \
		"${CARGO_HOME:-${_xdg_data}/cargo}/bin" \
		"$_gobin" \
		"${BUN_INSTALL:-$HOME/.cache/.bun}/bin" \
		"${npm_config_prefix:-${_xdg_data}/npm}/bin" \
		"${CODEX_BIN:-${_xdg_data}/codex/bin}"; do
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
			_out="${_out}\$"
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
			_line="${_line%$'\r'}"
			[[ "$_line" =~ ^[[:space:]]*($|#) ]] && continue
			case "$_line" in
				*=*) ;;
				*)
					if [[ $- == *i* ]]; then
						printf 'env-load: invalid line in %s\n' "$_env_file" >&2
					fi
					continue
					;;
			esac
			_name="${_line%%=*}"
			_raw="${_line#*=}"
			if [[ ! "$_name" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]; then
				if [[ $- == *i* ]]; then
					printf 'env-load: invalid variable name in %s\n' "$_env_file" >&2
				fi
				continue
			fi
			# shellcheck disable=SC2016
			case "$_raw" in
				*'$('*|*'`'*|*'${('*|*';'*|*"\\"*|*'"'*|*'%h'*|*'%u'*)
					if [[ $- == *i* ]]; then
						printf 'env-load: skipped unsafe assignment %s in %s\n' "$_name" "$_env_file" >&2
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
				printf 'env-load: skipped unsupported expansion %s in %s\n' "$_name" "$_env_file" >&2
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
