# IPTV 节目源 + TiviMate 播放器

TiviMate（`ar.tvplayer.tv` 2.1.5，CopyMist 未加固版，盒上可用）与 IPTV 节目源独立管理。

| 路径 | 说明 |
|---|---|
| `playlist/` | 节目源快照（`merged.m3u`）+ 合并/过滤/校验/录播检测脚本 + 死源清单 |
| `deploy/` | 定时刷新 + 局域网 HTTP 服务的 systemd user 单元 + push 脚本 |
| `lowend/` | **Android 4.4 / API 19 老盒子**方案：TVBox 直播 txt 生成 + 推送（详见 `lowend/README.md`） |

> 第三方 App APK（TiviMate / TVBox / Material Files 等）、`manifest.tsv`、`checksums.sha256`
> 及 App 自动更新检查已移至私有备份仓库：<https://github.com/zseagate/iptv-app-backup>（仅个人恢复用）。

## 克隆

```bash
git clone https://github.com/zseagate/iptv-tivimate.git
```

> 文档与脚本中的 `192.168.10.x` 均为示例内网地址，请按自己的环境替换或通过 `BOX=ip:5555` 覆盖。
> 仓库不再存放第三方 APK，APK 仅保存在私有备份仓库中。

## TiviMate

- 版本：**2.1.5**（`versionCode 2151`，minSdk 21，target 29），未加固（CopyMist），创维 E9000V22C（Android 9）可直接安装。
- 恢复：从私有备份仓库 `zseagate/iptv-app-backup` 取 `apk/ar.tvplayer.tv.apk`，`adb install -r` 安装（签名冲突先卸载）。
- 盒内播放列表：`http://127.0.0.1:8099/iptv.m3u`（开机自启，见 `deploy/` + `/system/etc/init/iptv_httpd.rc`）。

## 节目源（实时更新）

定时任务每 4 小时自动刷新（`deploy/iptv-playlist.timer` → `iptv-refresh.sh`）：

```
git pull(仓库最新) -> 重新生成 playlist/merged.m3u -> 推送盒子 /sdcard/iptv.m3u -> 回推仓库(可选)
```

盒子上的 TiviMate 播放列表地址为**盒内本地服务**：

```
http://127.0.0.1:8099/iptv.m3u
```

> 盒内 `toybox nc -p 8099 -L /system/bin/iptv_serve_one.sh`（`/system/etc/init/iptv_httpd.rc` 开机自启）
> 直接服务 `/sdcard/iptv.m3u`，不依赖主机 IP，推送即生效。

> 注：`freetv.fun` 在本网络被 DNS 污染/阻断，无法作为节目源使用。

`playlist/merged.m3u`（2026-01-02 更新，**1341 频道**；台标签统一为 `CCTV-1综合` 格式；已剔除广告跳转台、DRM 加密台、录播/循环台及 metshop 流媒体测试源（动漫/剧集轮播，电影频道保留），保留春晚系列 38 路录播）+ `best_sorted.m3u` + `box-dead.env`（死源清单）。

测试源剔除：`merge_playlists.py` 内置 `TEST_SOURCE_NAMES`，按台名精确剔除 metshop 的 huya/douyu/yy 剧集与动漫轮播（名侦探柯南、中华小当家、海绵宝宝、三国演义等 37 路），电影频道（院线/影人轮播）保留。

补源：TVBox4.1+ 内置直播源（`http://120.46.147.127/tvbox/result.txt`，镜像 `20.205.10.127:8787`）已作为最低优先级补源接入，剥离 `$LR•...` 线路标签后补入 CCTV1-17、省级卫视、港澳台与少儿频道；探活失败的 URL 自动低并发复测一次，减少瞬时误杀。

补充源（`zseagate/fnos-optimize` 综合直播）：
- **BBC News**：`https://vs-hls-push-ww-live.akamaized.net/.../main.m3u8`（公网 akamaized 直连）
- **CNN International**：`http://192.168.10.100:18080/cnn.m3u8`（fnos 网关拉平，同网段盒子可直连）
- 两者均为单频道媒体播单，合并脚本直接构造单频道条目，归入"新闻频道"。

> AI 频道：公开 IPTV 源（iptv-org / YanG / CCSH / dongyubin / mymsnn / alantang / Oasisic 等）均无 AI 内容直播频道，故不加入假源，如实记录。

> 录播/循环剔除（2026-11-17）：对全部频道做直播性检测（媒体序列号 + 分片内容 MD5 双重比对），
> 确认 63 个频道为录播/循环（浙江 lantian 源地方台、乌克兰 hls.tv、点播流如春晚/电影等），
> 已全部剔除；检测脚本 `playlist/check_live.py` / `check_loop.py` / `check_content.py` / `remove_loop.py`。

## 合并 + 去重 + 死链过滤

`playlist/merge_playlists.py` 按优先级抓取多个源，合并成一份干净清单：

