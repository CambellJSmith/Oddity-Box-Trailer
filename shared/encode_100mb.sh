#!/bin/bash
# encode_100mb.sh <video.avi> <audio.wav> <out.mp4>
# Two-pass H.264 at full 1920x1080 sized to land just under 100 MB whatever
# the trailer's length (so it fits GitHub's 100 MB file limit): 192 kbps AAC
# audio and the rest of a 95 MB budget for video. If a pass still lands over
# 99 MB it re-encodes once with the bitrate trimmed to fit.
set -eu
SRC="$1"; WAV="$2"; OUT="$3"
DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$SRC")
VK=$(python3 -c "print(min(40000, int(95e6 * 8 / $DUR / 1000) - 192 - 16))")
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
VF="scale=1920:1080:flags=lanczos"
encode() {
  ffmpeg -loglevel error -y -i "$SRC" -vf "$VF" -c:v libx264 -preset slow -profile:v high -b:v ${VK}k \
    -maxrate $((VK * 2))k -bufsize $((VK * 4))k -pass 1 -passlogfile "$TMP/p" -an -f mp4 /dev/null
  ffmpeg -loglevel error -y -i "$SRC" -i "$WAV" -map 0:v -map 1:a -vf "$VF" -c:v libx264 -preset slow \
    -profile:v high -b:v ${VK}k -maxrate $((VK * 2))k -bufsize $((VK * 4))k -pass 2 -passlogfile "$TMP/p" \
    -pix_fmt yuv420p -c:a aac -b:a 192k -shortest -movflags +faststart "$TMP/out.mp4"
}
encode
SIZE=$(stat -c %s "$TMP/out.mp4")
if [ "$SIZE" -gt 99000000 ]; then
  VK=$(python3 -c "print(int($VK * 94e6 / $SIZE))")
  echo "landed at $SIZE bytes; re-encoding at ${VK}k"
  encode
fi
mv "$TMP/out.mp4" "$OUT"
echo "wrote $OUT ($(stat -c %s "$OUT") bytes, video ${VK}k)"
