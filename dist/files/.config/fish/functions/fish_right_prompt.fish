# ~/.config/fish/functions/fish_right_prompt.fish
function fish_right_prompt --description "Minimal command duration prompt"
	if set -q CMD_DURATION; and test "$CMD_DURATION" -ge 1000
		set -l total_s (math -s0 "$CMD_DURATION / 1000")
		set -l mins (math -s0 "$total_s / 60")
		set -l secs (math -s0 "$total_s % 60")
		set_color brblack
		if test $mins -gt 0
			printf '%dm %ds' $mins $secs
		else
			set -l dur (math -s2 "$CMD_DURATION / 1000")
			printf '%ss' $dur
		end
		set_color normal
	end
end
