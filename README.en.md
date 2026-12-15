# AgentReminder

[简体中文](README.md)

View agent notifications and pending approvals from the Mac menu bar. Pair a Waveshare ESP32-S3-Touch-AMOLED-2.16 or FoloToy AI Passport to receive cards, respond to approvals, and answer two-option questions on the device.

## macOS quick start

### 1. Run the installer

You need macOS 13 or later, Node.js 18 or later, Python 3, and Xcode Command Line Tools. Sign in to the Mac desktop, open Terminal, and run this command from the repository root:

```bash
bash install.sh --lang en
```

You can also install from GitHub without signing in. The installer reads the SHA-256 from the selected commit and verifies one Release archive containing the host, menu sources and both firmware bundles before extraction. If the asset is unavailable, retry later.

```bash
repo=popomars/agentreminder
revision="$(curl -q -fsSL --max-redirs 0 -H 'Accept: application/vnd.github.sha' "https://api.github.com/repos/$repo/commits/main")" &&
[[ $revision =~ ^[a-f0-9]{40}$ ]] &&
curl -q -fsSL --max-redirs 0 "https://raw.githubusercontent.com/$repo/$revision/install.sh" -o agentreminder-install.sh &&
  bash agentreminder-install.sh --ref "$revision" --lang en
```

After setup, click the **AgentReminder bell** in the menu bar. The installer puts a complete `AgentReminder.app` in your user Applications folder (`~/Applications`) and launches it through macOS. You can close Terminal. Setup registers the app to open when you sign in. Manage it under **Settings → Launch at login**. After quitting the app, choose Go → Go to Folder in Finder, enter `~/Applications`, and double-click **AgentReminder**.

### 2. Pair from the bell

**Device setup** opens once on first launch if no devices are paired. Choose **Set up later** to skip it and reopen it from **Add device…** in the bell menu. Macs with existing pairings skip automatic setup.

1. Connect one board with a USB data cable. Setup detects AgentReminder firmware and goes straight to pairing when available. Before flashing for the first time, back up the original firmware and select the correct model. Setup uses the bundled firmware or offers **Download and verify** if files are missing or damaged. Confirm the write and keep USB connected through restart.
2. If the pairing prompt is already on the device screen, confirm it there. If pairing times out, choose **Retry pairing** in the guide or **Continue pairing…** from the bell menu, then confirm on the board. Use the right button on a Waveshare with its screen facing you and USB port down. Use the middle function button on a Passport in portrait orientation.
3. Choose **Settings → Send test notification**. Check **Notifications** in the bell menu and look for the same card on the board. This test goes to the local service and its connected devices.
4. For wireless use on Waveshare, allow Bluetooth access when macOS asks and wait for the board to show a Bluetooth connection. Keep the board powered with a battery or USB power supply. You can reconnect the data cable at any time.

Local builds use ad hoc signing by default, so macOS may ask for Location access again after updates. To opt into stable signing, set `AGENTREMINDER_SIGN_IDENTITY` to the full 40-digit SHA-1 fingerprint of a code signing certificate when installing. The installer verifies and reuses that identity for subsequent updates and stops if signing fails. Changing identities may require fresh consent.

**Waveshare and AI Passport prefer Bluetooth LE** with Waveshare 0.3.34, Passport 0.3.33 and host 0.5.46. Allow Bluetooth when macOS asks. Reconnect USB once after upgrading to reuse an existing enrollment. The bell menu shows the active transport and USB attachment separately. You can unplug when Bluetooth LE or backup Wi-Fi is active and the board has power.

Both boards show the remaining battery percentage when available. A green bolt on Waveshare indicates charging. The USB symbol on Passport indicates a USB host connection and does not confirm charging. Unavailable readings stay hidden.

**Switching computers** — Connect the board to the new Mac over USB. Check the computer name on the device. To replace the previous pairing, press the right button on Waveshare or the middle button on Passport. Switching back also requires confirmation. Decline or wait 60 seconds to keep the current pairing. To retry on the same connection, use **Continue pairing…** in the bell menu. Reconnecting to the paired Mac needs no confirmation.

