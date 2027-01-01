# 低版本盒子（Android 4.4 / API 19）直播 + 点播方案

目标设备：**小米盒子 MiBOX2（dredd）**，Android 4.4.2（SDK 19），armeabi-v7a，
Amlogic Meson8，~755MB RAM。这类"存量老盒子"的系统自带 SSL 是 OpenSSL 1.0.1，
只到 TLS 1.0/1.1 协商成功，**对现代 CDN（要求 TLS 1.2/1.3 + 新密码套件）握手失败**，
表现为 App 内 `SSLHandshakeException / ssl3 alert handshake failure`。这决定了方案选型。

> 完整兼容性结论与通用方法学（不限小米盒子）见公开仓库：
> <https://github.com/zseagate/iptv-tvbox-lowend-android>

## 分工（最终形态）

| App | 用途 | 配置方式 | 持久性 |
|---|---|---|---|
| **TVBox4.1+**（`com.tvbox.android44`，v0.0.7） | **点播** | 设置 → 视频源 → 扫码添加接口，填 MacCMS `baseUrl` | App 内保存，重启有效 |
| **TVBox Q版**（`com.github.tvbox.osc.jun`） | **直播** | 设置 → 配置地址 → 直播填 `clan://localhost/iptv/live.txt` | 本地文件，重启有效 |
| VLC 3.7.2 | 备用播放器 | 直接打开 `/sdcard/iptv/iptv.m3u` | — |

**为什么这么分**：TiviMate 新版 `minSdk 21`，Android 4.4 直接 `INSTALL_FAILED_OLDER_SDK`
装不上；Q 版 TVBox 用系统 TLS，拉远程 HTTPS 配置/播放地址会握手失败，所以它**只走本地
`clan://` 文件做直播**；TVBox4.1+ 是 2026 新构建、自带较新 SSL，HTTPS 点播可用。

## 目录

- `gen_live.py` — 把 `../playlist/merged.m3u` 转成 TVBox 直播 txt（`组,#genre#` 格式，确定性排序）。
- `iptv_serve.sh` — busybox `nc` 单次应答脚本，按需把 `/sdcard/iptv/<file>` 用 HTTP 吐出
  （**仅当某 App 必须走 `http://127.0.0.1:8099` 时才用**；Q 版直播已用本地文件，不需要）。
- `live.txt` — 生成产物（不入库，由 4 小时定时刷新覆盖）。

## 推送（直播 only）

由仓库顶层 `deploy/iptv-refresh.sh` 每 4 小时调用 `deploy/iptv-push-lowend.sh`：

```bash
BOX=192.168.10.148:5555 ./deploy/iptv-push-lowend.sh
```

流程：`gen_live.py` → `live.txt` → `adb push` 到盒子 `/sdcard/iptv/live.txt`
→ 清 Q 版直播缓存（`/data/data/com.github.tvbox.osc.jun/files/<md5(直播源地址)>`，
经 `echo 'rm …' | su`；不删的话 App 会继续显示旧列表）。
**只推直播源**，点播（MacCMS 源）在 4.1+ 里手工配一次，不经此脚本下发。

## 手动一次性配置

### 1. Q 版直播（本地文件）

```bash
adb -s 192.168.10.148:5555 shell 'mkdir -p /sdcard/iptv'
adb -s 192.168.10.148:5555 push live.txt /sdcard/iptv/live.txt   # 或先跑推送脚本
# 电视上：TVBox → 设置 → 配置地址 → 直播填：clan://localhost/iptv/live.txt
```

也可用网页下发（Q 版在 9978 提供 /action）：

```bash
curl -X POST -d 'do=liveApi' \
  --data-urlencode 'url=clan://localhost/iptv/live.txt' \
  http://192.168.10.148:9978/action
```

### 2. TVBox4.1+ 点播（MacCMS 源）

电视上：设置 → 视频源 → **扫码添加接口**，会显示 `http://<box-ip>:9979/<token>`（5 分钟有效）。
主机侧直接 POST 即可（token 从电视屏幕 / `uiautomator dump` 获取）：

```bash
TOKEN=<从电视读取>
curl -X POST -d 'name=暴风资源' \
  --data-urlencode 'baseUrl=https://bfzyapi.com/api.php/provide/vod/' \
  "http://192.168.10.148:9979/$TOKEN"
```

点播源挑选标准（老盒子友好）：

- API 与播放地址 **TLS 1.2 可达**（`openssl s_client -tls1_2` 能协商即可）。
- 播放地址是**直链 `index.m3u8`**（如暴风资源）优于 `/share/<hash>` 解析页（如量子/非凡，
  老播放器还要二次解析）。
- 实测可用：`bfzyapi`（暴风，173k 条，直链 m3u8）、`cj.lziapi`（量子）、`suoniapi`（索尼）。

> 遥控器无焦点/触屏授权问题见公开仓库"排障"章节；盒子 root/ADB 细节不在本仓库范围。
