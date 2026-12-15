# Current Sprint

- Install signed SmartReminder updates from the menu bar.

- Distinguish Codex CLI hooks from desktop approval mirroring in the menu.
  Detect native CLI installs and remember custom Codex and Claude settings directories.
- Ship a host and firmware installer that uses the same Git commit for both.
- Verify the five-minute approval deadline, physical device queue and source metadata.
- Keep one local daemon. Use a CoreBluetooth helper only for a paired macOS device and the Codex bridge only for the desktop session.
- Provide Chinese and English setup and removal instructions.
- Route supported human-input events to the shared device queue with an explicit desktop handoff.

USB and macOS Bluetooth have passed a physical device round trip. Codex desktop command approvals, physical queue counts, two-choice rendering and desktop handoff have been exercised. A logged-in Claude session, a real dsh profile, Linux hardware, and managed cloud approvals remain outside the verified matrix.

Host v0.4.4 and firmware v0.3.5 add receipt times and group completion cards
by host, project, and conversation. The new firmware was flashed and connected
over USB and Bluetooth. Visual layout and physical controls in this build
still await manual confirmation.

The multi-host branch adds automatic Tailnet discovery and peer fan-out to the
daemon. Integration tests cover three daemons with simulated device links.
Two Macs discovered each other without configured addresses and sent a test
notification and approval to physical devices over USB and Bluetooth. Approving
on the USB device cleared the same card on the Bluetooth device, as confirmed
on its screen.

The macOS installer places the signed bundle in the user’s Applications folder
and opens it through Launch Services. The bell starts or connects to the local
daemon. The menu offers a local test notification and optional Codex Desktop
approval setup. On a Mac with two
paired boards, the menu showed two unread notifications and one pending
approval. Opening a notification reduced the unread count to one, and settling
the approval on a board cleared the pending count. Re-pairing the Waveshare
through the menu saved its new key and authenticated a Bluetooth reconnect. The
Passport enrollment was retained.

Menu bar v0.5.2 was installed and tested on the Mac. The completion entry showed
the host, project, conversation, and completion status. Clearing only
notifications left the pending approval in place. Clearing both reset the two
counts, withdrew the card from the physical device, and returned the approval
to its originating client.

Dismissed notifications now clear by card ID across boards and Mac inboxes
on the same host or Tailnet group. This keeps newer cards from the same
conversation visible and lets reconnecting boards catch up on recent clears.

The macOS daemon defaults to preventing idle sleep while retaining normal
display sleep. The bell remembers an explicit off preference, and the
assertion follows the daemon's lifetime.

The bell participates in the same approval queue as devices and Tailnet peers.
It can keep an approval open through a board disconnect. Codex Desktop
resolution removes the card from the bell and connected devices.
Reconnecting Bluetooth boards receive those outstanding approvals and up to
20 unread notifications from the current inbox.

The Agent integrations menu shows Codex Desktop approvals alongside the hook
integrations, with shared status labels and enable/disable controls. Changing
the Codex setting offers to reopen ChatGPT now or later.
Codex Desktop can be discovered through macOS or selected from the menu.
The installer retains the Claude executable found on the shell's PATH so
menu setup can detect hook support after login.

The Tailnet service menu provides separate Initialize, Join, and View shared
key actions. The installer can open Initialize with `--init-tailnet`. A Mac
already in a group can view and copy its saved key. Two isolated daemons
exercise group setup and preserve their inboxes and service processes.

The installer and menu support WorkBuddy Desktop. Its Stop hook forwards
completion, and a command safety audit event produces a reminder to confirm
in WorkBuddy. The menu switch controls both paths independently of other agents.
WorkBuddy 5.11.3 on macOS delivered both cards to a physical AI Passport.

The AgentReminder login item now restores Codex Dock configuration and
removes the legacy AgentReminder-owned shell LaunchAgent during migration.
The migration and restoration of the GUI environment were verified on the Mac.

The menu notification list retains the latest entry and receipt time per host,
project, and conversation. Unread counts and clear actions use the displayed
entries. Clearing an older snapshot cannot clear a replacement notification.

The menu bar uses one entry for firmware setup and updates. Waveshare can be
flashed before it can pair, while Passport requires its compatible factory
partition layout. The installer verifies both firmware sets. The daemon keeps
its inbox and releases the USB port until the flasher exits.

See [Chinese setup](../README.md), [English setup](../README.en.md), [protocol](protocol.md), and [progress](progress.md).

The FoloToy branch adds AI Passport community-play and application-only images.
On a Passport with identities and assets adjacent to the factory app, the
application-only install kept the original partition table, NVS and assets
byte-for-byte before boot. The board booted, passed its font self-test and
accepted USB traffic. Passport firmware v0.3.6 puts key hints along the right
edge at the three side-key positions. The layout coordinates were checked with
LVGL and the new firmware passed its USB handshake. The center side key
confirmed USB enrollment. With USB disabled in the test daemon, the Passport
reconnected over Bluetooth after a daemon restart, returned an approval
and displayed the completion notice.
See [FoloToy feasibility](folotoy-feasibility.md).

