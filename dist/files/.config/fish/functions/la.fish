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
