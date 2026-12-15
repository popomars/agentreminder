import AppKit
import CryptoKit
import IOKit

// Display names belong to this Mac. The board identity stays unchanged across transports.
struct DeviceNames {
    let statePath: String
    var defaults: UserDefaults = .standard

    private func key(_ id: String) -> String { "AgentReminder.deviceName.\(statePath).\(id)" }

    func name(for id: String) -> String? { defaults.string(forKey: key(id)) }

    func save(_ value: String, for id: String) -> Bool {
        let name = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard name.count <= 24, name.utf8.count <= 256,
              name.rangeOfCharacter(from: .controlCharacters.union(.newlines)) == nil else { return false }
        if name.isEmpty { defaults.removeObject(forKey: key(id)) }
        else { defaults.set(name, forKey: key(id)) }
        return true
    }
}

struct WirelessBoardStatus: Decodable {
    let board: String?
    let id: String
    let transport: String
    let usb: Bool
    let bluetooth: Bool
    let bluetoothState: String
    let wifiSaved: Bool
    let needsPairing: Bool?
    let batteryPercent: Int?
    let batteryPower: String?
    var fw: String?

    var model: FirmwareBoard? { FirmwareBoard(rawValue: board ?? FirmwareBoard.passport.rawValue) }

    func displayName(english: Bool, alias: String? = nil) -> String {
        let name = model == .waveshare ? (english ? "Waveshare" : "微雪")
            : model == nil ? (english ? "Device" : "设备") : "AI Passport"
        return (alias ?? name) + " " + id.suffix(4)
    }

    func title(english: Bool, alias: String? = nil) -> String {
        var parts = [displayName(english: english, alias: alias)]
        if needsPairing == true {
            parts.append(english ? "USB · Pair again" : "USB · 需重新配对")
        } else {
            switch transport {
            case "ble": parts.append(english ? "Bluetooth LE" : "低功耗蓝牙")
            case "wifi": parts.append(bluetooth ? (english ? "Backup Wi-Fi" : "备用 Wi-Fi") : "Wi-Fi")
            case "usb": parts.append("USB")
            default: return parts[0] + (english ? "    Offline" : "    离线")
            }
            if transport != "usb" && (usb || batteryPower == "usb-host") {
                parts.append(english ? "USB attached" : "USB 已接入")
            }
            if let level = batteryPercent, (0...100).contains(level) {
                parts.append("\(level)%")
                if batteryPower == "charging" { parts.append(english ? "Charging" : "充电中") }
            }
        }
        return parts.joined(separator: "  ·  ")
    }

    var symbol: String {
        if needsPairing == true { return "exclamationmark.circle" }
        if transport == "offline" { return "circle.dashed" }
        guard let level = batteryPercent, (0...100).contains(level) else { return "checkmark.circle.fill" }
        if batteryPower == "charging" { return "battery.100.bolt" }
        return "battery.\(min(100, (level + 12) / 25 * 25))"
    }
}

enum FirmwareBoard: String, CaseIterable {
    case waveshare = "waveshare-amoled-2.16"
    case passport = "folotoy-passport"

    var name: String {
        self == .waveshare ? "Waveshare ESP32-S3 Touch AMOLED 2.16" : "FoloToy AI Passport"
    }
    var version: String {
        let versions = Bundle.main.object(forInfoDictionaryKey: "AgentReminderFirmwareVersions") as? [String: String]
        // Standalone Swift tools and tests run without the menu's Info.plist.
        return versions?[rawValue] ?? (self == .waveshare ? "0.3.34" : "0.3.33")
    }
    var folder: String { self == .waveshare ? rawValue : "folotoy-ai-passport" }
    var files: [String] {
        self == .waveshare ? ["bootloader.bin", "partitions.bin", "boot_app0.bin", "firmware.bin"]
            : ["AgentReminder-AI-Passport-app.bin", "AgentReminder-AI-Passport-full.bin"]
    }
}

