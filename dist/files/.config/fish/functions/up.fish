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
