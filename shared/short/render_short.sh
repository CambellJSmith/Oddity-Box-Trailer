#!/bin/bash
# render_short.sh <cut> <Name> [--content sample]
# Builds the cut's vertical short (edit, clips, music), renders it with Godot's
# movie writer at 1080x1920 (GPU, invisible headless Weston) and encodes it to
# renders/Oddity_Box_Trailer_<Name>_Short.mp4 (H.264 + AAC, well under 100 MB).
set -eu
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CUT="$ROOT/cuts/$1"; NAME="$2"; shift 2
OUT="$CUT/out"; mkdir -p "$OUT"
[ -e "$CUT/short" ] || ln -s ../../shared/short "$CUT/short"
export WAYLAND_DISPLAY=trailer-wl
if [ ! -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]; then
  setsid weston --backend=headless --renderer=gl --socket=$WAYLAND_DISPLAY \
    --width=1920 --height=1080 --idle-time=0 > "$OUT/weston.txt" 2>&1 < /dev/null &
  for i in $(seq 20); do [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] && break; sleep 0.5; done
fi
python3 "$ROOT/shared/short/build_short.py" "$(basename "$CUT")" "$@"
rm -f "$OUT/short.avi"
# The movie size comes from the project's window size, so a temporary override.cfg
# makes it 1080x1920 and the short the main scene (removed again afterwards).
cat > "$CUT/override.cfg" <<EOF
[application]
run/main_scene="res://short/short.tscn"
[display]
window/size/viewport_width=1080
window/size/viewport_height=1920
window/size/window_width_override=1080
window/size/window_height_override=1920
EOF
trap 'rm -f "$CUT/override.cfg"' EXIT
godot --path "$CUT" --display-driver wayland --audio-driver Dummy \
  --write-movie "$OUT/short.avi" --fixed-fps 30 > "$OUT/short.log" 2>&1
rm -f "$CUT/override.cfg"
grep -E "SCRIPT ERROR" -A2 "$OUT/short.log" | head -20 || true
ffmpeg -loglevel error -y -i "$OUT/short.avi" -i "$CUT/audio/short.wav" -map 0:v -map 1:a \
  -c:v libx264 -preset slow -crf 17 -maxrate 16M -bufsize 32M -profile:v high -pix_fmt yuv420p \
  -c:a aac -b:a 192k -shortest -movflags +faststart "$ROOT/renders/Oddity_Box_Trailer_${NAME}_Short.mp4"
ls -la "$ROOT/renders/Oddity_Box_Trailer_${NAME}_Short.mp4"