// Recovery downloads are checked against the manifest in the signed app.
// Never accept file paths or new hashes from a network response.
struct FirmwarePackage {
    let board: FirmwareBoard
    let directory: URL
    let manifest: Data
    private let hashes: [String: String]

    init(board: FirmwareBoard, root: URL, manifest: Data) throws {
        self.board = board
        directory = root.appendingPathComponent("firmware/release/" + board.folder)
        self.manifest = manifest
        var values: [String: String] = [:]
        for line in String(decoding: manifest, as: UTF8.self).split(separator: "\n") {
            let pair = line.split(separator: " ").map(String.init)
            guard pair.count == 2, board.files.contains(pair[1]), values[pair[1]] == nil,
                  pair[0].range(of: "^[0-9a-f]{64}$", options: .regularExpression) != nil else {
                throw CocoaError(.fileReadCorruptFile)
            }
            values[pair[1]] = pair[0]
        }
        guard values.count == board.files.count else { throw CocoaError(.fileReadCorruptFile) }
        hashes = values
    }

    func matches(_ data: Data, _ file: String) -> Bool {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() == hashes[file]
    }

    var ready: Bool {
        guard (try? Data(contentsOf: directory.appendingPathComponent("SHA256SUMS"))) == manifest else { return false }
        return board.files.allSatisfy { file in
            guard let data = try? Data(contentsOf: directory.appendingPathComponent(file)) else { return false }
            return matches(data, file)
        }
    }