**Pair once and grant access as needed.** Choose Pair device and sync Wi-Fi… and respond to the separate macOS Bluetooth and Location prompts. If credentials are missing, pairing can request Keychain access once per network. Restore denied permissions in System Settings. First-time enterprise login still requires you to confirm server trust. When only the bell is visible, the app stays out of the Dock.

**Pairing includes optional backup Wi-Fi.** On first confirmation or manual pairing, the service tries to sync the current 2.4 GHz network. If you need to choose a network or fill in missing details, one window opens. Choose Skip to use Bluetooth alone.

After two seconds of authenticated Bluetooth, the board shuts down Wi-Fi. After eight seconds without Bluetooth, it tries the saved 2.4 GHz network. USB carries cards while both wireless links are unavailable. Reconnect USB after changing networks to try a silent 2.4 GHz sync. Use backup Wi-Fi settings in the bell menu to choose another access point or fill in missing details.

You can connect both boards to one Mac. Check the model and last four digits of the board ID in the bell menu before setting up backup Wi-Fi. Both boards support personal networks and PEAP/MSCHAPv2 enterprise networks.

### 3. Connect your agent

The installer detects Codex CLI, Claude Code CLI, dsh, and WorkBuddy and merges the required hooks. For a CLI installed in a custom location, run the installer from a terminal that can run the command. If you use an alias, add the executable's directory to `PATH`, or use `--agent codex`, `--agent claude`, or `--agent dsh` to write the hooks explicitly. The installer remembers the Claude executable it finds so the menu bar service can check its version after login.

Codex CLI defaults to `~/.codex/hooks.json` and Claude Code to `~/.claude/settings.json`. If either client uses a custom configuration directory, follow the GitHub download steps above and replace the final line with the command below. The menu service remembers the directories you pass. Set only the variable for each directory you customized.

```bash
CODEX_HOME="$HOME/custom settings/codex" \
CLAUDE_CONFIG_DIR="$HOME/custom settings/claude" \
bash agentreminder-install.sh --ref "$revision" --lang en
```

When installing from a checkout, keep the same environment variables and use `bash install.sh --lang en` as the final line. Use **Local agent integrations** to enable agents installed later.

For a relocated Codex Desktop app, the bell looks through running apps and apps registered with macOS. If there are multiple copies or none is detected, use **Local agent integrations → Codex Desktop approvals → Choose Desktop App…** and select the `.app` you use. After relocating WorkBuddy, open it once and enable its integration from the bell. Configure the dsh profile you actually use as shown below.

| Agent | After installation |
| --- | --- |
| Codex Hooks | Review and trust the AgentReminder `PermissionRequest` and `Stop` hooks in desktop **Settings → Hooks** or CLI `/hooks`. Open **Local agent integrations → Codex Hooks** in the bell to see each hook’s trust status or refresh it. |
| Codex Desktop | Choose **Local agent integrations → Codex Desktop approvals → Enable** from the bell, then choose **Restart Now** or **Reopen Later**. Use manual approval and set the reviewer to the user. |
| Claude Code CLI | Start a new `claude` session. AgentReminder supports `AskUserQuestion` and, on version 2.1.76 or later, `Elicitation`. |
| dsh | Install the Claude Code hooks bridge in your profile, merge the Cordis example, and set `configPath` to the absolute path of `~/.agentreminder/dsh-hooks.json`. [Cordis configuration](integrations/dsh/cordis.patch.yml) |
| WorkBuddy (macOS) | Reopen WorkBuddy. Task completions are forwarded automatically. When a command triggers WorkBuddy's local security approval, the device prompts you to return to WorkBuddy to confirm. Approval reminders appear under **Notifications**. |

### 4. Handle approvals in the CLI

1. Choose **Settings → Send test notification** from the bell. To send a sample approval to the bell and any connected boards, run `node ~/.agentreminder/app/host/agentreminder.js test`.
2. Start a new session in your project. To test with Codex CLI, run `codex --sandbox read-only --ask-for-approval on-request` and complete the trust review in `/hooks`. For Claude Code, run `claude --permission-mode default`. Ask the agent to perform a harmless operation that requires permission, such as creating a temporary test file. Operations already allowed by the active policy run directly.
3. Approve or deny from the bell or a board. If you hand the request back to the agent or the wait expires, handle it in the original terminal. The CLI waits for the approval hook before showing its own prompt. Simultaneous prompts are available through Codex Desktop approvals.
4. After the task finishes, look for its completion in the bell's **Notifications**. If Codex cannot start or has no `/hooks` command, check `codex --version` and install a version that supports hooks.

