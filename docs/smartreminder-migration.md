# SmartReminder 迁移对接指南

## AgentReminder 0.5.46（构建号 47）

旧菜单仍使用 GitHub。0.5.44 和 0.5.45 会优先检查 SmartReminder 仓库，可能跳过此过渡版。保留原仓库的正式 Release 和首次安装入口。

0.5.46 菜单只读取 `https://updates.teneva.ai/v1/latest.json`，不跟随重定向。使用内置 Ed25519 公钥校验 Base64 解码后的 payload 原始字节，再验证提交、plist、固件版本及摘要。归档清单（如 0.6.1 的 `supportsChunks=false`）不提供安装。首次可用升级需发布支持分片的 SmartReminder 签名清单。

用户确认安装时使用本轮已校验的 `releases/{revision}/install.sh`，在下文参数基础上增加 `--update-digest` 和 `--update-chunks`（按顺序用逗号分隔 SHA-256）。从 `objects/{sha256}.bin` 下载最多 8 个分片，每片最多 8 MiB，逐片和整包校验后执行原有安装检查。服务失败时不回退到 GitHub。固件修复使用 0.6.1 的同版归档和应用自带的校验清单，更新固件包时需同步调整 `UpdateCheck.firmwareRevision`。

以下为旧菜单的过渡协议。

## 发布顺序

1. 保留 `popomars/agentreminder` 的 `main`、旧版所需的原始文件和完整 Release 附件。0.5.43 及更早菜单仍按原流程获取脚本并传入 SHA，0.5.44 增加仓库和清单参数，0.5.45 开始检查 Release 是否就绪。
2. 在 `Teneva-ai/smartreminder` 的受保护分支准备可公开读取的版本。首版主机版本必须高于 0.5.45，两套固件版本均不得降低。按下文构建、验证并发布安装包。**旧菜单在合入 main 后就能发现版本**，应提前准备好附件并尽量缩短合入和发布的间隔。附件还未就绪时，旧菜单安装会安全退出，可稍后重试。
3. 新仓库的安装器将 `publisher` 和裸脚本默认分支分别设为 `$primary_repo` 和 `$primary_branch`，同步修改新仓库 README 的首次安装命令。旧仓库的脚本保留原发布者，以兼容旧菜单的 `--ref`。两边都必须优先使用菜单显式指定的仓库和 SHA。
4. 首版可将 `CFBundleName`、`CFBundleDisplayName` 设为 SmartReminder。保留原安装路径、可执行文件和身份，覆盖原应用，避免出现两个登录项。物理改名、迁移 Bundle ID 或配置目录需要单独设计并验证。

## 构建及发布整包

1. 修改主机、菜单、安装器或固件后，在仓库根目录运行 `python3 host/tools/release-package.py --update`。提交生成的 `release-package.sha256` 和源码。保留构建工具中的文件白名单。构建使用固定顺序、权限和时间戳的标准 USTAR，包内含 install.sh，摘要独立存放以避免循环依赖。
2. 从计划发布的准确提交运行 `asset=$(python3 host/tools/release-package.py)`，默认输出在 dist。未加 --update 时会拒绝过期摘要。使用该命令返回的文件名，勿上传 dist 通配符匹配的历史构建。可执行 `(cd dist && shasum -a 256 -c ../release-package.sha256)` 再次核对。
3. 在对应仓库以同一提交创建正式 Release，标签 `vX.Y.Z`。上传 `AgentReminder-X.Y.Z-<SHA256前12位>.tar`，沿用这个兼容文件名前缀。另保留两款独立固件包及各自的校验信息。确认 GitHub 返回的 digest 与提交中完整的 64 位摘要一致。同一主机版本仅升级固件时，需向该版本 Release 增加新摘要命名的整包，保留历史附件。
4. 不要将发布凭据写入客户端。旧菜单和新菜单均可匿名安装。GitHub 分支查询与 Release 元数据仍受共享 IP 限额约束，受限时稍后重试。

## 0.5.44 和 0.5.45 检查接口与信任边界

`install.sh` 文件头定义发行策略（主、备用 owner/repo 和 branch），安装时生成应用签名资源 `Contents/Resources/UpdateSources.json`。顺序即检查优先级，分支承载稳定渠道。不要将来源放入用户偏好或远端清单。

```json
[
  {"provider":"github","repository":"Teneva-ai/smartreminder","branch":"main"},
  {"provider":"github","repository":"popomars/agentreminder","branch":"main"}
]
```

`host/menu-bar/UpdateCheck.swift` 的 `UpdateRepository` 独立限制可信身份。新增仓库需要在可信旧版本中先发布白名单变更。缺失、损坏、未知提供方或非法仓库会丢弃整份策略并使用内建安全默认值。自建服务器需要新增经过审核的 provider、固定 HTTPS 主机、清单和签名验证、下载实现及测试。当前不支持任意 URL。

以 `https://api.github.com/repos/{owner}/{repo}/` 为根，禁止重定向。检查顺序如下。

1. GET `git/ref/heads/{branch}`，Accept 为 `application/vnd.github+json`。只接受对应的 `refs/heads/{branch}`、`object.type=commit` 和 40 位小写十六进制 SHA。
2. 0.5.45 从 `https://raw.githubusercontent.com/{owner}/{repo}/{sha}/` 读取 `host/menu-bar/Info.plist`、安装脚本及摘要。0.5.44 仍用 GitHub Contents API 获取清单和脚本。清单必须包含以下字段。