    func restore(fetch: (String) async throws -> Data) async throws {
        var files: [String: Data] = [:]
        for file in board.files {
            let data = try await fetch("firmware/release/\(board.folder)/\(file)")
            guard matches(data, file) else { throw CocoaError(.fileReadCorruptFile) }
            files[file] = data
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for (file, data) in files { try data.write(to: directory.appendingPathComponent(file), options: .atomic) }
        try manifest.write(to: directory.appendingPathComponent("SHA256SUMS"), options: .atomic)
    }
}

struct SetupDevice: Decodable {
    let id: String
    let board: String
    let fw: String?
    let phase: String
}

// Both supported boards expose the same Espressif USB Serial/JTAG ID.
// Count physical devices, never infer S3 vs C3 from a serial port name.
func attachedEspressifBoards() -> Int {
    var iterator: io_iterator_t = 0
    guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOUSBHostDevice"), &iterator) == KERN_SUCCESS else { return 0 }
    defer { IOObjectRelease(iterator) }
    var count = 0
    while true {
        let device = IOIteratorNext(iterator)
        if device == 0 { break }
        defer { IOObjectRelease(device) }
        func number(_ key: String) -> Int? {
            IORegistryEntryCreateCFProperty(device, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? Int
        }
        if number("idVendor") == 0x303a && number("idProduct") == 0x1001 { count += 1 }
    }
    return count
}

enum GuideStage: Equatable {
    case connecting, unplugged, multiple, detecting, choose, flashing, restarting, confirm, retry, syncing, done

    static func resolve(devices: [SetupDevice]?, count: Int, elapsed: TimeInterval,
                        writing: Bool, restarting: Bool) -> Self {
        if writing { return .flashing }
        guard let devices else { return .connecting }
        if devices.count > 1 || count > 1 { return .multiple }
        if let device = devices.first {
            switch device.phase {
            case "paired": return .done
            case "syncing": return .syncing
            case "confirm": return .confirm
            case "retry": return .retry
            default: return .detecting
            }
        }
        if restarting { return .restarting }
        if count == 0 { return .unplugged }
        return elapsed < 9 ? .detecting : .choose
    }

    static func autoStart(marker: URL, paired: Bool, skip: Bool) -> Bool {
        guard !FileManager.default.fileExists(atPath: marker.path) else { return false }
        guard !skip || paired else { return false }
        do { try Data().write(to: marker, options: .withoutOverwriting) }
        catch { return false }
        return !paired
    }
}

@MainActor
final class DeviceGuideController: NSWindowController, NSWindowDelegate {
    enum Action: Equatable { case download(FirmwareBoard), install(FirmwareBoard), pair, finish }
    var onAction: ((Action) -> Void)?
    var onClose: (() -> Void)?
    var deviceName: ((String) -> String?)?
    var onBackup: ((String) -> Void)?
    var packageReady: ((FirmwareBoard) -> Bool)?
    var firmwareTarget: ((FirmwareBoard, String) -> String?)?
    private let english: Bool
    private let heading = NSTextField(labelWithString: "")
    private let detail = NSTextField(wrappingLabelWithString: "")
    private let caption = NSTextField(wrappingLabelWithString: "")
    private let picker = NSPopUpButton()
    private let primary = NSButton()
    private let later = NSButton()
    private let steps = (0..<3).map { _ in NSTextField(labelWithString: "") }
    private var selected: FirmwareBoard?
    private var ready = false
    private var detectedAt: Date?
    private var restartUntil = Date.distantPast
    private(set) var stage = GuideStage.connecting
    private(set) var action: Action?
    private var firmwareMessage: String?
    var downloading = false
    private var serialDevice: SetupDevice?
    private var offerBackup = false

    init(english: Bool) {
        self.english = english
        let panel = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 508, height: 322),
                             styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        super.init(window: panel)
        panel.isReleasedWhenClosed = false
        panel.title = text("设备设置向导", "Device setup")
        panel.delegate = self
        panel.center()
        for (index, step) in steps.enumerated() {
            step.frame = NSRect(x: 24 + index * 156, y: 269, width: 148, height: 19)
            step.font = .systemFont(ofSize: 13, weight: .medium)
            step.alignment = .center
            step.stringValue = (english ? ["1   USB", "2   Firmware", "3   Pairing"] : ["1   连接 USB", "2   安装固件", "3   配对"])[index]
            step.wantsLayer = true
            step.layer?.cornerRadius = 6
            panel.contentView?.addSubview(step)
        }
        heading.frame = NSRect(x: 26, y: 209, width: 456, height: 33)
        heading.font = .systemFont(ofSize: 22, weight: .semibold)
        detail.frame = NSRect(x: 26, y: 132, width: 456, height: 72)
        detail.font = .systemFont(ofSize: 14)
        picker.frame = NSRect(x: 24, y: 112, width: 460, height: 28)
        picker.addItem(withTitle: text("选择设备型号…", "Choose board model…"))
        picker.addItems(withTitles: FirmwareBoard.allCases.map(\.name))
        picker.target = self
        picker.action = #selector(pick)
        caption.frame = NSRect(x: 26, y: 56, width: 456, height: 48)
        caption.textColor = .secondaryLabelColor
        caption.font = .systemFont(ofSize: 12)
        for button in [primary, later] { button.bezelStyle = .rounded; button.target = self }
        later.title = text("稍后设置", "Set up later")
        later.action = #selector(dismissGuide)
        later.keyEquivalent = "\u{1b}"
        later.frame = NSRect(x: 18, y: 16, width: 182, height: 32)
        primary.frame = NSRect(x: 260, y: 16, width: 228, height: 32)
        primary.action = #selector(proceed)
        for view in [heading, detail, picker, caption, primary, later] as [NSView] { panel.contentView?.addSubview(view) }
        render()
    }

    required init?(coder: NSCoder) { fatalError() }
    private func text(_ zh: String, _ en: String) -> String { english ? en : zh }
    func windowWillClose(_ notification: Notification) { onClose?() }
    @objc private func dismissGuide() {
        if stage == .done, offerBackup, let device = serialDevice { onBackup?(device.id) }
        else { window?.close() }
    }
    @objc private func proceed() { if let action { onAction?(action) } }
    @objc private func pick() {
        let index = picker.indexOfSelectedItem - 1
        selected = index < 0 ? nil : FirmwareBoard.allCases[index]
        firmwareMessage = nil
        ready = selected.flatMap { packageReady?($0) } ?? false
        render()
    }
    func downloaded(_ success: Bool) {
        downloading = false
        ready = success
        firmwareMessage = success ? nil : text("下载或校验失败，请检查网络后重试。", "Download or verification failed. Check your connection and retry.")
        render()
    }
    func flashed() {
        restartUntil = Date().addingTimeInterval(25)
        detectedAt = nil
        update(devices: [], count: 0, writing: false)
    }

    func update(devices: [SetupDevice]?, count: Int, writing: Bool, offerBackup: Bool = false,
                progress: String? = nil, now: Date = Date()) {
        self.offerBackup = offerBackup
        if count != 1 || devices?.isEmpty != true { detectedAt = nil }
        else if detectedAt == nil { detectedAt = now }
        if let device = devices?.first { serialDevice = device; restartUntil = .distantPast }
        else { serialDevice = nil }
        let next = GuideStage.resolve(devices: devices, count: count, elapsed: now.timeIntervalSince(detectedAt ?? now),
                                      writing: writing, restarting: now < restartUntil)
        if next != .choose && next != .flashing {
            selected = nil
            picker.selectItem(at: 0)
            firmwareMessage = nil
        }
        stage = next
        render()
        if writing, let progress { caption.stringValue = String(progress.prefix(120)) }
    }

    private func render() {
        var title: String
        var message: String
        var hint = ""
        var button = ""
        action = nil
        let device = serialDevice
        let model = device.flatMap { FirmwareBoard(rawValue: $0.board) }
        if let device {
            hint = [deviceName?(device.id) ?? model?.name, String(device.id.suffix(4))].compactMap { $0 }.joined(separator: "  ·  ")
            if let version = device.reportedFirmware {
                hint += text("  ·  固件 \(version)", "  ·  Firmware \(version)")
                if let model, let target = firmwareTarget?(model, version) {
                    hint += text("  ·  可更新至 \(target)", "  ·  Update to \(target)")
                }
            } else {
                hint += text("  ·  未读到固件版本", "  ·  Firmware version unknown")
            }
        }
        switch stage {
        case .connecting:
            title = text("正在连接 Mac 服务", "Connecting to the Mac service")
            message = text("服务就绪后会自动检测 USB 设备。", "USB detection starts when the service is ready.")
        case .unplugged:
            title = text("用 USB 数据线连接设备", "Connect your device by USB")
            message = text("请只接入一台微雪 2.16 英寸屏或 AI Passport。接入后会自动检测，已有 AgentReminder 固件可直接配对。",
                           "Connect one Waveshare 2.16″ or AI Passport. Detection is automatic. Boards running AgentReminder go straight to pairing.")
            hint = text("没有反应？请换用支持数据传输的线。微雪可按住 BOOT/− 接入，再松开。", "No response? Try another data cable. On Waveshare, hold BOOT/− while connecting, then release.")
        case .multiple:
            title = text("检测到多台 USB 设备", "Multiple USB boards detected")
            message = text("请仅保留要设置的那一台，向导会自动继续。", "Leave only the board you want to set up connected. Setup will continue automatically.")
        case .detecting, .restarting:
            title = stage == .restarting ? text("固件已安装，等待设备重启", "Waiting for the board to restart") : text("已接入 USB，正在识别设备", "USB connected. Checking firmware")
            message = text("请保持连接。如果设备显示配对请求，请核对电脑名称后在设备上确认。", "Keep USB connected. If a pairing prompt appears, check the Mac name and confirm on the board.")
        case .choose:
            title = text("确认设备型号", "Confirm your board model")
            message = text("未收到 AgentReminder 的响应。首次使用请先备份原固件，再选择型号。已刷过的设备可以先重插 USB。", "No AgentReminder response. Back up the original firmware and select your model. If already installed, try reconnecting USB first.")
            if let selected {
                hint = firmwareMessage ?? (ready ? text("固件 \(selected.version) 已下载并通过校验。安装前会再次确认。", "Firmware \(selected.version) is downloaded and verified. You’ll confirm before flashing.")
                     : text("本机固件缺失或校验失败，请从 updates.teneva.ai 下载 \(selected.version)。", "Local firmware missing or damaged. Download \(selected.version) from updates.teneva.ai."))
                button = ready ? text("安装固件…", "Install firmware…") : text("下载并校验固件", "Download and verify")
                action = ready ? .install(selected) : .download(selected)
            }
        case .flashing:
            title = text("正在安装固件", "Installing firmware")
            message = text("请勿拔线。写入完成后设备会重启并自动进入配对。", "Keep USB connected. The board will restart and begin pairing after flashing.")
        case .confirm, .retry:
            title = stage == .retry ? text("配对未完成", "Pairing incomplete") : text("请在设备上确认配对", "Confirm on your device")
            let key = model == .waveshare ? text("右键", "the right button") : model == .passport ? text("中键", "the middle button") : text("同意键", "the accept button")
            message = text("核对设备上的电脑名称，按\(key)同意。换电脑配对会替换原配对。", "Check the Mac name and press \(key) to accept. Pairing to another Mac replaces the previous pairing.")
            if stage == .retry { action = .pair; button = text("重新配对", "Retry pairing") }
        case .syncing:
            title = text("已配对，正在同步 Wi-Fi", "Paired. Syncing Wi-Fi")
            message = text("请保持 USB 连接。低功耗蓝牙优先，Wi-Fi 用作备用。", "Keep USB connected. Bluetooth LE takes priority and Wi-Fi is optional.")
        case .done:
            title = text("设备已配对", "Device paired")
            message = text("在铃铛菜单查看连接和电量，或从「设置」发送测试通知。蓝牙或 Wi-Fi 连上后就可以拔线。", "Check connection and battery in the bell menu or send a test from Settings. Unplug once Bluetooth or Wi-Fi is connected.")
            if offerBackup {
                message = text("蓝牙连上后就可以拔线。备用 Wi-Fi 尚未配置，可现在设置，也可稍后在铃铛菜单设置。",
                               "Unplug once Bluetooth connects. You can set up backup Wi-Fi now or later in the bell menu.")
            }
            action = .finish
            button = text("完成", "Done")
        }
        let step = [.connecting, .unplugged, .multiple, .detecting].contains(stage) ? 0 :
            [.choose, .flashing, .restarting].contains(stage) ? 1 : 2
        for (index, label) in steps.enumerated() {
            label.textColor = index < step || stage == .done ? .systemGreen : (index == step ? .controlAccentColor : .secondaryLabelColor)
            label.layer?.backgroundColor = label.textColor?.withAlphaComponent(0.10).cgColor
        }
        if downloading { hint = text("正在从 updates.teneva.ai 下载并校验固件…", "Downloading and verifying firmware…"); action = nil }
        if heading.stringValue != title { heading.stringValue = title }
        if detail.stringValue != message { detail.stringValue = message }
        if caption.stringValue != hint { caption.stringValue = hint }
        picker.isHidden = stage != .choose
        picker.isEnabled = !downloading
        primary.title = button
        primary.isHidden = action == nil
        primary.keyEquivalent = action == .finish ? "\r" : ""
        later.isHidden = stage == .done && !offerBackup
        later.keyEquivalent = stage == .done ? "" : "\u{1b}"
        later.title = stage == .done ? text("设置备用 Wi-Fi…", "Set up backup Wi-Fi…") :
            stage == .flashing ? text("后台运行", "Run in background") : text("稍后设置", "Set up later")
    }
}