1. **基线**：上一次的 `merged.m3u`（只增补，防止上游抽风把好源弄丢）
2. jsDelivr `best_sorted.m3u`（上游）
3. iptv-org：`categories/news`、`countries/cn`、`countries/hk`、`countries/tw`、
   `languages/zho`、`categories/movies`、`categories/sports`、`categories/entertainment`
4. `zseagate/fnos-optimize` 综合直播：BBC News + CNN International

处理流程：

```
抓取 -> 按 URL 去重 -> 逐条探测 -> 删除死链 -> 按频道名去重 -> 清单校验 -> merged.m3u
```

- **URL 去重**：完全相同的流只保留第一次出现的一条。
- **频道名去重**：`CCTV-13` / `CCTV13` / `CCTV 13` 归一化后视为同一频道，先出现的源优先。
- **YouTube 链接**：TiviMate/ExoPlayer 无法播放，直接剔除。
- **探测判定**（`playlist/filter_playlist.py`）：
  - 只允许 `http(s)`；
  - `.m3u8` 必须真的返回 `#EXTM3U` 清单，否则剔除（返回 MP4/HTML 的都算坏源）。

## 分组与排序规则

`merged.m3u` 的 `group-title` 与顺序由 `classify_group()` + `sort_final()` 统一决定：

1. **央视频道**（第一组）：所有 `CCTV-*` / `CCTV+` / `CGTN` / 央视相关频道，按数字序
   `CCTV-1 → CCTV-2 → … → CCTV-17`（不是字典序）。
2. 其余分组顺序：
   ```
   电影频道 → 少儿动漫 → 新闻频道 → 音乐频道
   → 港澳台频道 → 综艺频道 → 纪录人文 → 体育频道 → 教育频道
   → 文旅频道 → 生活频道 → 其他频道 → 海外频道
   → 卫视频道 → 各省频道
   ```
3. 同一组内按**英文字母顺序**排列；`海外频道·Italy` 等子组、`浙江频道` 等省份组保持连续。
4. 分类特例：
   - `凤凰中文/凤凰资讯`、TVB、東森、中天、台视、纬来等 → `港澳台频道`
   - 名称含 `电影/電影`（含 `特种兵之火凤凰`）→ `电影频道`，即使上游把它放在省份组

## 录播/循环检测

对 `merged.m3u` 做 3 层验证（详见 `playlist/check_*.py`）：

1. `check_live.py`：双采样媒体序列号，判直播/固定/不可读
2. `check_loop.py`：30s 间隔播放列表滚动检测，区分直播滚动 vs 分片固定
3. `check_content.py`：分片内容 MD5 双重比对，确认录播循环（内容重复）
4. `remove_loop.py`：按频道名剔除确认录播的频道

## App 备份与自动更新检查

已移至私有备份仓库 <https://github.com/zseagate/iptv-app-backup>：

- APK 库：`apk/` + `manifest.tsv` + `checksums.sha256`
- 自动更新：`.github/workflows/app-update.yml` 每天 09:00 检查上游 Release
- 配置：`configs/app-updates.json`、`scripts/check-app-updates.py`

> 盒子需要更新 App 时，从该私有仓库取新 APK，用 `adb install -r` 覆盖安装（签名不变可覆盖）。

## 部署到盒子

```bash
./deploy/install.sh --enable-linger   # 安装 4h 刷新定时器(推送盒子)
BOX=192.168.10.109:5555 ./deploy/install.sh   # 指定 STB 地址(默认 192.168.10.109:5555)
```

- 盒内一次配置（已写入本仓库 `deploy/`）：
  - `/system/bin/iptv_serve_one.sh`：`toybox nc -L` 每连接应答 `/sdcard/iptv.m3u`（末尾 `sleep 1` 保证局域网完整刷出）。
  - `/system/etc/init/iptv_httpd.rc`：开机启动 `nc -p 8099 -L iptv_serve_one.sh`。
- 推送：`deploy/iptv-push-box.sh`（把 `playlist/merged.m3u` 推到盒子 `/sdcard/iptv.m3u`，并广播让 TiviMate 下次刷新重载）。
- 刷新：`deploy/iptv-refresh.sh`（git pull → `merge_playlists.py` 重新生成 → 推送盒子 → `SYNC_REPO=1` 时把新快照提交回 GitHub）。
- `deploy/iptv-playlist.service` / `.timer`：每 4 小时跑一次 `iptv-refresh.sh`。
- `deploy/iptv-playlist-server.service`：旧版“局域网 HTTP 发布”方式，仅当你想用 `http://<主机IP>:8899/merged.m3u` 时才装，默认不再使用（盒内回环服务已取代）。

> 盒子时钟必须正确（时间签名源依赖它）：`adb shell "date MMDDhhmm[[CC]YY]"`；
> 盒内 `sqlite3` CLI 损坏时，改 TiviMate 播放列表 URL 需在主机侧改库（拉 `TvPlayer.db` → 改 `playlists.url` → 推回 → 清 WAL → 重启）。
