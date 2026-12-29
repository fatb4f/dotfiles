# Ensure fish inherits the systemd --user ssh-agent socket even before a fresh login.
if not set -q SSH_AUTH_SOCK; or test -z "$SSH_AUTH_SOCK"
	if set -q XDG_RUNTIME_DIR; and test -S "$XDG_RUNTIME_DIR/ssh-agent.socket"
		set -gx SSH_AUTH_SOCK "$XDG_RUNTIME_DIR/ssh-agent.socket"
	end
end
