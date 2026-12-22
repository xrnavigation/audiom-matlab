#!/usr/bin/env bash
# Says which window has the focus, and what each window asks of the window manager.
echo "window manager: $(pgrep -a 'openbox|metacity|mutter|xfwm4' || echo none)"
# Without -f xdotool names the window of the figure for one inside it.
printf 'focus: 0x%x, which is in %s\n' "$(xdotool getwindowfocus -f)" "$(xdotool getwindowfocus getwindowname)"
xwininfo -root -tree | grep 0x | grep -v ' 1x1+' | head -40
xprop -root _NET_ACTIVE_WINDOW _NET_CLIENT_LIST_STACKING
for window in $(xprop -root _NET_CLIENT_LIST | grep -o '0x[0-9a-f]*'); do
  echo "window $((window)) ($window)"
  xprop -id "$window" WM_NAME WM_CLASS WM_HINTS WM_PROTOCOLS _NET_WM_STATE _NET_WM_USER_TIME _NET_WM_WINDOW_TYPE WM_TRANSIENT_FOR
done