[Codex hooks documentation](https://learn.chatgpt.com/docs/hooks) · [Claude Code hooks documentation](https://code.claude.com/docs/en/hooks)

## Use the bell menu

Only the bell appears when idle. It shows unread groups as a number and flags pending approvals and updates separately. Hover over the bell for the online count. Open a device row to rename it, configure Wi-Fi or update firmware. **Add device…** opens the guide and changes to **Continue pairing…** when pairing is pending.

| Item | What it does |
| --- | --- |
| **Notifications** | Keeps the latest notice per host, project, and conversation with its receipt time. Opening a notice marks it read, and the bell counts unread groups. Dismissing a notice on a board removes it from the bell and other boards. Mark all as read and Clear all notifications apply only to cards listed when you opened the menu. New arrivals stay unread. |
| **Pending approvals** | Shows approvals and questions even when the board is offline. Open a card to approve, deny, answer a two-choice question, or hand it back to its agent. With Codex Desktop approvals enabled, settling a request in Codex, the menu, or on a board clears the other copies. **Hand back all approvals and clear notifications…** asks for confirmation before returning approvals to the originating clients and clearing notifications locally and on connected boards. |
| **Device status** | Shows each paired device, ID suffix, active connection, USB attachment and available battery percentage. A bolt and Charging indicate charge on Waveshare. Passport reports USB host presence only. Sleeping boards keep their last reading. Offline rows hide battery data. |
| **Add device…** | Detects USB boards, guides firmware download, verification and installation when needed, and shows pairing progress. |
| **Device → Rename…** | Set a local name of up to 24 characters. Clear it to restore the default. The ID suffix helps distinguish devices with identical names. |
| **Device → Pair device and sync Wi-Fi…** | Appears when this device is detected over USB. Pair again or sync its backup network. |
| **Device → Update firmware…** | Connecting USB automatically shows the firmware version reported over USB, even when notifications use Bluetooth. The device row shows “installed → available” for updates. Reconnect USB if the version is unknown. Connect only that device over USB and confirm before flashing. You can reinstall the same version. Downgrades are disabled. Keep USB connected during the update. |
| **Local agent integrations** | Manages integrations on this Mac only. Shows Codex hook trust and provides independent controls for Codex Hooks, Codex Desktop approvals, Claude Code CLI, dsh, and WorkBuddy. Codex Desktop changes apply after reopening ChatGPT. |
| **Tailnet service** | Shows the online node count. Expand to see this Mac and other computers separately. **Initialize** creates and copies a new group key. **Join Tailnet service** uses an existing group key. **View shared key** displays or copies the saved key. |
| **Settings → Send test notification** | Checks delivery to the menu and local devices. |
| **Settings → Launch at login** | Appears as AgentReminder in macOS Login Items & Extensions. It starts the bell and local service, and restores the Codex Dock configuration when enabled. |
| **Settings → Prevent idle sleep** | Defaults to on when the macOS service starts and keeps the system awake while the Mac is locked or the display is off. Turning it off is remembered across restarts. |
| **Settings → Automatically check for updates** | Enabled by default. Checks the Mac service and both firmware packages at first launch and 24 hours after success. Failures retry after one hour. Connecting a supported USB board also refreshes the catalog if the last check was at least an hour ago. Turning this off still allows local comparisons against bundled and cached versions. An ↑ beside the bell indicates an update. No device information is uploaded. |
| **Settings → Check for updates…** | Shows the Mac service and each device together. Reconnect offline boards to check them. New firmware packages on the update service are detected even at the same Mac version. **Install firmware package** installs the Mac service with the new images and reopens the bell, preserving pairings and Tailnet settings. It never flashes a board automatically. |

The board shows one approval at a time with a five-minute default deadline. For a question with two preset answers, use the indicated buttons. Return to the original conversation for extra choices, text input, or authentication. Press **PWR** briefly on Waveshare or the bottom function button on Passport in portrait orientation to hand a question back.

Synced dismissal requires host 0.5.11, Waveshare firmware 0.3.17, and Passport firmware 0.3.21 or later. It also works across hosts with the Tailnet service enabled.

Starting with host 0.5.13, a board reconnecting over Bluetooth receives any approvals still pending and up to 20 of the latest unread notifications from the local bell. Replayed cards keep their original receipt time. The host skips read, dismissed, and superseded notifications and settled approvals. For a paired board with compatible firmware, updating the host software enables this feature.

Turning off **Prevent idle sleep** or stopping the host service releases the sleep assertion. macOS still manages lid closure, manual sleep, and low battery. To turn it off on a headless Mac, set `"preventIdleSleep": false` in `~/.agentreminder/config.json` and restart the service.

Press **Control–Command–Q** to lock the screen while keeping the menu and agents in your signed-in session. **Shift–Command–Q** signs you out and closes the menu bar app. **Prevent idle sleep** only controls idle sleep. At the next login, **Launch at login** reopens the bell if macOS has granted permission. If the receiving host was offline when an approval was sent, check the originating agent for it. [Apple keyboard shortcuts](https://support.apple.com/102650)

Connect only one board when flashing. When the Waveshare USB port is missing, hold **BOOT/−** while plugging in USB, then release it. Back up your Passport before its first flash. The flasher checks the existing partition layout and installs esptool when needed. [Waveshare flashing guide](https://docs.waveshare.com/ESP32-S3-Touch-AMOLED-2.16/Instructions-For-Use) · [Passport backup and recovery](firmware/release/folotoy-ai-passport/README.md#安装与恢复)

## Board controls

On AI Passport, hold the bottom button for half a second on the idle or notification screen to cycle through Loud, Soft and Mute. Both audible levels preview the same double beep. The setting survives a restart.

On Waveshare, Bluetooth, USB and Wi-Fi labels turn green when connected and gray otherwise. With no approvals pending, the display goes dark after 30 seconds. The first tap or short press wakes the screen. In the notification view, press left for the preceding card, center to clear, and right for the next card. Touch controls do the same. On the idle or notification screen, tap the volume button or hold right to cycle through Loud, Soft and Mute. Both audible levels preview the same double beep. Hold left to rotate. Both settings survive a restart. On an approval, hold left to scroll or hold right to rotate. Short presses deny on left, hand back on center, and approve on right. Button positions refer to USB facing down. [Waveshare firmware guide](firmware/release/waveshare-amoled-2.16/README.md) · [Passport controls](firmware/release/folotoy-ai-passport/README.md)

## Update or uninstall

- **0.5.46 transition**. The bell checks only `updates.teneva.ai` for signed updates. Confirm an upgrade to SmartReminder to keep your settings and pairings in place. Older menus and fresh installs can still use GitHub. See the [migration guide (Chinese)](docs/smartreminder-migration.md).
- **Update the Mac app and hooks**. Choose **Settings → Check for updates…** or select the new version in the main menu or rerun the installer. Updates retain pairings, Tailnet settings, and an explicitly saved sleep preference. Add `--skip-hooks --no-pair` when running the installer to update just the app and host components. Upgrades keep unchanged Codex hook entries and preserve their trust. When a definition changes, follow the prompt to review it in **Settings → Hooks** or `/hooks`. Reopen other agents after their hooks change. Add `--no-autostart` to skip registering launch at login.
- **Update board firmware**. Connect just the target board over USB. When the newer image is already on this Mac, open the flash confirmation from the check results or device menu. Local firmware comparisons also work when the update service is unavailable.
- **Uninstall**. Run `bash ~/.agentreminder/app/uninstall.sh --lang en` to remove the app, host software, and installer-managed hooks while retaining pairings, logs, and unrelated hooks.

## Linux, SSH, and command line

On Linux, run the same installer and connect by USB. Use `--no-menu-bar` for a headless macOS installation. For a remote host that only forwards hooks, use `--no-menu-bar --no-pair`. [SSH setup](docs/protocol.md#ssh-远程-agent)

- Use `node ~/.agentreminder/app/host/agentreminder.js pair` to pair manually over USB.
- Use `node ~/.agentreminder/app/host/agentreminder.js status` to check connections. To change the approval wait, set `approvalTimeoutSec` in `~/.agentreminder/config.json`, rerun the installer for your agent, and reopen it.
- From a checkout, run `bash flash.sh` for Waveshare or `bash flash.sh --board folotoy-passport` for Passport. Use `--check` to verify the images or `--port DEVICE` to select a specific serial port.

## Multiple computers and devices

Connect the Macs to the same Tailnet.

1. On the first Mac, choose **Tailnet service → Initialize**. AgentReminder creates and saves a shared key and copies it to the clipboard.
2. On each other Mac, choose **Tailnet service → Join Tailnet service** and paste the same key.
3. On any configured Mac, choose **Tailnet service → View shared key** to display or copy the key again. Once configured, the submenu shows the group status and View shared key.

Run `bash install.sh --init-tailnet` to open initialization during installation. When installing from GitHub, append `--init-tailnet` to the line that runs the downloaded script. This option requires the macOS menu bar app version 0.5.8 or later. On a configured Mac, it opens the saved key.

Opening the bell menu checks for other members of the group. Results are cached for up to 30 seconds. The count includes this Mac while listening and other computers that authenticate with the same shared key. Tailscale discovery alone does not count, and paired boards are excluded. Checks send no notifications or approvals.

Tailscale discovers computer addresses automatically. The service authenticates peers with the shared key before forwarding cards. Allow TCP port `47323` between group members. Enabling the Tailnet service from the menu keeps existing notifications, approvals, and device pairings. [Tailscale CLI](https://tailscale.com/docs/reference/tailscale-cli)

### Headless hosts

A computer that only sends events can install with `--no-menu-bar --no-pair` and start the service separately.

Merge the following into each computer's `~/.agentreminder/config.json`, keeping existing pairing settings. Use the same key on each member. The daemon uses `tailscale status --json` to discover its local address and online peers every 10 seconds. Adding a computer requires no edits on existing members.

```json
{
  "tailnet": {
    "enabled": true,
    "key": "replace-with-the-same-64-lowercase-hex-characters-on-each-computer"
  }
}
```

Generate one key with `node -p "require('node:crypto').randomBytes(32).toString('hex')"`. Share it privately and set the config file's permissions to `600`. The daemon verifies that a peer holds the key before sending a card. To migrate from manual configuration, remove `listen` and `peers` together, then restart.

Run the following after configuring the service manually. When `tailnet.listening` is true, use `node ~/.agentreminder/app/host/agentreminder.js test` on any member to send sample cards.

```bash
node ~/.agentreminder/app/host/agentreminder.js stop
node ~/.agentreminder/app/host/agentreminder.js start
node ~/.agentreminder/app/host/agentreminder.js status
```

The service broadcasts supported notifications, approvals, and questions to online members. Each Mac's bell and its paired boards can receive them, and the originating computer can have no device. The first valid response to reach the origin wins and clears the other copies. **Continue on computer** hands the request back to the original conversation. Bluetooth reconnect can replay cards already received by the local host. Events missed while a Tailnet host is offline are skipped. Each computer can pair with multiple boards.

## Development

Run `node --test host/test/*.test.js`. On a logged-in Mac, run `bash host/test/menu-bar.sh` to check both menu languages. Build Waveshare firmware with `pio run -d firmware` and regenerate Passport binaries and checksums with `bash firmware/build-passport.sh`. [Protocol and remote integration](docs/protocol.md)

Enterprise setup reuses the current Mac’s authenticated PEAP/MSCHAPv2 session and network-specific Keychain account, with a local secure-input fallback. The board validates the CA chain and pins the accepted server certificate. A server certificate rotation requires USB resync. EAP-TLS, TTLS and MFA are not implemented. See the [protocol](docs/protocol.md).

When you see **Backup Wi-Fi saved**, choose **Done** or press Return. Notifications continue after you close the window. To switch networks, open **Bell menu → Device → Backup Wi-Fi settings…**, choose **Change backup network…** and connect that board with a USB data cable. Press Esc to cancel while waiting for USB.

Passwords go to the device over USB and stay out of host settings and logs. Passport 0.3.23 and later support personal and PEAP/MSCHAPv2 enterprise networks. Captive portals and guest isolation are unsupported. See the [Passport guide](firmware/release/folotoy-ai-passport/README.md).
