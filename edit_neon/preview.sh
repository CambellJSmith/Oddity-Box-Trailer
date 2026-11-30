#!/bin/bash
# Quick partial render: preview.sh <from_frame> <frames> -> out/preview.avi
HERE="$(cd "$(dirname "$0")" && pwd)"
export WAYLAND_DISPLAY=trailer-wl
TRAILER_FROM=$1 TRAILER_FRAMES=$2 godot --path "$HERE" --display-driver wayland --resolution 1920x1080 \
  --audio-driver Dummy --write-movie "$HERE/out/preview.avi" --fixed-fps 30 > "$HERE/out/preview.log" 2>&1
grep -c ERROR "$HERE/out/preview.log"
