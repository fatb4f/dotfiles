# ~/.config/fish/functions/y.fish
function y --description "Run yazi and cd to its last directory"
	set -l tmp (mktemp -t "yazi-cwd.XXXXXX"); or return 1
	command yazi $argv --cwd-file="$tmp"
	set -l code $status
	if test -f "$tmp"
		set -l cwd (command cat -- "$tmp" | string collect)
		set cwd (string replace -r '\n$' '' -- "$cwd")
		if test -n "$cwd"; and test "$cwd" != "$PWD"; and test -d "$cwd"
			builtin cd -- "$cwd"
		end
	end
	command rm -f -- "$tmp"
	return $code
end
