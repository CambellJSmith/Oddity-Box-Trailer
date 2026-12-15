#!/usr/bin/env bash
# finish.sh long|short : mux music+sfx onto already-rendered chunks
set -eu
here=$(dirname "$(readlink -f "$0")"); root=$(dirname "$here"); mode=$1
if [ "$mode" = long ]; then name=OddityBox_Trailer_16x9_1080p_2m30; else name=OddityBox_Short_9x16_30s; fi
b=$here/build/$mode
python3 -I "$here/music/compose.py" "$here/build" > /dev/null
python3 -I -c "import sys; sys.path.insert(0,'$here/music'); import sfx; sfx.main('$b/events.json','$here/build/music_$mode.wav','$b/mix.wav')"
mkdir -p "$root/final"
ffmpeg -v error -y -f concat -safe 0 -i "$b/list.txt" -i "$b/mix.wav" -c:v copy -c:a aac -b:a 320k -ar 48000 -movflags +faststart -shortest "$root/final/$name.mp4"
ffprobe -v error -show_entries format=duration,size -show_entries stream=codec_name,width,height,r_frame_rate -of compact "$root/final/$name.mp4"
