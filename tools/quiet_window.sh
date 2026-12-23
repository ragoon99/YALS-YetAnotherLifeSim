#!/usr/bin/env bash
# Runs a command whose windows open on Hyprland workspace 3 without taking the focus, so test
# windows (drawn even while hidden) never cover what is on screen. Waits for it, prints its output, returns its exit code.
#   tools/quiet_window.sh <command> [args...]
set -u
WORKSPACE=3
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
{
	echo '#!/usr/bin/env bash'
	export -p | grep -v ' HL_[A-Z_]*='  # Hyprland matches its rules by its own token
	printf 'cd %q\n' "$PWD"
	printf 'echo $$ > %q\n' "$dir/pid"
	printf '%q ' "$@"
	printf '> %q 2>&1 < /dev/null\n' "$dir/out"
	printf 'echo $? > %q\n' "$dir/code.tmp"
	printf 'mv %q %q\n' "$dir/code.tmp" "$dir/code"
} > "$dir/run.sh"
stop() {
	[ -s "$dir/pid" ] && pkill -TERM -P "$(cat "$dir/pid")"
	exit 143
}
trap stop TERM INT
reply=$(hyprctl eval "hl.exec_cmd([[bash $dir/run.sh]], { workspace = \"$WORKSPACE silent\", no_initial_focus = true, render_unfocused = true, suppress_event = \"activate activatefocus fullscreen\" })")
if [ "$reply" != ok ]; then
	echo "quiet_window: Hyprland said: $reply" >&2
	exit 1
fi
while [ ! -e "$dir/code" ]; do sleep 0.2; done
cat "$dir/out"
exit "$(cat "$dir/code")"
