#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Convert an extended M3U playlist to the TVBox live txt format.

TVBox "直播" source format (``type: 0``):

    分组名,#genre#
    频道名,http(s)://<stream>

We derive groups from ``group-title="..."`` and channel names from the
``#EXTINF`` display name.  Output is deterministic (stable group order,
alphabetical within a group) so the 4-hour refresh produces minimal diffs.

Usage:
    python3 gen_live.py [merged.m3u] [live.txt]
Defaults: ../playlist/merged.m3u -> ./live.txt

Note: this is the LIVE source only.  Q 版 TVBox on the Android 4.4 box is
used for 直播 exclusively; the 点播 (VOD/MacCMS) sources are configured on
TVBox4.1+ once, manually, and are deliberately NOT pushed here.
"""
import io
import re
import sys
import os

# group order mirrors playlist/merged.m3u classification; unknown groups sort last.
GROUP_ORDER = [
    "央视频道", "卫视频道", "港澳台频道", "新闻频道", "电影频道", "体育频道",
    "少儿动漫", "动漫片", "纪录人文", "综艺频道", "音乐频道", "教育频道",
    "文旅频道", "生活频道", "其他频道", "海外频道",
]


def rank(group):
    # keep sub-groups (海外频道·Italy, 浙江频道 ...) right after their family
    fam = group.split("·")[0]
    if fam in GROUP_ORDER:
        return (GROUP_ORDER.index(fam), group)
    return (len(GROUP_ORDER), group)


def parse(path):
    rows, cur = [], None
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            line = line.rstrip("\n")
            if line.startswith("#EXTINF"):
                g = re.search(r'group-title="([^"]*)"', line)
                name = line.rsplit(",", 1)[-1].strip()
                cur = (g.group(1) if g else "其他频道", name)
            elif line.startswith("#"):
                continue
            elif line.strip() and cur:
                rows.append((cur[0], cur[1], line.strip()))
                cur = None
    return rows


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    src = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "..", "playlist", "merged.m3u")
    dst = sys.argv[2] if len(sys.argv) > 2 else os.path.join(here, "live.txt")

    if not os.path.isfile(src):
        sys.exit("input m3u not found: %s" % src)

    rows = parse(src)
    # dedup by (group, name), keep first occurrence (source priority preserved)
    seen, uniq = set(), []
    for g, n, u in rows:
        if (g, n) in seen:
            continue
        seen.add((g, n))
        uniq.append((g, n, u))

    groups = {}
    for g, n, u in uniq:
        groups.setdefault(g, []).append((n, u))
    for g in groups:
        groups[g].sort(key=lambda x: x[0].lower())

    out = io.StringIO()
    for g in sorted(groups, key=rank):
        out.write("%s,#genre#\n" % g)
        for n, u in groups[g]:
            out.write("%s,%s\n" % (n, u))

    with open(dst, "w", encoding="utf-8") as f:
        f.write(out.getvalue())

    print("gen_live: %d channels / %d groups -> %s"
          % (len(uniq), len(groups), dst))


if __name__ == "__main__":
    main()
