#!/bin/bash
# encode_10mb.sh <video.avi> <audio.wav> <out.mp4>
# Two-pass H.264 at 854x480 sized to land just under 10 MB whatever the
# trailer's length: 64 kbps AAC audio, the rest of a 9.6 MB budget for video.
set -eu
SRC="$1"; WAV="$2"; OUT="$3"
DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$SRC")
VK=$(python3 -c "print(int(9.6e6 * 8 / $DUR / 1000) - 64 - 6)")
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
VF="scale=854:480:flags=lanczos"
ffmpeg -loglevel error -y -i "$SRC" -vf "$VF" -c:v libx264 -preset slow -b:v ${VK}k \
  -pass 1 -passlogfile "$TMP/p" -an -f mp4 /dev/null
ffmpeg -loglevel error -y -i "$SRC" -i "$WAV" -map 0:v -map 1:a -vf "$VF" -c:v libx264 -preset slow \
  -b:v ${VK}k -pass 2 -passlogfile "$TMP/p" -pix_fmt yuv420p -c:a aac -b:a 64k -shortest \
  -movflags +faststart "$TMP/out.mp4"
mv "$TMP/out.mp4" "$OUT"
echo "wrote $OUT ($(du -h "$OUT" | cut -f1), video ${VK}k)"
