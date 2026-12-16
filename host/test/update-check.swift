import CryptoKit
import Foundation

@main
struct UpdateCheckTest {
    @MainActor static func main() async throws {
        let suite = "io.github.popomars.agentreminder.update-test." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        func load(_ installed: String = "0.5.9") -> UpdateCheck {
            UpdateCheck(installed: installed, statePath: "/temporary/test", defaults: defaults)
        }
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let cacheKey = "AgentReminder.updates./temporary/test"
        defaults.set(["enabled": false, "latest": "9.9.9", "lastSuccess": start], forKey: cacheKey)
        let previous = load()
        precondition(!previous.enabled && previous.available == nil && previous.lastSuccess == nil)
        defaults.removeObject(forKey: cacheKey)
        var updates = load()
        precondition(updates.due(at: start) && updates.available == nil)
        let sha = String(repeating: "a", count: 40)
        let bundled = Dictionary(uniqueKeysWithValues: FirmwareBoard.allCases.map { ($0.rawValue, $0.version) })
        let metadata = try Data(contentsOf: URL(fileURLWithPath: "host/menu-bar/Info.plist"))
        let local = try PropertyListSerialization.propertyList(from: metadata, format: nil) as! [String: Any]
        precondition(local["AgentReminderFirmwareVersions"] as? [String: String] == bundled)
        let script = try Data(contentsOf: URL(fileURLWithPath: "install.sh"))
        func catalog(_ version: String) throws -> Data {
            var fixture = local
            fixture["CFBundleShortVersionString"] = version
            fixture["CFBundleName"] = "SmartReminder"
            return try PropertyListSerialization.data(fromPropertyList: fixture, format: .xml, options: 0)
        }
        let key = Curve25519.Signing.PrivateKey()
        let publicKey = key.publicKey.rawRepresentation
        let digest = String(repeating: "c", count: 64)
        func signed(_ plist: Data, fault: String = "") throws -> Data {
            let payload = try JSONSerialization.data(withJSONObject: [
                "revision": fault == "revision" ? "../unsafe" : sha,
                "chunks": fault == "chunks" ? ["../bad"] : [digest],
                "digest": digest, "plist": plist.base64EncodedString(),
                "installer": SHA256.hash(data: script).map { String(format: "%02x", $0) }.joined(),
                "supportsChunks": fault != "legacy"])
            let signature = try key.signature(for: fault == "signature" ? Data() : payload)
            return try JSONEncoder().encode(["payload": payload, "signature": signature])
        }
        var paths: [String] = []
        let result = try await UpdateCheck.query(installed: updates.installed, key: publicKey) { repo, path, _ in
            precondition(repo.url(path).absoluteString == "https://updates.teneva.ai/v1/" + path)
            paths.append(path)
            return path == "latest.json" ? try signed(catalog("0.5.10")) : script
        }
        precondition(paths == ["latest.json", "releases/\(sha)/install.sh"])
        precondition(result.installer == script && result.metadataHash.count == 64 && result.arguments.last == digest)
        for fault in ["empty", "offline", "version", "installer", "signature", "revision", "chunks"] {
            let failed = try? await UpdateCheck.query(installed: updates.installed, key: publicKey) { _, path, _ in
                if fault == "offline" { throw URLError(.timedOut) }
                if fault == "empty" { return Data() }
                if path == "latest.json" { return try signed(catalog(fault == "version" ? "preview" : "0.5.10"), fault: fault) }
                precondition(fault == "installer")
                return script + Data([0])
            }
            precondition(failed == nil)
        }
        let archive = try await UpdateCheck.query(installed: updates.installed, key: publicKey) { _, path, _ in
            precondition(path == "latest.json")
            return try signed(catalog("0.6.1"), fault: "legacy")
        }
        updates.record(archive)
        precondition(archive.installer == nil && updates.available == nil && !updates.hasPackageUpdate)
        for target in ["0.4.0", "0.1.0"] {
            var fixture = local
            var versions = bundled
            versions[FirmwareBoard.passport.rawValue] = target
            fixture["AgentReminderFirmwareVersions"] = versions
            fixture["CFBundleShortVersionString"] = target == "0.4.0" ? updates.installed : "0.6.2"
            let plist = try PropertyListSerialization.data(fromPropertyList: fixture, format: .xml, options: 0)
            let release = try? await UpdateCheck.query(installed: updates.installed, key: publicKey) { _, path, _ in
                if path == "latest.json" { return try signed(plist) }
                precondition(target == "0.4.0")
                return script
            }
            if target == "0.4.0" { precondition(release?.installer == script) }
            else { precondition(release == nil) }
        }
        for old in ["0.5.8", "0.5.9"] {
            let release = try await UpdateCheck.query(installed: updates.installed, key: publicKey) { _, path, _ in
                precondition(path == "latest.json")
                return try signed(catalog(old))
            }
            precondition(release.installer == nil)
        }
        updates.record(result, at: start)
        precondition(updates.available == "0.5.10" && load().available == "0.5.10")
        precondition(load("0.5.10").available == nil && load("0.6.0").available == nil)
        precondition(!load().due(at: start + 86399) && load().due(at: start + 86400))
        let wave = SetupDevice(id: "1111", board: FirmwareBoard.waveshare.rawValue, fw: "0.3.33", phase: "paired")
        let passport = SetupDevice(id: "2222", board: FirmwareBoard.passport.rawValue, fw: "0.3.32", phase: "confirm")
        let unknown = SetupDevice(id: "3333", board: "unknown", fw: "invalid", phase: "waiting")
        precondition(!updates.shouldRefreshOnUSB([wave], at: start + 3599))
        precondition(!updates.shouldRefreshOnUSB([wave], at: start + 3600))
        precondition(!updates.shouldRefreshOnUSB(nil, at: start + 3600))
        precondition(!updates.shouldRefreshOnUSB([wave, unknown], at: start + 3600))
        precondition(updates.shouldRefreshOnUSB([wave, passport], at: start + 3600))
        precondition(!updates.shouldRefreshOnUSB([passport, wave], at: start + 3601))
        precondition(!updates.shouldRefreshOnUSB([], at: start + 3602))
        precondition(updates.shouldRefreshOnUSB([wave], at: start + 3603))
        updates.record(nil, at: start + 86400)
        precondition(!updates.shouldRefreshOnUSB([passport], at: start + 89999))
        precondition(updates.shouldRefreshOnUSB([wave], at: start + 90000))
        precondition(load().lastSuccess == start && load().available == "0.5.10")
        precondition(!load().due(at: start + 89999) && load().due(at: start + 90000))
        updates.toggle()
        precondition(!load().enabled && !load().due(at: start + 999999))
        precondition(!updates.shouldRefreshOnUSB([passport], at: start + 999999))
        updates.record(result, at: start + 91000)
        precondition(load().failedAt == nil && !load().enabled)
        updates.toggle()
        precondition(load().due(at: start)) // clock moved backwards
        for bad in ["", "v1.2.3", "1.0", "1.2.3-dev", "0.6.2\n", "1.0.0.1"] {
            precondition(!UpdateCheck.valid(bad))
        }
        for invalid in [[:], ["folotoy-passport": "0.4.1"], ["folotoy-passport": "bad", "waveshare-amoled-2.16": "0.3.42"]] {
            do {
                _ = try await UpdateCheck.query(installed: updates.installed, key: publicKey) { _, _, _ in
                    var broken = local
                    broken["AgentReminderFirmwareVersions"] = invalid
                    return try signed(PropertyListSerialization.data(fromPropertyList: broken,
                        format: .xml, options: 0))
                }
                fatalError("Invalid firmware metadata accepted")
            } catch {}
        }
        func board(_ model: String?, _ fw: String?, route: String = "ble", stale: Bool = false) -> String? {
            updates.target(for: WirelessBoardStatus(board: model, id: "1234", transport: route, usb: false, bluetooth: true,
                                bluetoothState: "connected", wifiSaved: true, needsPairing: stale,
                                batteryPercent: nil, batteryPower: nil, fw: fw))
        }
        precondition(board(nil, "0.3.32") == FirmwareBoard.passport.version)
        precondition(board(nil, "0.3.33") == nil)
        precondition(board(nil, "0.3.36") == nil)
        precondition(board(FirmwareBoard.waveshare.rawValue, "0.3.33", route: "usb") == FirmwareBoard.waveshare.version)
        precondition(board(FirmwareBoard.waveshare.rawValue, "0.3.34") == nil)
        precondition(board(nil, "0.3.32", route: "offline") == nil)
        precondition(board(nil, "0.3.32", stale: true) == nil)
        precondition(board("unknown", "0.1.0") == nil && board(nil, nil) == nil)
        var newer = bundled
        newer[FirmwareBoard.passport.rawValue] = "0.4.0"
        updates.record(.init(revision: sha, version: updates.installed, firmware: newer, repository: .smart, metadataHash: "", installer: nil))
        precondition(load().available == nil && load().hasPackageUpdate)
        precondition(board(nil, "0.3.33", route: "wifi") == "0.4.0")
        precondition(board(nil, "0.4.1") == nil && board(nil, "0.3.33", route: "offline") == nil)
        precondition(!load("0.6.0").hasPackageUpdate)
        updates.record(nil)
        precondition(load().packageUpdate(for: .passport) == "0.4.0")
        updates.record(result)
        precondition(!load().hasPackageUpdate)
        print("Update scheduling, persistence, metadata validation and firmware checks passed")
    }
}