Passport v0.3.13 adds a short doorbell chime for new cards with steady screen brightness.
Holding the lower right button on the idle or notification screen toggles the chime
and saves the setting to device storage.

Passport v0.3.14 adds landscape. Holding the middle button rotates the current
screen. Landscape puts the three action labels along the top edge, and the
selected orientation is saved on the device. On the Passport, the landscape
approval labels lined up with the physical buttons and a short middle press
approved the test card. After a restart, USB and Bluetooth reported landscape.

Passport v0.3.15 uses the landscape idle screen width for the host and parallel
Bluetooth and USB status. Its two-note alert is about 0.1 seconds long.

Passport v0.3.16 displays sound state on the landscape idle and notification
screens. A silent playback test was clean. On the device, the former
98 ms tone took 638 ms to synthesize and feed through I2S. The new 72 ms single
tone is synthesized before I2S starts, and its peak PCM level is 3 dB higher
than the single-tone sample played during the audition.

Passport v0.3.17 places sound state below the two connection indicators on the
landscape idle screen and moves the content up to keep the final line visible.
The device reported 87 ms for PCM output including the drain wait. The listener
confirmed both a complete status line and clean sound.

Passport v0.3.18 centers the landscape idle footer and raises the alert's PCM
level by 6 dB while retaining headroom.

Passport v0.3.19 aligns the landscape idle footer with the host name at the left.

Passport v0.3.20 gives the host and project separate full-width lines on
landscape cards.

The installer accepts `--flash --board folotoy-passport`. It stages the Passport
package from the same revision as the host, validates the existing partition
layout, and writes only the factory application. Uninstall removes the staged
images and keeps pairing data.

Host v0.4.5 keeps multiple enrollments in one daemon. Automated tests cover
two paired boards receiving the same message and the first decision clearing
both cards. Passport has also reconnected to this version of the main daemon.

Waveshare uses the shared ES8311 chime for new cards and controls its
onboard speaker amplifier during playback. The listener heard v0.3.7 in an
isolated USB test. Waveshare v0.3.8 keeps the 80 ms amplifier wake delay and
uses a quieter 140 ms cue with a gentler envelope. The board reconnected over
USB and Bluetooth and reported playback for both isolated USB test cards.
Waveshare v0.3.9 lowers the PCM peak by about 3 dB while retaining the cue
length and envelope. It was flashed and logged one isolated USB playback.
Waveshare v0.3.10 halves the PCM amplitude again and passes an isolated USB
playback test.
Waveshare v0.3.12 uses two 40 ms tones separated by 120 ms. The first tone
starts after 70 ms of silence following DAC unmute. The listener heard both
tones during an isolated USB test.
Waveshare v0.3.13 reduces each tone to 30 ms and its PCM peak by about 2 dB.
An isolated USB test logged playback on the board.
Waveshare v0.3.15 reduces the PCM peak to 1500 after a further volume
reduction, keeps the two 30 ms tones and passes an isolated USB playback test.
The listener approved this cue after a Waveshare-only replay.

Waveshare v0.3.16 shares the Passport-style idle view, one-card notification
paging and approval reading behavior. The Waveshare touch controls and
physical keys support muting, and the device stores the sound and orientation
settings. The host suite, both firmware builds and the package checks pass.
A headless LVGL check verified paging, mute, rotation and rotated touch hit
testing. On the Waveshare board, the listener confirmed the Passport-style
idle layout and physical paging and clearing. After a single touchscreen tap
to mute, a device reboot preserved the setting. Two test notifications and
one approval rendered without an audible cue.

The Codex Hooks menu reports the desktop or CLI trust status for Stop and
PermissionRequest. Unchanged upgrades retain their original entries and
trust. A test with an isolated Codex configuration confirmed that changing
the approval timeout marks only PermissionRequest for review. A local upgrade
preserved both trusted hooks. On November 26, a real Codex completion at 21:21
reached the other Mac's menu bar and its Bluetooth-connected AI Passport
over Tailnet.

## 2026-12-14: Passport Wi-Fi pairing branch

Branch `feat/passport-wifi-priority` adds host 0.5.15 and Passport 0.3.22.
USB pairing syncs current macOS Wi-Fi and Keychain credentials, with a native
Location permission path and manual USB fallback. Passport uses authenticated
Wi-Fi and USB, omitting BLE to fit the original 3 MiB app partition. Unique
hostnames support multiple boards; Wi-Fi takes priority for cards.

Host tests cover credential reads, validation, USB acknowledgements, encrypted
TCP, transport preference, replay, installation and existing behavior. Both
firmware builds, Swift typecheck and Passport packaging pass.

The physical Passport was flashed on December 14 after saving a complete
8 MiB Flash backup and the prior host installation locally. Application-only
write verification passed. Separate device digest checks confirmed the original
partition table and the identity/assets region at 0x310000 remained unchanged.
The board rebooted into 0.3.22, passed its font check and reconnected over USB;
host 0.5.15 is installed and the board reports Bluetooth disabled. USB pairing
was confirmed on the device. The connected Mac uses WPA2-Enterprise, which
this build does not implement, and automatic password retrieval was unavailable.
Wi-Fi association, unplugged approvals and battery life remain unverified.
Prior Bluetooth acceptance records refer to earlier firmware.

