#!/bin/bash
# Render the NEON trailer: Godot movie writer (GPU, invisible headless Weston),
# then mux with the music into an H.264 MP4 next to this folder.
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
FINAL="$HERE/../Oddity_Box_Trailer_Neon.mp4"
ffmpeg -loglevel error -y -i "$OUT/trailer.avi" -i "$HERE/audio/beat.wav" -map 0:v -map 1:a \
  -c:v libx264 -preset slow -crf 21 -tune grain -pix_fmt yuv420p -c:a aac -b:a 256k -shortest -movflags +faststart "$FINAL"
echo "wrote $FINAL ($(du -h "$FINAL" | cut -f1))"
