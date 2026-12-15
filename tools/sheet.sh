#!/usr/bin/env bash
# sheet.sh <clip.mp4> <out.png> [interval_seconds]  -> contact sheet with timestamps
set -eu
clip=$1; out=$2; step=${3:-0.75}
ffmpeg -v error -y -i "$clip" -vf "fps=1/$step,scale=384:216,drawtext=text='%{pts\:hms}':x=4:y=4:fontsize=16:fontcolor=white:box=1:boxcolor=black@0.6,tile=4x6:padding=4:color=gray" -frames:v 1 "$out"
