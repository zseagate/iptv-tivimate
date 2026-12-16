# Contributing to iptv-tivimate

感谢你考虑为这个项目做贡献！本仓库管理 **TiviMate 播放器 + IPTV 节目源**（合并/过滤/校验/录播检测/盒子部署）。

## 报告问题

- 先搜索现有 [Issues](https://github.com/zseagate/iptv-tivimate/issues)
- 提 Issue 时请附上：
  - 发行版/主机环境（或盒子型号、Android 版本）
  - 相关脚本与 Python 版本
  - 复现步骤与日志输出
  - **不要**粘贴任何私有 Token、账号、Cookie 或内网敏感信息

## 提交改动

1. Fork 仓库并建分支：`git checkout -b my-fix`
2. 保持脚本兼容 Python 3.10+ 与 bash
3. 改动后本地验证：
   ```bash
   bash -n deploy/*.sh lowend/*.sh sync.sh 2>/dev/null || true
   python3 -m py_compile playlist/*.py lowend/*.py
   python3 playlist/verify_playlist.py playlist/merged.m3u
   ```
4. 提交 PR，说明改了什么、为什么改、如何验证

## 节目源与分类约定

- 只收录**公开可访问**的直播源，不加入付费/私有/盗版源
- 新增/修改源后需重新运行合并/过滤/校验流程，确认 `playlist/merged.m3u` 可正常生成
- 分组与排序遵循 `playlist/merge_playlists.py` 的 `classify_group()` + `sort_final()`
  - 央视频道（CCTV 数字序）排第一
  - 其余分组顺序见 README
- 录播/循环源应通过 `playlist/check_live.py` / `check_loop.py` / `check_content.py` 检出并剔除

## 部署脚本约定

- 机器相关的 IP / 路径请使用环境变量覆盖，不要把个人路径写死进模板
- `deploy/iptv-playlist.service` 模板中的 `@REPO@` 由 `deploy/install.sh` 自动替换
- 盒子地址通过 `BOX=ip:5555` 覆盖（默认值仅为示例）
- 不要提交 `out/`、`playlist/probe-cache.json`、`playlist/*.tmp` 等生成物

## 安全要求

- **绝不提交**任何 Token、密钥、Cookie、`.env` 或真实账号
- 发现敏感信息泄露请按 [SECURITY.md](SECURITY.md) 私下报告
