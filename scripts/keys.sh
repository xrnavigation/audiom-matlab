#!/usr/bin/env bash
# Tells which window of a figure takes keys, and what each one hears.
#   keys.sh listen <title> <folder>  listens to the figure's window and those inside it
#   keys.sh where <title>  says where the focus is: page, figure, gtk (the 1x1 window that
#     GTK gives the focus to), or elsewhere
#   keys.sh away <title>  goes to a window of another program and back, by the window manager
set -uo pipefail

# The figure's window, then the first one inside it that is as large, and so on.
windows() {
  local window found=""
  # The window manager's list: a window manager can give its own frame the same name.
  for window in $(xprop -root _NET_CLIENT_LIST | grep -oE '0x[0-9a-f]+'); do
    [[ "$(xprop -id "$window" WM_NAME)" == *"\"$1\""* ]] && found=$window
  done
  while [ -n "$found" ]; do
    echo "$found"
    found=$(xwininfo -id "$found" -children | awk '/^ +0x/ && !/ (1x1|10x10)\+/ && !seen {print $1; seen = 1}')
  done
}

case "$1" in
  listen)
    for window in $(windows "$2"); do
      nohup stdbuf -oL xev -id "$window" -event focus -event keyboard > "$3/$window.txt" 2>&1 < /dev/null &
    done
    ;;
  where)
    mapfile -t all < <(windows "$2")
    focused=$(printf '0x%x' "$(xdotool getwindowfocus -f)")
    if [ "$focused" = "${all[-1]:-}" ] && [ "${#all[@]}" -gt 1 ]; then echo "page"
    elif [ "$focused" = "${all[0]:-}" ]; then echo "figure"
    elif xwininfo -id "${all[0]:-0}" -children | grep "$focused " | grep -q ' 1x1+'; then echo "gtk"
    else echo "elsewhere"
    fi
    ;;
  away)
    mapfile -t all < <(windows "$2")
    nohup xmessage -title Other other > /dev/null 2>&1 < /dev/null &
    timeout 10 xdotool search --sync --onlyvisible --name '^Other$' > /dev/null
    mapfile -t other < <(windows Other)
    timeout 10 xdotool windowactivate --sync "${other[0]}"
    timeout 10 xdotool windowactivate --sync "${all[0]}"
    kill $! 2> /dev/null
    ;;
esac
