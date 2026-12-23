# shellcheck shell=bash
# ~/.bashrc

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

_dotfiles_path_prepend
unset -f _dotfiles_path_prepend

[ -z "${PS1:-}" ] && return

alias ls='ls --color=auto'
alias grep='grep --color=auto'
PS1='[\u@\h \W]\$ '