## 2026-12-14: Company Wi-Fi and menu fallback delivered

Passport 0.3.23 and host/menu 0.5.18 implement the observed company network's
PEAP/MSCHAPv2 authentication with a CA chain and a Mac-accepted server leaf pin.
A separate 2.4 GHz SSID is selectable without changing the Mac's association.
The owner confirmed the enterprise login flow. Current-session metadata,
network-specific Keychain credentials and server trust were read through native
APIs; no account/password values were saved in the repository or host config.

Physical acceptance: the board associated with the company 2.4 GHz network,
reported pinMatched=true and tlsFlags=0, and established an encrypted service
connection using its USB-learned IP. The service then paused its USB transport:
a local test notification was delivered over Wi-Fi, authenticated heartbeats
continued, and the USB configuration channel was restored. The final service
stayed connected across multiple ordinary heartbeat intervals. Bluetooth stayed
off. The USB serial device was later absent while the authenticated Wi-Fi
service remained online. USB was available again in a later check.
Battery life and cold-start acceptance remain open.

The bell now includes Wi-Fi settings with device/network selection, native
secure password fields, CA/pin fallback and live association/service status.
The installed window was visually inspected. Ordinary approvals no longer block
Wi-Fi configuration; pairing/flashing still does. A bounded connection deadline,
per-socket callbacks and less aggressive kernel keepalive support recovery on
enterprise LANs. Host tests cover stalled lookups and stale socket errors.

Final host suite: 66 passed. Passport packaging, Swift compilation and package
range/hash checks pass; Waveshare's shared-code regression build is also checked.

## 2026-12-14: Automatic setup and stable completion (0.5.20)

The installed host/menu now reads available service and Mac profiles first and
asks only for missing fields. For a new enterprise network, macOS performs login
and the user's server-trust confirmation; pending setup retries discovery and
continues when authenticated trust is available. It never bypasses certificate
verification. Credentials stay in a bounded 20-minute process-memory cache;
only nonsecret network/trust metadata is persisted.

A live authenticated Wi-Fi service connection now ends setup immediately, even
when Mac credential discovery reports a missing session. The window displays a
stable completion state and stops profile reads; only explicit Change network
reopens setup. Temporary disconnection after success displays reconnection,
without restarting onboarding. Background certificate checks no longer toggle
busy controls, and late profile responses cannot overwrite completion.

Chinese and English privacy purpose resources now explain that macOS requires
Location authorization for Wi-Fi names/scanning; the app does not request location
coordinates. Both resources are included in the installed app.

The installed completion screen was inspected with the physical device connected.
First-login/certificate transitions are covered by host tests; this update did
not disconnect the working company network to repeat first-login acceptance.

Validation for 0.5.20: 73 host tests passed; Swift completion/reconnection/edit
presentation checks passed; the installer compiled the native app successfully.
Repeated native window snapshots retained the completed state, and the local
service reported version 0.5.20 with Wi-Fi as the active device transport.

## 2026-12-14: Follow Mac network changes (0.5.21)

The menu's existing two-second timer observes the current SSID and radio band,
including while the setup window is closed. An association change invalidates
loaded form secrets and any outstanding profile response. Automatic discovery
uses the current Mac network instead of a saved form target or the device's last
network; explicit user-selected targets stay scoped to that network. A live
working device connection still remains a completed setup.

Native discovery checks 2.4 GHz availability before any credential lookup. A
network seen only on 5/6 GHz gets a dedicated compatibility message and never
enters Keychain lookup. A unique matching 2.4 GHz SSID remains auto-selectable.
While the window is waiting for a compatible access point, bounded discovery
retries every 15 seconds; scan also triggers a profile refresh.

Automatic profile reads disable Keychain interaction in the isolated helper.
The helper has an independent 25-second watchdog (including synchronous native
calls), the host kills an unresponsive profile helper after 30 seconds, and the
window's request deadline is 35 seconds. Timeout has a distinct user message.
No Wi-Fi credentials are printed or persisted by this change.

Validation: the full host suite passed 75 tests; the final timeout-classification
change then passed all 10 setup tests. Swift presentation checks and installer
compilation passed. On the installed 0.5.21 app, current-network discovery returned
unsupported-band in about 2.3 seconds; the native settings window displayed the
current SSID rather than the old company SSID and its 2.4 GHz requirement.
Actual association with a newly enabled 2.4 GHz access point remains pending.

## 2026-12-14: USB-first setup with minimal interaction (0.5.22)

Each USB attachment now starts one fresh setup attempt. Unknown devices receive
one on-device pairing confirmation; the menu still supports manual pairing.
Enrolled compatible devices skip repeated pairing and re-read the current Mac
network before syncing. A replug creates a fresh attempt even if discovery for
the previous attachment is still running. Old/disconnected links cannot send or
save the new result. Manual pairing can retry a completed attempt on the same
attachment, while concurrent retries share the active operation.

