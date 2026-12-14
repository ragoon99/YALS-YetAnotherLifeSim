#!/usr/bin/env bash
# Watches the Android emulator with a screenshot every INTERVAL seconds and shuts it down
# once the screen has not changed for IDLE_LIMIT seconds, so it never sits idle for hours.
# The status bar (clock) is ignored when comparing.
#   tools/emu_watchdog.sh [interval=60] [idle_limit=600] [shots_dir=/tmp/yals_emu_shots]
set -u
INTERVAL=${1:-60}
IDLE_LIMIT=${2:-600}
SHOTS=${3:-/tmp/yals_emu_shots}
ADB=${ADB:-$HOME/Android/platform-tools/adb}
STATUS_ROWS=160  # rows of the status bar to skip (1080x2400 at 420 dpi)

mkdir -p "$SHOTS"
last_hash=""
idle=0
while "$ADB" get-state >/dev/null 2>&1; do
	stamp=$(date +%H%M%S)
	raw="$SHOTS/raw.bin"
	"$ADB" exec-out screencap > "$raw" 2>/dev/null || break
	width=$(od -An -tu4 -N4 "$raw" | tr -d ' ')
	hash=$(tail -c +$((16 + width * 4 * STATUS_ROWS + 1)) "$raw" | md5sum | cut -d' ' -f1)
	"$ADB" exec-out screencap -p > "$SHOTS/shot_$stamp.png" 2>/dev/null
	ls -1t "$SHOTS"/shot_*.png 2>/dev/null | tail -n +11 | xargs -r rm -f  # keep the last 10
	if [ "$hash" = "$last_hash" ]; then
		idle=$((idle + INTERVAL))
	else
		idle=0
		last_hash=$hash
	fi
	echo "$stamp idle ${idle}s"
	if [ "$idle" -ge "$IDLE_LIMIT" ]; then
		echo "$stamp screen unchanged for ${idle}s: shutting the emulator down"
		"$ADB" emu kill
		break
	fi
	sleep "$INTERVAL"
done
echo "watchdog stopped"
