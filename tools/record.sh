#!/usr/bin/env bash
# record.sh <Game> <res://_capture/scene.tscn> <clip_name> [-- user args...]
# Records with Godot Movie Maker (fixed 60 fps, offline, so slowness never causes stutter)
# and writes clips/<Game>/<clip_name>.mp4 at 1920x1080 (nearest-neighbour upscale for pixel art).
# Extra engine flags: ENGINE_ARGS env var. Timeout seconds: REC_TIMEOUT (default 1500).
set -eu
source "$(dirname "$(readlink -f "$0")")/env.sh"
game=$1; scene=$2; name=$3; shift 3
[ "${1:-}" = "--" ] && shift
proj=$W/repos/$game
printf '[editor]\n\nmovie_writer/video_quality=0.95\nmovie_writer/mix_rate=48000\n\n[display]\n\nwindow/size/window_width_override=0\nwindow/size/window_height_override=0\nwindow/size/mode=0\nwindow/vsync/vsync_mode=0\n' > "$proj/override.cfg"
mkdir -p "$W/clips/$game" "$W/capture/raw/$game"
raw=$W/capture/raw/$game/$name.avi
log=$W/capture/raw/$game/$name.log
res=${RES:-1920x1080}
timeout "${REC_TIMEOUT:-1500}" godot --path "$proj" --display-driver wayland --audio-driver Dummy \
  --resolution "$res" ${ENGINE_ARGS:-} --write-movie "$raw" --fixed-fps 60 "$scene" -- "$@" > "$log" 2>&1 &
pid=$!
# Watchdog: godot can hang on exit after writing every frame; also catches stalls. Kill our own process only.
last=-1; still=0
while kill -0 $pid 2>/dev/null; do
  sleep 5
  size=$(stat -c %s "$raw" 2>/dev/null || echo 0)
  if [ "$size" = "$last" ] && [ "$size" -gt 100000 ]; then still=$((still+5)); else still=0; fi
  last=$size
  if [ $still -ge ${STALL_SECONDS:-60} ]; then echo "movie stopped growing; ending godot"; pkill -TERM -P $pid || true; kill $pid 2>/dev/null || true; sleep 2; pkill -KILL -P $pid 2>/dev/null || true; break; fi
done
wait $pid 2>/dev/null || echo "godot exit $? (see $log)"
[ -s "$raw" ] || { echo "no movie produced; log tail:"; tail -30 "$log"; exit 1; }
grep -E 'SCRIPT ERROR|Parse Error|recording movie in' "$log" | head -8 || true
w=$(ffprobe -v error -select_streams v -show_entries stream=width -of csv=p=0 "$raw")
flags=lanczos; [ "$w" -le 960 ] && flags=neighbor
ffmpeg -v error -y -i "$raw" -vf "scale=1920:1080:force_original_aspect_ratio=decrease:flags=$flags,pad=1920:1080:(ow-iw)/2:(oh-ih)/2:black,format=yuv420p" \
  -c:v libx264 -preset fast -crf 15 -c:a aac -b:a 192k "$W/clips/$game/$name.mp4"
rm -f "$raw"
echo "$W/clips/$game/$name.mp4 $(ffprobe -v error -show_entries format=duration -of csv=p=0 "$W/clips/$game/$name.mp4")s"