If the Mac is using 2.4 GHz, available settings sync automatically. If it is
using another band, the owner chooses a 2.4 GHz SSID from the detected list;
settings are then loaded and synced without another Connect click when complete.
Only missing credentials require input. The normal window hides the single-device
selector and inferred authentication settings; technical fallback stays Advanced.
Pairing and Wi-Fi setup notices focus the affected USB device.

Validation: all 82 host tests passed, including per-attachment deduplication,
replug refresh, network choice without partial sends, stale-result rejection,
wireless/unpaired exclusion, and manual retry. Native compilation and Swift
presentation checks passed. The installed minimal window hides the single-device
and inferred authentication selectors. Live acceptance stopped at macOS Wi-Fi
read authorization on this build; it did not establish a new 2.4 GHz connection.
The visible app now requests Location authorization when needed; permission-wait
states retry automatically after authorization. System Settings inspection was
unavailable, so the final OS permission flow still needs user confirmation.

## 2026-12-15: USB recovery and discoverable setup windows (0.5.24)

The Mac reported a secured personal network while older metadata marked the
same SSID open. The Passport had returned reason 15. Fresh discovery now
requires current evidence of an open network before sending an empty password.
USB setup can request Keychain access once when silent reading fails.

The installed service detected the board, obtained a USB save acknowledgement,
and established authenticated Wi-Fi. A controlled five-second serial pause kept
Wi-Fi online. After the port reopened, detection and saving took roughly three
seconds. Reapplying settings restarted the device radio and Wi-Fi returned
about five seconds later. This checks the serial lifecycle with the cable
attached. Earlier physical disconnects lacked a recorded close reason.

USB heartbeats refresh the on-device host identification and probe a stale port
before closing it. Serial closure reasons are logged without credentials.
User-facing windows enable the Dock while the menu remains available. The
completion layout detaches the single-device form grid and sets an explicit
width so no hidden column can compress the heading or buttons.

The host suite passed 86 tests. Swift presentation checks passed.

## 2026-12-15: Passport reconnect and same-network checks (0.5.26)

Replacing the menu bundle without changing its version left the running
daemon reporting EPIPE and repeated EHOSTUNREACH while a separate local
process could still reach the device server. The precise OS cause remains
unconfirmed. An installer replacement now uses the existing local daemon
handoff for Wi-Fi pairings, including the inbox and pending approval checks.
Ordinary menu startup and connection retries do not trigger this handoff.

On the connected Passport, the replacement daemon authenticated in about
300 ms. A controlled serial pause reopened USB and fresh discovery reported
already-connected in under three seconds. No settings were rewritten.
The Mac helper now returns the current SSID on successful reads and discards
results if the association changes during the scan.

Verified compact reconnect and connected windows in the installed app.
Reconnection uses a neutral Close button without a Return shortcut.
Successful authentication changes it to the default Done button.

## 2026-12-15: Bluetooth LE first on AI Passport

Host 0.5.27 and firmware 0.3.24 support authenticated Bluetooth LE with
optional personal or PEAP/MSCHAPv2 Wi-Fi backup, USB enrollment and fallback.
The bell shows the active transport and USB attachment. Bluetooth permission
and power issues link to macOS settings. Automatic dual-radio setup leaves
missing Wi-Fi details in the menu. The settings window distinguishes a saved
backup from a live Wi-Fi session.

The C3 requests controller modem sleep with the main crystal, 0 dBm transmit
power, 500–750 ms advertising, 60–90 ms connection intervals and peripheral
latency 3. Actual parameters depend on the central. CPU frequency is 80 MHz.
After 30 seconds without a pending approval the display backlight turns off.
New cards and physical input wake it. A wake tap does not dismiss a card.

Both firmware targets built. The packaged Passport application fits the
3 MiB partition. Both SHA-256 checks passed. The build-time font comparison
verified all 21,703 glyphs including metrics and pixels. The 92 host tests,
Swift presentation tests and native firmware logic tests passed. Physical
BLE authentication, fallback, display, sound and current draw on this build
still require a device run.

## 2026-12-15 — Passport pairing and double notification tone

Host 0.5.28 combines USB pairing with optional backup Wi-Fi. On a newly
approved enrollment or explicit menu pairing, missing settings open one
device-specific form with Skip. Reattachments remain silent on dual-radio
boards. The bell distinguishes a saved backup from the active transport.

Passport 0.3.25 plays two 72 ms tones 100 ms apart with a 2.9 dB increase
in digital amplitude. Reusing one PCM buffer preserves memory. Mute and the
one-second cooldown remain in effect. The published board interfaces do
not document a vibration motor.

Both firmware builds and Passport SHA-256 checks passed. Native tests
covered both waveforms and the cooldown. All 21,703 glyphs matched.
The Mac menu built, the Swift presentation checks passed, and 93 host
tests passed with loopback enabled.

Installed host 0.5.28 and verified an app-only USB update from 0.3.23
to 0.3.25 on a paired Passport. Both enrollments and the stored Wi-Fi
settings were retained. The board connected via Wi-Fi during BLE discovery.
Two BLE handshakes disconnected before the third authenticated. The menu
reported BLE delivery and the board reported modem sleep and Wi-Fi standby.
One local test notification went over BLE and the USB log confirmed 264 ms
of PCM playback. Fresh Mac network discovery returned `permissions-required`.
First-time enrollment, BLE loss after connection, speaker loudness and
current draw remain unverified on this build.

