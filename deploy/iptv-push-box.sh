#!/usr/bin/env bash
# Push the freshly generated playlist to the STB.
# TiviMate on the box reads http://127.0.0.1:8099/iptv.m3u (on-box toybox nc
# service), so this only needs to place the file at /sdcard/iptv.m3u.
#
# Env overrides: ADB, BOX (default 192.168.10.109:5555), SRC, DST.
set -euo pipefail

ADB="${ADB:-$(command -v adb || true)}"
[[ -n "$ADB" ]] || { echo "[push] adb not found: install android-tools-adb or set ADB=/path/to/adb" >&2; exit 1; }
BOX="${BOX:-192.168.10.109:5555}"
SRC="${SRC:-$(dirname "$0")/../playlist/merged.m3u}"
DST="${DST:-/sdcard/iptv.m3u}"

[[ -s "$SRC" ]] || { echo "[push] $SRC missing, skip push" >&2; exit 0; }

"$ADB" connect "$BOX" >/dev/null 2>&1 || true
if "$ADB" -s "$BOX" push "$SRC" "$DST" >/dev/null; then
  echo "[push] $(grep -c '^#EXTINF' "$SRC") channels -> $BOX:$DST $(date)"
  # nudge TiviMate to reload on its next refresh (no force restart while user watches)
  "$ADB" -s "$BOX" shell 'am broadcast -a ar.tvplayer.tv.START_BACKGROUND -p ar.tvplayer.tv >/dev/null 2>&1 || true'
else
  echo "[push] STB unreachable, skip push" >&2
fi
