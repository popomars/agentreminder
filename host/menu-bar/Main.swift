import AppKit
import ServiceManagement
import UniformTypeIdentifiers
import CoreWLAN
import CoreLocation
import CoreBluetooth
import CryptoKit

private struct Installation: Decodable {
    let node: String
    let python: String?
    let revision: String?
    var repository: String?
    let statePath: String
    let language: String

    var stateDirectory: URL { URL(fileURLWithPath: statePath, isDirectory: true) }

    var usesDefaultStateDirectory: Bool {
        let standard = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".agentreminder")
        return stateDirectory.resolvingSymlinksInPath().path == standard.resolvingSymlinksInPath().path
    }

    var loginItemMarker: URL { stateDirectory.appendingPathComponent("login-item-registered") }
    var configFile: URL { stateDirectory.appendingPathComponent("config.json") }
    var host: URL { stateDirectory.appendingPathComponent("app/host/agentreminder.js") }
    var flashScript: URL { stateDirectory.appendingPathComponent("app/flash.sh") }
    var legacyApp: URL { stateDirectory.appendingPathComponent("app/AgentReminder.app") }
    var codexSetup: URL { stateDirectory.appendingPathComponent("app/host/configure-codex-dock.js") }

    private static let codexBundleIDs = ["com.openai.codex", "com.openai.chat"]
    private var codexAppPreference: String { "CodexAppPath:" + statePath }

    func supportsCodexApp(_ app: URL) -> Bool {
        guard let id = Bundle(url: app)?.bundleIdentifier, Self.codexBundleIDs.contains(id) else { return false }
        let cli = app.appendingPathComponent("Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex")
        return FileManager.default.isExecutableFile(atPath: cli.path)
    }

    func selectCodexApp(_ app: URL) {
        UserDefaults.standard.set(app.path, forKey: codexAppPreference)
    }

    var codexApp: URL? {
        if let path = UserDefaults.standard.string(forKey: codexAppPreference) {
            let selected = URL(fileURLWithPath: path)
            if supportsCodexApp(selected) { return selected }
        }
        let running = Self.codexBundleIDs.flatMap {
            NSRunningApplication.runningApplications(withBundleIdentifier: $0).compactMap(\.bundleURL)
        }
        let registered = Self.codexBundleIDs.flatMap { NSWorkspace.shared.urlsForApplications(withBundleIdentifier: $0) }
        let standard = [URL(fileURLWithPath: "/Applications/ChatGPT.app"),
                        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications/ChatGPT.app")]
        return (running + registered + standard).first(where: supportsCodexApp)
    }

    var processEnvironment: [String: String] {
        var environment = ProcessInfo.processInfo.environment
        let nodeDirectory = URL(fileURLWithPath: node).deletingLastPathComponent().path
        environment["AGENTREMINDER_HOME"] = stateDirectory.path
        if let python { environment["AGENTREMINDER_BOOTSTRAP_PYTHON"] = python }
        let localBin = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin").path
        environment["PATH"] = [nodeDirectory, environment["PATH"] ?? "", localBin, "/opt/homebrew/bin", "/usr/local/bin",
                               "/usr/bin", "/bin", "/usr/sbin", "/sbin"].joined(separator: ":")
        return environment
    }

    var endpoint: URL {
        let settings = (try? Data(contentsOf: configFile))
            .flatMap { try? JSONDecoder().decode(Settings.self, from: $0) }
        var url = URLComponents()
        url.scheme = "http"
        url.host = "127.0.0.1"
        let port = settings?.httpPort ?? 47321
        url.port = (1...65535).contains(port) ? port : 47321
        return url.url!
    }

    var tailnetKey: String? {
        let key = (try? Data(contentsOf: configFile))
            .flatMap { try? JSONDecoder().decode(Settings.self, from: $0) }?.tailnet?.key
        guard let key, key.count == 64, key.range(of: "^[0-9a-fA-F]{64}$", options: .regularExpression) != nil else { return nil }
        return key
    }

    private struct Settings: Decodable {
        struct Tailnet: Decodable { let key: String? }
        let httpPort: Int?
        let tailnet: Tailnet?
    }
}

private struct Card: Decodable {
    let id: String
    let title: String
    let detail: String?
    let host: String?
    let project: String?
    let conversation: String?
    let receivedTime: String?
    let unread: Bool?
    let kind: String?
    let interaction: Bool?
    let choices: [String]?
    let actionable: Bool?
    let operation: String?

