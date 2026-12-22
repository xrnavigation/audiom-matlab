#!/usr/bin/env bash
# A display for the later steps of a job on Linux, with a window manager, so that
# windows get the focus, and xdotool, which presses keys.
#   display.sh [openbox|metacity|mutter|xfwm4]
set -euo pipefail
manager="${1:-openbox}"
case "$manager" in
  openbox) command=(openbox) ;;
  metacity) command=(dbus-run-session -- metacity --no-composite) ;;
  mutter) command=(dbus-run-session -- mutter --x11) ;;
  xfwm4) command=(dbus-run-session -- xfwm4 --compositor=off) ;;
  *) echo "no window manager $manager" >&2; exit 1 ;;
esac
sudo apt-get update
sudo apt-get install -y xvfb "$manager" dbus xdotool x11-utils procps
export DISPLAY=:99
Xvfb :99 -screen 0 1280x1024x24 > /dev/null 2>&1 &
for _ in $(seq 100); do
  xdotool getdisplaygeometry > /dev/null 2>&1 && break
  sleep 0.1
done
xdotool getdisplaygeometry
log="$(mktemp)"
nohup "${command[@]}" > "$log" 2>&1 &
for _ in $(seq 300); do
  xprop -root _NET_SUPPORTING_WM_CHECK | grep -q 0x && break
  sleep 0.1
done
xprop -root _NET_SUPPORTING_WM_CHECK | grep 0x || { cat "$log"; exit 1; }
echo "DISPLAY=:99" >> "$GITHUB_ENV"
