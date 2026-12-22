#!/usr/bin/env bash
# A display for the later steps of a job on Linux, with a window manager, so that
# windows get the focus, and xdotool, which presses keys.
set -euo pipefail
sudo apt-get update
sudo apt-get install -y xvfb openbox xdotool x11-utils procps
export DISPLAY=:99
Xvfb :99 -screen 0 1280x1024x24 > /dev/null 2>&1 &
for _ in $(seq 100); do
  xdotool getdisplaygeometry > /dev/null 2>&1 && break
  sleep 0.1
done
xdotool getdisplaygeometry
nohup openbox > /dev/null 2>&1 &
echo "DISPLAY=:99" >> "$GITHUB_ENV"
