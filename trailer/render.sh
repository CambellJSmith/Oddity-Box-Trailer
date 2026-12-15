#!/usr/bin/env bash
# render.sh long|short [--notags]  -> final/OddityBox_Trailer_<mode>.mp4
# Renders the picture in chunks (Godot's AVI writer is limited to 4 GB), concatenates, then adds music + SFX.
set -eu
here=$(dirname "$(readlink -f "$0")"); root=$(dirname "$here")
source "$root/tools/env.sh"
mode=$1; shift
if [ "$mode" = long ]; then frames=9000; res=1920x1080; name=OddityBox_Trailer_16x9_1080p_2m30; else frames=1800; res=1080x1920; name=OddityBox_Short_9x16_30s; fi
jobs=${JOBS:-2}; chunk=${CHUNK:-900}
b=$here/build/$mode; rm -rf "$b"; mkdir -p "$b" "$root/final"
cd "$here"
if [ "$mode" = short ]; then printf "[display]\nwindow/size/viewport_width=1080\nwindow/size/viewport_height=1920\n" > "$here/override.cfg"; else rm -f "$here/override.cfg"; fi
godot_run() { timeout 3600 godot --path "$here" --display-driver wayland --audio-driver Dummy --resolution $res "$@"; }
render_chunk() {
  from=$1; to=$(( from + chunk < frames ? from + chunk : frames )); id=$(printf '%05d' "$from")
  godot_run --write-movie "$b/$id.avi" --fixed-fps 60 res://main.tscn -- --mode=$mode --from=$from --to=$to "${@:2}" > "$b/$id.log" 2>&1 &
  pid=$!; last=-1; still=0
  while kill -0 $pid 2>/dev/null; do   # Godot sometimes hangs on exit after the last frame
    sleep 5; size=$(stat -c %s "$b/$id.avi" 2>/dev/null || echo 0)
    if [ "$size" = "$last" ] && [ "$size" -gt 100000 ]; then still=$((still+5)); else still=0; fi
    last=$size
    if [ $still -ge 90 ]; then pkill -TERM -P $pid || true; kill $pid 2>/dev/null || true; fi
  done
  wait $pid 2>/dev/null || true
  if grep -q 'SCRIPT ERROR' "$b/$id.log"; then echo "script error in chunk $id"; exit 1; fi
  ffmpeg -v error -y -i "$b/$id.avi" -map 0:v -frames:v $(( to - from )) -c:v libx264 -preset slow -crf 17 -pix_fmt yuv420p -r 60 \
    -vf scale=in_range=full:out_range=tv:in_color_matrix=bt601:out_color_matrix=bt709,format=yuv420p -color_range tv -colorspace bt709 -color_primaries bt709 -color_trc bt709 "$b/$id.mp4"
  got=$(ffprobe -v error -count_packets -select_streams v -show_entries stream=nb_read_packets -of csv=p=0 "$b/$id.mp4")
  [ "$got" = $(( to - from )) ] || { echo "chunk $id has $got frames, expected $(( to - from ))"; exit 1; }
  rm -f "$b/$id.avi"; echo "chunk $id done ($got frames)"
}
for (( f=0; f<frames; f+=chunk )); do
  while [ "$(jobs -rp | wc -l)" -ge "$jobs" ]; do wait -n; done
  render_chunk $f "$@" &
done
wait
for (( f=0; f<frames; f+=chunk )); do id=$(printf '%05d' $f); [ -s "$b/$id.mp4" ] || { echo "missing chunk $id"; exit 1; }; echo "file '$b/$id.mp4'"; done > "$b/list.txt"
timeout -s KILL 90 godot --path "$here" --display-driver wayland --audio-driver Dummy --resolution $res res://main.tscn -- --mode=$mode --events="$b/events.json" > "$b/events.log" 2>&1
python3 -I "$here/music/compose.py" "$here/build" > /dev/null
python3 -I -c "import sys; sys.path.insert(0,'$here/music'); import sfx; sfx.main('$b/events.json','$here/build/music_$mode.wav','$b/mix.wav')"
ffmpeg -v error -y -f concat -safe 0 -i "$b/list.txt" -i "$b/mix.wav" -c:v copy -c:a aac -b:a 320k -ar 48000 -movflags +faststart -shortest "$root/final/$name.mp4"
ffprobe -v error -show_entries format=duration,size -show_entries stream=codec_name,width,height,r_frame_rate -of compact "$root/final/$name.mp4"
