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
