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
