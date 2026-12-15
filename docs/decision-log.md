# Decision Log

> Purpose: preserve why consequential choices were made so future contributors do not repeatedly reopen settled questions. ChatGPT should help compare options and draft entries. Codex should read relevant entries before changing architecture or contracts and append an entry when a new durable decision is accepted. Never rewrite history; mark superseded entries and link to the replacement.

## Status vocabulary

- **Proposed**: under discussion; not yet authoritative.
- **Accepted**: current direction.
- **Superseded**: replaced by a newer linked decision.
- **Rejected**: considered and intentionally not chosen.

## Entry template

Copy this section for each decision. Use IDs such as `ADR-0001`.

### ADR-XXXX: [Decision title]

- Date: YYYY-MM-DD
- Status: Proposed
- Owners: [Names or roles]
- Related: [Issue, PR, document, or replacing ADR]

#### Context

[What forces, constraints, or problem require a decision?]

#### Decision

[State the chosen direction clearly.]

#### Options considered

1. **[Option]** — [Key advantages and disadvantages]
2. **[Option]** — [Key advantages and disadvantages]

#### Consequences

- Positive: [Expected benefit]
- Negative: [Accepted cost or limitation]
- Follow-up: [Required work or validation]

---

## Decisions

### ADR-0001: Install the host from GitHub and enroll over USB

- Date: 2026-11-25
- Status: Accepted

The installer copies the host runtime from one GitHub commit or a local checkout.
A physical confirmation on the single attached device enrolls its ID on the host.
The enrolled host sends approval cards and notifications over that USB connection.
This works with the existing firmware and keeps setup independent of the firmware toolchain.

### ADR-0002: Mirror native Codex approvals through the App Server

- Date: 2026-11-25
- Status: Accepted

Codex's desktop launcher mirrors the App Server's native command and file
requests over USB. The first decision wins. The pre-prompt AgentReminder
permission hook yields inside this launch mode so the native prompt can open.

### ADR-0003: Version the firmware and host together

- Date: 2026-11-25
- Status: Accepted

The host installer can flash the bundled Waveshare firmware when explicitly
invoked with `--flash`. A remote install resolves a Git commit first and takes
both its runtime and firmware from that commit. Firmware integrity is verified
before flashing. The HTTP listener owns the USB and Bluetooth transports so
concurrent hook startup cannot attach duplicate device clients. Uninstall keeps
pairing data and removes only the installer-managed files and hooks.

### ADR-0004: Timestamp cards at receipt and group completed conversations

- Date: 2026-11-25
- Status: Accepted

The daemon stamps cards in its local time when it first receives the event.
The device can display that time without maintaining a wall clock, and a
pending card keeps the same timestamp across transport replays. The device
keeps the latest completion per source host, project, and conversation.
A session ID distinguishes conversations with the same title. Firmware can
still display cards from an older daemon that sends no formatted timestamp.

### ADR-0005: Build AI Passport as an independent community play

- Date: 2026-11-25
- Status: Accepted on the FoloToy branch

Use the same AgentReminder host and authenticated USB-enrolled Bluetooth link
for both boards. Build the Passport application for ESP32-C3 and package it
as a community-play image. Also provide an application-only image for devices
with a compatible factory partition, so an installation can keep the existing
partition table, identity data and assets. The full image is bounded by the
start of the asset partitions observed on the test board.

The installation and flash scripts require an explicit Passport board selection.
The script verifies the existing partition table before writing only the factory
application. The full image remains available for the community-play installer.

### ADR-0006: Share cards across enrolled devices

- Date: 2026-11-25
- Status: Accepted on the FoloToy branch

Keep one host daemon with a per-board enrollment key. Accept legacy single-board
settings so existing enrollments survive an upgrade. Send each request ID to
all eligible links and broadcast its first resolution to the connected devices.

### ADR-0007: Mirror cards directly between selected Tailnet peers

