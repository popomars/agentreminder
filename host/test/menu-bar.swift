
// Appended to Main.swift by menu-bar.sh to exercise its private AppKit menu.
extension MenuBar {
    func verifyMenu() throws {
        defer { NSStatusBar.system.removeStatusItem(item) }
        let suite = UUID().uuidString
        let isolated = UserDefaults(suiteName: suite)!
        defer { isolated.removePersistentDomain(forName: suite) }
        updates = UpdateCheck(installed: "1.0.0", statePath: "test", defaults: isolated)
        deviceNames = DeviceNames(statePath: "test", defaults: isolated)
        let setup = label("添加设备…", "Add device…")
        let waveID = "00112233ABCD"
        let passportID = "00112233DCBA"
        precondition(deviceNames.save("  办公桌  ", for: waveID))
        precondition(DeviceNames(statePath: "test", defaults: isolated).name(for: waveID) == "办公桌")
        precondition(DeviceNames(statePath: "other", defaults: isolated).name(for: waveID) == nil)
        precondition(!deviceNames.save("name\nnext", for: waveID))
        precondition(!deviceNames.save(String(repeating: "a", count: 25), for: waveID))
        precondition(deviceNames.name(for: passportID) == nil)
        precondition(deviceNames.save("办公桌", for: passportID))
        let check = label("检查更新…", "Check for updates…")
        let pair = label("配对设备并同步 Wi-Fi…", "Pair device and sync Wi-Fi…")
        let settings = label("设置", "Settings")
        let mark = label("全部标为已读", "Mark all as read")
        let approval = ["id": "a", "title": "Approve"]
        let first: [String: Any] = ["id": "n", "title": "First", "unread": true]
        let next: [String: Any] = ["id": "m", "title": "New", "unread": true]
        var wave: [String: Any] = ["id": "00112233ABCD", "board": FirmwareBoard.waveshare.rawValue,
            "transport": "ble", "bluetooth": true, "bluetoothState": "connected", "wifiSaved": true,
            "usb": false, "batteryPercent": 52, "fw": FirmwareBoard.waveshare.version]
        var passport = wave
        passport["id"] = "00112233DCBA"
        passport["board"] = FirmwareBoard.passport.rawValue
        passport["fw"] = FirmwareBoard.passport.version
        var network: [String: Any] = ["tailnetConfigured": false, "canInitializeTailnet": true]
        func render(_ boards: [[String: Any]], notices: [[String: Any]] = [], pending: Bool = false,
                    usb: [[String: String]] = []) throws {
            var data: [String: Any] = ["passports": boards, "devices": boards.count, "setupDevices": usb,
                "notifications": notices, "unread": notices.count, "approvals": pending ? [approval] : [],
                "canClear": true, "canSendTest": true, "canUpdateFirmware": true]
            data.merge(network) { _, value in value }
            inbox = try JSONDecoder().decode(Inbox.self, from: JSONSerialization.data(withJSONObject: data))
            redraw()
        }
        try render([])
        precondition(menu.item(withTitle: setup)?.isEnabled == true)
        precondition(approvalMenuItem == nil && item.button?.title == "")
        try render([wave, passport])
        precondition(menu.items.filter { !$0.isSeparatorItem }.count == 8)
        let service = label("联机服务", "Tailnet service")
        let agents = label("本地 Agent 接入", "Local agent integrations")
        let entry = menu.item(withTitle: service + label(" · 待配置", " · Not configured"))!
        precondition(menu.index(of: entry) == menu.indexOfItem(withTitle: agents) + 1)
        precondition(entry.submenu?.items.filter { !$0.isHidden && $0.isEnabled }.count == 2)
        precondition(menu.item(withTitle: settings)!.submenu!.items.allSatisfy { !$0.title.contains(service) })
        network = ["tailnetConfigured": true, "tailnetListening": true]
        try render([wave, passport])
        let active = tailnetMenuItem!
        precondition(active.title.contains(label("正在检查节点", "Checking nodes")))
        trackingMenu = true
        network["tailnetNodeCount"] = 3
        try render([wave, passport])
        precondition(active === tailnetMenuItem && active.title == service + label(" · 3 个节点在线", " · 3 nodes online"))
        precondition(active.submenu!.items.first!.title.contains(label("其他电脑 2 台", "2 other computers")))
        network["tailnetNodeCount"] = 1
        try render([wave, passport])
        precondition(active.title.contains(label("1 个节点在线", "1 node online")))
        precondition(active.submenu!.items.first!.title == label("仅本机在线", "Only this Mac is online"))
        network["tailnetListening"] = false
        try render([wave, passport])
        precondition(active.title.contains(label("离线", "Offline")))
        network["tailnetError"] = true
        try render([wave, passport])
        precondition(active.title.contains(label("状态异常", "Unavailable")))
        trackingMenu = false
        network = ["tailnetConfigured": true, "tailnetListening": true, "tailnetNodeCount": 2]
        try render([wave, passport])
        precondition(menu.item(withTitle: setup)?.isEnabled == true)
        let test = label("发送测试通知", "Send test notification")
        precondition(menu.item(withTitle: test) == nil)
        precondition(menu.item(withTitle: settings)?.submenu?.item(withTitle: test)?.isEnabled == true)
        precondition(menu.item(withTitle: settings)?.submenu?.item(withTitle: check) != nil)
        for id in [waveID, passportID] {
            let row = boardRows[id]!
            precondition(row.title.hasPrefix("办公桌 " + id.suffix(4)))
            let actions = row.submenu!
            precondition(actions.item(withTitle: pair)?.isHidden == true)
            precondition(actions.item(withTitle: label("重命名…", "Rename…"))?.isEnabled == true)
            precondition(actions.items.last?.isEnabled == false && actions.items.last!.title.contains("USB"))
            for entry in actions.items where entry.action != nil {
                precondition(selectedBoard(entry)?.id == id)
            }
        }
        let wifi = WifiSettingsController(endpoint: installation.endpoint, tokenFile: installation.configFile,
                                         helper: installation.host, language: installation.language)
        wifi.verifyCompletion()
        wifi.deviceName = deviceNames.name(for:)
        wifi.selectDevice(waveID, optionalBackup: false, manualPairing: false)
        precondition(wifi.window?.title.contains("办公桌 ABCD") == true)
        wifi.selectDevice(passportID, optionalBackup: false, manualPairing: false)
        precondition(wifi.window?.title.contains("办公桌 DCBA") == true)
        precondition(deviceNames.save("   ", for: passportID))
        wifi.refreshDeviceTitle()
        precondition(wifi.window?.title.contains("办公桌") == false)
        precondition(deviceNames.name(for: passportID) == nil)
        precondition(menu.item(withTitle: agents)?.submenu?.items.count == 5)
        func waveUSB(_ version: String) -> [[String: String]] {
            [["id": waveID, "board": FirmwareBoard.waveshare.rawValue, "phase": "paired", "fw": version]]
        }
        var usb = waveUSB(FirmwareBoard.waveshare.version)
        wave["usb"] = true
        wave["batteryPower"] = "charging"
        try render([wave, passport], notices: [first], pending: true, usb: usb)
        precondition(boardRows[passportID]!.title.hasPrefix("AI Passport DCBA"))
        let waveActions = boardRows[waveID]!.submenu!
        precondition(waveActions.item(withTitle: pair)?.isHidden == false)
        precondition(waveActions.items.last!.isEnabled)
        precondition(!boardRows[passportID]!.submenu!.items.last!.isEnabled)
        precondition(!firmwareTargetMatches(waveID, model: .passport))
        precondition(!firmwareTargetMatches(passportID, model: .waveshare))
        let row = boardRows["00112233ABCD"]!
        precondition(row.title.contains(label("充电中", "Charging")))
        precondition(row.title.contains(label("固件 ", "Firmware ") + FirmwareBoard.waveshare.version))
        let list = notificationMenuItem!.submenu!
        let read = list.item(withTitle: mark)!
        precondition(menu.item(withTitle: mark) == nil && approvalMenuItem?.isEnabled == true)
        let clear = approvalMenuItem!.submenu!.items.last!.representedObject as! [String: [String]]
        precondition(clear["approvals"] == ["a"] && clear["notifications"] == ["n"])
        trackingMenu = true
        try render([wave, passport], notices: [first], pending: true, usb: usb + [
            ["id": passportID, "board": FirmwareBoard.passport.rawValue, "phase": "paired"]])
        precondition(!waveActions.items.last!.isEnabled)
        precondition(!boardRows[passportID]!.submenu!.items.last!.isEnabled)
        wave["transport"] = "offline"
        try render([wave, passport], notices: [first, next])
        precondition(!waveActions.items.last!.isEnabled && row.title.contains("办公桌"))
        precondition(approvalMenuItem?.isHidden == true && !row.title.contains("%"))
        precondition(read.representedObject as? [String] == ["n"] && item.button?.title == "2")
        try render([wave, passport], notices: [next])
        precondition(!read.isEnabled && notificationMenuItem?.isEnabled == false)
        trackingMenu = false
        wave["transport"] = "usb"
        wave["fw"] = "0.0.1"
        wave["bluetoothState"] = "bluetooth-off"
        passport["bluetoothState"] = "bluetooth-off"
        passport["transport"] = "wifi"
        try render([wave, passport], notices: [next])
        precondition(menu.items.filter { $0.title == label("打开蓝牙设置…", "Open Bluetooth settings…") }.count == 1)
        precondition(item.button?.title.contains("↑") == true && notificationMenuItem?.isEnabled == true)
        let sha = String(repeating: "0", count: 40)
        let bundled = Dictionary(uniqueKeysWithValues: FirmwareBoard.allCases.map { ($0.rawValue, $0.version) })
        let same = UpdateCheck.Release(revision: sha, version: "1.0.0", firmware: bundled, repository: .smart, metadataHash: "", installer: nil)
        updates.record(same)
        let (wireless, noUSB) = updateSummary(same)
        precondition(wireless.messageText == label("有可用更新", "Updates available"))
        precondition(wireless.informativeText.contains("0.0.1 → " + FirmwareBoard.waveshare.version))
        precondition(wireless.informativeText.contains("USB") && noUSB.isEmpty)
        usb = waveUSB("0.0.1")
        try render([wave, passport], usb: usb)
        let (direct, actions) = updateSummary(same)
        guard actions.count == 1, case .flash(let selected) = actions[0] else { fatalError("Missing flash action") }
        precondition(selected.id == waveID && direct.buttons.last!.title.contains("办公桌"))
        precondition(canFlash(selected, model: .waveshare))
        try render([wave], pending: true, usb: usb)
        precondition(updateSummary(same).1.isEmpty)
        try render([wave], usb: usb + [["id": passportID, "board": FirmwareBoard.passport.rawValue, "phase":"paired"]])
        precondition(!canFlash(selected, model: .waveshare) && updateSummary(same).1.isEmpty)
        // A new USB handshake overrides stale wireless firmware, even in an open menu.
        wave["transport"] = "ble"
        try render([wave], usb: usb)
        trackingMenu = true
        try render([wave], usb: waveUSB("9.0.0"))
        precondition(boardRows[waveID]!.title.contains("9.0.0") && item.button!.title == "")
        precondition(!boardRows[waveID]!.submenu!.items.last!.isEnabled)
        precondition(!canFlash(selected, model: .waveshare))
        for invalid in ["invalid", ""] {
            try render([wave], usb: waveUSB(invalid))
            precondition(boardRows[waveID]!.title.contains(label("未读到固件版本", "Firmware version unknown")))
            precondition(!boardRows[waveID]!.submenu!.items.last!.isEnabled && !canFlash(selected, model: .waveshare))
            precondition(updateSummary(same).1.isEmpty)
        }
        var swapped = waveUSB("0.2.0")
        swapped[0]["board"] = FirmwareBoard.passport.rawValue
        try render([wave], usb: swapped)
        precondition(!canFlash(selected, model: .waveshare) && item.button!.title == "")
        wave["fw"] = nil
        try render([wave], usb: usb)
        precondition(boardRows[waveID]!.title.contains("0.0.1 → " + FirmwareBoard.waveshare.version))
        precondition(canFlash(selected, model: .waveshare) && item.button!.title == "↑")
        wave["usb"] = false
        try render([wave])
        precondition(!boardRows[waveID]!.title.contains("0.0.1") && item.button!.title == "")
        let newPassport = [["id": passportID, "board": FirmwareBoard.passport.rawValue, "fw": "0.3.20", "phase": "confirm"]]
        try render([wave], usb: newPassport)
        precondition(menu.items.contains { $0.title.contains("DCBA") && $0.title.contains("0.3.20") })
        trackingMenu = false
        var wiredPassport = passport
        wiredPassport["usb"] = true
        try render([wiredPassport], usb: [newPassport[0].merging(["phase": "paired"]) { _, next in next }])
        precondition(boardRows[passportID]!.title.contains("0.3.20 → " + FirmwareBoard.passport.version))
        precondition(updateSummary(same).1.count == 1)
        wave["usb"] = true
        wave["fw"] = "9.0.0"
        usb = waveUSB("9.0.0")
        try render([wave], usb: usb)
        precondition(!canFlash(selected, model: .waveshare) && updateSummary(same).1.isEmpty)
        wave["transport"] = "offline"
        try render([wave])
        precondition(updateSummary(same).0.informativeText.contains(label("离线", "Offline")))
        var newer = bundled
        newer[FirmwareBoard.waveshare.rawValue] = "0.4.0"
        let firmwareOnly = UpdateCheck.Release(revision: sha, version: same.version, firmware: newer, repository: .smart, metadataHash: "", installer: nil)
        updates.record(firmwareOnly)
        wave["transport"] = "ble"
        wave["fw"] = FirmwareBoard.waveshare.version
        usb = waveUSB(FirmwareBoard.waveshare.version)
        try render([wave, passport], usb: usb)
        let (package, packageActions) = updateSummary(firmwareOnly)
        guard case .install(let ref) = packageActions.first else { fatalError("Missing package upgrade") }
        precondition(ref.revision == sha && package.informativeText.contains("0.4.0"))
        precondition(package.buttons[1].title == label("安装固件包", "Install firmware package"))
        precondition(item.button!.title.contains("↑") && boardRows[waveID]!.title.contains("0.4.0"))
        precondition(menu.item(withTitle: label("有新固件包…", "Firmware update available…")) != nil)
        let combined = UpdateCheck.Release(revision: sha, version: "1.0.1", firmware: newer, repository: .smart, metadataHash: "", installer: nil)
        updates.record(combined)
        let combinedText = updateSummary(combined).0.informativeText
        precondition(combinedText.contains("1.0.1") && combinedText.contains("0.4.0"))
        wave["fw"] = "0.0.1"
        try render([wave], usb: waveUSB("0.0.1"))
        let (failed, localActions) = updateSummary(nil)
        precondition(failed.informativeText.contains(label("无法读取在线版本", "Update service unavailable")) && !failed.informativeText.contains("0.4.0"))
        guard localActions.count == 1, case .flash = localActions[0] else { fatalError("Offline install offered") }
        updates.record(same)
        wave["fw"] = FirmwareBoard.waveshare.version
        try render([wave, passport])
        let (latest, noUpdates) = updateSummary(same)
        precondition(noUpdates.isEmpty && latest.messageText == label("未发现可用更新", "No updates found"))
        updates.record(.init(revision: sha, version: "1.0.1", firmware: bundled, repository: .smart, metadataHash: "", installer: nil))
        updates.record(nil)
        try render([passport])
        precondition(menu.items.contains { $0.title.contains("1.0.1") })
        precondition(menu.item(withTitle: settings)?.submenu?.item(withTitle: check) == nil)
        wave["needsPairing"] = true
        try render([wave], usb: [["id": waveID, "board": FirmwareBoard.waveshare.rawValue, "phase": "retry"]])
        precondition(menu.item(withTitle: label("继续配对…", "Continue pairing…"))?.isEnabled == true)
        precondition(!boardRows[waveID]!.submenu!.items.last!.isEnabled)
        inbox = nil
        redraw()
        precondition(boardRows.isEmpty && menu.item(withTitle: label("重试连接", "Retry connection")) != nil)
        print("Menu checks passed", installation.language)
    }
}

@main struct MenuTests {
    @MainActor static func main() throws {
        NSApplication.shared.setActivationPolicy(.prohibited)
        for language in ["zh", "en"] {
            let installation = Installation(node: "", python: nil, revision: nil,
                                            statePath: CommandLine.arguments[1], language: language)
            try MenuBar(installation: installation).verifyMenu()
        }
    }
}
