#!/usr/bin/env bash
# Regenerate the TVBox LIVE txt source and push it to the low-end (Android 4.4)
# STB.  Q 版 TVBox on that box reads its live list from the on-box local file
# via  clan://localhost/iptv/live.txt  — no HTTP service, survives reboot.
#
# *** LIVE ONLY ***  The 点播/MacCMS sources for that box are configured once,
# manually, on TVBox4.1+ and are deliberately NOT written/pushed by this script.
#
# Env overrides: ADB, BOX (default 192.168.10.148:5555), SRC (merged.m3u),
#                DST (default /sdcard/iptv/live.txt), IPTV_OUT (working dir).
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="${REPO:-$(dirname "$here")}"
ADB="${ADB:-$(command -v adb || true)}"
[[ -n "$ADB" ]] || { echo "[lowend] adb not found: install android-tools-adb or set ADB=/path/to/adb" >&2; exit 1; }
BOX="${BOX:-192.168.10.148:5555}"
SRC="${SRC:-$REPO/playlist/merged.m3u}"
DST="${DST:-/sdcard/iptv/live.txt}"
WORK="${IPTV_OUT:-$REPO/lowend}"

# 1. m3u -> TVBox live txt (deterministic order)
python3 "$here/../lowend/gen_live.py" "$SRC" "$WORK/live.txt"

# 2. push the live txt to the box (mkdir first; older sdcard fuse needs it)
if ! "$ADB" connect "$BOX" >/dev/null 2>&1; then
  echo "[lowend] $BOX offline, skip push" >&2
  exit 0
fi
if "$ADB" -s "$BOX" shell "mkdir -p /sdcard/iptv" >/dev/null 2>&1 \
   && "$ADB" -s "$BOX" push "$WORK/live.txt" "$DST" >/dev/null; then
  ch="$(grep -c ',#genre#' "$WORK/live.txt" || true)"
  echo "[lowend] live.txt -> $BOX:$DST ($ch groups) $(date +%F_%T)"
  # nudge Q 版 to reload live list on next open; never force-kill while watching
  "$ADB" -s "$BOX" shell 'am broadcast -a android.intent.action.MEDIA_MOUNTED -d "file:///sdcard/iptv" >/dev/null 2>&1 || true'
else
  echo "[lowend] push failed (offline? permission?), skip" >&2
fi
