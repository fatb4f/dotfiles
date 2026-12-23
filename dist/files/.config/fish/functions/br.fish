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