    var summary: String {
        [host, project, conversation, receivedTime].compactMap { $0 }
            .filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

private struct WifiSetupNotice: Decodable {
    let id: String
    let deviceId: String
    let enrollment: Bool?
}
private struct Inbox: Decodable {
    let wifiSetupNotice: WifiSetupNotice?
    let passports: [WirelessBoardStatus]?
    let setupDevices: [SetupDevice]?

    // The notification link can stay on Bluetooth while USB provides a newer
    // handshake. Never use a different device's version for a flash decision.
    var boards: [WirelessBoardStatus]? {
        passports?.map { status in
            guard let usb = setupDevices?.first(where: { $0.id == status.id }) else { return status }
            var board = status
            board.fw = usb.board == status.model?.rawValue ? usb.reportedFirmware : nil
            return board
        }
    }
    let notifications: [Card]
    let unread: Int
    let approvals: [Card]
    let devices: Int
    let canClear: Bool?
    let canResolveApprovals: Bool?
    let canUpdateFirmware: Bool?
    let canSendTest: Bool?
    let canInitializeTailnet: Bool?
    let tailnetConfigured: Bool?
    let tailnetListening: Bool?
    let tailnetNodeCount: Int?
    let tailnetError: Bool?
    let canManageIntegrations: Bool?
    let agentIntegrations: [String: String]?
    let canManageSleepPrevention: Bool?
    let sleepPrevention: SleepPrevention?
}

private struct SleepPrevention: Decodable {
    let supported: Bool
    let enabled: Bool
    let active: Bool
}

private struct WifiSync: Decodable {
    let ok: Bool
    let error: String?
}

private struct Pairing: Decodable {
    let wifi: WifiSync?
    let deviceId: String?
    let bluetoothPaired: Bool?
    let error: String?
}

private struct ReadResult: Decodable { let ok: Bool }
private struct TestResult: Decodable { let delivered: Int }
private struct TailnetSetupResult: Decodable { let ok: Bool?; let error: String? }
private struct CodexDockStatus: Decodable { let dockOverrideActive: Bool }

private enum HookTrust: String, Decodable {
    case trusted, modified, untrusted, disabled, missing, unavailable

    var needsReview: Bool { self == .modified || self == .untrusted }
}

private struct CodexHookStatus: Decodable {
    let source: String?
    let stop: HookTrust
    let permissionRequest: HookTrust
}
private struct AgentIntegrationResult: Decodable { let status: String; let installedHooks: Bool? }
private enum AgentIntegration: String, CaseIterable {
    case codex, codexDesktop, claude, dsh, workbuddy

    struct Action {
        let agent: AgentIntegration
        let enabled: Bool
    }
}

private enum IntegrationStatus: String { case enabled, disabled, unconfigured, unavailable, notInstalled }
private enum TailnetSetupMode: String { case create, join }

private final class TailnetKeyField: NSSecureTextField {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        if modifiers == .command, event.charactersIgnoringModifiers == "v", let editor = currentEditor() {
            // The menu bar app has no Edit menu to dispatch the paste shortcut.
            editor.paste(self)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

private struct FirmwareUpdate {
    let board: FirmwareBoard
    let directory: URL
    let process: Process

    var logFile: URL { directory.appendingPathComponent("flash.log") }

    var latestLines: [String] {
        guard let log = try? FileHandle(forReadingFrom: logFile) else { return [] }
        defer { try? log.close() }
        guard let end = try? log.seekToEnd() else { return [] }
        let start = end > 4096 ? end - 4096 : 0
        try? log.seek(toOffset: start)
        guard let tail = try? log.read(upToCount: 4096) else { return [] }
        return String(decoding: tail, as: UTF8.self).split(whereSeparator: \.isNewline).map(String.init)
    }
}

// Keep the normal menu-bar-only behavior when no user-facing window is open.
// Count modal panels separately so a nested alert cannot hide the settings icon.
@MainActor
private enum DialogDock {
    private static var modalDepth = 0
    private static weak var settings: NSWindow?

    private static let bellIcon: NSImage = {
        let image = NSImage(size: NSSize(width: 512, height: 512))
        image.lockFocus()
        NSColor(calibratedRed: 0.21, green: 0.30, blue: 0.77, alpha: 1).setFill()
        NSBezierPath(roundedRect: NSRect(x: 30, y: 30, width: 452, height: 452),
                     xRadius: 108, yRadius: 108).fill()
        let symbol = NSImage(systemSymbolName: "bell.fill", accessibilityDescription: "AgentReminder")?
            .withSymbolConfiguration(.init(paletteColors: [.white]))
        symbol?.draw(in: NSRect(x: 122, y: 112, width: 268, height: 288))
        image.unlockFocus()
        return image
    }()

    static func update(presenting: Bool = false) {
        let visible = presenting || WifiSetupPresentation.showDock(modal: modalDepth > 0,
            visible: settings?.isVisible == true, minimized: settings?.isMiniaturized == true)
        let policy: NSApplication.ActivationPolicy = visible ? .regular : .accessory
        if NSApp.activationPolicy() != policy {
            if visible { NSApp.applicationIconImage = bellIcon }
            NSApp.setActivationPolicy(policy)
        }
        if presenting { NSApp.activate(ignoringOtherApps: true) }
    }

    static func present(_ window: NSWindow) {
        settings = window
        update(presenting: true)
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
    }

    static func closed() {
        settings = nil
        DispatchQueue.main.async { update() }
    }

    @discardableResult
    static func run(_ alert: NSAlert) -> NSApplication.ModalResponse {
        modalDepth += 1
        update(presenting: true)
        defer {
            modalDepth -= 1
            DispatchQueue.main.async { update() }
        }
        return alert.runModal()
    }

    static func run(_ panel: NSOpenPanel) -> NSApplication.ModalResponse {
        modalDepth += 1
        update(presenting: true)
        defer {
            modalDepth -= 1
            DispatchQueue.main.async { update() }
        }
        return panel.runModal()
    }
}

@MainActor
private final class MenuBar: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let installation: Installation
    private lazy var item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    private let session: URLSession
    private var inbox: Inbox?
    private var timer: Timer?
    private var refreshing = false
    private var starting: Process?
    private var serviceNeedsStartup = true
    private var lastStart = Date.distantPast
    private var pairing = false
    private var wifiSettings: WifiSettingsController?
    private var observedWifiSignature: String?
    private let wifiLocationManager = CLLocationManager()
    private var shownWifiSetupNotice: String?
    private var setupUsb = ProcessInfo.processInfo.arguments.contains("--setup-usb")
    private var configuringCodex = false
    private var changingSleepPrevention = false
    private var codexDockStatus: CodexDockStatus?
    private var codexStatusCheck: Task<Void, Never>?
    private var codexMenuItem: NSMenuItem?
    private var codexHookMenuItem: NSMenuItem?
    private var codexHookStatus: CodexHookStatus?
    private var codexHookCheck: Task<Void, Never>?
    private var lastCodexHookCheck = Date.distantPast
    private var showCodexHookReviewOnInstall = ProcessInfo.processInfo.arguments.contains("--replace-existing")
    private var notificationMenuItem: NSMenuItem?
    private var approvalMenuItem: NSMenuItem?
    private var activeApproval: (id: String, alert: NSAlert)?
    private var configuringTailnet = false
    private var tailnetMenuItem: NSMenuItem?
    private var updatingHookAgents: Set<AgentIntegration> = []
    private var checkingUpdates = false
    private var updates: UpdateCheck
    private var installingUpdate = false
    private var initTailnetOnLaunch = ProcessInfo.processInfo.arguments.contains("--init-tailnet")
    private var trackingMenu = false
    private var firmwareUpdate: FirmwareUpdate?
    private var guide: DeviceGuideController?
    private var checkedGuide = false
    private var downloadingFirmware = false
    private var boardRows: [String: NSMenuItem] = [:]
    private var deviceNames: DeviceNames
    private var bellSymbol = ""

    init(installation: Installation) {
        self.installation = installation
        deviceNames = DeviceNames(statePath: installation.statePath)
        updates = UpdateCheck(installed: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
                              statePath: installation.statePath)
        let config = URLSessionConfiguration.ephemeral
        config.connectionProxyDictionary = [:]
        config.timeoutIntervalForResource = 75
        session = URLSession(configuration: config)
    }

    private func label(_ chinese: String, _ english: String) -> String {
        installation.language == "en" ? english : chinese
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard ProcessInfo.processInfo.arguments.contains("--replace-existing"),
              let bundleID = Bundle.main.bundleIdentifier else {
            showMenu()
            return
        }
        let current = NSRunningApplication.current
        let bundle = Bundle.main.bundleURL.resolvingSymlinksInPath()
        let legacy = installation.legacyApp.resolvingSymlinksInPath()
        let paths = [bundle, legacy]
        let previous = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).filter {
            $0.processIdentifier != current.processIdentifier &&
                $0.bundleURL.map { paths.contains($0.resolvingSymlinksInPath()) } == true &&
                ($0.launchDate ?? .distantPast) <= (current.launchDate ?? .distantFuture)
        }
        previous.forEach { _ = $0.terminate() }
        Task {
            for _ in 0..<40 {
                let stopped = previous.allSatisfy { application in
                    application.isTerminated || (kill(application.processIdentifier, 0) == -1 && errno == ESRCH)
                }
                if stopped {
                    if legacy != bundle, Bundle(url: legacy)?.bundleIdentifier == bundleID {
                        try? FileManager.default.removeItem(at: installation.legacyApp)
                    }
                    showMenu()
                    return
                }
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
            showAlert(label("新版已安装", "Update installed"),
                      label("旧版铃铛还在运行。设备操作结束后，退出铃铛，再从访达打开 AgentReminder。",
                            "The previous bell is still running. When device operations finish, quit it and reopen AgentReminder from Finder."))
            NSApp.terminate(nil)
        }
    }

    private func showMenu() {
        item.menu = menu
        menu.autoenablesItems = false
        menu.delegate = self
        redraw()
        Task {
            if installation.usesDefaultStateDirectory {
                do {
                    let result = try await runCodexCommand("restore", app: installation.codexApp)
                    if result.exitCode != 0 {
                        NSLog("AgentReminder could not restore Codex Dock configuration: %@",
                              String(decoding: result.output, as: UTF8.self))
                    }
                } catch { NSLog("AgentReminder could not run Codex Dock setup: %@", error.localizedDescription) }
            }
            refreshCodexStatus()
        }
        if ProcessInfo.processInfo.arguments.contains("--register-login"),
           !UserDefaults.standard.bool(forKey: "AgentReminderLoginItemOptOut") {
            registerAtLogin()
        }
        startService(force: true)
        refresh()
        timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        if let timer {
            RunLoop.main.add(timer, forMode: .common)
            RunLoop.main.add(timer, forMode: .modalPanel)
        }
        if ProcessInfo.processInfo.arguments.contains("--wifi-setup") { showWifiSettings() }
    }

    private func request<T: Decodable>(
        _ path: String, method: String = "GET", body: Data? = nil, timeout: TimeInterval = 2
    ) async throws -> T {
        var request = URLRequest(url: installation.endpoint.appendingPathComponent(path))
        request.httpMethod = method
        request.timeoutInterval = timeout
        request.httpBody = body
        if method == "POST" { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        let tokenFile = installation.stateDirectory.appendingPathComponent("menu-setup.token")
        if path == "inbox" {
            if let token = try? String(contentsOf: tokenFile, encoding: .utf8) {
                request.setValue(token.trimmingCharacters(in: .whitespacesAndNewlines), forHTTPHeaderField: "X-AgentReminder-Setup")
                request.setValue(String(ProcessInfo.processInfo.processIdentifier), forHTTPHeaderField: "X-AgentReminder-Menu-Pid")
                if trackingMenu { request.setValue("1", forHTTPHeaderField: "X-AgentReminder-Menu-Open") }
            }
        } else if ["pair", "tailnet/setup", "agent-integrations", "sleep-prevention", "inbox/decision"].contains(path) {
            let token = try String(contentsOf: tokenFile, encoding: .utf8)
            request.setValue(token.trimmingCharacters(in: .whitespacesAndNewlines), forHTTPHeaderField: "X-AgentReminder-Setup")
        }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) || (path == "pair" && http.statusCode == 409) ||
                (path == "tailnet/setup" && [400, 409].contains(http.statusCode))
        else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func refresh() {
        // A window can be ordered out without receiving windowWillClose.
        DialogDock.update()
        // Read association only: no active scan or Keychain lookup in the menu timer.
        if let radio = CWWiFiClient.shared().interface(), let ssid = radio.ssid(), !ssid.isEmpty {
            let signature = ssid + "\0" + String(radio.wlanChannel()?.channelBand.rawValue ?? 0)
            if let previous = observedWifiSignature, previous != signature { wifiSettings?.macNetworkChanged() }
            observedWifiSignature = signature
        }

        if !FileManager.default.fileExists(atPath: installation.host.path) {
            NSApp.terminate(nil)
            return
        }
        // The menu timer also runs after wake. Reuse it instead of waking
        // the Mac or starting a separate polling service.
        if updates.due(at: Date()) && !installingUpdate { checkUpdates(manual: false) }
        guard !refreshing else { return }
        refreshing = true
        Task {
            defer { refreshing = false }
            do {
                inbox = try await request("inbox")
                if updates.shouldRefreshOnUSB(inbox?.setupDevices, at: Date()), firmwareUpdate == nil {
                    checkUpdates(manual: false)
                }
                refreshGuide()
                if let notice = inbox?.wifiSetupNotice, notice.id != shownWifiSetupNotice, firmwareUpdate == nil {
                    shownWifiSetupNotice = notice.id
                    let board = inbox?.boards?.first { $0.id == notice.deviceId }
                    if let board, !pairing, !(guide != nil && board.bluetooth), board.needsPairing != true,
                       WifiSetupPresentation.shouldPresent(bluetooth: board.bluetooth, enrollment: notice.enrollment == true,
                                                           attached: board.usb, saved: board.wifiSaved, usingWifi: board.transport == "wifi"),
                       wifiSettings?.window?.isVisible != true, wifiSettings?.window?.isMiniaturized != true {
                        presentWifiSettings(deviceID: notice.deviceId, optionalBackup: board.bluetooth)
                    }
                }
                promptForCodexHookReview()
                if serviceNeedsStartup || inbox?.canManageIntegrations == nil || inbox?.canInitializeTailnet == nil {
                    startService()
                }
                if initTailnetOnLaunch && inbox?.canInitializeTailnet == true {
                    initTailnetOnLaunch = false
                    Task {
                        if inbox?.tailnetConfigured == true { showTailnetKey() }
                        else { initializeTailnet() }
                    }
                }
            }
            catch {
                inbox = nil
                refreshGuide()
                startService()
            }
            redraw()
        }
    }

    private func startService(force: Bool = false) {
        guard !installingUpdate, firmwareUpdate == nil, starting == nil,
              force || Date().timeIntervalSince(lastStart) >= 10 else { return }
        let process = Process()
        let executable = URL(fileURLWithPath: installation.node)
        process.executableURL = executable
        var arguments = [installation.host.path, setupUsb ? "setup-usb" : "menu-start"]
        if serviceNeedsStartup && ProcessInfo.processInfo.arguments.contains("--replace-existing") {
            arguments.append("--replace-existing")
        }
        process.arguments = arguments
        process.environment = installation.processEnvironment
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { [weak self] completed in
            let succeeded = completed.terminationStatus == 0
            Task { @MainActor in
                if succeeded {
                    self?.setupUsb = false
                    self?.serviceNeedsStartup = false
                }
                self?.starting = nil
                self?.refresh()
            }
        }
        lastStart = Date()
        do {
            try process.run()
            starting = process
        } catch { starting = nil }
    }

    private func action(_ title: String, _ selector: Selector? = nil, enabled: Bool = true) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: selector, keyEquivalent: "")
        entry.target = self
        entry.isEnabled = enabled
        return entry
    }

    private func oneLine(_ text: String, limit: Int) -> String {
        let line = text.split(whereSeparator: \.isNewline).joined(separator: " ")
        return line.count > limit ? String(line.prefix(limit - 1)) + "…" : line
    }

    private func cardTitle(_ card: Card, notification: Bool) -> String {
        guard notification else { return card.title }
        return card.kind == "done" ? label("任务完成", "Task completed") : card.title
    }

    private func clearAction(_ title: String, notifications: [Card], approvals: [Card] = []) -> NSMenuItem {
        let entry = action(title, #selector(clearInbox(_:)),
                           enabled: inbox?.canClear == true && (!notifications.isEmpty || !approvals.isEmpty))
        entry.representedObject = ["notifications": notifications.map(\.id), "approvals": approvals.map(\.id)]
        return entry
    }

    private func addCards(_ cards: [Card], notifications: Bool = false) {
        guard notifications || !cards.isEmpty else { return }
        let title = cardListTitle(cards, notifications: notifications)
        let entry = action(title, enabled: !cards.isEmpty)
        if notifications { notificationMenuItem = entry }
        else { approvalMenuItem = entry }
        if !cards.isEmpty {
            let list = NSMenu(title: title)
            list.autoenablesItems = false
            for card in cards {
                let subject = oneLine(cardTitle(card, notification: notifications), limit: notifications ? 32 : 72)
                let context = notifications ? [card.host, card.project, card.conversation].compactMap { $0 }
                    .map { oneLine($0, limit: 24) }.filter { !$0.isEmpty } : []
                let time = notifications ? card.receivedTime.flatMap { $0.isEmpty ? nil : $0 } : nil
                let caption = (context + [subject] + [time].compactMap { $0 }).joined(separator: " · ")
                let row = action((card.unread == true ? "● " : "") + caption,
                                 notifications ? #selector(showCard(_:)) : #selector(showApproval(_:)))
                row.representedObject = card
                list.addItem(row)
            }
            let unread = cards.filter { $0.unread == true }.map(\.id)
            if notifications && !unread.isEmpty {
                let read = action(label("全部标为已读", "Mark all as read"), #selector(markAll(_:)))
                read.representedObject = unread
                list.insertItem(read, at: 0)
                list.insertItem(.separator(), at: 1)
            }
            if inbox?.canClear == true {
                list.addItem(.separator())
                if notifications {
                    list.addItem(clearAction(label("清除所有通知", "Clear all notifications"), notifications: cards))
                } else {
                    list.addItem(clearAction(label("交回全部审批并清除通知…", "Hand back all approvals and clear notifications…"),
                                             notifications: inbox?.notifications ?? [], approvals: cards))
                }
            }
            entry.submenu = list
        }
        menu.addItem(entry)
    }

    private func cardListTitle(_ cards: [Card], notifications: Bool) -> String {
        guard notifications else { return label("待审批（\(cards.count)）", "Pending approvals (\(cards.count))") }
        if cards.isEmpty { return label("暂无通知", "No notifications") }
        let unread = cards.filter { $0.unread == true }.count
        return unread == 0 ? label("通知", "Notifications")
            : label("通知（\(unread) 未读）", "Notifications (\(unread) unread)")
    }

    // Leave the menu under the pointer stable. Newly arrived cards appear on the next open.
    private func refreshCards(_ entry: NSMenuItem?, cards: [Card], notifications: Bool = false) {
        guard let entry else { return }
        let byID = Dictionary(cards.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var visible: [Card] = []
        for row in entry.submenu?.items ?? [] {
            guard let snapshot = row.representedObject as? Card else { continue }
            guard let current = byID[snapshot.id] else { row.isHidden = true; continue }
            if snapshot.unread == true && current.unread != true && row.title.hasPrefix("● ") {
                row.title.removeFirst(2)
            }
            visible.append(current)
        }
        entry.title = cardListTitle(visible, notifications: notifications)
        entry.isEnabled = !visible.isEmpty
        entry.isHidden = !notifications && visible.isEmpty
        if let read = entry.submenu?.items.first, read.action == #selector(markAll(_:)) {
            read.isEnabled = visible.contains { $0.unread == true }
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        firmwareUpdate == nil && !downloadingFirmware && !pairing && !configuringCodex && !configuringTailnet ? .terminateNow : .terminateCancel
    }

    func menuWillOpen(_ menu: NSMenu) {
        trackingMenu = true
        if inbox?.tailnetConfigured == true { refresh() }
        refreshCodexStatus()
    }

    func menuDidClose(_ menu: NSMenu) {
        trackingMenu = false
        Task { redraw() }
    }

    private func updateBoardRow(_ row: NSMenuItem, _ board: WirelessBoardStatus) {
        updateDeviceActions(row, board)
        var title = board.title(english: installation.language == "en", alias: deviceNames.name(for: board.id))
        if board.usb, board.needsPairing != true {
            if let version = board.onlineFirmware {
                title += label("  ·  固件 \(version)", "  ·  Firmware \(version)")
                if let target = updates.target(for: board) { title += " → \(target)" }
            } else {
                title += label("  ·  未读到固件版本", "  ·  Firmware version unknown")
            }
        } else if let version = updates.target(for: board) {
            title += label("  ·  可更新至 \(version)", "  ·  Update to \(version)")
        }
        if row.title != title {
            row.title = title
            let color: NSColor = board.needsPairing == true ? .systemOrange :
                board.transport == "offline" ? .secondaryLabelColor :
                board.batteryPower != "charging" && (board.batteryPercent ?? 100) <= 15 ? .systemOrange : .systemGreen
            row.image = NSImage(systemSymbolName: board.symbol, accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(paletteColors: [color]))
        }
        var details: [String] = []
        if let fw = board.fw { details.append(label("固件 \(fw)", "Firmware \(fw)")) }
        if board.bluetooth && board.wifiSaved { details.append(label("已保存备用 Wi-Fi", "Backup Wi-Fi saved")) }
        row.toolTip = details.isEmpty ? nil : details.joined(separator: " · ")
    }

    private var deviceBusy: Bool { pairing || downloadingFirmware || firmwareUpdate != nil }

    private func addDevices(_ inbox: Inbox) {
        let boards = inbox.boards ?? []
        for board in boards {
            let row = action("")
            boardRows[board.id] = row
            let options = submenu(row, in: menu)
            func add(_ title: String, _ selector: Selector) {
                let entry = action(title, selector)
                entry.representedObject = board.id
                options.addItem(entry)
            }
            options.addItem(action("", enabled: false))
            add(label("重命名…", "Rename…"), #selector(renameDevice(_:)))
            options.addItem(.separator())
            add(label("配对设备并同步 Wi-Fi…", "Pair device and sync Wi-Fi…"), #selector(pairDevice(_:)))
            add(board.bluetooth ? label("备用 Wi-Fi 设置…", "Backup Wi-Fi settings…")
                                : label("Wi-Fi 设置…", "Wi-Fi settings…"), #selector(deviceWifi(_:)))
            add("", #selector(updateFirmware(_:)))
            updateBoardRow(row, board)
        }
        if !deviceBusy { addBluetoothHelp(boards) }
        menu.addItem(action(guideTitle(inbox), #selector(showGuide), enabled: !deviceBusy))
        if let update = firmwareUpdate {
            menu.addItem(action(label("正在更新固件", "Updating firmware"), enabled: false))
            if let line = update.latestLines.last {
                menu.addItem(action(String(line.prefix(100)), enabled: false))
            }
        } else if pairing {
            menu.addItem(action(label("配对中，请按设备提示确认", "Pairing… Check your device"), enabled: false))
        }
    }

    private func guideTitle(_ inbox: Inbox) -> String {
        let pending = inbox.setupDevices?.filter { ["confirm", "retry", "waiting"].contains($0.phase) } ?? []
        guard !pending.isEmpty else { return label("添加设备…", "Add device…") }
        var title = label("继续配对…", "Continue pairing…")
        if pending.count == 1, let device = pending.first, let version = device.reportedFirmware {
            title += "  ·  \(device.id.suffix(4))" + label("  ·  固件 \(version)", "  ·  Firmware \(version)")
        }
        return title
    }

    private func updateDeviceActions(_ row: NSMenuItem, _ board: WirelessBoardStatus) {
        guard let options = row.submenu else { return }
        let info = board.displayName(english: installation.language == "en")
        options.items.first?.title = [info, board.fw.map { label("固件 \($0)", "Firmware \($0)") }]
            .compactMap { $0 }.joined(separator: " · ")
        let attached = inbox?.setupDevices?.contains { $0.id == board.id } == true
        for entry in options.items {
            switch entry.action {
            case #selector(pairDevice(_:)):
                entry.isHidden = !attached
                entry.isEnabled = !deviceBusy && attached
            case #selector(deviceWifi(_:)):
                entry.isEnabled = !deviceBusy && board.needsPairing != true
            case #selector(updateFirmware(_:)):
                guard let model = board.model else {
                    entry.title = label("无法识别固件型号", "Unknown firmware model")
                    entry.isEnabled = false
                    continue
                }
                if let version = updates.packageUpdate(for: model), updates.target(for: board) != nil {
                    entry.title = label("获取固件包 \(version)…", "Get firmware package \(version)…")
                    entry.isEnabled = !deviceBusy && !checkingUpdates
                    continue
                }
                if board.transport == "offline" {
                    entry.title = label("连接设备后检查固件", "Reconnect to check firmware")
                    entry.isEnabled = false
                    continue
                }
                guard let version = board.onlineFirmware else {
                    entry.title = board.needsPairing == true ? label("请先完成配对", "Finish pairing first")
                        : label("未读到固件版本，请重插 USB", "Reconnect USB to read firmware version")
                    entry.isEnabled = false
                    continue
                }
                let newer = UpdateCheck.newer(version, than: model.version)
                let title = board.fw == model.version
                    ? label("重新刷写固件 \(model.version)…", "Reinstall firmware \(model.version)…")
                    : label("更新固件至 \(model.version)…", "Update firmware to \(model.version)…")
                let ready = firmwareTargetMatches(board.id, model: model)
                let hint = !attached ? label("需接入 USB", "Connect USB")
                    : inbox?.setupDevices?.count != 1 ? label("仅连接此设备", "Connect only this device")
                    : label("请先完成配对", "Finish pairing first")
                entry.title = newer ? label("设备固件版本更高", "Newer firmware installed")
                    : ready ? title : title + "  ·  " + hint
                entry.isEnabled = ready && !newer && !deviceBusy && inbox?.canUpdateFirmware == true
            default: break
            }
        }
    }

    private func firmwareTargetMatches(_ id: String, model: FirmwareBoard) -> Bool {
        guard let devices = inbox?.setupDevices, devices.count == 1, let usb = devices.first else { return false }
        return usb.id == id && usb.board == model.rawValue && usb.phase == "paired"
    }

    private func selectedBoard(_ sender: NSMenuItem) -> WirelessBoardStatus? {
        guard let id = sender.representedObject as? String else { return nil }
        return inbox?.boards?.first { $0.id == id }
    }

    @objc private func renameDevice(_ sender: NSMenuItem) {
        guard let board = selectedBoard(sender) else { return }
        let original = board.displayName(english: installation.language == "en")
        let alert = NSAlert()
        alert.messageText = label("重命名 \(original)", "Rename \(original)")
        alert.informativeText = label("名称仅在这台 Mac 上显示，最多 24 个字符。留空可恢复默认名称。",
                                     "Use up to 24 characters on this Mac. Leave blank to restore the default name.")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 300, height: 24))
        field.placeholderString = original
        field.stringValue = deviceNames.name(for: board.id) ?? ""
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        alert.addButton(withTitle: label("保存", "Save"))
        alert.addButton(withTitle: label("取消", "Cancel"))
        while DialogDock.run(alert) == .alertFirstButtonReturn {
            if deviceNames.save(field.stringValue, for: board.id) {
                redraw()
                wifiSettings?.refreshDeviceTitle()
                refreshGuide()
                return
            }
            alert.informativeText = label("请输入不超过 24 个字符的单行名称。", "Enter a single line of up to 24 characters.")
        }
    }

    @objc private func deviceWifi(_ sender: NSMenuItem) {
        guard let board = selectedBoard(sender), !deviceBusy else { return }
        presentWifiSettings(deviceID: board.id)
    }

    @objc private func pairDevice(_ sender: NSMenuItem) {
        guard let board = selectedBoard(sender), !deviceBusy else { return }
        pair(deviceID: board.id)
    }

    private func addBluetoothHelp(_ boards: [WirelessBoardStatus]) {
        let fallback = boards.filter { $0.bluetooth && $0.transport != "ble" && $0.needsPairing != true }
        let permission = fallback.contains { $0.bluetoothState == "bluetooth-permission" }
        if permission || fallback.contains(where: { $0.bluetoothState == "bluetooth-off" }) {
            let entry = action(permission ? label("允许蓝牙访问…", "Allow Bluetooth access…") : label("打开蓝牙设置…", "Open Bluetooth settings…"), #selector(openBluetoothSettings(_:)))
            entry.representedObject = permission
            menu.addItem(entry)
        } else if let board = fallback.first(where: { $0.transport == "usb" }) {
            let unavailable = ["unavailable", "helper-failed", "bluetooth-unavailable"].contains(board.bluetoothState)
            let hint = unavailable
                ? label("蓝牙暂不可用，正在使用 USB", "Bluetooth unavailable. Using USB.")
                : label("正在连接蓝牙，请暂时保留 USB", "Connecting Bluetooth. Keep USB attached.")
            menu.addItem(action(hint, enabled: false))
        }
    }

    private func submenu(_ entry: NSMenuItem, in parent: NSMenu) -> NSMenu {
        let options = NSMenu(title: entry.title)
        options.autoenablesItems = false
        entry.submenu = options
        parent.addItem(entry)
        return options
    }

    private func updateBell() {
        guard let button = item.button else { return }
        var parts: [String] = []
        if let inbox {
            if inbox.unread > 0 { parts.append(String(inbox.unread)) }
            let count = inbox.approvals.count
            if count > 0 { parts.append(label("待审批 \(count)", count == 1 ? "1 approval" : "\(count) approvals")) }
        }
        let symbol = parts.isEmpty ? "bell" : "bell.badge"
        if bellSymbol != symbol {
            bellSymbol = symbol
            button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "AgentReminder")
        }
        if updates.available != nil || updates.hasPackageUpdate || inbox?.boards?.contains(where: { updates.target(for: $0) != nil }) == true {
            parts.append("↑")
        }
        if inbox == nil { parts.append("…") }
        let title = parts.joined(separator: "  ")
        if button.title != title { button.title = title }
        button.imagePosition = title.isEmpty ? .imageOnly : .imageLeading
        button.toolTip = inbox.map { "AgentReminder · " + connectedTitle($0) }
            ?? label("正在连接服务", "Connecting to service")
    }

    @objc private func openBluetoothSettings(_ sender: NSMenuItem) {
        let permission = sender.representedObject as? Bool == true
        let section = permission ? "com.apple.preference.security?Privacy_Bluetooth" : "com.apple.BluetoothSettings"
        if let url = URL(string: "x-apple.systempreferences:" + section) { NSWorkspace.shared.open(url) }
    }

    private func redraw() {
        updateBell()
        if let inbox, let activeApproval, !inbox.approvals.contains(where: { $0.id == activeApproval.id }),
           NSApp.modalWindow === activeApproval.alert.window {
            NSApp.abortModal()
            activeApproval.alert.window.orderOut(nil)
        }
        if trackingMenu {
            updateTailnetMenu()
            guard let inbox else {
                for row in boardRows.values { row.isHidden = true }
                notificationMenuItem?.isEnabled = false
                approvalMenuItem?.isEnabled = false
                return
            }
            if let guideItem = menu.items.first(where: { $0.action == #selector(showGuide) }) {
                guideItem.title = guideTitle(inbox)
            }
            for board in inbox.boards ?? [] {
                if let row = boardRows[board.id] {
                    row.isHidden = false
                    updateBoardRow(row, board)
                }
            }
            refreshCards(notificationMenuItem, cards: inbox.notifications, notifications: true)
            refreshCards(approvalMenuItem, cards: inbox.approvals)
            return
        }
        menu.removeAllItems()
        boardRows.removeAll()
        tailnetMenuItem = nil
        codexMenuItem = nil
        codexHookMenuItem = nil
        notificationMenuItem = nil
        approvalMenuItem = nil
        if installingUpdate {
            menu.addItem(action(label("正在安装 AgentReminder 更新…", "Installing AgentReminder update…"), enabled: false))
            return
        }
        if let inbox {
            addCards(inbox.approvals)
            addCards(inbox.notifications, notifications: true)
            menu.addItem(.separator())
            addDevices(inbox)
        } else {
            menu.addItem(action(label("正在连接服务", "Connecting to service"), enabled: false))
            menu.addItem(action(label("重试连接", "Retry connection"), #selector(retry)))
        }
        menu.addItem(.separator())
        addAgentIntegrations()
        addTailnetMenu()
        menu.addItem(.separator())
        let settings = submenu(action(label("设置", "Settings")), in: menu)
        addSettings(to: settings)
        addUpdateCheck(to: updates.available == nil && !updates.hasPackageUpdate ? settings : menu)
        menu.addItem(action(label("退出菜单栏应用", "Quit menu bar app"), #selector(quit),
                            enabled: applicationShouldTerminate(NSApp) == .terminateNow))
    }

    private func addSettings(to menu: NSMenu) {
        let test = action(label("发送测试通知", "Send test notification"), #selector(sendTest),
                          enabled: inbox?.canSendTest == true && firmwareUpdate == nil)
        test.toolTip = label("只发送到本机和本机连接的设备", "Only this Mac and its connected devices receive the test")
        menu.addItem(test)
        menu.addItem(.separator())
        let sleep = action(label("阻止闲置睡眠", "Prevent idle sleep"), #selector(toggleSleepPrevention),
                           enabled: inbox?.canManageSleepPrevention == true && !changingSleepPrevention)
        if let prevention = inbox?.sleepPrevention, prevention.enabled {
            sleep.state = prevention.active ? .on : .mixed
        }
        menu.addItem(sleep)
        let login = action(label("登录时启动", "Launch at login"), #selector(toggleLoginItem))
        switch SMAppService.mainApp.status {
        case .enabled: login.state = .on
        case .requiresApproval: login.state = .mixed
        default: break
        }
        menu.addItem(login)
        menu.addItem(.separator())
        let automatic = action(label("自动检查更新", "Automatically check for updates"), #selector(toggleAutomaticUpdates))
        automatic.state = updates.enabled ? .on : .off
        menu.addItem(automatic)
    }

    private func addUpdateCheck(to menu: NSMenu) {
        let title = updates.available.map { label("发现新版 \($0)…", "Version \($0) available…") }
            ?? (updates.hasPackageUpdate ? label("有新固件包…", "Firmware update available…") : label("检查更新…", "Check for updates…"))
        let check = action(checkingUpdates ? label("正在检查更新…", "Checking for updates…") : title,
                           #selector(checkForUpdates), enabled: !checkingUpdates)
        var details: [String] = [label("本机 \(updates.installed)", "Installed \(updates.installed)")]
        if let date = updates.lastSuccess {
            let time = DateFormatter.localizedString(from: date, dateStyle: .short, timeStyle: .short)
            details.append(label("上次检查成功 \(time)", "Last successful check \(time)"))
        }
        if updates.failedAt != nil { details.append(label("最近一次检查失败", "Last attempt failed")) }
        check.toolTip = details.joined(separator: " · ")
        menu.addItem(check)
    }

    @objc private func retry() { startService(force: true) }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func toggleSleepPrevention() {
        guard inbox?.canManageSleepPrevention == true, let prevention = inbox?.sleepPrevention,
              prevention.supported, !changingSleepPrevention else { return }
        changingSleepPrevention = true
        redraw()
        Task {
            defer { changingSleepPrevention = false; refresh(); redraw() }
            do {
                let body = try JSONEncoder().encode(["enabled": !prevention.enabled])
                let result: ReadResult = try await request("sleep-prevention", method: "POST", body: body)
                guard result.ok else { throw URLError(.badServerResponse) }
                inbox = try await request("inbox")
            } catch {
                showAlert(label("无法更改闲置睡眠设置", "Could not change the idle sleep setting"),
                          label("请检查本机 AgentReminder 服务。", "Check the local AgentReminder service."))
            }
        }
    }

    private func registerAtLogin() {
        let service = SMAppService.mainApp
        if service.status == .notRegistered || service.status == .notFound {
            do { try service.register() } catch {
                NSLog("AgentReminder login item registration failed: %@", error.localizedDescription)
            }
        }
        if service.status == .enabled || service.status == .requiresApproval {
            FileManager.default.createFile(atPath: installation.loginItemMarker.path, contents: nil)
        }
    }

    @objc private func toggleLoginItem() {
        let service = SMAppService.mainApp
        switch service.status {
        case .requiresApproval:
            SMAppService.openSystemSettingsLoginItems()
        case .enabled:
            do {
                try service.unregister()
                UserDefaults.standard.set(true, forKey: "AgentReminderLoginItemOptOut")
                try? FileManager.default.removeItem(at: installation.loginItemMarker)
            } catch {
                showAlert(label("无法关闭登录启动", "Could not disable launch at login"), error.localizedDescription)
            }
        default:
            UserDefaults.standard.removeObject(forKey: "AgentReminderLoginItemOptOut")
            registerAtLogin()
            if service.status != .enabled {
                showAlert(label("请检查登录项", "Check Login Items"),
                          label("在系统设置的「登录项与扩展」中允许 AgentReminder。",
                                "Allow AgentReminder in System Settings under Login Items & Extensions."))
            }
        }
        redraw()
    }

    private func fetchUpdateMetadata(_ repository: UpdateRepository, _ path: String, accept: String) async throws -> Data {
        let url = repository.url(path)
        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue(accept, forHTTPHeaderField: "Accept")
        let (data, result) = try await UpdateTransport.session.data(for: request)
        guard let response = result as? HTTPURLResponse, response.url == url, response.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return data
    }

    @objc private func toggleAutomaticUpdates() {
        updates.toggle()
        redraw()
        if updates.due(at: Date()) { checkUpdates(manual: false) }
    }

    @objc private func checkForUpdates() { checkUpdates(manual: true) }

    private enum UpdateAction {
        case install(UpdateCheck.Release)
        case flash(WirelessBoardStatus)
        case instructions(UpdateCheck.Release)
    }

    // Only a fresh result can authorize a download. A failed request still lets
    // the user inspect and apply a verified firmware package already on this Mac.
    private func updateSummary(_ result: UpdateCheck.Release?) -> (NSAlert, [UpdateAction]) {
        let alert = NSAlert()
        var actions: [UpdateAction] = []
        var lines: [String] = []
        var buttons: [String] = []
        func add(_ title: String, _ action: UpdateAction) {
            buttons.append(title)
            actions.append(action)
        }
        let english = installation.language == "en"
        let appUpdate = result != nil && updates.available != nil
        let packages = FirmwareBoard.allCases.filter { result != nil && updates.packageUpdate(for: $0) != nil }
        let install = appUpdate || !packages.isEmpty
        let mac = label("Mac 服务", "Mac service") + "  " + updates.installed
        if let result {
            lines.append(appUpdate ? mac + " → SmartReminder " + result.version : mac + "  ·  " +
                (result.version == updates.installed ? label("已是最新", "Up to date") : "SmartReminder " + result.version))
        } else {
            lines.append(label("无法读取在线版本，以下仅核对本机已有的固件。", "Update service unavailable. Only firmware already on this Mac was checked."))
        }
        let boards = inbox?.boards ?? []
        var hasDeviceUpdate = false
        var needsUSB = false
        for board in boards {
            let name = board.displayName(english: english, alias: deviceNames.name(for: board.id))
            guard let version = board.onlineFirmware, let model = board.model else {
                let reason = board.needsPairing == true ? label("需重新配对", "Pair again")
                    : board.transport == "offline" ? label("离线，连接后检查", "Offline, check after reconnecting")
                    : label("无法确认固件版本", "Firmware version unknown")
                lines.append(name + "  ·  " + reason)
                continue
            }
            let current = name + "  " + version
            if let target = updates.target(for: board, localOnly: result == nil) {
                hasDeviceUpdate = true
                lines.append(current + " → " + target)
                if target == model.version {
                    if firmwareTargetMatches(board.id, model: model) {
                        if !deviceBusy && inbox?.canUpdateFirmware == true && inbox?.approvals.isEmpty == true {
                            add(label("更新 \(name) 固件…", "Update \(name) firmware…"), .flash(board))
                        } else {
                            lines.append(label("请先处理当前操作或审批。", "Finish pending actions or approvals first."))
                        }
                    } else { needsUSB = true }
                }
            } else {
                let latest = (result == nil ? nil : updates.packageUpdate(for: model)) ?? model.version
                lines.append(current + "  ·  " + (UpdateCheck.newer(version, than: latest)
                    ? label("设备版本更高", "Newer on device") : label("已是最新", "Up to date")))
            }
        }
        if inbox == nil { lines.append(label("本机服务未连接，暂时无法检查设备。", "Local service unavailable. Devices could not be checked.")) }
        else if boards.isEmpty { lines.append(label("暂无已配对设备。", "No paired devices.")) }
        if needsUSB {
            lines.append(label("请用 USB 只连接一台待更新设备，然后从设备菜单更新。", "Connect one target by USB, then update it from its device menu."))
        }
        if let result, install {
            for model in packages {
                let name = model == .waveshare ? label("微雪", "Waveshare") : "AI Passport"
                if let version = updates.packageUpdate(for: model) {
                    lines.append(label("\(name) 固件包  \(model.version) → \(version)", "\(name) package  \(model.version) → \(version)"))
                }
            }
            lines.append(packages.isEmpty
                ? label("安装后铃铛会重新打开，保留配对和联机设置。", "The bell will reopen with pairings and Tailnet settings preserved.")
                : label("先安装含新固件包的 Mac 服务。重开后，连接 USB 并确认刷写。", "Install the Mac service with the new firmware package first. After relaunch, connect USB and confirm flashing."))
            let title = !appUpdate && !packages.isEmpty ? label("安装固件包", "Install firmware package")
                : label("安装 Mac 更新", "Install Mac update")
            add(title, .install(result))
            add(label("查看安装说明", "View installation instructions"), .instructions(result))
        }
        if install || hasDeviceUpdate {
            alert.messageText = label("有可用更新", "Updates available")
        } else if result == nil {
            alert.messageText = label("无法检查在线更新", "Could not check online")
        } else {
            alert.messageText = label("未发现可用更新", "No updates found")
        }
        alert.informativeText = lines.joined(separator: "\n\n")
        alert.addButton(withTitle: buttons.isEmpty ? label("好", "OK") : label("稍后", "Later"))
        for title in buttons { alert.addButton(withTitle: title) }
        return (alert, actions)
    }

    private func checkUpdates(manual: Bool) {
        guard !checkingUpdates, !installingUpdate else { return }
        checkingUpdates = true
        redraw()
        Task {
            defer { checkingUpdates = false; redraw() }
            let result = try? await UpdateCheck.query(installed: updates.installed) { repository, path, accept in
                try await self.fetchUpdateMetadata(repository, path, accept: accept)
            }
            updates.record(result)
            guard manual else { return }
            let (alert, actions) = updateSummary(result)
            let index = DialogDock.run(alert).rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue - 1
            guard actions.indices.contains(index) else { return }
            switch actions[index] {
            case .install(let release): await installUpdate(release)
            case .instructions(let release):
                if let url = URL(string: "https://github.com/\(release.repository.rawValue)/tree/\(release.revision)") {
                    NSWorkspace.shared.open(url)
                }
            case .flash(let board):
                guard let model = board.model, canFlash(board, model: model) else {
                    showAlert(label("设备状态已变化", "Device state changed"),
                              label("请检查 USB 连接后重试。", "Check the USB connection and retry."))
                    return
                }
                confirmFirmware(model, target: board)
            }
        }
    }

    private func installUpdate(_ release: UpdateCheck.Release) async {
        guard !installingUpdate else { return }
        guard firmwareUpdate == nil, !downloadingFirmware, !pairing, !configuringCodex, !configuringTailnet,
              updatingHookAgents.isEmpty, inbox?.approvals.isEmpty != false else {
            showAlert(label("暂时无法安装更新", "Update is temporarily unavailable"),
                      label("请先完成当前操作和待审批事项，再重试。", "Finish active operations and pending approvals, then try again."))
            return
        }
        installingUpdate = true
        redraw()
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("agentreminder-app-update-" + UUID().uuidString, isDirectory: true)
        defer {
            try? FileManager.default.removeItem(at: directory)
            installingUpdate = false
            redraw()
        }
        do {
            guard let data = release.installer else {
                throw URLError(.cannotDecodeContentData)
            }
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false,
                                                    attributes: [.posixPermissions: 0o700])
            let script = directory.appendingPathComponent("install.sh")
            let log = directory.appendingPathComponent("install.log")
            try data.write(to: script)
            try Data().write(to: log)
            let result = try await runAppInstaller(script: script, log: log, release: release)
            if result != 0 {
                let file = try FileHandle(forReadingFrom: log)
                defer { try? file.close() }
                let end = try file.seekToEnd()
                try file.seek(toOffset: end > 4096 ? end - 4096 : 0)
                let details = String(decoding: try file.read(upToCount: 4096) ?? Data(), as: UTF8.self)
                    .split(whereSeparator: \.isNewline).suffix(8).joined(separator: "\n")
                showAlert(label("安装更新失败", "Could not install the update"),
                          details.isEmpty ? label("安装器已退出，请稍后重试。", "The installer exited. Try again later.") : details)
            }
        } catch {
            showAlert(label("安装更新失败", "Could not install the update"), error.localizedDescription)
        }
    }

    private func runAppInstaller(script: URL, log: URL, release: UpdateCheck.Release) async throws -> Int32 {
        let output = try FileHandle(forWritingTo: log)
        defer { try? output.close() }
        var environment = installation.processEnvironment
        if installation.usesDefaultStateDirectory { environment.removeValue(forKey: "AGENTREMINDER_HOME") }
        return try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/bash")
            // The new app can replace this process's parent before Swift gets a completion callback.
            process.arguments = ["-c", """
                script=$1
                shift
                if grep -Fq -- '--refresh-codex-hooks' "$script"; then
                    set -- "$@" --refresh-codex-hooks
                fi
                /bin/bash "$script" "$@"
                result=$?
                if [ "$result" -eq 0 ]; then rm -rf -- "${script%/*}"; fi
                exit "$result"
                """, "agentreminder-update", script.path] + release.arguments + [
                "--skip-hooks", "--no-pair", "--no-autostart", "--lang", installation.language]
            process.environment = environment
            process.standardOutput = output
            process.standardError = output
            process.terminationHandler = { completed in continuation.resume(returning: completed.terminationStatus) }
            do { try process.run() }
            catch { continuation.resume(throwing: error) }
        }
    }

    @objc private func sendTest() {
        Task {
            do {
                let body = try JSONEncoder().encode(["lang": installation.language])
                let result: TestResult = try await request("inbox/test", method: "POST", body: body)
                refresh()
                if result.delivered == 0 {
                    showAlert(label("已发送测试通知", "Test notification sent"),
                              label("铃铛的「通知」里可以查看。设备连上后可再试一次。",
                                    "See it under Notifications in the bell menu. Send another test after connecting a device."))
                }
            } catch {
                showAlert(label("无法发送测试通知", "Could not send the test notification"),
                          label("请检查铃铛是否已连接本机服务。", "Check the bell’s connection to the local service."))
            }
        }
    }

    private var canSetUpTailnet: Bool {
        inbox?.canInitializeTailnet == true && inbox?.tailnetConfigured == false && !configuringTailnet
    }

    private func updateTailnetMenu() {
        guard let entry = tailnetMenuItem else { return }
        let status: String
        var detail: String?
        if inbox?.tailnetError == true {
            status = label("状态异常", "Unavailable")
            detail = label("请检查联机配置和 Tailscale 状态", "Check your configuration and Tailscale status")
        } else if inbox?.tailnetConfigured == false {
            status = label("待配置", "Not configured")
        } else if inbox?.tailnetConfigured != true {
            status = label("状态不可用", "Status unavailable")
        } else if inbox?.tailnetListening == false {
            status = label("离线", "Offline")
            detail = label("请检查本机的 Tailscale 连接", "Check Tailscale on this Mac")
        } else if let count = inbox?.tailnetNodeCount, count > 0 {
            status = label("\(count) 个节点在线", count == 1 ? "1 node online" : "\(count) nodes online")
            detail = count == 1 ? label("仅本机在线", "Only this Mac is online")
                : label("本机 1 台 · 其他电脑 \(count - 1) 台",
                        count == 2 ? "This Mac and 1 other computer" : "This Mac and \(count - 1) other computers")
        } else {
            status = label("正在检查节点…", "Checking nodes…")
            detail = label("正在确认同组电脑", "Checking other computers in this group")
        }
        let title = label("联机服务", "Tailnet service") + " · " + status
        if entry.title != title { entry.title = title }
        if let info = entry.submenu?.items.first {
            info.title = detail ?? ""
            info.isHidden = detail == nil
        }
    }

    private func addTailnetMenu() {
        let entry = action("")
        tailnetMenuItem = entry
        let options = submenu(entry, in: menu)
        options.addItem(action("", enabled: false))
        updateTailnetMenu()
        let hasKey = installation.tailnetKey != nil
        if canSetUpTailnet || (!hasKey && inbox?.tailnetConfigured != true) {
            options.addItem(action(label("初始化…", "Initialize…"), #selector(initializeTailnet), enabled: canSetUpTailnet))
            options.addItem(action(label("加入联机服务…", "Join Tailnet service…"), #selector(joinTailnet), enabled: canSetUpTailnet))
        }
        if hasKey {
            options.addItem(action(label("查看联机密钥…", "View shared key…"), #selector(showTailnetKey), enabled: !configuringTailnet))
        }
    }

    @objc private func showTailnetKey() {
        guard !configuringTailnet, let key = installation.tailnetKey else { return }
        let alert = NSAlert()
        alert.messageText = label("联机密钥", "Tailnet shared key")
        alert.informativeText = inbox?.tailnetConfigured == true && inbox?.tailnetListening == false
            ? label("密钥已保存。请确认 Tailscale 已连接。", "The key is saved. Check that Tailscale is connected.")
            : label("其他 Mac 可以用这把密钥加入同一联机服务。",
                    "Use this key to join the same Tailnet service from another Mac.")
        alert.addButton(withTitle: label("完成", "Done"))
        alert.addButton(withTitle: label("复制密钥", "Copy key"))
        let field = NSTextField(labelWithString: key)
        field.isSelectable = true
        field.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        field.sizeToFit()
        alert.accessoryView = field

        if DialogDock.run(alert) == .alertSecondButtonReturn { _ = copyTailnetKey(key) }
    }

    private func copyTailnetKey(_ key: String) -> Bool {
        NSPasteboard.general.clearContents()
        return NSPasteboard.general.setString(key, forType: .string)
    }

    @objc private func initializeTailnet() {
        guard canSetUpTailnet else { return }
        let alert = NSAlert()
        alert.messageText = label("初始化联机服务", "Initialize Tailnet service")
        alert.informativeText = label("在第一台 Mac 生成并保存共享密钥。其他 Mac 可用这把密钥加入。",
                                      "Generate and save a shared key on the first Mac. Use it to join from the other Macs.")
        alert.addButton(withTitle: label("取消", "Cancel"))
        alert.addButton(withTitle: label("初始化", "Initialize"))

        guard DialogDock.run(alert) == .alertSecondButtonReturn else { return }
        configureTailnet(.create)
    }

    @objc private func joinTailnet() {
        guard canSetUpTailnet else { return }
        let alert = NSAlert()
        alert.messageText = label("加入联机服务", "Join Tailnet service")
        alert.informativeText = label("粘贴已加入联机服务的 Mac 上的共享密钥。",
                                      "Paste the shared key from a Mac that has already joined.")
        let input = TailnetKeyField(frame: NSRect(x: 0, y: 0, width: 336, height: 26))
        alert.accessoryView = input
        alert.addButton(withTitle: label("取消", "Cancel"))
        alert.addButton(withTitle: label("加入", "Join"))
        alert.window.initialFirstResponder = input

        guard DialogDock.run(alert) == .alertSecondButtonReturn else { return }
        configureTailnet(.join, key: input.stringValue)
    }

    private func configureTailnet(_ mode: TailnetSetupMode, key: String? = nil) {
        guard canSetUpTailnet else { return }
        configuringTailnet = true
        redraw()
        Task {
            defer { configuringTailnet = false; refresh(); redraw() }
            do {
                var setup = ["mode": mode.rawValue]
                setup["key"] = key
                let body = try JSONEncoder().encode(setup)
                let result: TailnetSetupResult = try await request("tailnet/setup", method: "POST", body: body)
                if result.ok == true {
                    if let latest: Inbox = try? await request("inbox") { inbox = latest }
                    let copied = mode == .create && installation.tailnetKey.map(copyTailnetKey) == true
                    let title = mode == .create ? label("联机服务已初始化", "Tailnet service initialized")
                                                : label("已加入联机服务", "Joined Tailnet service")
                    let message = copied
                        ? label("共享密钥已保存并复制。连接 Tailscale 后会自动发现同组电脑。",
                                "The shared key was saved and copied. Group members are discovered when Tailscale is connected.")
                        : label("共享密钥已保存在本机。连接 Tailscale 后会自动发现同组电脑。",
                                "The shared key is saved on this Mac. Group members are discovered when Tailscale is connected.")
                    showAlert(title, message)
                } else if result.error == "invalid-key" {
                    showAlert(label("共享密钥格式有误", "Invalid shared key"),
                              label("请粘贴 64 位十六进制密钥。", "Paste the 64-character hexadecimal key."))
                } else if result.error == "already-configured" {
                    showAlert(label("联机服务已配置", "Tailnet service is already configured"),
                              label("可从「联机服务 → 查看联机密钥」打开现有密钥。",
                                    "Open the current key under Tailnet service → View shared key."))
                } else {
                    throw URLError(.badServerResponse)
                }
            } catch {
                showAlert(label("无法配置联机服务", "Could not configure Tailnet service"),
                          label("请检查本机服务是否正常，再从铃铛重试。", "Check the local service and retry from the bell menu."))
            }
        }
    }

    private func integrationTitle(_ agent: AgentIntegration) -> String {
        switch agent {
        case .codex: return "Codex Hooks"
        case .codexDesktop: return label("Codex 双端审批（桌面端）", "Codex Desktop approvals")
        case .claude: return "Claude Code"
        case .dsh: return "dsh"
        case .workbuddy: return "WorkBuddy"
        }
    }

    private func integrationStatusLabel(_ state: IntegrationStatus) -> String {
        switch state {
        case .enabled: return label("已启用", "Enabled")
        case .disabled: return label("已停用", "Disabled")
        case .unconfigured: return label("待配置", "Not configured")
        case .unavailable: return label("状态不可用", "Status unavailable")
        case .notInstalled: return label("未安装受支持的桌面端", "Supported app not installed")
        }
    }

    private func addAgentIntegrations() {
        let agents = submenu(action(label("本地 Agent 接入", "Local agent integrations")), in: menu)
        for agent in AgentIntegration.allCases {
            let name = integrationTitle(agent)
            let row = action(name)
            let options = submenu(row, in: agents)
            for enabled in [true, false] {
                let option = action(enabled ? label("启用", "Enable") : label("停用", "Disable"), #selector(toggleAgent(_:)))
                option.representedObject = AgentIntegration.Action(agent: agent, enabled: enabled)
                options.addItem(option)
            }
            if agent == .codexDesktop {
                options.addItem(.separator())
                options.addItem(action(label("选择桌面应用…", "Choose Desktop App…"), #selector(chooseCodexApp)))
            }
            let hint: String?
            switch agent {
            case .codex:
                hint = nil
                options.addItem(.separator())
                for tag in 1...3 {
                    let status = action("", enabled: false)
                    status.tag = tag
                    options.addItem(status)
                }
                options.addItem(action(label("重新检查信任状态", "Check hook trust"), #selector(checkCodexHooks)))
                options.addItem(action(label("在 Codex 设置 → Hooks 或 CLI /hooks 审核", "Review in Codex Settings → Hooks or CLI /hooks"),
                                       enabled: false))
            case .codexDesktop:
                hint = installation.codexApp == nil
                    ? nil
                    : label("更改后需要重新打开 ChatGPT", "Reopen ChatGPT after changing this setting")
            case .claude: hint = nil
            case .dsh: hint = label("需在 dsh profile 中加载 hooks 桥接", "Requires the hooks bridge in the dsh profile")
            case .workbuddy: hint = label("命令审批请回 WorkBuddy 确认", "Confirm command approvals in WorkBuddy")
            }
            if let hint {
                options.addItem(.separator())
                options.addItem(action(hint, enabled: false))
            }
            updateAgentMenuItem(row, agent: agent)
            if agent == .codexDesktop { codexMenuItem = row }
            if agent == .codex { codexHookMenuItem = row }
        }
    }

    private func updateAgentMenuItem(_ row: NSMenuItem, agent: AgentIntegration) {
        let state: IntegrationStatus
        let ready: Bool
        let codexApp = agent == .codexDesktop ? installation.codexApp : nil
        if agent == .codexDesktop {
            state = codexApp == nil
                ? .notInstalled : codexDockStatus.map { $0.dockOverrideActive ? .enabled : .disabled } ?? .unavailable
            ready = !configuringCodex
        } else {
            state = inbox?.agentIntegrations?[agent.rawValue].flatMap(IntegrationStatus.init(rawValue:)) ?? .unavailable
            ready = inbox?.canManageIntegrations == true && !updatingHookAgents.contains(agent)
        }
        let status = agent == .codex && state == .enabled ? codexHookSummary() : integrationStatusLabel(state)
        row.title = "\(integrationTitle(agent)) · \(status)"
        if agent == .codex, let options = row.submenu {
            options.item(withTag: 1)?.title = "Stop · " + hookTrustLabel(codexHookStatus?.stop)
            options.item(withTag: 2)?.title = "PermissionRequest · " + hookTrustLabel(codexHookStatus?.permissionRequest)
            let source = codexHookStatus?.source == "desktop"
                ? label("检查来源 · Codex 桌面端", "Checked by Codex Desktop")
                : label("检查来源 · Codex CLI", "Checked by Codex CLI")
            options.item(withTag: 3)?.title = source
            options.item(withTag: 3)?.isHidden = codexHookStatus?.source == nil
        }
        for option in row.submenu?.items ?? [] {
            if option.action == #selector(chooseCodexApp) {
                option.isEnabled = ready
                option.toolTip = codexApp?.path
            }
            guard let action = option.representedObject as? AgentIntegration.Action else { continue }
            option.state = state == (action.enabled ? .enabled : .disabled) ? .on : .off
            option.isEnabled = ready && (agent != .codexDesktop || !action.enabled || state != .notInstalled)
        }
    }

    @objc private func toggleAgent(_ sender: NSMenuItem) {
        guard let action = sender.representedObject as? AgentIntegration.Action else { return }
        if action.agent == .codexDesktop { configureCodex(enabled: action.enabled) }
        else { toggleHookAgent(action) }
    }

    private func toggleHookAgent(_ action: AgentIntegration.Action) {
        let agent = action.agent
        guard inbox?.canManageIntegrations == true, updatingHookAgents.insert(agent).inserted else { return }
        let name = integrationTitle(agent)
        let firstSetup = inbox?.agentIntegrations?[agent.rawValue] == "unconfigured"
        redraw()
        Task {
            defer { updatingHookAgents.remove(agent); refresh(); redraw() }
            do {
                let body = try JSONSerialization.data(withJSONObject: ["agent": agent.rawValue, "enabled": action.enabled])
                let result: AgentIntegrationResult = try await request("agent-integrations", method: "POST", body: body, timeout: 6)
                guard result.status == (action.enabled ? "enabled" : "disabled") else {
                    throw URLError(.badServerResponse)
                }
                if action.enabled && (result.installedHooks ?? firstSetup) {
                    let detail: String
                    switch agent {
                    case .codex:
                        detail = label("在 Codex 桌面端「设置 → Hooks」或 CLI /hooks 审核并信任 AgentReminder 的 PermissionRequest 和 Stop。",
                                       "Review and trust the AgentReminder PermissionRequest and Stop hooks in desktop Settings → Hooks or CLI /hooks.")
                        refreshCodexHooks(force: true)
                    case .claude:
                        detail = label("Hooks 已写入。请开启新的 Claude Code 会话。", "Hooks are installed. Start a new Claude Code session.")
                    case .dsh:
                        detail = label("已生成 dsh-hooks.json。请在 dsh profile 中配置 Claude Code hooks 桥接。",
                                       "dsh-hooks.json is ready. Configure the Claude Code hooks bridge in your dsh profile.")
                    case .workbuddy:
                        detail = label("请重开 WorkBuddy。设备会收到任务完成通知和命令待确认提醒。",
                                       "Reopen WorkBuddy to receive task completions and command approval reminders on your device.")
                    case .codexDesktop: return
                    }
                    let status = agent == .codex ? label("Hooks 已配置", "Hooks configured") : integrationStatusLabel(.enabled)
                    showAlert("\(name) · \(status)", detail)
                }
            } catch {
                showAlert(label("无法更新 \(name) 接入", "Could not update \(name)"),
                          label("请检查本机服务和 Agent 的 hook 配置后重试。",
                                "Check the local service and the agent’s hook configuration, then try again."))
            }
        }
    }

    private func updateCodexMenuState() {
        if let codexMenuItem { updateAgentMenuItem(codexMenuItem, agent: .codexDesktop) }
    }

    private func hookTrustLabel(_ trust: HookTrust?) -> String {
        switch trust {
        case .trusted: label("已信任", "Trusted")
        case .modified: label("已变更，需重新信任", "Changed, needs review")
        case .untrusted: label("待信任", "Needs review")
        case .disabled: label("已在 Codex 停用", "Disabled in Codex")
        case .missing: label("待配置", "Not configured")
        case .unavailable, nil: label("信任状态不可用", "Trust status unavailable")
        }
    }

    private func codexHookSummary() -> String {
        guard let status = codexHookStatus else {
            return codexHookCheck == nil ? hookTrustLabel(nil) : label("正在检查信任状态", "Checking hook trust")
        }
        let states = [status.stop, status.permissionRequest]
        if states.contains(where: \.needsReview) { return label("需审核信任", "Requires trust review") }
        if states.allSatisfy({ $0 == .trusted }) { return hookTrustLabel(.trusted) }
        if states.contains(.disabled) { return hookTrustLabel(.disabled) }
        return hookTrustLabel(nil)
    }

    @objc private func checkCodexHooks() { refreshCodexHooks(force: true) }

    private func refreshCodexHooks(force: Bool = false) {
        guard codexHookCheck == nil, force || Date().timeIntervalSince(lastCodexHookCheck) >= 3 else { return }
        lastCodexHookCheck = Date()
        let app = installation.codexApp
        codexHookCheck = Task {
            if let result = try? await runCodexCommand("codex-hook-status", app: app, script: installation.host),
               result.exitCode == 0 {
                codexHookStatus = try? JSONDecoder().decode(CodexHookStatus.self, from: result.output)
            } else { codexHookStatus = nil }
            codexHookCheck = nil
            promptForCodexHookReview()
            if let row = codexHookMenuItem { updateAgentMenuItem(row, agent: .codex) }
        }
        if let row = codexHookMenuItem { updateAgentMenuItem(row, agent: .codex) }
    }

    private func promptForCodexHookReview() {
        guard guide == nil, showCodexHookReviewOnInstall, inbox?.agentIntegrations?["codex"] == "enabled",
              let status = codexHookStatus, status.stop.needsReview || status.permissionRequest.needsReview else { return }
        showCodexHookReviewOnInstall = false
        showAlert(label("Codex Hooks 需要审核信任", "Codex hooks require trust review"),
                  label("在 Codex 桌面端「设置 → Hooks」或 CLI /hooks 审核待信任的 AgentReminder hooks。",
                        "Review the AgentReminder hooks marked for review in desktop Settings → Hooks or CLI /hooks."))
    }

    private func runCodexCommand(_ command: String, app: URL? = nil, script: URL? = nil) async throws -> (exitCode: Int32, output: Data) {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: installation.node)
            process.arguments = [(script ?? installation.codexSetup).path, command]
            var environment = installation.processEnvironment
            if let app { environment["AGENTREMINDER_CODEX_APP"] = app.path }
            process.environment = environment

            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe
            process.terminationHandler = { completed in
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                continuation.resume(returning: (completed.terminationStatus, data))
            }
            do {
                try process.run()
                try? pipe.fileHandleForWriting.close()
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }

    private func readCodexStatus(app: URL?) async -> CodexDockStatus? {
        guard let result = try? await runCodexCommand("status", app: app), result.exitCode == 0 else { return nil }
        return try? JSONDecoder().decode(CodexDockStatus.self, from: result.output)
    }

    private func refreshCodexStatus() {
        refreshCodexHooks()
        guard !configuringCodex else { return }
        let app = installation.codexApp
        codexStatusCheck?.cancel()
        codexStatusCheck = Task {
            let status = await readCodexStatus(app: app)
            guard !Task.isCancelled else { return }
            codexDockStatus = status
            updateCodexMenuState()
        }
    }

    @objc private func chooseCodexApp() {
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.applicationBundle]
        picker.message = label("选择包含 Codex 的桌面应用。", "Choose the desktop app that contains Codex.")
        picker.directoryURL = installation.codexApp?.deletingLastPathComponent()

        guard DialogDock.run(picker) == .OK, let app = picker.url else { return }
        guard installation.supportsCodexApp(app) else {
            showAlert(label("无法使用此应用", "This app is unsupported"),
                      label("请选择包含 Codex CLI 的 OpenAI 桌面应用。", "Choose an OpenAI desktop app with the bundled Codex CLI."))
            return
        }
        installation.selectCodexApp(app)
        if codexDockStatus?.dockOverrideActive == true { configureCodex(enabled: true) }
        else { refreshCodexStatus(); redraw() }
    }

    private func configureCodex(enabled: Bool) {
        guard !configuringCodex else { return }
        let app = installation.codexApp
        guard !enabled || app != nil else { return }
        let command = enabled ? "install" : "uninstall"
        configuringCodex = true
        codexStatusCheck?.cancel()
        updateCodexMenuState()
        Task {
            defer { configuringCodex = false; updateCodexMenuState() }
            do {
                let result = try await runCodexCommand(command, app: app)
                codexDockStatus = await readCodexStatus(app: app)
                updateCodexMenuState()
                guard result.exitCode == 0 else {
                    showAlert(label("无法更新 Codex 配置", "Could not update Codex setup"),
                              String(decoding: result.output, as: UTF8.self))
                    return
                }
                guard let app else { return }

                let restart = NSAlert()
                restart.messageText = "\(integrationTitle(.codexDesktop)) · \(integrationStatusLabel(enabled ? .enabled : .disabled))"
                restart.informativeText = label("重新打开 ChatGPT 后生效。可以稍后从 Dock 重开，或现在重启。退出可能中断正在运行的任务。",
                                                "The setting takes effect when ChatGPT reopens. Reopen it later from the Dock, or restart now. Quitting may interrupt running tasks.")
                restart.addButton(withTitle: label("稍后重开", "Reopen Later"))
                restart.addButton(withTitle: label("现在重启", "Restart Now"))

                if DialogDock.run(restart) == .alertSecondButtonReturn { try await restartCodex(app: app) }
            } catch {
                showAlert(label("无法完成 Codex 设置", "Could not complete Codex setup"), error.localizedDescription)
            }
        }
    }

    private func restartCodex(app: URL) async throws {
        let bundle = app.resolvingSymlinksInPath().standardizedFileURL
        let running = NSWorkspace.shared.runningApplications.filter {
            $0.bundleURL?.resolvingSymlinksInPath().standardizedFileURL.path == bundle.path
        }
        for application in running { _ = application.terminate() }
        for _ in 0..<60 {
            if running.allSatisfy({ $0.isTerminated || (kill($0.processIdentifier, 0) == -1 && errno == ESRCH) }) {
                _ = try await NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration())
                return
            }
            try await Task.sleep(nanoseconds: 250_000_000)
        }
        showAlert(label("ChatGPT 仍在运行", "ChatGPT is still running"),
                  label("请处理 ChatGPT 的退出提示，或稍后从原来的 Dock 图标重开。设置已保存。",
                        "Handle any quit prompt in ChatGPT, or reopen it later from its usual Dock icon. The setting is already saved."))
    }

    @objc private func showCard(_ sender: NSMenuItem) {
        guard let card = sender.representedObject as? Card else { return }
        if card.unread == true { markRead([card.id]) }
        let message = [card.summary, card.detail ?? ""].filter { !$0.isEmpty }.joined(separator: "\n\n")
        showAlert(cardTitle(card, notification: card.unread != nil), message)
    }

    @objc private func showApproval(_ sender: NSMenuItem) {
        guard activeApproval == nil, let snapshot = sender.representedObject as? Card,
              let card = inbox?.approvals.first(where: { $0.id == snapshot.id }) else { return }
        let alert = NSAlert()
        alert.messageText = card.title
        alert.informativeText = [card.summary, card.detail, card.operation].compactMap { $0 }
            .filter { !$0.isEmpty }.joined(separator: "\n\n")
        alert.addButton(withTitle: label("关闭", "Close")).keyEquivalent = "\u{1B}"
        var decisions: [String] = []
        if inbox?.canResolveApprovals == true && card.actionable == true {
            if card.interaction != true {
                alert.addButton(withTitle: label("拒绝", "Deny")).keyEquivalent = ""
                alert.addButton(withTitle: label("同意", "Approve")).keyEquivalent = ""
                decisions += ["deny", "allow"]
            } else if let choices = card.choices, choices.count == 2 {
                for choice in choices {
                    alert.addButton(withTitle: oneLine(choice, limit: 48)).keyEquivalent = ""
                }
                decisions += ["deny", "allow"]
            }
            alert.addButton(withTitle: label("回原 Agent 处理", "Continue in the agent")).keyEquivalent = ""
            decisions.append("skip")
        }
        activeApproval = (card.id, alert)

        let response = DialogDock.run(alert)
        activeApproval = nil
        let index = response.rawValue - NSApplication.ModalResponse.alertSecondButtonReturn.rawValue
        guard decisions.indices.contains(index) else { return }
        let decision = decisions[index]
        Task {
            defer { refresh() }
            do {
                let body = try JSONEncoder().encode(["id": card.id, "decision": decision])
                let _: ReadResult = try await request("inbox/decision", method: "POST", body: body)
            } catch {
                showAlert(label("审批提交失败", "Could not submit decision"),
                          label("请检查 AgentReminder 服务后重试。", "Check the AgentReminder service and try again."))
            }
        }
    }

    @objc private func markAll(_ sender: NSMenuItem) {
        guard let ids = sender.representedObject as? [String], !ids.isEmpty else { return }
        markRead(ids)
    }

    private func markRead(_ ids: [String]) {
        Task {
            let body = try? JSONEncoder().encode(["ids": ids])
            let _: ReadResult? = try? await request("inbox/read", method: "POST", body: body)
            refresh()
        }
    }

    @objc private func clearInbox(_ sender: NSMenuItem) {
        guard let cards = sender.representedObject as? [String: [String]] else { return }
        if cards["approvals"]?.isEmpty == false {
            let alert = NSAlert()
            alert.messageText = label("交回审批并清除通知？", "Hand back approvals and clear notifications?")
            alert.informativeText = label("列表中的审批将交回原 Agent 处理，通知也会从已连接设备上清除。",
                                          "Listed approvals go back to their agents. Notifications will also be cleared on connected devices.")
            alert.addButton(withTitle: label("取消", "Cancel"))
            alert.addButton(withTitle: label("交回并清除", "Hand back and clear"))
            guard DialogDock.run(alert) == .alertSecondButtonReturn else { return }
        }
        Task {
            do {
                let body = try JSONEncoder().encode(cards)
                let _: ReadResult = try await request("inbox/clear", method: "POST", body: body)
                refresh()
            } catch {
                showAlert(label("清除失败", "Could not clear the inbox"),
                          label("请检查 AgentReminder 服务后重试。", "Check the AgentReminder service and try again."))
            }
        }
    }

    private func connectedTitle(_ inbox: Inbox) -> String {
        label("\(inbox.devices) 台设备在线", "\(inbox.devices) online")
    }

    private var guideMarker: URL { installation.stateDirectory.appendingPathComponent("app/device-guide-shown") }

    private func refreshGuide() {
        if !serviceNeedsStartup, let boards = inbox?.boards, inbox?.setupDevices != nil, !checkedGuide {
            checkedGuide = true
            let args = ProcessInfo.processInfo.arguments
            let skip = (args.contains("--replace-existing") && !args.contains("--setup-usb"))
                || args.contains("--init-tailnet") || args.contains("--wifi-setup")
            if GuideStage.autoStart(marker: guideMarker, paired: !boards.isEmpty, skip: skip) { showGuide() }
        }
        guard let guide else { return }
        let board = inbox?.boards?.first { $0.id == inbox?.setupDevices?.first?.id }
        guide.update(devices: inbox?.setupDevices, count: attachedEspressifBoards(), writing: firmwareUpdate != nil,
                     offerBackup: board?.bluetooth == true && board?.wifiSaved == false,
                     progress: firmwareUpdate?.latestLines.last)
    }

    private func package(_ board: FirmwareBoard) throws -> FirmwarePackage {
        guard let url = Bundle.main.url(forResource: board.folder, withExtension: "sha256") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try FirmwarePackage(board: board, root: installation.flashScript.deletingLastPathComponent(),
                                   manifest: Data(contentsOf: url))
    }

    @objc private func showGuide() {
        if let guide, let window = guide.window { DialogDock.present(window); return }
        wifiSettings?.window?.close()
        let controller = DeviceGuideController(english: installation.language == "en")
        guide = controller
        controller.deviceName = { [weak self] in self?.deviceNames.name(for: $0) }
        controller.onBackup = { [weak self] id in
            self?.presentWifiSettings(deviceID: id, optionalBackup: true, manualPairing: true)
        }
        controller.firmwareTarget = { [weak self] model, current in self?.updates.target(for: model, current: current) }
        controller.packageReady = { [weak self] board in (try? self?.package(board).ready) == true }
        controller.onClose = { [weak self] in self?.guide = nil; DialogDock.closed() }
        controller.onAction = { [weak self] action in self?.guideAction(action) }
        refreshGuide()
        if let window = controller.window { DialogDock.present(window) }
    }

    private func guideAction(_ action: DeviceGuideController.Action) {
        guard let guide, !downloadingFirmware else { return }
        refreshGuide()
        guard guide.action == action else { return }
        switch action {
        case .finish: guide.close()
        case .pair:
            if let id = inbox?.setupDevices?.first?.id { pair(deviceID: id) }
        case .install(let board): confirmFirmware(board, target: nil)
        case .download(let board):
            downloadingFirmware = true
            guide.downloading = true
            refreshGuide()
            redraw()
            Task {
                defer { downloadingFirmware = false; redraw() }
                do {
                    let bundle = try package(board)
                    try await bundle.restore { file in
                        try await self.fetchUpdateMetadata(.smart, "releases/\(UpdateCheck.firmwareRevision)/\(file)", accept: "*/*")
                    }
                    guide.downloaded(bundle.ready)
                } catch { guide.downloaded(false) }
            }
        }
    }

    private func canFlash(_ board: WirelessBoardStatus, model: FirmwareBoard) -> Bool {
        guard let current = inbox?.boards?.first(where: { $0.id == board.id }),
              current.model == model, let version = current.onlineFirmware, version == board.onlineFirmware,
              !UpdateCheck.newer(version, than: model.version) else { return false }
        return firmwareTargetMatches(board.id, model: model)
    }

    @objc private func updateFirmware(_ sender: NSMenuItem) {
        guard let board = selectedBoard(sender), let model = board.model else { return }
        if updates.packageUpdate(for: model) != nil && updates.target(for: board) != nil {
            checkForUpdates()
            return
        }
        guard canFlash(board, model: model) else { return }
        confirmFirmware(model, target: board)
    }

    private func confirmFirmware(_ board: FirmwareBoard, target: WirelessBoardStatus?) {
        guard firmwareUpdate == nil, !downloadingFirmware, !pairing,
              let inbox, inbox.canUpdateFirmware == true else { return }
        guard inbox.approvals.isEmpty else {
            showAlert(label("有待审批的请求", "Pending approvals"),
                      label("请处理审批后再更新固件。", "Finish the pending approvals before updating firmware."))
            return
        }

        let confirm = NSAlert()
        let name = target.map { $0.displayName(english: installation.language == "en", alias: deviceNames.name(for: $0.id)) }
        let destination = name ?? board.name
        confirm.messageText = label("为 \(destination) 刷写固件 \(board.version)？",
                                    "Flash firmware \(board.version) on \(destination)?")
        let usb = label("只用 USB 数据线连接这一台设备，写入时请保持连接。将使用安装包附带的固件。",
                        "Connect only this board with a USB data cable and leave it connected while writing. The bundled firmware will be used.")
        let setup: String
        switch board {
        case .waveshare:
            setup = label("刷写会替换板上的现有程序。找不到串口时，按住 BOOT/− 键接入 USB，再松开按键。",
                          "Flashing replaces the program on the board. If the port is missing, hold BOOT/− while connecting USB, then release it.")
        case .passport:
            setup = label("首次安装前请备份原固件。只有分区兼容的设备才会写入应用。",
                          "Back up the original firmware before your first installation. The app is written only when the partition layout is compatible.")
        }
        confirm.informativeText = usb + "\n\n" + setup
        confirm.alertStyle = .warning
        confirm.addButton(withTitle: label("取消", "Cancel"))
        confirm.addButton(withTitle: label("开始刷写", "Start flashing"))

        guard DialogDock.run(confirm) == .alertSecondButtonReturn else { return }
        let valid = target.map { canFlash($0, model: board) }
            ?? (guide?.action == .install(board) && self.inbox?.setupDevices?.isEmpty == true)
        guard valid, attachedEspressifBoards() == 1, !deviceBusy, self.inbox?.approvals.isEmpty == true,
              self.inbox?.canUpdateFirmware == true else {
            showAlert(label("设备状态已变化", "Device state changed"),
                      label("请检查 USB 连接后重试。", "Check the USB connection and retry."))
            return
        }
        guard (try? package(board).ready) == true else {
            showAlert(label("固件包校验失败", "Firmware verification failed"),
                      label("请通过「添加设备」恢复固件包，或重新安装 Mac 服务。", "Restore the package in Add device or reinstall the Mac service."))
            return
        }
        runFirmwareUpdate(board, target: target)
        refreshGuide()
    }

    private func runFirmwareUpdate(_ board: FirmwareBoard, target: WirelessBoardStatus?) {
        var arguments = [installation.flashScript.path, "--board", board.rawValue, "--menu-update",
                         "--lang", installation.language]
        if let target {
            guard let version = target.onlineFirmware else {
                showAlert(label("未读到固件版本", "Firmware version unknown"),
                          label("请重新连接 USB 后重试。", "Reconnect USB and try again."))
                return
            }
            arguments += ["--device-id", target.id, "--expected-firmware", version]
        }
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("agentreminder-update-" + UUID().uuidString, isDirectory: true)
        let process = Process()
        let update = FirmwareUpdate(board: board, directory: directory, process: process)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false,
                                                    attributes: [.posixPermissions: 0o700])
            try Data().write(to: update.logFile)
            let log = try FileHandle(forWritingTo: update.logFile)
            defer { try? log.close() }

            process.executableURL = URL(fileURLWithPath: "/bin/bash")
            process.arguments = arguments
            process.environment = installation.processEnvironment
            process.standardOutput = log
            process.standardError = log
            process.terminationHandler = { [weak self] completed in
                let code = completed.terminationStatus
                Task { @MainActor in self?.finishFirmwareUpdate(code) }
            }
            firmwareUpdate = update
            try process.run()
            redraw()
        } catch {
            firmwareUpdate = nil
            try? FileManager.default.removeItem(at: directory)
            showAlert(label("无法启动固件更新", "Could not start the firmware update"), error.localizedDescription)
            redraw()
        }
    }

    private func finishFirmwareUpdate(_ code: Int32) {
        guard let update = firmwareUpdate else { return }
        let details = update.latestLines.suffix(10).joined(separator: "\n")
        firmwareUpdate = nil
        try? FileManager.default.removeItem(at: update.directory)
        refresh()
        redraw()
        if code == 0 {
            if let guide { guide.flashed(); return }
            showAlert(label("固件刷写完成", "Firmware flashed"),
                      label("\(update.board.name) 正在重启。首次安装请保持 USB 连接，按设备提示确认配对。",
                            "\(update.board.name) is restarting. For a first installation, keep USB connected and confirm pairing on the device."))
        } else {
            showAlert(label("固件更新失败", "Firmware update failed"), details)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if let modal = sender.modalWindow {
            modal.makeKeyAndOrderFront(nil)
        } else if let window = guide?.window {
            DialogDock.present(window)
        } else if let window = wifiSettings?.window, window.isVisible || window.isMiniaturized {
            DialogDock.present(window)
        } else {
            showWifiSettings()
        }
        return false
    }

    @objc private func showWifiSettings() { presentWifiSettings() }

    private func presentWifiSettings(deviceID: String? = nil, optionalBackup: Bool = false, manualPairing: Bool = false) {
        guide?.close()
        if wifiSettings == nil, let helper = Bundle.main.executableURL {
            wifiSettings = WifiSettingsController(endpoint: installation.endpoint,
                tokenFile: installation.stateDirectory.appendingPathComponent("menu-setup.token"),
                helper: helper, language: installation.language)
        }
        wifiSettings?.deviceName = { [weak self] in self?.deviceNames.name(for: $0) }
        if let deviceID { wifiSettings?.selectDevice(deviceID, optionalBackup: optionalBackup, manualPairing: manualPairing) }
        wifiSettings?.onClose = { DialogDock.closed() }
        if let window = wifiSettings?.window { DialogDock.present(window) }
        wifiSettings?.showWindow(nil)

        // Request in the visible app, not only in a background helper. macOS may
        // defer the latter when the app's authorization has not been established.
        if wifiLocationManager.authorizationStatus == .notDetermined {
            wifiLocationManager.requestWhenInUseAuthorization()
        } else if manualPairing && wifiLocationManager.authorizationStatus == .denied {
            wifiSettings?.openLocationSettings()
        }
    }

    private func checkPairingBluetooth() async {
        // The daemon owns BLE discovery. Only request consent in the foreground
        // if macOS has not resolved it for this app yet. Never start a second scan.
        if CBManager.authorization == .notDetermined {
            let manager = CBCentralManager(delegate: nil, queue: .main,
                options: [CBCentralManagerOptionShowPowerAlertKey: false])
            for _ in 0..<120 where CBManager.authorization == .notDetermined {
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
            withExtendedLifetime(manager) {}
        }
        if CBManager.authorization == .denied,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Bluetooth") {
            NSWorkspace.shared.open(url)
        }
    }

    private func pair(deviceID: String) {
        guard !pairing, firmwareUpdate == nil else { return }
        pairing = true
        redraw()
        Task {
            defer { pairing = false; redraw(); refresh() }
            do {
                let body = try JSONEncoder().encode(["deviceId": deviceID])
                let result: Pairing = try await request("pair", method: "POST", body: body, timeout: 250)
                if let id = result.deviceId, id == deviceID {
                    if result.bluetoothPaired == true { await checkPairingBluetooth() }
                    if result.bluetoothPaired == true && result.wifi != nil && result.wifi?.error != "wifi-unsupported" {
                        if guide == nil && result.wifi?.ok == false && result.wifi?.error != "device-disconnected" {
                            presentWifiSettings(deviceID: id, optionalBackup: true, manualPairing: true)
                        }
                        return
                    }
                    let text: String
                    if result.wifi?.ok == true {
                        text = label("Wi-Fi 已同步。请等设备显示 Wi-Fi 已连接后拔掉 USB。",
                                     "Wi-Fi settings saved. Wait for Wi-Fi to connect before unplugging USB.")
                    } else if let wifi = result.wifi, wifi.error != "wifi-unsupported" {
                        presentWifiSettings(deviceID: id, manualPairing: true)
                        return
                    } else {
                        text = result.bluetoothPaired == true
                            ? label("蓝牙已配对。连接稳定后可拔掉 USB。", "Bluetooth paired. Unplug USB after it connects.") : id
                    }
                    showAlert(label("配对完成", "Device paired"), text)
                } else { showPairingError(result.error) }
            } catch { showPairingError(nil) }
        }
    }

    private func showPairingError(_ error: String?) {
        let message: String
        switch error {
        case "device-disconnected":
            message = label("请重新接入所选设备的 USB 数据线。", "Reconnect the selected device by USB.")
        case "no-usb", "multiple-usb":
            showGuide()
            return
        case "pairing-in-progress":
            message = label("已有配对正在进行，请在设备上确认。", "Pairing is already in progress. Confirm on the device.")
        case "approval-pending":
            message = label("请先处理当前审批，再配对新设备。", "Resolve the pending approvals before pairing.")
        case "bluetooth-pairing-not-saved":
            message = label("未能验证设备保存的新配对。请保持 USB 连接并重新配对。", "Could not verify the new pairing. Keep USB connected and pair again.")
        case "timeout", "deny":
            message = label("请在设备屏幕上确认配对后重试。", "Try again and confirm the pairing prompt on the device.")
        default:
            message = label("请检查设备和 USB 连接后重试。", "Check the device and USB connection, then try again.")
        }
        showAlert(label("配对未完成", "Pairing incomplete"), message)
    }

    private func showAlert(_ title: String, _ message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        DialogDock.run(alert)
    }
}

// Optional read-only macOS EAP session API. Missing/changed API fails closed.
private func enterpriseSession(_ interface: String, authenticated: Bool = true) -> [String: Any]? {
    guard let handle = dlopen("/System/Library/PrivateFrameworks/EAP8021X.framework/EAP8021X", RTLD_LAZY) else { return nil }
    defer { dlclose(handle) }
    typealias CopyStatus = @convention(c) (UnsafePointer<CChar>, UnsafeMutablePointer<Int32>, UnsafeMutablePointer<Unmanaged<CFDictionary>?>) -> Int32
    guard let symbol = dlsym(handle, "EAPOLControlCopyStateAndStatus") else { return nil }
    let copy = unsafeBitCast(symbol, to: CopyStatus.self)
    var state: Int32 = 0
    var result: Unmanaged<CFDictionary>?
    guard copy(interface, &state, &result) == 0, let value = result?.takeRetainedValue() as? [String: Any] else { return nil }
    if authenticated && (state != 2 || value["ClientStatus"] as? Int != 0 || value["SupplicantState"] as? Int != 4) { return nil }
    return value
}

@MainActor
private func enterpriseCredentials(_ interface: CWInterface, ssid: String, allowPrompt: Bool = true, allowMissing: Bool = false) -> [String: Any] {
    guard let name = interface.interfaceName, let bytes = ssid.data(using: .utf8) else { return ["ssid": ssid, "auth": "wpa2-enterprise", "phase": "login-required"] }
    let snapshot = interface.ssid() == ssid ? enterpriseSession(name, authenticated: false) : nil
    let session = interface.ssid() == ssid ? enterpriseSession(name) : nil
    let extra = session?["AdditionalProperties"] as? [String: Any]
    let supported = session?["EAPType"] as? Int == 25 && extra?["InnerEAPType"] as? Int == 26
    if session != nil && !supported { return ["ssid": ssid, "auth": "wpa2-enterprise", "phase": "unsupported-auth"] }
    let chain = extra?["TLSServerCertificateChain"] as? [Data]
    var username: NSString?
    var password: NSString?
    for domain: CWKeychainDomain in [.user, .system] {
        let status = CWKeychainFindWiFiEAPUsernameAndPassword(domain, bytes, &username, &password)
        if status == errSecUserCanceled || status == errSecAuthFailed { break }
        if status == errSecSuccess, username != nil, password != nil { break }
    }
    var account = username as String? ?? ""
    var secret = password as String? ?? ""
    guard let chain, chain.count >= 2, let leaf = chain.first, let root = chain.last,
          SecCertificateCreateWithData(nil, leaf as CFData) != nil,
          SecCertificateCreateWithData(nil, root as CFData) != nil else {
        let code = snapshot?["ClientStatus"] as? Int ?? 0
        let waiting = session != nil || [6, 10, 11, 14].contains(code)
        let phase = [12, 13].contains(code) ? "certificate-invalid" : waiting ? "certificate-pending" : "login-required"
        if allowMissing {
            return ["ssid": ssid, "auth": "wpa2-enterprise", "phase": phase, "trustVerified": false,
                "eap": ["method": "peap-mschapv2", "username": account, "identity": account, "password": secret]]
        }
        return ["error": waiting ? "wifi-server-certificate-pending" : "wifi-login-required"]
    }
    if allowPrompt && (account.isEmpty || secret.isEmpty) {
        let alert = NSAlert()
        alert.messageText = "公司 Wi-Fi 配网 / Enterprise Wi-Fi setup"
        alert.informativeText = "系统未提供此网络的账号密码。请输入用于 \(ssid) 的 Wi-Fi 账号密码；仅通过 USB 同步到已配对的设备，不保存到主机配置。\nEnter the Wi-Fi account for this network. It is sent only over USB to the paired device."
        alert.addButton(withTitle: "同步 / Sync")
        alert.addButton(withTitle: "取消 / Cancel")
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 340, height: 68))
        let user = NSTextField(frame: NSRect(x: 0, y: 38, width: 340, height: 24))
        user.placeholderString = "Wi-Fi 用户名 / Username"; user.stringValue = account
        let pass = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 340, height: 24))
        pass.placeholderString = "Wi-Fi 密码 / Password"
        view.addSubview(user); view.addSubview(pass); alert.accessoryView = view

        guard DialogDock.run(alert) == .alertFirstButtonReturn else { return ["error": "wifi-user-cancelled"] }
        account = user.stringValue; secret = pass.stringValue
    }
    guard allowMissing || (!account.isEmpty && !secret.isEmpty) else { return ["error": "wifi-enterprise-credentials-unavailable"] }
    // Recheck the association before returning credentials for this network.
    guard interface.ssid() == ssid, let current = enterpriseSession(name),
          let currentExtra = current["AdditionalProperties"] as? [String: Any],
          (currentExtra["TLSServerCertificateChain"] as? [Data])?.first == leaf else { return ["error": "wifi-network-changed"] }
    let pem = "-----BEGIN CERTIFICATE-----\n" + root.base64EncodedString(options: [.lineLength64Characters, .endLineWithLineFeed]) + "\n-----END CERTIFICATE-----\n"
    let pin = SHA256.hash(data: leaf).map { String(format: "%02x", $0) }.joined()
    return ["ssid": ssid, "auth": "wpa2-enterprise", "trustVerified": true, "eap": ["method": "peap-mschapv2", "identity": account,
        "username": account, "password": secret, "caPem": pem, "serverSha256": pin],
        "unixTime": Int(Date().timeIntervalSince1970)]
}

private func wifiFamily(_ ssid: String) -> String {
    ssid.lowercased().replacingOccurrences(of: "[-_ .]*(?:2\\.?4|5|6)g(?:hz)?$", with: "", options: .regularExpression)
}

@MainActor
private final class WifiNetworkProbe: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private func output(_ value: [String: Any]) -> Never {
        guard let data = try? JSONSerialization.data(withJSONObject: value) else { exit(2) }
        FileHandle.standardOutput.write(data); exit(0)
    }
    func run() -> Never {
        // CoreWLAN/Keychain can block inside macOS. This independent watchdog also
        // covers synchronous calls so callers always receive a bounded result.
        let allowKeychain = ProcessInfo.processInfo.arguments.contains("--wifi-allow-keychain")
        DispatchQueue.global().asyncAfter(deadline: .now() + (allowKeychain ? 115 : 25)) {
            FileHandle.standardOutput.write(Data("{\"phase\":\"read-timeout\"}".utf8)); exit(0)
        }
        let profile = ProcessInfo.processInfo.arguments.contains("--wifi-form-profile")
        if profile && !allowKeychain { SecKeychainSetUserInteractionAllowed(false) }
        manager.delegate = self
        // A new helper may briefly see .notDetermined before locationd returns
        // an existing grant. Profile reads may wait for it but must never prompt.
        if !profile && manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        let deadline = Date().addingTimeInterval(profile ? 2 : 12)
        while Date() < deadline {
            switch manager.authorizationStatus {
            case .authorizedAlways, .authorizedWhenInUse:
                guard let interface = CWWiFiClient.shared().interface(), interface.powerOn() else { output(["phase": "wifi-unavailable"]) }
                let args = ProcessInfo.processInfo.arguments
                let index = args.firstIndex(of: "--wifi-target")
                let requested = index.flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil }
                let current = interface.ssid() ?? ""
                if args.contains("--wifi-ssid") { output(["ssid": current]) }
                if args.contains("--wifi-state") { output(["ssid": current, "channel": interface.wlanChannel()?.channelNumber ?? 0]) }
                let networks = (try? interface.scanForNetworks(withSSID: nil, includeHidden: true)) ?? []
                let available = networks.filter { $0.wlanChannel?.channelBand == .band2GHz && $0.ssid?.isEmpty == false }
                let list: [[String: Any]] = available.map { network in
                    ["name": network.ssid ?? "", "channel": network.wlanChannel?.channelNumber ?? 0,
                     "enterprise": network.supportsSecurity(.wpa2Enterprise) || network.supportsSecurity(.wpaEnterprise) || network.supportsSecurity(.wpa3Enterprise)]
                }
                let currentChannel = interface.wlanChannel()?.channelNumber ?? 0
                var radio: [String: Any] = ["currentSSID": current, "currentChannel": currentChannel, "currentBand": interface.wlanChannel()?.channelBand.rawValue ?? 0, "networks": list]
                if args.contains("--wifi-radio") { radio["country"] = interface.countryCode() ?? ""; output(radio) }
                let target = requested?.isEmpty == false ? requested! : current
                if (requested == nil || requested == ""), !current.isEmpty,
                   interface.wlanChannel()?.channelBand != .band2GHz {
                    radio["ssid"] = ""
                    radio["phase"] = available.contains(where: { $0.ssid == current }) ? "choose-network" : "unsupported-band"
                    radio["error"] = "wifi-select-24ghz"
                    output(radio)
                }
                guard !target.isEmpty, target.utf8.count <= 32, !target.contains("\0") else {
                    output(["phase": "choose-network", "networks": list])
                }
                let selected = available.first { $0.ssid == target }
                if selected == nil {
                    let observedHighBand = networks.contains { $0.ssid == target && $0.wlanChannel?.channelBand != .band2GHz }
                    let highBand = observedHighBand || (target == current && interface.wlanChannel()?.channelBand != .band2GHz && currentChannel > 0)
                    radio["ssid"] = target
                    radio["phase"] = highBand ? "unsupported-band" : "network-not-found"
                    radio["error"] = highBand ? "wifi-unsupported-band" : "wifi-network-not-found"
                    output(radio)
                }
                let sameFamily = !current.isEmpty && wifiFamily(current) == wifiFamily(target)
                let currentEnterprise = [.wpaEnterprise, .wpa2Enterprise, .enterprise, .wpa3Enterprise].contains(interface.security())
                let enterprise = selected.map { $0.supportsSecurity(.wpa2Enterprise) || $0.supportsSecurity(.wpaEnterprise) || $0.supportsSecurity(.wpa3Enterprise) } ?? (sameFamily && currentEnterprise)
                var result: [String: Any]
                if enterprise {
                    let source = sameFamily && currentEnterprise ? current : target
                    result = enterpriseCredentials(interface, ssid: source, allowPrompt: !args.contains("--wifi-form-profile"), allowMissing: args.contains("--wifi-form-profile"))
                    if let error = result["error"] as? String {
                        result["auth"] = "wpa2-enterprise"
                        result["phase"] = error == "wifi-network-changed" ? "login-required" : "permissions-required"
                    }
                    result["ssid"] = target
                } else {
                    var password: NSString?
                    let open = selected?.supportsSecurity(.none) == true
                    if !open {
                        for domain: CWKeychainDomain in [.user, .system] {
                            let status = CWKeychainFindWiFiPassword(domain, Data(target.utf8), &password)
                            if status == errSecSuccess || status == errSecUserCanceled || status == errSecAuthFailed { break }
                        }
                    }
                    result = ["ssid": target, "pass": password as String? ?? "", "passwordKnown": password != nil || open,
                              "security": open ? "open" : "personal"]
                    if password == nil && !open && !args.contains("--wifi-form-profile") { result["error"] = "wifi-password-unavailable" }
                }
                // Successful scans need the same association fields as failures.
                // Never return credentials for a network left during the scan.
                let latest = interface.ssid() ?? ""
                if latest != current {
                    output(["currentSSID": latest, "phase": "choose-network", "error": "wifi-network-changed"])
                }
                result["currentSSID"] = latest
                result["currentChannel"] = currentChannel
                result["networks"] = list
                if selected == nil { result["phase"] = "network-not-found" }
                if let country = interface.countryCode(), country.count == 2, country.allSatisfy({ $0.isASCII && $0.isUppercase }) { result["country"] = country }
                output(result)
            case .denied, .restricted: output(["phase": "permissions-required"])
            default: break
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        output(["phase": "permissions-required"])
    }
}

@main
private struct AgentReminderApp {
    @MainActor static func main() {
        let app = NSApplication.shared
        if ProcessInfo.processInfo.arguments.contains("--wifi-state") || ProcessInfo.processInfo.arguments.contains("--wifi-ssid") || ProcessInfo.processInfo.arguments.contains("--wifi-credentials") || ProcessInfo.processInfo.arguments.contains("--wifi-radio") || ProcessInfo.processInfo.arguments.contains("--wifi-form-profile") {
            app.setActivationPolicy(.accessory)
            let probe = WifiNetworkProbe()
            withExtendedLifetime(probe) { probe.run() }
        }
        guard let config = Bundle.main.url(forResource: "Installation", withExtension: "json"),
              let data = try? Data(contentsOf: config),
              let installation = try? JSONDecoder().decode(Installation.self, from: data) else {
            let error = NSAlert()
            error.messageText = "AgentReminder installation is incomplete."
            DialogDock.run(error)
            exit(1)
        }
        if ProcessInfo.processInfo.arguments.contains("--unregister-login") {
            let service = SMAppService.mainApp
            if service.status == .enabled || service.status == .requiresApproval {
                do { try service.unregister() } catch { exit(1) }
            }
            try? FileManager.default.removeItem(at: installation.loginItemMarker)
            return
        }
        let menuBar = MenuBar(installation: installation)
        app.setActivationPolicy(.accessory)
        app.delegate = menuBar
        withExtendedLifetime(menuBar) { app.run() }
    }
}