- Date: 2026-11-25
- Status: Accepted

Every participating computer runs the same daemon and connects directly to its
peer list, discovered through Tailscale by default. Both peers prove possession
of the shared key before any card is sent. The source daemon owns the response
to its agent. Receivers serve cards locally without forwarding them. A separate
Tailnet listener keeps hook administration and pairing on loopback. The macOS
Tailnet service menu exposes initialization, joining, and key viewing as
separate actions. The optional installer flag opens initialization. The
daemon activates the mesh in place and retains its inbox and pending
approvals. Group keys stay in private local configuration and can be
copied during initialization or from the key dialog.

Notification dismissals carry only card UUIDs. The host clears those IDs
locally and sends them directly to authenticated Tailnet peers. The initiating
host keeps a bounded retry history, so clearing one card leaves its newer
conversation replacement visible.

### ADR-0008: Show AgentReminder in the macOS menu bar

- Date: 2026-11-26
- Status: Accepted

The macOS installer installs a signed application bundle in the user's
Applications folder and launches it through Launch Services. The menu can
run after the installing terminal closes. Upgrades replace the old bell
without restarting the same-version daemon. The app starts or connects to
the host daemon on loopback. Headless installations can use
`--no-menu-bar`. Pairing, firmware and the local delivery test are in
the bell menu. The installer registers the macOS login item by default.
The menu checks the published application version and revision on GitHub.
Installing from the menu downloads the installer from that exact revision
and preserves existing pairings, login preferences and agent hook files.
Agent integrations shows Codex Dock configuration alongside the Claude Code,
dsh and WorkBuddy hooks. Hook switches gate local forwarding at runtime and
preserve existing third-party settings. Codex applies its configuration the
next time ChatGPT opens. Codex CLI has its own row. The menu confirms that
hooks were installed and Codex handles trust review through `/hooks`.
The local service remembers custom CLI configuration directories and the Claude
executable found at install, since login services may lack the shell's PATH.
The menu locates Codex Desktop through running apps and Launch Services, with
an explicit bundle selection when needed. Login restores the enabled bridge
using the current bundle location.
The daemon owns unread counts and retains the latest notification in each
host, project, and conversation group, up to 100 groups. The app shows the
latest notification and its reception time. The app uses the existing USB pairing endpoint and the
same device confirmation as the command-line flow.

The macOS daemon uses the system `caffeinate` utility to hold an idle system
sleep assertion. The utility watches the daemon's PID and releases the
assertion on daemon exit, including crashes. Initially opt-in, the setting
defaults to on in the 0.5.13 release and preserves an explicitly saved off preference.

The authenticated menu process can hold and settle approvals independently of
board availability. The daemon uses its process lifetime so throttling of GUI
polling during screen lock does not interrupt a pending request. The desktop
bridge still cancels the shared request when Codex resolves it.
The Bluetooth handshake reuses the daemon's grouped inbox for reconnect
delivery. Replay keeps each notification ID and respects the firmware's
20-card capacity. Each send checks the inbox again for reads or dismissals.

The AgentReminder login item also restores opt-in Codex Dock configuration.
Launch migrates the older AgentReminder-owned Codex LaunchAgent, which
macOS displayed as `sh`, into the menu app's startup.

### ADR-0009: Share the ES8311 notification player across boards

- Date: 2026-11-26
- Status: Accepted

Both firmware targets use one background playback task and trigger it after
the card queue accepts a new approval, question, or notification. Each board
provides its own I2S pins. Waveshare shares its existing I2C bus with the
touch controller and PMIC, and enables the speaker amplifier just for playback.

### ADR-0010: Share screen behavior across Waveshare and Passport

- Date: 2026-11-26
- Status: Accepted

Waveshare uses the same idle status layout, notification paging and reading
behavior. Touch targets follow the edge with the physical keys. Waveshare
keeps its left, center and right approval actions. Sound uses the shared
preference, and the square panel uses LVGL rotation and matching touch input
when the controls move to the right edge.

