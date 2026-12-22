#!/usr/bin/env bash
# Finds out which window of a figure takes keys, and what each one hears.
#   keys.sh listen <title> <folder>  listens to the figure's window and those inside it
#   keys.sh focus outer|middle|inner <title>  gives one of them the X focus
#   keys.sh send <title>  sends the key x to the innermost one, whatever has the focus
#   keys.sh away <title>  goes to a window of another program and back, by the window manager
set -uo pipefail

# The figure's window, then the first one inside it that is as large, and so on.
windows() {
  local window
  # The window manager's list: a window manager can give its own frame the same name.
  for window in $(xprop -root _NET_CLIENT_LIST | grep -oE '0x[0-9a-f]+'); do
    xprop -id "$window" WM_NAME | grep -q "\"$1\"" && break
  done
  echo "$window"
  while window=$(xwininfo -id "$window" -children | grep -E '^ +0x' | grep -vE ' (1x1|10x10)\+' |
      grep -oE '0x[0-9a-f]+' | head -1); [ -n "$window" ]; do
    echo "$window"
  done
}

case "$1" in
  listen)
    for window in $(windows "$2"); do
      nohup stdbuf -oL xev -id "$window" -event focus -event keyboard > "$3/$window.txt" 2>&1 < /dev/null &
      echo "listens to $window $(xwininfo -id "$window" | grep 'Window id')"
    done
    ;;
  focus)
    mapfile -t all < <(windows "$3")
    case "$2" in
      outer) window=${all[0]} ;;
      middle) window=${all[1]:-${all[0]}} ;;
      inner) window=${all[-1]} ;;
    esac
    xdotool windowfocus --sync "$window"
    ;;
  send)
    xdotool key --window "$(windows "$2" | tail -1)" x
    ;;
  away)
    figure=$(windows "$2" | head -1)
    nohup xmessage -title Other other > /dev/null 2>&1 < /dev/null &
    timeout 10 xdotool search --sync --onlyvisible --name '^Other$' > /dev/null
    other=$(windows Other | head -1)
    timeout 10 xdotool windowactivate --sync "$other"
    timeout 10 xdotool windowactivate --sync "$figure"
    kill $!
    ;;
esac
# Without -f xdotool names the figure's window for one inside it.
focused=$(xdotool getwindowfocus -f)
printf 'the focus is in 0x%x "%s"\n' "$focused" "$(xdotool getwindowname "$focused")"
