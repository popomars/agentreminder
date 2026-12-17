# AgentReminder

[English](README.en.md)

从 Mac 菜单栏查看 agent 的通知和待审批事项。配对微雪 ESP32-S3-Touch-AMOLED-2.16 或 FoloToy AI Passport 后，也可以在设备上收卡、审批和回答二选一问题。

## 项目迁移：SmartReminder

AgentReminder 的后续开发已迁至 [Teneva-ai/smartreminder](https://github.com/Teneva-ai/smartreminder)，新名称为 **SmartReminder**。0.6.1 于 2026 年 12 月 15 日发布，0.6.2 和 0.6.3 于 12 月 16 日发布。本仓库继续保留旧版源码、安装入口和 Release 附件，供已有用户升级及历史版本使用。

- **首次安装（包括 Linux / SSH）**：请直接按照 [SmartReminder 中文安装说明](https://github.com/Teneva-ai/smartreminder/blob/main/README.md) 操作，查看 [最新正式版本](https://github.com/Teneva-ai/smartreminder/releases/latest)。不要使用本文后面的旧版安装命令。
- **已有 AgentReminder 用户**：优先按下面的版本路径原位升级，不要先卸载、删除配置目录、重新配对或刷写固件。

### 已有用户如何升级

先在原 Agent 中处理完待审批事项，保留现有应用，并私下备份原状态目录、Agent hooks 配置（含自定义目录）。用同一个 macOS 用户和原安装环境操作。

| 当前主机版本 | 推荐路径 |
| --- | --- |
| 0.5.43 及更早版本 | 从旧铃铛选择「设置 → 检查更新…」，先安装旧仓库提供的过渡版。原 [0.5.45 过渡版](https://github.com/popomars/agentreminder/releases/tag/v0.5.45) 仍保留；若更新到 0.5.44/0.5.45 或 0.5.46，按对应的下一行继续。 |
| 0.5.44 / 0.5.45 | 选择「设置 → 检查更新…」，确认 SmartReminder 更新。旧菜单优先检查新仓库，必要时回退旧仓库；0.5.45 会核对正式 Release 附件是否就绪。若收到的是 AgentReminder 0.5.46，按下一行继续。 |
| 0.5.46 | 在旧铃铛选择「设置 → 检查更新…」，优先通过签名服务升级。[0.5.46 过渡版](https://github.com/popomars/agentreminder/releases/tag/v0.5.46) **仅**从 `updates.teneva.ai` 检查更新，不会自动回退 GitHub。2026-12-16 已核对 [SmartReminder 0.6.3](https://github.com/Teneva-ai/smartreminder/releases/tag/v0.6.3) 的线上清单签名、安装脚本及分块校验；未执行 Mac 真机升级。若菜单未提供更新或服务不可用，可按下文手动原位升级。 |
| 已是 SmartReminder 0.6.x | 不要降级或再安装 AgentReminder。在 SmartReminder 铃铛中检查更新：0.6.1 / 0.6.2 通过 GitHub 升至 0.6.3；0.6.3 起使用签名服务获取后续更新。 |

如遇 GitHub 限流、附件未就绪、网络或签名服务错误，请稍后重试；不要绕过校验。旧版菜单的更新协议和信任边界见[本仓库迁移对接指南](docs/smartreminder-migration.md)及[新仓库迁移对接指南](https://github.com/Teneva-ai/smartreminder/blob/main/docs/smartreminder-migration.md)。

### 手动原位升级（有桌面的 Mac）

如果旧铃铛不可用或 0.5.46 未提供签名更新，可按 SmartReminder 官方 GitHub 安装流程手动升级，而不是更改旧版的更新源。以下以已发布的 [SmartReminder 0.6.2](https://github.com/Teneva-ai/smartreminder/releases/tag/v0.6.2) 对应提交为备用示例（并非最新版本），适用于仍在使用 AgentReminder 的用户；未来版本请按新仓库的正式安装说明选择匹配的提交及附件。

```bash
repo=Teneva-ai/smartreminder
revision=20a14e60d5eda0faa106ad9910dd34e75509f2d1
curl -q -fsSL --max-redirs 0 "https://raw.githubusercontent.com/$repo/$revision/install.sh" -o smartreminder-install.sh &&
  bash smartreminder-install.sh --ref "$revision" --skip-hooks --refresh-codex-hooks --no-pair --no-autostart --lang zh
```

使用原来的 Node.js、Python 和签名环境。如果原安装使用自定义 `AGENTREMINDER_HOME`，运行时保持相同的值；默认安装不要额外设置它。按原语言选择 `--lang zh` 或 `--lang en`。上述命令不重新启用所有 hooks、不主动配对、不重新注册登录项，也不刷机；安装器按指定提交校验 GitHub 整包的 SHA-256，再编译、签名并替换应用。手动 GitHub 安装与 0.5.46 的签名更新渠道是两条独立路径，不是签名服务的自动回退。

### 哪些内容兼容，哪些需要重新验证

- **应用与配置**：原位覆盖相同应用身份（Bundle ID `io.github.popomars.agentreminder.menu`），默认路径仍为 `~/Applications/AgentReminder.app`、可执行文件仍为 `AgentReminder`。保留 `~/.agentreminder` 或原自定义状态目录、`config.json`（含未知字段、手动休眠设置、Agent 自定义目录等）和既有 CLI 路径；保留登录项选择及原配对 ID、密钥、蓝牙和 Wi-Fi 设置。SmartReminder 是显示名称，无需另建应用或移动目录。已有稳定代码签名身份会被安装器核对并沿用；临时签名/身份变化后 macOS 仍可能要求重新授权蓝牙或定位。
- **设备**：微雪 0.3.34 与 Passport 0.3.33 在 0.6.1 / 0.6.2 中未变。0.6.3 提供独立的固件更新，升级 Mac 服务不会自动刷机。兼容固件及原配对可继续使用，必要时接一次 USB；迁移本身不需要重刷或重新配对。旧版固件如需升级，应单独按新仓库向导确认；0.6.2 对早期 Passport 的升级流程仅有模拟验证（0.3.21 尚未在该版真机验证）。
- **Agent hooks**：菜单升级跳过常规 hooks 安装，并在安装器支持时刷新已有的 Codex 接入。如果尚无受管理的 Codex hooks，不会主动启用；已有时可能补齐缺失定义、合并重复项或更新路径/超时。未变更的条目及信任、其他 Agent 的 hooks 应保留；定义变化时在 Codex 的「设置 → Hooks」/ CLI `/hooks` 重新审核 `PermissionRequest` 和 `Stop`，不要手工伪造信任。Claude Code、dsh、WorkBuddy 原接入路径保留，若随后更改 hooks，请重开相应 Agent。在「本地 Agent 接入」核对启停和信任状态，再验证真实审批及完成通知。
- **多电脑联机**：旧 Tailnet 密钥和 peers 保留在磁盘，但 SmartReminder 0.6.1 起采用 Teneva Hub，原有 Tailnet 设置不会自动恢复跨 Mac 通知或授权。单机无需账号；跨电脑同步需在各 Mac 注册/登录同一 Teneva 账户，不再要求安装 Tailscale。远程审批默认关闭，需在发起审批的 Mac 为可信目标逐方向授权；不要把旧版与新版主机间联机互通视为已验证。
- **验收**：升级后核对菜单显示的版本、登录项、系统权限、设备状态；发送本机测试通知、再在新 Agent 会话触发无害的真实审批和完成通知；多机用户另测跨机通知/授权及设备重连。两仓库的迁移测试使用临时 HOME、真实编译签名及模拟下载、签名服务（旧仓库）和 `open`，覆盖配置/hooks 校验、升级与失败回滚，但不等于生产环境、真实 Launch Services 交接、权限、Keychain、跨机或真机已验证。安装失败的回滚以应用和主机文件为限，不保证撤销 hooks 刷新；掉电、强杀或启动请求成功后崩溃不保证自动回滚。

以下说明仅供仍在使用 **AgentReminder 旧版** 的用户查阅（保留安装器及协议兼容入口）。SmartReminder 用户应使用新仓库说明。

## macOS 快速开始

> 以下安装步骤仅适用于需继续使用 AgentReminder 旧版的用户，不是 SmartReminder 的首次安装指南。

### 1. 运行安装脚本

需要 macOS 13 或更新版本、Node.js 18 或更新版本、Python 3 和 Xcode 命令行工具。在已经登录桌面的 Mac 上打开终端，从项目根目录运行：

```bash
bash install.sh
```

也可以直接从 GitHub 安装，无需登录。安装器从选定提交读取 SHA-256，下载一份包含主机、菜单源码和两套固件的 Release 安装包，校验通过后才解包。若附件尚未发布或下载失败，请稍后重试。

```bash
repo=popomars/agentreminder
revision="$(curl -q -fsSL --max-redirs 0 -H 'Accept: application/vnd.github.sha' "https://api.github.com/repos/$repo/commits/main")" &&
[[ $revision =~ ^[a-f0-9]{40}$ ]] &&
curl -q -fsSL --max-redirs 0 "https://raw.githubusercontent.com/$repo/$revision/install.sh" -o agentreminder-install.sh &&
  bash agentreminder-install.sh --ref "$revision"
```

安装完成后，点击菜单栏的 **AgentReminder 铃铛**。安装器把完整的 `AgentReminder.app` 放在用户的「应用程序」文件夹（`~/Applications`），并通过 macOS 启动。现在可以关掉终端。安装器默认注册 macOS 登录启动，可在铃铛的「设置 → 登录时启动」查看或更改。退出应用后，可从访达选择「前往 → 前往文件夹」，输入 `~/Applications`，双击 **AgentReminder**。

### 2. 从铃铛配对设备

首次启动且尚无配对时，**设备设置向导** 会自动打开一次。可以选「稍后设置」，以后从铃铛菜单的「添加设备…」重新打开。已配对的 Mac 升级时不会自动弹出。

1. 用 USB 数据线接入一台设备。向导会检测 USB 和现有固件，能识别 AgentReminder 时直接进入配对。首次刷机请先备份原固件，再选择准确型号。优先使用已下载的固件，缺失或损坏时点 **下载并校验固件**。确认刷写后保持 USB 连接，等待重启和配对提示。
2. 如果设备已经显示「配对这台电脑」，直接在设备上确认。如果配对超时，在向导里选择 **重新配对**，或从铃铛菜单选择 **继续配对…**，再在设备上确认。微雪面向屏幕、USB 朝下时按右键；Passport 竖放时按三个功能键的中键。
3. 在铃铛里选择 **设置 → 发送测试通知**。在 **通知** 子菜单查看，也可以到设备上确认收到了同一条卡片。这个测试只发到本机和本机已连接的设备。
4. 微雪如需拔线使用，请允许 macOS 的蓝牙权限，并等设备上的「蓝牙」变绿。用电池或 USB 电源给设备供电。以后也可以插回 USB 使用。

本机开发构建默认使用临时签名，更新后 macOS 可能要求重新授权定位。如有开发者签名证书，可在安装时指定环境变量 `AGENTREMINDER_SIGN_IDENTITY` 为证书完整的 40 位 SHA-1 指纹。安装器会核对并沿用选定的签名身份，签名失败会停止更新。首次切换签名后需重新确认系统授权。

**微雪和 AI Passport 都优先使用低功耗蓝牙**（微雪 0.3.34、Passport 0.3.33、主机 0.5.46）。首次使用按系统提示允许蓝牙。已配对的设备升级后，插一次 USB 即可沿用原配对。铃铛菜单会显示当前通知通道和 USB 接入状态。看到「低功耗蓝牙」或「备用 Wi-Fi」后可以拔线，请确保设备有电。

两款设备有有效读数时会显示剩余电量。微雪的绿色闪电表示正在充电。Passport 的 USB 图标表示已接入 USB 主机，不能据此判断是否正在充电。电量计未就绪时，设备会隐藏电量。

**换电脑时**，把设备用 USB 接到新 Mac，核对设备上的电脑名称后确认。微雪按右键，Passport 按中键。确认后会替换原电脑的配对，换回去也需要再次确认。拒绝或等待 60 秒会保留原配对。本次连接不会重复提醒，可从铃铛菜单点「继续配对…」重试。接回当前配对的 Mac 无需再确认。

**一次配对，按需授权。** 手动点击「配对设备并同步 Wi-Fi…」后，按 macOS 提示分别确认蓝牙和定位。只有缺少账号或密码时才尝试交互式读取钥匙串，同一次配对对同一网络只尝试一次。已拒绝的权限需要在系统设置中打开。企业网络首次登录仍需本人确认服务器证书。只有菜单栏铃铛时，AgentReminder 不显示在程序坞里。

**配对时可一起设置备用 Wi-Fi。** 首次确认配对或从菜单手动配对时，服务会尝试同步 Mac 当前的 2.4 GHz 网络。需要选网络或补资料时，只打开一个窗口。点「跳过」即可继续用蓝牙。

蓝牙稳定连接 2 秒后设备关闭 Wi-Fi。蓝牙断开 8 秒仍未恢复时，设备会尝试已保存的 2.4 GHz 网络。有线连接可在无线不可用时继续收卡。换网后接入 USB，服务会尝试静默同步 Mac 当前的 2.4 GHz 网络。需要选择网络或填写密码时，从铃铛菜单进入「设备 → 备用 Wi-Fi 设置…」。缺少备用网络不会打断蓝牙使用。

一台 Mac 可同时连接两块板。铃铛菜单分别显示名称或型号、设备编号末四位和当前通知通道。从设备行打开备用 Wi-Fi 设置时，窗口会锁定该设备。

看到「备用 Wi-Fi 已保存」后，点**完成**或按回车即可关闭窗口，设备会继续接收通知。需要换网时，从 **铃铛菜单 → 设备 → 备用 Wi-Fi 设置…** 点「更换备用网络…」，用 USB 数据线连接所选设备。等待接线时可按 Esc 取消更换。

密码通过 USB 写入设备，不写入主机配置或日志。两款新版固件都支持个人网络和 PEAP/MSCHAPv2 企业网络，暂不支持网页认证或访客隔离。详见 [Passport 说明](firmware/release/folotoy-ai-passport/README.md)。

### 3. 接入你的 agent

安装器会自动检测 Codex CLI、Claude Code CLI、dsh 和 WorkBuddy，并合并所需 hooks。CLI 装在自定义位置时，从能运行对应命令的终端执行安装。如果命令只在别名里可用，可以先把实际可执行文件所在目录加到 `PATH`，或用 `--agent codex`、`--agent claude`、`--agent dsh` 显式写入 hooks。安装器会记住找到的 Claude 可执行文件，菜单服务登录后也能用它检查版本。

Codex CLI 默认使用 `~/.codex/hooks.json`，Claude Code 默认使用 `~/.claude/settings.json`。如果客户端使用自定义配置目录，按上面的 GitHub 下载步骤取得脚本，再把最后一行替换为下面的命令。菜单服务会记住这些目录。只改了一个客户端的目录，就只传相应变量。

```bash
CODEX_HOME="$HOME/自定义目录/codex" \
CLAUDE_CONFIG_DIR="$HOME/自定义目录/claude" \
bash agentreminder-install.sh --ref "$revision"
```

从仓库安装时，保留相同的环境变量，把最后一行改为 `bash install.sh`。后来才安装的 Agent 可以从 **本地 Agent 接入** 启用。

Codex 桌面端移到其他文件夹后，铃铛会从正在运行的应用和 macOS 注册的应用中查找。如果有多个副本或未找到，在 **本地 Agent 接入 → Codex 双端审批（桌面端）→ 选择桌面应用…** 中选实际使用的 `.app`。WorkBuddy 搬动后，可先打开一次，再从 **本地 Agent 接入** 启用。dsh 按表中的方法配置实际使用的 profile。

| Agent | 安装后要做什么 |
| --- | --- |
| Codex Hooks | 在桌面端「设置 → Hooks」或 CLI `/hooks` 审核并信任 AgentReminder 的 `PermissionRequest` 和 `Stop`。在 **本地 Agent 接入 → Codex Hooks** 可分别查看两个 hook 的信任状态，也可立即重新检查。 |
| Codex 桌面端 | 从铃铛选择 **本地 Agent 接入 → Codex 双端审批（桌面端）→ 启用**，再选择「现在重启」或「稍后重开」。需要审批时用手动审批，审核人设为用户。 |
| Claude Code CLI | 开启新的 `claude` 会话。支持 `AskUserQuestion`，2.1.76 及更新版本还支持 `Elicitation`。 |
| dsh | 在 profile 中安装 Claude Code hooks 桥接，合并 Cordis 示例，并将 `configPath` 指向 `~/.agentreminder/dsh-hooks.json` 的绝对路径。 [Cordis 配置示例](integrations/dsh/cordis.patch.yml) |
| WorkBuddy（macOS） | 重开 WorkBuddy。任务完成自动通知；命令触发 WorkBuddy 本地安全审批时，设备会提醒回 WorkBuddy 确认。审批提醒显示在「通知」。 |

### 4. 在 CLI 处理审批

1. 从铃铛选择「设置 → 发送测试通知」。也可以运行 `node ~/.agentreminder/app/host/agentreminder.js test`，在铃铛和已连接的设备中查看模拟审批。
2. 在项目目录打开新会话。Codex CLI 可用 `codex --sandbox read-only --ask-for-approval on-request` 测试，先在 `/hooks` 完成信任。Claude Code CLI 可用 `claude --permission-mode default`。请 Agent 执行一个需要批准的无害操作，例如创建临时测试文件。当前权限已允许的操作会直接执行。
3. 收到真实审批卡后，在铃铛或设备上选择「同意」或「拒绝」。选「回原 Agent 处理」或等待超时后，可回原终端处理提示。CLI 先等待审批 hook 返回，再显示原生确认。同一时间也能在原窗口审批的功能由 Codex 桌面双端审批提供。
4. 任务结束后，在铃铛的「通知」查看完成卡。若 Codex 启动失败或没有 `/hooks`，先用 `codex --version` 检查 CLI，再安装支持 hooks 的版本。

[Codex hooks 官方说明](https://learn.chatgpt.com/docs/hooks) · [Claude Code hooks 官方说明](https://code.claude.com/docs/en/hooks)

## 铃铛菜单怎么用

空闲时只显示铃铛。数字表示未读通知组数，待审批和可用更新有单独提示。将指针停在铃铛上可查看在线设备数。直接展开设备行即可重命名、配置 Wi-Fi 或更新固件。「添加设备…」会打开设置向导，遇到待配对设备时显示「继续配对…」。

| 入口 | 功能 |
| --- | --- |
| **通知** | 按主机、项目、对话分组，每组保留最新一条并显示接收时间。打开通知会标为已读，铃铛显示未读组数。在设备上清除一条通知，会把它从菜单栏和其他设备一并移除。子菜单里可以全部标为已读或清除所有通知。批量操作只处理打开菜单时列出的卡片，后来收到的通知会保留。 |
| **待审批** | 即使设备离线，铃铛也能显示审批和问题。打开卡片可以同意、拒绝、回答二选一或交回原 Agent。Codex 桌面双端审批在原窗口、铃铛或设备任一处处理后，其余位置会撤下卡片。「交回全部审批并清除通知…」需再次确认，审批交回原客户端，通知从本机和已连接设备上移除。 |
| **设备状态** | 每台配对设备显示名称或型号、编号末四位、通知通道、USB 接入和可用的电量读数。微雪充电时显示闪电和「充电中」。Passport 仅能确认 USB 主机接入。熄屏时保留最近读数，离线时隐藏电量。 |
| **添加设备…** | 自动检测 USB，按需下载、校验和安装固件，再引导配对。已配对的设备可以直接查看结果。 |
| **设备 → 重命名…** | 名称只在本机显示，最多 24 个字符。留空可恢复默认名。同名设备可看编号末四位区分。 |
| **设备 → 配对设备并同步 Wi-Fi…** | 仅在检测到该设备的 USB 连接后显示，可重新配对或主动同步当前网络。 |
| **设备 → 更新固件…** | 接入 USB 后自动读取固件版本，即使正在用蓝牙收通知，设备行也会显示 USB 上报的版本。有更新时显示「当前版本 → 可用版本」。未读到版本时请重插 USB。只用 USB 接入这一台，确认后才写入。同版本可重新刷写，设备版本更高时不降级。写入期间保持 USB 连接。 |
| **本地 Agent 接入** | 仅管理这台 Mac 上的接入。查看 Codex Hooks 的信任状态，并分别启停 Codex Hooks、Codex 桌面双端审批、Claude Code CLI、dsh 和 WorkBuddy。Codex 桌面设置在重开 ChatGPT 后生效。 |
| **联机服务** | 显示在线节点数，展开可看本机和其他电脑的数量。**初始化**生成并复制新组密钥，**加入联机服务**使用现有组密钥，**查看联机密钥**可查看或复制本机已保存的密钥。 |
| **设置 → 发送测试通知** | 快速验证菜单栏和本机设备是否能收卡。 |
| **设置 → 登录时启动** | 在 macOS「登录项与扩展」中显示为 AgentReminder。它启动铃铛和后台服务，并恢复已启用的 Codex Dock 配置。 |
| **设置 → 阻止闲置睡眠** | macOS 后台服务启动时默认开启，让 Mac 在锁屏或熄屏后保持系统唤醒。手动关闭后，下次启动仍保持关闭。 |
| **设置 → 自动检查更新** | 默认开启。首次启动和上次成功检查 24 小时后，静默检查 Mac 服务与两种固件包，失败后 1 小时重试。接入支持的 USB 设备时，如果距上次检查已满 1 小时，会提前联网检查。关闭自动检查仍会读取设备版本并与本机和缓存的版本比较。铃铛旁的 ↑ 表示有更新。设备信息不会上传。 |
| **设置 → 检查更新…** | 一次查看 Mac 服务和各台设备的版本。离线设备连接后再检查。即使 Mac 版本相同，也能发现更新服务上的新固件包。选择「安装固件包」会安装附带新固件的 Mac 服务并重开铃铛，保留配对和联机设置。设备不会自动刷写。 |

设备一次显示一张审批，默认等待 5 分钟。两个预设选项可以在设备上选择。多选项、文字输入和登录验证可回原对话完成。微雪短按 PWR、Passport 竖放时短按下键，可把问题交回电脑。

同步清除需将各台主机升级到 0.5.11、微雪升级到 0.3.17、Passport 升级到 0.3.21 或更新版本。启用了 Tailnet 的电脑也会同步清除。

主机 0.5.13 起，设备蓝牙重连后会收到仍在等待的审批，以及本机铃铛里最近 20 条未读通知。补发保留原接收时间，菜单栏已读、清除、同组替换的通知和已经结束的审批会跳过。已配对并使用兼容固件的设备只需更新主机软件即可使用。

关闭「阻止闲置睡眠」或停止后台服务会释放防睡眠状态。合盖、手动睡眠和低电量时仍遵循 macOS 的电源管理。无菜单栏的 Mac 可在 `~/.agentreminder/config.json` 中设置 `"preventIdleSleep": false`，再重启服务以关闭这项功能。

离开 Mac 时，可以按 **Control–Command–Q** 锁屏，让菜单栏和 Agent 继续在登录会话内运行。**Shift–Command–Q** 会退出登录并关闭菜单栏应用。「阻止闲置睡眠」只管理闲置睡眠。重新登录时，已允许的「登录时启动」会重新打开铃铛。接收端主机离线期间错过的审批不会补发，请回原 Agent 查看。 [Apple 键盘快捷键](https://support.apple.com/102650)

刷机时只接一块板。微雪串口若未出现，按住 **BOOT/−** 接入 USB，再松开。Passport 首刷前先备份原固件，刷机脚本会检查原有分区表。首次刷机时脚本会按需安装 esptool。 [微雪刷机说明](https://docs.waveshare.com/ESP32-S3-Touch-AMOLED-2.16/Instructions-For-Use) · [Passport 备份和恢复](firmware/release/folotoy-ai-passport/README.md#安装与恢复)

## 设备按键

AI Passport 在空闲页或通知页长按下键约半秒，可按「大声 → 小声 → 静音」循环切换。大声和小声都是相同的两声「滴滴」，切换时自动试听，重启后保留档位。

微雪空闲时显示主机，蓝牙、USB 和 Wi-Fi 标签绿色表示已连接，灰色表示未连接。无待审批时，30 秒后熄屏，首次轻触或短按只唤醒。通知页短按左键上一张、中键清除、右键下一张，触屏也可操作。空闲或通知页点音量按钮或长按右键，依次切换大声、小声、静音。有声档会试听两声。长按左键切换方向，音量和方向在重启后保留。审批页长按左键滚动、长按右键旋转。短按左键拒绝、中键回电脑、右键同意。按键位置以 USB 口朝下为准。 [微雪固件说明](firmware/release/waveshare-amoled-2.16/README.md) · [Passport 按键](firmware/release/folotoy-ai-passport/README.md)

## 更新或卸载

- **迁移到 SmartReminder**。请按本文开头的版本路径操作。0.5.46 只能接收可安装的签名更新；如尚未提供，可等待或手动原位升级，不要卸载。
- **更新 Mac 应用和 hooks**。可以从铃铛选择「设置 → 检查更新…」或直接点击第一层的新版提示，也可以重新运行安装脚本。升级会保留配对、联机配置和手动保存的休眠选项。手动运行脚本时可加 `--skip-hooks --no-pair` 仅更新应用及主机组件。升级保留未变更 Codex hook 的原条目及信任记录。定义变化时，按提示在「设置 → Hooks」或 `/hooks` 重新审核。其他 Agent 的 hooks 更新后，重开对应的 Agent。用 `--no-autostart` 安装时可跳过注册登录启动。
- **更新设备固件**。只用 USB 连接目标设备。如果本机已有新版固件，可从检查结果或设备菜单进入刷写确认。更新服务暂时不可用时仍可核对本机固件。
- **卸载**。执行 `bash ~/.agentreminder/app/uninstall.sh`，移除应用、主机程序和安装器管理的 hooks，保留配对记录、日志及其他 hooks。

## Linux、SSH 与命令行

以下为旧版命令；新用户及迁移后的用户请以 SmartReminder 安装说明为准。

Linux 运行同一安装脚本，通过 USB 使用。macOS 无图形会话或纯转发的场合可加 `--no-menu-bar`。远端只装 hooks 并转发至本机时，加 `--no-menu-bar --no-pair`。 [SSH 接入说明](docs/protocol.md#ssh-远程-agent)

- `node ~/.agentreminder/app/host/agentreminder.js pair` 通过 USB 手动配对。
- `node ~/.agentreminder/app/host/agentreminder.js status` 检查连接。可在 `~/.agentreminder/config.json` 中调整 `approvalTimeoutSec`，再重跑对应 agent 的安装并重开 agent。
- 从仓库运行 `bash flash.sh` 刷微雪或 `bash flash.sh --board folotoy-passport` 刷 Passport。加 `--check` 只校验镜像，加 `--port DEVICE` 指定串口。

## 多台电脑与多个设备

以下 Tailnet 配置仅适用于旧版 AgentReminder；迁移后的 SmartReminder 使用 Teneva Hub。

先让各台 Mac 登录同一个 Tailnet。

1. 在第一台 Mac 选择 **联机服务 → 初始化**。AgentReminder 生成并保存共享密钥，复制到剪贴板。
2. 在其他 Mac 选择 **联机服务 → 加入联机服务**，粘贴同一把密钥。
3. 任意已配置的 Mac 都可以选择 **联机服务 → 查看联机密钥**，查看或重新复制。配置完成后，菜单显示联机状态和查看密钥的入口。

运行 `bash install.sh --init-tailnet` 可在安装时直接打开初始化。使用 GitHub 下载方式时，在执行脚本的那一行加上 `--init-tailnet`。这个选项需要 0.5.8 或更新的 macOS 菜单栏版本。如果本机已经配置，则打开密钥查看。

打开铃铛菜单时，联机服务会检查同组电脑，结果最多缓存 30 秒。在线节点数包含正在监听的本机和通过共享密钥认证的其他电脑。仅出现在 Tailscale 列表里的电脑以及微雪、AI Passport 都不计入。检查不发送通知或审批。

联机服务启用后，Tailscale 自动发现电脑地址。各机器通过共享密钥认证后才转发卡片，组内需要允许访问 TCP `47323`。启用联机服务时会保留现有通知、审批和设备配对。 [Tailscale CLI](https://tailscale.com/docs/reference/tailscale-cli)

### 无菜单栏的主机

纯发起端可以用 `--no-menu-bar --no-pair` 安装，并单独启动服务。

在每台电脑的 `~/.agentreminder/config.json` 中合并以下字段，保留原有配对配置。所有参加的电脑使用同一把密钥。服务会通过 `tailscale status --json` 自动读取本机地址和在线对端，每 10 秒刷新。新增电脑后不需要修改其他电脑的配置。

```json
{
  "tailnet": {
    "enabled": true,
    "key": "替换为这组电脑共享的 64 个小写十六进制字符"
  }
}
```

在一台可信电脑上运行 `node -p "require('node:crypto').randomBytes(32).toString('hex')"` 生成一次密钥。通过私密渠道给参加的电脑配置相同的值，并将配置文件权限设为 `600`。服务先验证对端也持有密钥，再发送卡片。已有手动配置可删除 `listen` 和 `peers`，重启服务后切换为自动发现。

手动配置后，运行下面的命令。看到 `tailnet.listening: true` 后，可从任意成员运行 `node ~/.agentreminder/app/host/agentreminder.js test` 发测试卡。

```bash
node ~/.agentreminder/app/host/agentreminder.js stop
node ~/.agentreminder/app/host/agentreminder.js start
node ~/.agentreminder/app/host/agentreminder.js status
```

服务把收到的通知、审批和可交互问题广播给在线成员。各台 Mac 的铃铛和已绑定设备都可接收，发起电脑可以没有设备。最先到达发起服务的有效答复生效，其余铃铛和设备会撤卡。「回电脑继续」会把请求交回原对话。蓝牙重连可补发本机已收到的卡片，Tailnet 主机离线期间漏掉的事件会跳过。每台电脑可绑定多块板。

## 开发

运行 `node --test host/test/*.test.js`。在已登录桌面的 Mac 上运行 `bash host/test/menu-bar.sh` 可验证中英文菜单。微雪固件可用 `pio run -d firmware` 构建；Passport 用 `bash firmware/build-passport.sh` 生成固件和校验文件。 [协议与远程接入](docs/protocol.md)

Passport 企业 Wi-Fi：USB 配网可同步 Mac 当前已认证的 PEAP/MSCHAPv2 账号和服务器信任信息。钥匙串不提供账号时，会出现本机安全输入框。设备同时验证 CA 链和服务器证书指纹；公司更换服务器证书后需重新 USB 配网。EAP-TLS、TTLS 和 MFA 暂不支持。详见 [协议](docs/protocol.md)。