## 2026-12-15 — Compact Passport links and Mac pairing permissions

Passport 0.3.26 keeps all three link names in one row in either orientation.
Green indicates a connected service channel. Gray includes standby Wi-Fi.
The labels use 167 of the 178 available portrait pixels including spacing.
Both targets built, the app and full image digests passed, the packaged
app contains no connection suffixes, and the glyph comparison passed.

Mac 0.5.29 handles manual pairing consent in one flow. It offers one
interactive Keychain lookup per selected network, distinguishes radio and
probe errors from Location permissions, and shows the Dock icon only for
a dialog or visible/minimized settings window. The installer supports a
verified, opt-in signing identity. All 95 host tests, Swift presentation
checks and the optimized menu build passed. The Keychain suppression API
still emits a deprecation warning.

Verified an app-only USB flash to 0.3.26. The board rejoined over BLE
and reported playback of a test notification. Both device registrations
and their saved network settings survived the update. The new display
and perceived sound level still need physical confirmation.

Installed Mac 0.5.30 with the same local signing identity as 0.5.29.
The running menu passed signature verification. Silent profile reads
now wait up to two seconds for an existing Location grant. The service
identified the saved network twice. A new password lookup still needed
Keychain consent and the existing backup remained in place.

AppKit checks covered the default Done button, Return key, reconnect,
reopening and editing in both languages. The host suite passed 95 tests.

## 2026-12-15 — Passport 0.3.27 and Mac 0.5.31

The board uses a 30-second fast advertising window and delays its idle
connection request until after authentication. The Mac retries a lost
authenticated helper on the next poll. The PCM comparison
measured +7.16 dB RMS across the synthesized cue relative to 0.3.26.
The two 1175 Hz beeps last 100 ms each with 85 ms of silence between them.
Speaker loudness and long-term battery life remain unmeasured.

Both board targets built. The radio, BLE timing, cooldown, and both cue
tests passed, as did 96 host tests and the release image checksums.
Verified the app-only flash, same-identity Mac update and saved pairings.
With 0.3.27 and USB attached, stopping only the paired BLE helper three
times took 17.05–17.71 seconds to restore BLE on host 0.5.30. On host
0.5.31 the same test took 2.38–2.49 seconds with one attempt each.
The new daemon started and authenticated BLE in 1.99 seconds. One BLE
test card was delivered and the device logged 298 ms of PCM playback.
The trials covered local recovery. Range and interference remain untested.

## 2026-12-15 — Passport 0.3.28 audible double beep

The listener heard only one beep on 0.3.27 despite a successful PCM
write. The exact cause was not isolated. Passport now streams 200 ms
of silence after unmute, two 120 ms tones separated by 208 ms, and
64 ms of silence before draining the DMA buffers. Frequency and peak
amplitude are unchanged. The worker counts separate groups of nonzero
blocks after successful I2S writes.

Both board builds and cue tests passed. The application-only update and
the local menu firmware package passed verification. After BLE reconnect,
one test notification produced two logged PCM bursts in 722 ms. The
listener confirmed two distinct beeps on the physical Passport.

## 2026-12-15 — Passport 0.3.29 local volume

Holding the bottom button on idle or notification screens cycles Loud,
Soft and Mute. Both audible levels preview the same double beep. The
11,392 samples of the loud waveform matched 0.3.28 exactly. Soft
measured 6.02 dB lower in PCM. Key, cooldown, volume, radio and font
checks passed. Both firmware targets built and the Passport release
checksums passed. The app-only flash restored BLE with Wi-Fi on standby
and the prior enabled setting reported Loud. The local menu's package
also matches the flashed release.

## 2026-12-15 — Release verification for 0.3.29 and 0.5.31

The USB log recorded Soft, Mute, Loud and Soft in order. Each audible
selection wrote two PCM bursts. Mute produced no preview. The last observed
selection was Soft, while the original hello still reported Loud. Treat
the handshake value as a snapshot. Soft after a cold boot and battery
runtime still need hardware checks.

All 96 host tests passed, including a simulated GitHub install verifying
the Wi-Fi helper, localized permission strings and default signing behavior.
The AppKit button checks passed. Repackaging produced byte-identical images
in the checkout and the Mac menu. The application has 75,680 bytes left in
the factory partition. The Mac detected the saved SSID without prompting.
The silent lookup did not return a password. The existing backup remained
configured. A fresh enterprise login on this build remains unverified.

**Resolved below in 0.3.30 and 0.5.32** — A simulated return to Mac A after pairing on
Mac B reached Wi-Fi setup with no fresh approval. The board reports only
whether it has a key. A's stored key can be stale. Check that the pairing
still matches before automatic provisioning and provide a confirmed USB
re-pair path. Preserve silent reattachment for a matching pair. No real
pairing keys were changed in this check.

## 2026-12-15 — Passport 0.3.30 and Mac 0.5.32 USB re-pairing

