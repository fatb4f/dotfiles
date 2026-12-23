# ~/.config/fish/conf.d/10-named-dirs.fish
status is-interactive; or return

set -g dl /tmp
set -g work "$HOME/src"

if set -q DOTS_SOURCE_DIR; and test -n "$DOTS_SOURCE_DIR"
	set -g dots "$DOTS_SOURCE_DIR"
	set -g hypr "$DOTS_SOURCE_DIR/private_dot_config/hypr"
	set -g fish "$DOTS_SOURCE_DIR/private_dot_config/fish"
	set -g units "$DOTS_SOURCE_DIR/private_dot_config/systemd/user"
	set -g nvim "$DOTS_SOURCE_DIR/private_dot_config/nvim"
	set -g lvim "$DOTS_SOURCE_DIR/private_dot_config/nvim/lua"
	set -g yazi "$DOTS_SOURCE_DIR/private_dot_config/yazi"
end