### ADR-0011: Remind users to confirm WorkBuddy command approvals on the Mac

- Date: 2026-11-26
- Status: Accepted

WorkBuddy Desktop forwards task completion through its `Stop` hook.
WorkBuddy 5.11.3 emits a command safety audit event when its native approval
appears. The existing AgentReminder daemon reads that event from the live
spool or daily audit file and sends a notification. It deduplicates both
sources and omits shell commands and arguments. The user makes the approval
decision in WorkBuddy. One menu switch controls both WorkBuddy paths.

### ADR-0012: Preserve Codex hook positions and report trust from Codex

- Date: 2026-11-26
- Status: Accepted

The menu asks Codex App Server for the managed Stop and PermissionRequest
hooks' trust. Hook entries retain their order and definitions across routine
upgrades. An update checks previously configured Codex hooks and prompts
for review when Codex reports a new or changed definition. Codex stores the
review decision.

### ADR-0013: Use Wi-Fi and USB on AI Passport

- Date: 2026-12-14
- Status: Accepted

USB confirmation syncs current macOS Wi-Fi and Keychain credentials. Passport
omits BLE: Wi-Fi plus BLE and the existing font exceeded the preserved 3 MiB
app partition (3,389,852 bytes). Wi-Fi plus USB fits at about 2.7 MB, closes
Bluetooth and retains the partition layout. Waveshare keeps Bluetooth.
Battery-life improvements require measurement.

Use the USB enrollment key for authenticated AES-GCM TCP with a Wi-Fi-specific
key derivation label and unique hostname per device. Prefer Wi-Fi for cards,
keep USB for setup/recovery, and persist credentials only on the device.
Failed reads do not undo USB pairing. macOS uses normal Location and Keychain
permission flows. See [protocol](protocol.md) and the Passport release guide.

### ADR-0014: Reuse the Mac-accepted PEAP server certificate and pin its leaf

- Date: 2026-12-14
- Status: Accepted

The target company network uses PEAP with MSCHAPv2 and server-certificate
trust. Support that observed method first. The Mac's current authenticated
session supplies a trusted CA and leaf fingerprint; Keychain supplies the
network-specific account, with a native secure-input fallback. Send the
configuration only over USB and retain credentials only in device NVS.

Require both normal CA-chain verification and a matching server leaf pin.
The IDF 4.4 adapter needs a narrowly scoped link wrapper to install that
verification callback. Retain date checks using a host-provided clock anchor.
Do not export client private keys, guess EAP methods or disable trust checks.
Document cold-boot clock limitations and require USB resync after a legitimate
certificate rotation. See the enterprise provisioning section in protocol.md.

### ADR-0015: Provide an owner-authenticated Wi-Fi settings window

- Date: 2026-12-14
- Status: Accepted

The bell exposes Wi-Fi settings as a fallback when automatic setup cannot read
credentials or the board needs a different 2.4 GHz access point. Target a selected
registered USB device and preserve ordinary approval handling during setup.
Use a native secure password field; retain only the target SSID as a UI preference.
Keep CA and server-pin requirements for enterprise networks. Show association
and authenticated service connectivity separately.

Prefer an IP learned over enrolled USB and persist it only after the encrypted
peer identity is verified. Bound DNS/handshake attempts and isolate socket
callbacks so old errors cannot tear down a replacement connection.

## 2026-12-14: Connected devices finish Wi-Fi setup

Authenticated device-to-service connectivity is the completion signal. A missing
Mac login session must not restart setup for a working device. After completion,
stop credential discovery and retain a reconnecting state across temporary loss;
only explicit configuration editing restarts discovery. During new enterprise
setup, obtain trust from the Mac's authenticated session after the user confirms
system login/trust. Keep credential caching bounded and in memory, with public
network/trust metadata stored separately.

