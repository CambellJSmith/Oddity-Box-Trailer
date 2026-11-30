#!/bin/bash
# Probe every Oddity Box game: input actions, buttons, one screenshot.
G=~/.local/share/Steam/steamapps/common/CambellOddityBox/games
OUT=~/Downloads/trailer/capture/probe
for d in "$G"/*/; do
  id=$(basename "$d"); pck=$(ls "$d"*.pck | head -1)
  mkdir -p "$OUT/$id"
  PROBE_OUT="$OUT/$id" timeout 120 xvfb-run -a -s "-screen 0 1920x1080x24" godot --main-pack "$pck" --audio-driver Dummy --resolution 1920x1080 --script "$HOME/Downloads/trailer/capture/probe.gd" > "$OUT/$id/log.txt" 2>&1
  echo "$id $(basename "$pck") exit=$? lines=$(grep -c PROBE "$OUT/$id/log.txt") png=$(test -f "$OUT/$id/probe.png" && echo y || echo n)"
done
