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