## 2026-12-14: Automatic network discovery follows current association

Saved device settings are metadata for the same explicitly selected SSID, not
an automatic target. Observe SSID/band changes through the native menu timer,
clear stale form credentials, and reject responses from the previous network
generation. Check band compatibility before reading secrets. Keep background
Keychain reads noninteractive and bound all native reads independently of the
main run loop; show unsupported-band and timeout separately from permissions.

## 2026-12-14: USB attachment is the setup trigger

An enrolled device should not require another enrollment ceremony after a network
change. Treat each USB Link as one fresh network setup attempt; keep unknown-device
consent and a manual retry path. A 2.4 GHz Mac association allows automatic sync;
other bands require a single explicit network choice before attempting to sync.
Deduplicate attempts on one attachment and reject stale results after unplugging.
Do not share a pending read across different USB attachment generations.

## 2026-12-15: Verify open networks and recover existing USB sessions

A missing password and a previously saved empty password do not establish that
a network is open. Require a current scan and keep Keychain prompts out of
background polling. Record USB acknowledgement separately from Wi-Fi readiness.
Refresh the device's USB host label through the existing hello handshake. On a
missed deadline, allow one probe before discarding an otherwise intact port.

## 2026-12-15: Keep a healthy Passport session through USB discovery

The board already listens on TCP 47322. Reprovisioning restarts its Wi-Fi
interface. Check the current network and a recent authenticated session
before requesting Keychain access again. Keep manual provisioning available.
Show Done only after service authentication. During recovery, Close has no
Return shortcut and the daemon keeps retrying independently of the window.

## 2026-12-15: Prefer Bluetooth LE on dual-radio Passport

Firmware 0.3.24 and host 0.5.27 supersede the Wi-Fi-only decision for
Passport. Reuse the USB enrollment key and retain the distinct BLE and Wi-Fi
session derivations. Always authenticate the board before moving cards off
USB. Select one transport per Passport, in order of BLE, Wi-Fi, USB.
Waveshare retains its existing delivery policy.

Allow eight seconds for BLE before starting backup Wi-Fi. Allow two seconds
of authenticated BLE before stopping an active Wi-Fi interface. Suppress
TCP retries while BLE is ready. A missing Wi-Fi password is optional during
BLE setup, so automatic discovery remains silent and the bell offers backup
configuration. Use the board's USB capabilities to migrate old enrollments.

Keep the 3 MiB factory partition and the entire 24 px glyph set. Compress
byte-aligned glyph rows in independent blocks of 32 and decode using the
ESP32-C3 ROM inflater. Keeping one decoded block bounds the RAM requirement.

## 2026-12-15: Offer backup Wi-Fi during Passport pairing

Use the first USB confirmation or a manual pairing request to offer one
skippable Wi-Fi step if automatic discovery cannot finish. Keep subsequent
USB discovery silent for Bluetooth-capable Passports. Bind the optional
form to the paired device so another attached board cannot receive its
settings. Bluetooth can connect while the user completes or skips the form.

## 2026-12-15: Keep consent scoped to explicit pairing and signing identity

The macOS Location service logged different stored and incoming designated
requirements during the 0.5.26 to 0.5.28 upgrade. Both builds used ad hoc
signatures. Local developers can explicitly select a signing certificate
fingerprint. Verify the previous app against the selected certificate before
reuse and fail the upgrade if signing fails. Never choose a developer's
identity just because it is present in the keychain.

Manual pairing can join the existing USB confirmation, initiate Bluetooth
and Location consent and retry a missing Keychain credential once per SSID.
Automatic reattachment stays noninteractive for dual-radio Passports.

## 2026-12-15: Enable Done only after the service confirms setup

Use the default Done button for an authenticated Wi-Fi connection or
an authenticated Bluetooth connection with a saved Wi-Fi backup.
Keep Done disabled while saving, awaiting confirmation or reconnecting.
Opening the same window again requires a fresh status response. Skip is
available during optional enrollment before saving. The title bar close
control remains available and does not interrupt background retries.

