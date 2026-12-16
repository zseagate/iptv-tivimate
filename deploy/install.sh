#!/usr/bin/env bash
# Install the playlist refresh timer as user units.
# The box serves its own copy at http://127.0.0.1:8099/iptv.m3u, so this only
# needs the refresh timer (+ push), NOT a LAN HTTP server.
#
# Usage: ./deploy/install.sh [--enable-linger]
#        BOX=192.168.10.109:5555 ./deploy/install.sh   # override STB address
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
units="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
mkdir -p "$units"

# make scripts executable and render unit templates with the repo path
repo_root="$(cd "$here/.." && pwd)"
chmod 0755 "$here"/iptv-refresh.sh "$here"/iptv-push-box.sh
sed "s#@REPO@#${repo_root}#g" \
  "$here/iptv-playlist.service" > "$units/iptv-playlist.service"
install -m 0644 "$here/iptv-playlist.timer" "$units/iptv-playlist.timer"

if [[ -n "${BOX:-}" ]]; then
  mkdir -p "$units/iptv-playlist.service.d"
  printf '[Service]\nEnvironment=BOX=%s\n' "$BOX" > "$units/iptv-playlist.service.d/box.conf"
fi

systemctl --user daemon-reload
systemctl --user enable --now iptv-playlist.timer

if [[ "${1:-}" == "--enable-linger" ]]; then
  loginctl enable-linger "$USER"
fi

systemctl --user list-timers iptv-playlist.timer --no-pager || true
echo "STB playlist: http://127.0.0.1:8099/iptv.m3u (on-box toybox nc service)"