The Mac checks the device's saved key on each USB attachment. A stale
pairing triggers one on-device request showing the computer name and the
effect of replacing the old pairing. A manual retry remains available.
Wi-Fi setup waits for verification and drops stale cached lookups on a
confirmed switch. Updating a paired board preserves the enrollment.

All 100 host tests passed, including two isolated Mac configurations and
a simulated Passport switching A → B → A. Tests cover denial, timeout,
manual retry, a bad acknowledgement, an old challenge, a late credential
lookup, preserving another device, and silent reattachment. Both boards
built. Passport key, radio, sound, font and Mac AppKit checks passed.

Installed 0.5.32 with the existing development identity and verified the
running app's signature. Flashed only the 0.3.30 application partition
after checking the table and image. The device verified the write hash.
The existing Passport passed USB verification on restart, reconnected over
BLE and retained its soft sound level and Wi-Fi standby configuration.
After a heartbeat the menu still showed BLE with USB attached, with no
pending setup. Both local enrollment keys and network metadata matched
the backup. The real Passport stayed paired to the same Mac throughout.

## 2026-12-15 — Waveshare 0.3.31 and Mac 0.5.33

Waveshare now uses the verified USB pairing flow, authenticated BLE
with controller sleep and delayed Wi-Fi fallback. The Wi-Fi backup
supports personal networks and PEAP/MSCHAPv2. The menu identifies the
board model alongside the last four ID digits. Touch or hold the right
key to cycle volume. Loud and soft use the same double beep. The first
tap after display sleep only wakes the screen.

Both firmware targets built. All 101 host tests, the AppKit checks,
hardware key and radio timing tests, and stereo waveform tests passed.
Verified 4,233 Waveshare metadata glyphs and 21,703 Passport glyphs.
The S3 image leaves 52,384 bytes in its application slot. The signed
Mac update preserved both enrollment records. On a 16 MB S3, verified
the chip ID and partition layout, backed up the old 6 MiB app slot and
wrote only the application at 0x10000. The image hash and partition
table verified. The board reported font and BLE modem sleep success.
The new USB check detected a stale enrollment on this computer.

After physical confirmation the S3 verified its new pairing and connected
over BLE. The user distinguished both notes of a targeted test. Serial
diagnostics recorded two PCM bursts on loud and on the soft preview.
The Mac supplied the current 2.4 GHz personal network over USB. An initial
live failover revealed that learning an IP from an authenticated mDNS
connection caused the manager to unnecessarily close that same socket.

Mac 0.5.34 keeps that socket and pauses futile wireless retries during
a confirmed USB mismatch. All 102 host tests passed. The signed upgrade
retained both pairings and networks. In a second test with only the S3 BLE
helper interrupted, encrypted Wi-Fi took over after 13.2 seconds, stayed
online across a heartbeat, and yielded to BLE when the helper resumed.
USB reported Wi-Fi standby again. The Passport stayed online during the
test. S3 enterprise association and battery runtime still need field tests.

## 2026-12-15 — Waveshare 0.3.32 local font optimization

Both firmware targets built. The first S3 candidate was 5,199,920 bytes, leaving
1,091,536 bytes in the existing slot. Static RAM grew by 336 bytes.
The host comparison matched LVGL metrics and pixels for 21,703 body
glyphs, ten additional aliases and 4,233 metadata glyphs. Both 24 px
font and label checks passed. Bootloader and partition bytes match
0.3.31. The packaged image is still 0.3.31.

An instrumented 0.3.32 build on the S3 scrolled the same synthetic
notification by 6 px per step. Across 100 frame intervals per run,
top-key mode improved from 7.41 to 18.51 fps with glyph caching.
Side-key mode improved from 7.15 to 15.88 fps. All four start/end
framebuffers matched byte for byte across builds. This measures LVGL
through the last panel write. Physical touch latency remains unmeasured.
Native font comparison passed with caching and simulated PSRAM failure.
Backed up 0.3.31 and installed the uninstrumented cached 0.3.32
(5,200,160 bytes) on the S3. Verified the write and partition table,
font self-test, BLE reconnection, USB key proof and saved Wi-Fi.

## 2026-12-15 — Local battery indicator builds

Waveshare 0.3.33 reads the AXP2101 battery-present flag and SOC.
Passport 0.3.32 uses the optional CW2017 on the existing audio I2C
bus. Poll while awake without reloading the card. Hide missing or
invalid readings, including a gauge reporting zero cell voltage at
startup. Keep the existing calibration. Both builds and reading
boundary tests passed.

Verified the 0.3.32 rollback image against the S3 before writing only
the Waveshare 0.3.33 application. The image hash and partition table
verified. USB and BLE reported 9% after reboot. Four USB heartbeat
replies over 32 seconds and a fresh handshake also reported 9%. The
temporary test card was dismissed. This checks reporting on USB power.
Charge calibration and discharge behavior remain unverified.

## 2026-12-15 — Passport battery verification and power icons

The first 0.3.32 test found an asleep CW2017. Wake alone restored voltage
but SOC remained invalid. All 80 profile bytes were zero. The original
application referenced an older 520 mAh profile. With the owner's choice
of FoloToy's current Wanli profile, installed the opt-in Passport 0.3.33
application. Verified the flash write and unchanged regions below
0x10000 and above the 3 MiB application budget. The live factory partition
extends to 0x800000, so the write was deliberately capped at 0x310000.