## 2026-12-15: Keep BLE discovery and authentication responsive

The previous firmware requested a 60–90 ms interval with peripheral latency
at connection time. Its six-second timeout included discovery, even though
the Mac allowed ten seconds to subscribe. Defer that request until after
authentication. Use a short burst of fast advertising, then switch to a
longer interval from [Apple QA1931](https://developer.apple.com/library/archive/qa/qa1931/_index.html).
Keep the existing Wi-Fi fallback timer independent of untrusted connections.

An interrupted, previously authenticated Mac helper waited 15 seconds
before restarting. Retry it on the next poll. Retain backoff if the next
launch fails so a broken helper cannot create a tight restart loop.

## 2026-12-15: Keep the approved Passport beep at both volume levels

Use one waveform for alerts and manual previews. Loud preserves the
0.3.28 PCM samples. Soft divides each signed sample by two. A long
press advances one level and previews audible settings independently
of the notification cooldown. Reuse the existing NVS sound byte so
0 stays muted, 1 stays loud and 2 selects soft. Waveshare retains
its two-state control.

## 2026-12-15 — Verify Passport pairing before USB sync

A Passport holds one enrollment key. A Mac can retain the right board ID
and a stale key after the user pairs on another Mac. Verify the current
key with a fresh USB challenge before reusing a pairing. A mismatch needs
one device confirmation per attachment. Allow manual retries. Verify the
newly saved key before updating the Mac and starting Wi-Fi setup. Discard
the previous local network cache and address for this board only. Keep the
device's saved access point available until the owner supplies a replacement.
See [Passport USB pairing verification](protocol.md#passport-usb-pairing-verification).

## 2026-12-15 — Share authenticated wireless transport across both boards

Waveshare 0.3.31 adopts the same USB key check, encrypted Wi-Fi session,
enterprise certificate checks and BLE-first radio timing as Passport. Keep
the Waveshare pins, amplifier power sequence, touch controls and existing
NVS layout. Read a legacy personal network only when the atomic Wi-Fi
profile is absent. The menu distinguishes both boards even when offline
using the Waveshare identifier saved after verification.

The first S3 build exceeded the 6 MiB application slot. Compress the
existing 24 px metadata glyphs in independently decodable blocks, as
Passport does for its body font. Preserve the 35 px body font and the
original partition table. Compare all decoded glyphs to the source.

## 2026-12-15 — Pack the Waveshare 35 px font without changing the display

The 0.3.31 image left 52,384 bytes in the application slot. Its 35 px
bitmap and glyph descriptors alone used 4,204,802 bytes. Keep the 6 MiB
slot and full 2 bpp character set. Repack the font at build time, sharing
the existing S3 ROM inflater with the metadata font. Blocks of eight
glyphs keep a cache miss below 2.5 KiB of output. Larger blocks saved
less than 100 KiB extra at 16 glyphs while nearly doubling that buffer.
Compare both fonts with LVGL before packaging a new image.

## 2026-12-15 — Cache rendered characters on Waveshare

The single decompressed block works for small labels but thrashes when
the same CJK lines are drawn in consecutive strips. On S3, reuse up to
128 expanded glyphs in a 204 KiB PSRAM ring. Key entries by descriptor
address to distinguish the two fonts. Retain the uncached path for
allocation failures and oversized glyphs. The C3 has no such cache.

## 2026-12-15 — Separate charge direction from USB host presence

Waveshare reads AXP2101 STATUS2 and shows a bolt only while the PMIC
reports charging. Passport shows a USB symbol for an attached USB host.
The Passport BSP exposes no equivalent charging signal. A standalone
charger may have no host. Percentage and voltage alone cannot prove
the direction of current.

Wake a sleeping CW2017 and wait for valid voltage and SOC. Preserve
populated profiles. For a device with a blank gauge and a confirmed
choice of the [FoloToy Wanli 500 mAh profile](https://github.com/FoloToy/ai-passport/blob/main/assets/battery/wanli-500mah-profile2-xil40x-20261020.txt),
set `PASSPORT_WANLI_500_PROFILE` to the local vendor text file for that
build only. The build checks its SHA-256. The firmware verifies all 80
bytes before setting the update flag and restarting the gauge. A
conflicting nonzero byte prevents initialization. Normal builds supply
no profile. Follow [FoloToy's hardware guide](https://github.com/FoloToy/ai-passport/blob/main/docs/hardware-design/AI_HARDWARE_DEVELOPMENT_GUIDE.md)
when selecting a cell model. Do not infer it from voltage or capacity.

The public Passport packaging script rejects a profile override and
checks the generated header before copying binaries. Use a separate
PlatformIO build for a confirmed cell-specific setup.

## 2026-12-15 — First-run device setup

Use a per-installation marker so the guide opens once on an unpaired
Mac and stays accessible from the bell. Check the native USB inventory
only while the guide is open. Both models share an Espressif USB ID.
Prefer an AgentReminder handshake and leave model selection to the user
if it does not arrive. Require a separate confirmation before flashing.

Use bundled firmware first. Copy both release manifests into the signed
app so missing or damaged packages can be recovered from the installed
GitHub revision and verified before replacement. An unversioned local
build uses the matching v0.5.35 firmware assets. Keep the existing flash
script's own verification, chip selection and Passport layout checks.

## 2026-12-15 — Silent update checks

Check the Mac version on GitHub main using the existing revision-pinned
metadata flow. Only a higher version triggers a passive hint. Recheck
before a user-initiated installation. Keep the last successful result
when offline and retry after one hour. Successful checks are valid for
24 hours, including across relaunches. Use the existing menu refresh
timer so the schedule resumes after sleep.

Compare online board versions with the firmware installed alongside the
Mac app. No board identifiers or versions go to GitHub. Flashing still
requires explicit confirmation and a USB connection.

## 2026-12-15 — Keep common actions visible and scope bulk actions to displayed cards

Keep device status, pending work and the local test action in the main
menu. Show setup there when pairing needs attention. Group USB operations
under Manage devices and service preferences under Settings. Promote a
new Mac version to the main menu only while available.

Keep the list stable during menu tracking. Update battery readings and
withdraw resolved cards in place. Capture card IDs when building bulk
actions so later arrivals stay unread and cannot be cleared accidentally.
Confirm before returning approvals to the originating agents.

## 2026-12-15 — Organize actions by paired device

This revises the previous menu placement. Each device row opens its own
actions. Add device opens setup, the online count is in the bell tooltip,
and Send test notification is under Settings. Keep local display names in
Mac preferences keyed by installation state directory and full board ID.
An alias never replaces a protocol identity.

Device-specific actions must not fall back to a different board. Confirm
the selected model and ID in the menu and recheck the authenticated USB
link, model and port just before releasing it to the flasher. Keep first
installation separate for boards that cannot yet respond to a handshake.

## 2026-12-15 — Separate local integrations and group membership

Local agent integrations controls hooks and desktop approval mirroring
on this Mac. Place Tailnet service alongside it and keep local test
notifications in Settings. Count the listening host and services that
prove possession of the same group key. Tailscale presence alone does
not establish membership. Use the existing challenge exchange on menu
demand, cache results briefly and send no cards during status checks.

## 2026-12-15 — Allow for relayed Tailnet connections in the local build

A verified peer took up to three seconds to authenticate over a relay.
The one-second probe and two-second delivery deadline could hide a
member and drop its notifications. Allow time for both requests and
start menu refresh earlier within the existing cache lifetime. Let
hooks return after local acceptance while the daemon continues sending.
Keep synchronous delivery counts for callers that need them. Preserve
per-card authentication, one-use challenges and approval cancellation.

## 2026-12-15 — Unified Mac and firmware update checks in 0.5.41

Extend the silent check above with per-model versions in the same
revision-pinned Info.plist. This allows a firmware package update even
when the Mac version is unchanged and avoids per-device network requests.
When changing firmware, update AgentReminderFirmwareVersions, the
standalone Swift defaults and the corresponding release images and hashes.
A GitHub release attachment alone does not update the menu catalog.

Keep the Mac installer responsible for acquiring and verifying packages.
It installs from the freshly checked commit. Flashing remains a separate,
explicit USB operation. Recheck the target and signed checksum manifest
before starting the flasher. A failed check retains passive hints but can
only offer local firmware in its results.

## 2026-12-15 — Separate Wi-Fi completion from changing the network

A saved backup and a live Bluetooth connection are a successful outcome.
Show the active transport, keep Done as the default action and require a
separate choice to replace the network. Mention unplugging only when the
selected device has a USB connection. During a requested change, wait for
that device, allow Escape to cancel and keep the saved connection intact.

## 2026-12-15 — Read firmware on USB attachment

Use the USB handshake for the matching board ID and model while keeping
notification delivery on the preferred transport. A missing or invalid
USB version cannot authorize a device update. Refresh the version on
subsequent accepted handshakes in case a restart preserves the port.

Compare locally on every menu refresh. A newly attached supported board
can trigger the existing silent catalog check after a one-hour cooldown
shared across boards. Respect the automatic check preference and failure
backoff. Never send board details or start a flash on attachment.

For updates to a paired board, carry the confirmed running version
through the menu and flash script. The daemon must match it against
the current handshake before releasing USB and acknowledge the version
to the script. First-time installation without a handshake remains a
separate, explicit setup action.

## 2026-12-15 — Trusted repository transition in 0.5.44

Keep the old menu's SHA-only installer entry point bound to the publisher
of the bridge. The installer writes a signed, ordered source policy. The
menu restricts executable updates to reviewed GitHub repositories and
resolves branch heads. A fresh check carries the selected repository,
commit, plist digest and script together through confirmation. Only the
check may fall back. The same Mac version requires newer firmware to
justify installation. Keep the bundle identity and CLI paths independent
of the display name.

This supersedes the fixed main repository and v0.5.35 recovery fallback.
An unversioned checkout cannot safely select a remote repair package.
Keep its local images usable. See the [handoff](smartreminder-migration.md).

## 2026-12-15 — Verified Release packages in 0.5.45

A public menu update previously used one REST request per installed file
and could exhaust a shared IP's anonymous quota mid-install. Keep the
branch and immutable commit as the trust anchor. Fetch committed files
through raw.githubusercontent.com. Before offering an upgrade, check
the published tag's asset name, state and digest against the commit.
Only the Release attachment may redirect to GitHub's asset CDN.

Publish a deterministic USTAR of the installer inputs. A separate
tracked checksum covers the whole archive, including install.sh, without
a self-referential hash. The digest suffix allows firmware-only updates
under the same host tag without replacing an older archive. This adds a
release preparation step and downloads both firmware packages even for
remote headless installs. Local checkout installs remain offline.

Preserve protocol 1 and both legacy argument sets. A missing or invalid
package stops before extraction or activation. Never fall back to a
per-file download or prompt for GitHub login. See the [release steps](smartreminder-migration.md).

## 2026-12-15 — Signed SmartReminder updates in 0.5.46

Use the SmartReminder Ed25519 key and fixed HTTPS origin for menu updates.
Ignore archive-only releases to avoid returning to GitHub after migration.
Keep the old GitHub bootstrap for installed menus. Preserve automatic check
preferences but invalidate old results when changing sources. Use the
matching 0.6.1 archive for firmware repair because the service does not
host AgentReminder commits. See the [migration contract](smartreminder-migration.md).
