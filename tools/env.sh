# Source this before running Godot by hand. Keeps saves/settings away from the real user profile.
export W="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
mkdir -p "$W/capture/home/data" "$W/capture/home/config" "$W/capture/home/cache"
export HOME="$W/capture/home" XDG_DATA_HOME="$W/capture/home/data" XDG_CONFIG_HOME="$W/capture/home/config" XDG_CACHE_HOME="$W/capture/home/cache"
export WAYLAND_DISPLAY=wl-trailer
# Needs a headless compositor on that socket, e.g.:
#   weston --backend=headless --width=1920 --height=1080 --socket=wl-trailer &