Gauge readback matched the vendor file. Five samples yielded 4.146 V
and 97.40625% SOC. USB and BLE reported 97% and USB host presence after
restart. Four direct USB heartbeats over 32 seconds agreed. The test card
produced two PCM bursts. This demonstrates readout, not cell calibration.

## 2026-12-15 — Waveshare charging indicator

Backed up the Waveshare board’s 0.3.33 application and verified its digest against flash.
With USB power, the instrumented 0.3.34 build read 11% and AXP2101
STATUS2 = 0x20. Both 480 × 480 framebuffer captures of the test notification
showed a green bolt, battery and percentage without clipping in either
orientation. These captures cover the rendered pixels before panel output.

Installed the uninstrumented 0.3.34 application at 0x10000 and verified
the flash digest. The bootloader, partition table and NVS were unchanged
by the write. USB pairing verification and BLE reconnection succeeded.
Both transports reported 11% and `charging` after restart.
Four USB heartbeats over 32 seconds and a new handshake agreed. The test
card was dismissed. Unplugging and charge termination remain untested.
No released package changed.

## 2026-12-15 — AgentReminder 0.5.35 release checks

During charging the USB status reached 12% while the BLE status still
showed 11%. The host now refreshes its battery sample from heartbeats
and clears stale charging indicators. All 103 host tests passed,
including the USB, BLE and Wi-Fi sample regression and isolated macOS
install and upgrade tests. The menu compiled and AppKit checks passed.

Packaged Waveshare 0.3.34 and Passport 0.3.33. Both image manifests
verified. The S3 application is byte-identical to the tested image
and leaves 1,090,432 bytes free. The C3 public build excludes the
device-specific cell profile and leaves 69,680 bytes free. It differs
from the opt-in build tested on hardware. All seven native test
programs and glyph comparisons passed, including the S3 fallback
without a PSRAM cache.

## 2026-12-15 — Local Mac 0.5.36 device menu and setup guide

The bell lists per-device connections, battery readings and confirmed
charging. Setup detects a raw Espressif attachment or an existing USB
handshake and follows pairing through Wi-Fi sync. Backup Wi-Fi is
optional for BLE devices. Both board packages were fetched and verified
from GitHub in temporary storage. Tests covered rejecting corrupt data,
first-launch policy, model choice, retry, pairing and AppKit controls.

The signed local update preserved both pairing keys, Wi-Fi hosts and
Codex hooks. An offscreen AppKit menu using the live inbox showed two
BLE connections and the Waveshare USB and charging indicators. The guide
recognized the enrolled USB board. The first flash path used simulated
writes. Neither device was reflashed. No new public release.

## 2026-12-15 — Local Mac 0.5.37 update detection

The signed local build completed its first background check against
GitHub main (0.5.35). Both live board versions matched the bundled
images. The menu showed no upgrade prompt. An isolated AppKit test
displayed a simulated higher version, retained it across a failed
check and verified the opt-out. Time-based tests covered daily checks
and retries with a simulated clock. All 105 host tests passed. Both
pairings and the Codex hook file were preserved. No device was flashed.

## 2026-12-15 — Local Mac 0.5.38 menu

Compared both AppKit menus with the same live two-board snapshot and
an empty inbox. The main menu went from 19 rows to 8, excluding separators.
The signed local update retained the two pairings, Wi-Fi host names and
Codex hook file. Both boards reconnected over BLE with backup Wi-Fi on
standby. Subsequent battery changes reached the service and the offscreen
menu. No USB board was attached during this check.

All 105 host tests passed. The Chinese and English menu fixtures covered
setup, updates, approvals, changing notifications, charging and disconnects.
Guide transitions, Wi-Fi presentation and update policy checks also passed.
No firmware was written or release published.

## 2026-12-15 — Local Mac 0.5.39 device menus

Installed the signed local build with a rollback copy of 0.5.38.
Both boards reconnected via Bluetooth LE. A menu rendered from their
live status showed seven top-level rows with an empty inbox, two device
submenus, the online count on the bell tooltip and the test in Settings.
Isolated preferences verified rename and reset without changing user names.

All 105 host tests, both firmware checksum checks and the bilingual
AppKit menu, setup and Wi-Fi tests passed. Simulated USB tests checked
wrong IDs, models and ports. No USB hardware was attached, and no board
was flashed. Pairings and Codex hooks were unchanged. No public release.

## 2026-12-15 — Local Mac 0.5.40 service menus

The signed local update preserved pairings, Wi-Fi hosts, Tailnet settings
and Codex hooks. Both BLE boards reconnected. The live service and an
offscreen AppKit menu agreed on two nodes including the local listener
and one authenticated remote computer among 11 discovery candidates.
No notification or approval was sent for the check.

All 106 host tests and bilingual AppKit menu, guide and Wi-Fi checks
passed. Loopback tests covered wrong keys, expiry, disconnect and
concurrent checks. No board was flashed or release published.

