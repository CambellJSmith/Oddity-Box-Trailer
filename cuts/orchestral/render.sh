#!/bin/bash
# Render the Orchestral trailer: Godot movie writer (GPU, invisible headless Weston),
# then encode with the music straight to a 100 MB 1080p MP4 in ../../renders/.
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$HERE/out"; mkdir -p "$OUT"
export WAYLAND_DISPLAY=trailer-wl
if [ ! -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]; then
  setsid weston --backend=headless --renderer=gl --socket=$WAYLAND_DISPLAY \
    --width=1920 --height=1080 --idle-time=0 > "$OUT/weston.txt" 2>&1 < /dev/null &
  for i in $(seq 20); do [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] && break; sleep 0.5; done
fi
python3 "$HERE/build_edl.py"
python3 "$HERE/make_music.py"
rm -f "$OUT/trailer.avi"
godot --path "$HERE" --display-driver wayland --resolution 1920x1080 --audio-driver Dummy \
  --write-movie "$OUT/trailer.avi" --fixed-fps 30 > "$OUT/render.log" 2>&1
grep -E "SCRIPT ERROR" -A2 "$OUT/render.log" | head -20 || true
# Straight to the 100 MB 1080p version (no full-size master).
"$HERE/../../shared/encode_100mb.sh" "$OUT/trailer.avi" "$HERE/audio/beat.wav" "$HERE/../../renders/Oddity_Box_Trailer_Orchestral.mp4"
