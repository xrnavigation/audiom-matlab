#!/usr/bin/env bash
# Writes a line, with the time, whenever another window of X has the focus, and for each
# event of the focus in a window. Runs until it is stopped.
stamp() { while IFS= read -r line; do echo "XFOCUS $(date +%s%3N) $1 $line"; done; }
declare -A watched
last=''
while :; do
  now="$(timeout 5 xdotool getwindowfocus -f 2>/dev/null)"
  if [ "$now" != "$last" ]; then
    printf 'XFOCUS %s has the focus: 0x%x\n' "$(date +%s%3N)" "$now"
    last="$now"
  fi
  while read -r window title; do
    [ -n "${watched[$window]:-}" ] && continue
    watched[$window]=1
    echo "XFOCUS $(date +%s%3N) new window $window $title"
    stdbuf -oL xev -id "$window" -event focus 2>/dev/null | grep --line-buffered -A1 '^Focus' | stamp "$window" &
  done < <(timeout 5 xwininfo -root -tree 2>/dev/null | grep -o '0x[0-9a-f]* .*')
  sleep 0.02
done
