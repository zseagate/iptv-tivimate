#!/usr/bin/env bash
# Regenerate the playlist and push it to the STB, then (optionally) publish
# the refreshed snapshot back to GitHub.
#
# Env overrides: REPO, BOX, ADB, IPTV_OUT (default: repo/playlist),
#                SYNC_REPO=1 to commit+push the refreshed snapshot.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="${REPO:-$(dirname "$here")}"
ADB="${ADB:-$(command -v adb || true)}"
[[ -n "$ADB" ]] || { echo "[refresh] adb not found: install android-tools-adb or set ADB=/path/to/adb" >&2; exit 1; }
BOX="${BOX:-192.168.10.109:5555}"
export IPTV_OUT="${IPTV_OUT:-$REPO/playlist}"

cd "$REPO"
# 1. latest upstream tooling (best-effort: local copy is fine if offline)
if git pull --ff-only >/dev/null 2>&1; then
  echo "[refresh] git pull ok"
else
  echo "[refresh] git pull skipped (offline or dirty tree); using local copy"
fi

# 2. regenerate merged.m3u
echo "[refresh] $(date +%F_%T) merge ..."
cd "$REPO/playlist"
python3 merge_playlists.py

# 3. push to the STB (TiviMate reads http://127.0.0.1:8099/iptv.m3u on-box)
"$here/iptv-push-box.sh"

# 3b. push the LIVE txt source to the Android 4.4 box (Q 版 TVBox, 直播 only).
#     Best-effort: offline box / different subnet is skipped inside the script.
#     No 点播/MacCMS is ever pushed here -- that lives on TVBox4.1+, configured once.
if [[ "${LOWEND:-1}" == "1" ]]; then
  "$here/iptv-push-lowend.sh" || echo "[refresh] lowend push skipped" >&2
fi

# 4. publish refreshed snapshot back to GitHub (best-effort, optional)
if [[ "${SYNC_REPO:-0}" == "1" ]]; then
  cd "$REPO"
  git add playlist/merged.m3u playlist/best_sorted.m3u 2>/dev/null || true
  if ! git diff --cached --quiet; then
    git commit -q -m "playlist: refresh $(date +%F_%T)" || true
    if git push origin HEAD 2>/dev/null; then
      echo "[refresh] snapshot pushed to GitHub"
    else
      echo "[refresh] push-back skipped (network?)"
    fi
  fi
fi
echo "[refresh] done $(date +%F_%T)"