## 2026-12-15 — 0.5.40 release verification

Re-ran all 106 host tests and the Swift menu, guide, Wi-Fi and
update checks. The signed local service matched the release sources.
Both boards were connected over BLE. Two later membership checks
returned only the local listener, with the same 11 Tailscale candidates.
The loopback tests separately verified inclusion of same-key services
and exclusion of different keys. USB target checks used simulated boards.

The Waveshare 0.3.34 and AI Passport 0.3.33 ZIP checksums, image bytes
and manifests matched the previous release. No firmware change or
device flash is required for this host update.

## 2026-12-15 — Local relay patch for 0.5.40

The stock build missed a notification on a high-latency Tailnet relay.
Both Macs now run daemon 0.5.40-local.1 with the signed 0.5.40 menu
bundles unchanged. Backups were made before replacement. Both hosts
retained their configurations, pairings and existing inbox entries.

All 107 host tests passed, including a 2.15-second simulated handshake.
Both menus reported two authenticated nodes. A live notification from
the Mac without boards reached the other inbox with the same ID. The
synchronous call returned two BLE links after 6.02 seconds. Clearing
that ID on the receiving Mac removed it on the sender and preserved
an unrelated card. Physical display and audio were not verified.
This verification preceded inclusion in the 0.5.41 release.

## 2026-12-15 — 0.5.41 release verification

Mac and board versions now share one manual check and one background
schedule. The result identifies offline devices, distinguishes package
installation from USB flashing and retains local firmware checks when
GitHub is unreachable. Both models keep the verified 0.5.40 images.
The release includes the relay timeout and background hook changes above.

All 107 host tests passed, including the slow relay and installation
from a pinned revision. Swift menu, guide, Wi-Fi and update tests passed.
Bilingual AppKit fixtures cover package-only releases, concurrent app
and device updates, disconnected devices, single and multiple USB targets,
pending approvals, changed targets and refusal to downgrade. No hardware
was flashed for this release.

## 2026-12-15 — 0.5.42 Wi-Fi window

A single-device completion view now identifies the device and the active
transport without a USB selector. Network changes use a separate action.
When the selected device is wireless, the window waits for its USB
connection and offers cancellation. Ordinary reconnects and stale setup
notices for an already saved Bluetooth backup stay quiet. Bilingual AppKit
tests cover completion, cancellation, cable changes and reconnection.
A regression test reproduced a stale Change Network button after a
background lookup. The button now follows the lookup state independently
of layout caching. Tests also cover cancellation followed by attachment
and waiting for the selected device when another board is connected.
Both firmware archives match the 0.5.41 release byte for byte.

## 2026-12-15 — 0.5.43 USB firmware detection

The Mac menu and setup guide show USB firmware versions on connection.
An older device shows the available version. Missing versions block
device-specific flashing. All 108 host tests and the Swift update, guide,
Wi-Fi and bilingual menu checks passed. Simulations covered both boards,
Bluetooth delivery during USB detection, repeated handshakes, unplugging,
and catalog refresh throttling.

Hardware verification used a development build based on 0.5.42.
A physical AI Passport reported 0.3.33 at startup and again after unplugging and reconnecting USB without a daemon
restart. Switching the same USB port to a physical Waveshare identified
its firmware as 0.3.34 and verified its pairing automatically. Both
devices retained Bluetooth as the notification route. AppKit tests
with live daemon data showed the correct version for each USB attachment
and disabled flashing for the wireless-only Passport. No firmware was
written.

The 0.5.43 release also checks the confirmed version when the daemon
releases the USB port. Simulated handshakes on both models reproduced
the previous acceptance of a changed version. The fix rejects changed
or missing versions. A simulated serial port and flasher verified the
matching and mismatched paths through the menu's shell script. The
release menu also rendered the connected Waveshare's live 0.3.34 report.

## 2026-12-15 — 0.5.44 migration preparation

The bridge is ready for review. The signed menu prefers SmartReminder
and can fall back to the original repository. No firmware changes.
An isolated Mac test installed v0.5.43, upgraded through the original
arguments, restored the bridge after simulated launch failure, then
installed a simulated SmartReminder 0.6.0. It used real compilation,
signing and CLI calls with fixture downloads and a stand-in for open.
Live cutover, login permissions and physical devices remain unverified.
See the [migration contract](smartreminder-migration.md).

## 2026-12-15 — 0.5.45 Release package preparation

The installer now fetches a commit-pinned checksum and one Release
archive anonymously. Test fixtures cover v0.5.43 and v0.5.44 upgrades,
SmartReminder handoff, failed downloads, checksum and installer
mismatches, and rollback. Rebuild with `python3 host/tools/release-package.py`
from the publishing commit. Upload the exact returned file as described
in the [handoff](smartreminder-migration.md). The previous version's real
CDN assets passed anonymous download and digest checks. The new package
still requires verification against its published Release after approval.

## 2026-12-15 — AgentReminder 0.5.46

Prepared a local bridge release using updates.teneva.ai. The live 0.6.1
manifest is archive-only. A signed, chunk-capable SmartReminder release
is required for a live handoff. Publication and physical-device checks
remain pending.