| 字段 | 值或规则 |
| --- | --- |
| CFBundleIdentifier | `io.github.popomars.agentreminder.menu` |
| AgentReminderUpdateProtocol | 字符串 `1` |
| CFBundleShortVersionString | 三段十进制，每段 1–9 位，例 `0.6.0`。禁止 v 前缀和预发布后缀 |
| CFBundleVersion | 延续递增，0.5.45 为 46 |
| AgentReminderFirmwareVersions | 字典，键 `waveshare-amoled-2.16`、`folotoy-passport`，版本格式同上，过渡版分别为 0.3.34 和 0.3.33 |

3. 有升级时，0.5.45 读取 `release-package.sha256` 并查询 `releases/tags/v{version}`。仅接受公开正式版、uploaded 状态、文件名和 sha256 摘要完全一致的附件。随后从同一提交获取 `install.sh`。脚本必须使用 LF，前两行依次为 `#!/usr/bin/env bash` 和 `# AgentReminder-Update: 1`。仅允许更高主机版本，或同版本且至少一套固件包升版。不同提交本身不会触发重装。检查失败后从下一仓库重新解析，绝不混用清单和脚本。有效低版本不会触发安装。全失败时沿用静默冷却策略，缓存仅供提示。
4. 用户确认后运行本次检查取得的脚本。下载阶段不得切换仓库或分支。脚本从该 SHA 读取 `release-package.sha256`，通过 `https://github.com/{owner}/{repo}/releases/download/v{version}/{asset}` 下载整包，仅允许一次跳转至 GitHub 的 release-assets 或 objects 文件域名。解包前验证 SHA-256，解包后比对内外安装器。对照原始 plist 字节的 SHA-256、版本、主机常量和已安装版本。GitHub 仓库写权限属于信任边界，清单摘要不能认证发布者。应保护两个仓库的发布分支和维护者账号。

## 安装契约

```bash
bash install.sh --ref "$sha" --repository Teneva-ai/smartreminder \
  --expected-version 0.6.0 --plist-sha256 "$digest" \
  --skip-hooks --refresh-codex-hooks --no-pair --no-autostart --lang zh
```

摘要为 64 位小写十六进制。语言支持 zh 和 en。继续支持旧版仅传 `--ref "$sha"` 与常规选项、现有本地安装和无菜单 CLI。菜单更新不传 `--flash`、`--init-tailnet`。脚本成功退出码为 0，失败返回非零并写 stderr。先暂存、校验、编译和签名，再替换文件。通过 `open -n … --args --replace-existing` 交接，失败恢复旧应用和主机文件。进程被强杀、掉电、启动请求成功后的崩溃无法由 EXIT 回滚保证。

## 同一提交必须提供的路径

- 根目录 `release-package.sha256`、`install.sh`、`uninstall.sh`、`flash.sh`。
- `host/` 下的 `agentreminder.js`（保持单行 `const VERSION = '0.6.0';` 与 plist 一致）、`uninstall.js`、`bluetooth.js`、`bluetooth/agentreminder-bluetooth`、`tailnet.js`、`wifi.js`、`workbuddy.js`、`codex-hooks.js`、`codex-approval-proxy.js`、`codex-approval-cli`、`open-codex.sh`、`configure-codex-dock.js`、`tools/hardware-check.js`。另保留 `integrations/dsh/cordis.patch.yml`。
- `host/menu-bar/` 下的 `Info.plist`、`Main.swift`、`UpdateCheck.swift`、`DeviceSetup.swift`、`WiFiSettings.swift`、`en.lproj/InfoPlist.strings`、`zh-Hans.lproj/InfoPlist.strings`。
- `firmware/release/waveshare-amoled-2.16/` 下的 `SHA256SUMS`、`bootloader.bin`、`partitions.bin`、`boot_app0.bin`、`firmware.bin`。
- `firmware/release/folotoy-ai-passport/` 下的 `SHA256SUMS`、`AgentReminder-AI-Passport-app.bin`、`AgentReminder-AI-Passport-full.bin`。注意目录名与清单中的板型键不同。

## 原位兼容和验收

- 保留 `~/Applications/AgentReminder.app`、`Contents/MacOS/AgentReminder`、`~/.agentreminder` 或 `AGENTREMINDER_HOME` 及其 `app/host/agentreminder.js`、自定义路径和既有 CLI 子命令。保留 `Installation.json` 中的 statePath、node、python、language、signingIdentity（如有），记录实际 repository 和 revision。固件修复只从该来源取文件，核对签名包内的校验清单。无法确定提交的本地构建仅使用本地包。
- 原样保留 config.json 的未知字段、配对 ID 和密钥、蓝牙、Wi-Fi、Tailnet 密钥和 peers、睡眠偏好、Agent 自定义目录、UserDefaults、登录项选择、服务标识、端口和硬件协议。沿用已有签名身份。不得要求重新配对或自动刷写。
- 保留 Codex、Claude、dsh、WorkBuddy 的命令、顺序、路径和信任数据。只刷新已启用且需要变更的 Codex 定义。变更后提示用户在 Settings → Hooks 或 `/hooks` 审核，macOS 权限由用户在系统设置确认。禁止代写信任或授权。
- 在带 `v0.5.43` 、`v0.5.44` 和 `v0.5.45` 标签的本仓库运行 `bash host/test/migration.sh`。测试用临时 HOME、真实编译签名和模拟 GitHub、签名服务和 open。上线前还需在隔离 Mac 上验证实际 GitHub 访问、Launch Services 接管、登录项、权限提示、跨主机通知、设备连接和固件修复。保留旧仓库供长期未升级用户使用。
