#!/bin/bash
# Record one game clip with its bot.
#   record.sh <game> [max_seconds] [seed] [suffix]
# Looks up the repo in games.txt, injects bots/<game>.gd as an autoload via
# override.cfg, renders off-screen on Xvfb with Godot's movie writer at 30fps,
# then removes the injected files so the repo is left as it was.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
GAME="$1"; MAX="${2:-40}"; SEED="${3:-1234}"; SUFFIX="${4:-}"
REPO="$HERE/../repos/$(awk -v g="$GAME" '$1==g{print $2}' "$HERE/games.txt")"
OUT="$HERE/clips"; mkdir -p "$OUT" "$HERE/logs"
CLIP="$OUT/${GAME}${SUFFIX}.avi"
LOG="$HERE/logs/rec_${GAME}${SUFFIX}.txt"

cp "$HERE/bot_base.gd" "$REPO/_trailer_bot_base.gd"
cp "$HERE/bots/$GAME.gd" "$REPO/_trailer_bot.gd"
cat > "$REPO/override.cfg" <<EOF
[autoload]
TrailerBot="*res://_trailer_bot.gd"

[application]
config/use_custom_user_dir=true
config/custom_user_dir_name="OddityTrailerCapture/$GAME"

[editor]
movie_writer/mjpeg_quality=0.95

[display]
window/size/window_width_override=1920
window/size/window_height_override=1080
EOF
cleanup() { rm -f "$REPO/override.cfg" "$REPO/_trailer_bot.gd" "$REPO/_trailer_bot_base.gd" "$REPO"/_trailer_bot*.uid; }
trap cleanup EXIT
# Games share ~/.config/OddityBox/settings.cfg; restore it afterwards in case
# a capture run rewrites it.
SETTINGS=~/.config/OddityBox/settings.cfg
cp -p "$SETTINGS" "$HERE/logs/settings_before_$GAME.cfg" 2>/dev/null
trap 'cleanup; cp -p "$HERE/logs/settings_before_$GAME.cfg" "$SETTINGS" 2>/dev/null' EXIT

# Render on the real GPU inside an invisible headless Weston compositor
# (nothing appears on the desktop). Started once and reused across clips.
export WAYLAND_DISPLAY=trailer-wl
if [ ! -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]; then
  setsid weston --backend=headless --renderer=gl --socket=$WAYLAND_DISPLAY \
    --width=1920 --height=1080 --idle-time=0 > "$HERE/logs/weston.txt" 2>&1 < /dev/null &
  for i in $(seq 20); do [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] && break; sleep 0.5; done
fi

# Sandbox HOME per game: the games can't find the Steam client (no
# achievements, leaderboards or lobbies on the real account) and all saves and
# shared Oddity settings go to a throwaway folder instead of the real ones.
SANDBOX="$HERE/sandbox_home/$GAME"
mkdir -p "$SANDBOX"
export HOME="$SANDBOX" XDG_CONFIG_HOME="$SANDBOX/.config" XDG_DATA_HOME="$SANDBOX/.local/share" XDG_CACHE_HOME="$SANDBOX/.cache"

rm -f "$CLIP"
BOT_SEED="$SEED" timeout $((MAX * 25 + 180)) \
  godot --path "$REPO" --display-driver wayland --resolution 1920x1080 --windowed \
  --write-movie "$CLIP" --fixed-fps 30 --quit-after $((MAX * 30)) > "$LOG" 2>&1
echo "$GAME$SUFFIX exit=$? $(grep -c 'SCRIPT ERROR' "$LOG") script-errors, $(du -h "$CLIP" 2>/dev/null | cut -f1)"
# Contact sheet: one frame every 2 seconds, for review.
[ -f "$CLIP" ] && ffmpeg -loglevel error -y -i "$CLIP" -vf "fps=0.5,scale=384:216,tile=5x4" -frames:v 1 "$OUT/${GAME}${SUFFIX}_sheet.png"
