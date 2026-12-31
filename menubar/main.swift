import AppKit
import SwiftUI

// Wifey menu bar app. It places a Wi-Fi icon next to the system icons and
// calls the Blood engine binary (./blood/dist/wifey) for every portal action.

struct WifeyConfig {
    var username = ""
    var password = ""
    var portal = ""
    var probe = ""
    var auto = false
}

let homeDir = FileManager.default.homeDirectoryForCurrentUser
let configURL = homeDir.appendingPathComponent(".config/wifey/config.txt")

func hexValue(_ byte: UInt8) -> UInt8? {
    switch byte {
    case 48...57: return byte - 48
    case 65...70: return byte - 55
    case 97...102: return byte - 87
    default: return nil
    }
}

func percentDecode(_ value: String) -> String {
    let bytes = Array(value.utf8)
    var out = [UInt8]()
    out.reserveCapacity(bytes.count)
    var i = 0
    while i < bytes.count {
        if bytes[i] == 37, i + 2 < bytes.count,
           let hi = hexValue(bytes[i + 1]), let lo = hexValue(bytes[i + 2]) {
            out.append((hi << 4) | lo)
            i += 3
            continue
        }
        out.append(bytes[i])
        i += 1
    }
    return String(bytes: out, encoding: .utf8) ?? value
}

func loadConfig() -> WifeyConfig {
    var cfg = WifeyConfig()
    guard let text = try? String(contentsOf: configURL, encoding: .utf8) else { return cfg }
    let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
    var version = 1
    for raw in lines {
        let line = raw.trimmingCharacters(in: .whitespaces)
        guard let eq = line.firstIndex(of: "=") else { continue }
        let key = String(line[..<eq]).trimmingCharacters(in: .whitespaces)
        let val = String(line[line.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
        if key == "version" { version = Int(val) ?? 1 }
    }
    for raw in lines {
        let line = raw.trimmingCharacters(in: .whitespaces)
        guard let eq = line.firstIndex(of: "=") else { continue }
        let key = String(line[..<eq]).trimmingCharacters(in: .whitespaces)
        let rawVal = String(line[line.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
        let val = version == 2 ? percentDecode(rawVal) : rawVal
        switch key {
        case "username": cfg.username = val
        case "password": cfg.password = val
        case "portal": cfg.portal = val
        case "probe": cfg.probe = val
        case "auto": cfg.auto = (val == "1" || val == "on" || val == "true")
        default: break
        }
    }
    return cfg
}

func engineBinary() -> String {
    if let env = ProcessInfo.processInfo.environment["WIFEY_BIN"], !env.isEmpty { return env }
    let exe = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL.resolvingSymlinksInPath()
    let sibling = exe.deletingLastPathComponent().appendingPathComponent("wifey").path
    if FileManager.default.isExecutableFile(atPath: sibling) { return sibling }
    let inProject = FileManager.default.currentDirectoryPath + "/blood/dist/wifey"
    if FileManager.default.isExecutableFile(atPath: inProject) { return inProject }
    return "wifey"
}

func runEngine(_ args: [String], env: [String: String] = [:], done: @escaping (String) -> Void) {
    let bin = engineBinary()
    DispatchQueue.global(qos: .userInitiated).async {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: bin)
        proc.arguments = args
        if !env.isEmpty {
            var next = ProcessInfo.processInfo.environment
            for (k, v) in env { next[k] = v }
            proc.environment = next
        }
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = pipe
        var output = ""
        do {
            try proc.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            output = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        } catch {
            output = "Could not start the Wifey engine."
        }
        DispatchQueue.main.async { done(output) }
    }
}

final class Model: ObservableObject {
    @Published var username = ""
    @Published var password = ""
    @Published var savedPassword = ""
    @Published var portal = ""
    @Published var probe = ""
    @Published var auto = false
    @Published var status = "Checking..."
    @Published var detail = ""
    @Published var busy = false
    @Published var iconName = "wifi"

    var onIconChange: ((String) -> Void)?
    private var timer: Timer?

    init() {
        let cfg = loadConfig()
        username = cfg.username
        savedPassword = cfg.password
        portal = cfg.portal
        probe = cfg.probe
        auto = cfg.auto
    }

    func start() {
        if auto { tick() } else { refresh() }
        let t = Timer(timeInterval: 60.0, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() { timer?.invalidate() }

    private func setIcon(_ name: String) {
        if iconName != name {
            iconName = name
            onIconChange?(name)
        }
    }

    func refresh() {
        runEngine(["status"]) { [weak self] out in
            guard let self = self else { return }
            if out.hasPrefix("Online.") {
                self.status = "Online."
                self.detail = ""
                self.setIcon("wifi")
            } else if let first = out.split(separator: "\n").first, first.hasPrefix("Captive portal:") {
                let url = first.replacingOccurrences(of: "Captive portal: ", with: "")
                self.status = "Captive portal found."
                self.detail = "Portal: \(url)"
                self.setIcon("wifi.slash")
            } else {
                self.status = out.isEmpty ? "Offline." : out
                self.detail = ""
                self.setIcon("wifi.slash")
            }
        }
    }

    private func applyLoginOutput(_ out: String) {
        let lines = out.split(separator: "\n").map(String.init)
        if out.hasPrefix("Connected.") {
            if let portalLine = lines.first(where: { $0.hasPrefix("Portal: ") }) {
                portal = String(portalLine.dropFirst("Portal: ".count))
            }
            status = "Connected."
            detail = portal.isEmpty ? "" : "Portal: \(portal)"
            setIcon("wifi")
        } else if out.hasPrefix("Already online.") {
            status = "Online."
            detail = lines.first(where: { $0.hasPrefix("Credentials were not saved") }) ?? ""
            setIcon("wifi")
        } else if out.hasPrefix("Login sent") {
            status = out
            detail = ""
            setIcon("wifi.slash")
        } else {
            status = out
            detail = ""
            setIcon("wifi.slash")
        }
    }

    func connect() {
        let user = username.trimmingCharacters(in: .whitespaces)
        let pass = password.isEmpty ? savedPassword : password
        guard !user.isEmpty, !pass.isEmpty else {
            status = "Enter your username and password."
            detail = ""
            return
        }
        busy = true
        runEngine(["login"], env: ["WIFEY_USERNAME": user, "WIFEY_PASSWORD": pass]) { [weak self] out in
            guard let self = self else { return }
            self.busy = false
            self.applyLoginOutput(out)
            if out.hasPrefix("Connected.") {
                self.username = user
                self.savedPassword = pass
                self.password = ""
            } else if out.hasPrefix("Already online.") {
                self.password = ""
            }
        }
    }

    func logout() {
        busy = true
        runEngine(["logout"]) { [weak self] out in
            guard let self = self else { return }
            self.busy = false
            self.status = out.isEmpty ? "Log out finished." : out
            self.detail = ""
            if !out.hasPrefix("Logged out.") { self.setIcon("wifi.slash") }
            self.refresh()
        }
    }

    func setAuto(_ on: Bool) {
        auto = on
        runEngine(["config", on ? "--auto" : "--no-auto"]) { [weak self] out in
            guard let self = self else { return }
            if !out.hasPrefix("Saved to ") {
                self.status = "Could not save settings."
                self.detail = out
                self.setIcon("wifi.slash")
            }
        }
        if on { tick() }
    }

    func tick() {
        guard auto else {
            refresh()
            return
        }
        let cfg = loadConfig()
        guard !cfg.username.isEmpty, !cfg.password.isEmpty else {
            status = "Offline. Enter your username and password."
            detail = ""
            setIcon("wifi.slash")
            return
        }
        runEngine(["login"], env: ["WIFEY_USERNAME": cfg.username, "WIFEY_PASSWORD": cfg.password]) { [weak self] out in
            guard let self = self else { return }
            self.applyLoginOutput(out)
            if out.hasPrefix("Connected.") {
                self.savedPassword = cfg.password
                self.password = ""
            }
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0
        )
    }
}

let cBg = Color(hex: 0x0A0C10)
let cSurface = Color(hex: 0x14181F)
let cBorder = Color(hex: 0x262F3D)
let cText = Color(hex: 0xF1F5F9)
let cMuted = Color(hex: 0x94A3B8)
let cSubtle = Color(hex: 0x64748B)
let cAccent = Color(hex: 0xEF4444)
let cGreen = Color(hex: 0x34D399)
let cAmber = Color(hex: 0xFBBF24)
let cRed = Color(hex: 0xF87171)

func statusChip(_ status: String) -> (String, Color) {
    let lower = status.lowercased()
    if lower.hasPrefix("online") || lower.hasPrefix("connected") || lower.hasPrefix("already online") {
        return ("ONLINE", cGreen)
    }
    if lower.hasPrefix("captive portal") { return ("PORTAL", cAmber) }
    if lower.hasPrefix("offline") { return ("OFFLINE", cAmber) }
    if lower.hasPrefix("login sent") { return ("WAITING", cAmber) }
    if lower.isEmpty { return ("IDLE", cMuted) }
    return ("ACTION", cRed)
}

struct WifeyView: View {
    @ObservedObject var model: Model

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            statusCard
            accountCard
            actions
            autoCard
            footer
        }
        .padding(16)
        .frame(width: 320)
        .background(cBg)
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous).fill(cAccent)
                Image(systemName: "wifi").font(.system(size: 17, weight: .bold)).foregroundColor(.white)
            }
            .frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text("Wifey").font(.system(size: 18, weight: .semibold)).foregroundColor(cText)
                Text("IIIT Kottayam Wi-Fi").font(.system(size: 11)).foregroundColor(cMuted)
            }
            Spacer(minLength: 4)
            if model.auto {
                Text("AUTO")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(cRed)
                    .padding(.horizontal, 7).padding(.vertical, 3)
                    .background(cAccent.opacity(0.14))
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            }
        }
    }

    private var statusCard: some View {
        let chip = statusChip(model.status)
        let tone = chip.1
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Circle().fill(tone).frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 1) {
                    Text(model.status).font(.system(size: 14.5, weight: .semibold)).foregroundColor(cText)
                    Text(model.auto ? "Auto-login is on." : "Auto-login is off.")
                        .font(.system(size: 10.5, weight: .medium)).foregroundColor(cMuted)
                }
                Spacer(minLength: 4)
                Text(chip.0)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(tone)
                    .padding(.horizontal, 7).padding(.vertical, 3)
                    .background(tone.opacity(0.14))
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            }
            if !model.detail.isEmpty {
                Text(model.detail)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundColor(cMuted)
                    .lineLimit(2)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cSurface)
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(cBorder, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var fieldStyle: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(cBg)
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(cBorder, lineWidth: 1))
    }

    private var accountCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("CAMPUS ACCOUNT")
                .font(.system(size: 9.5, weight: .semibold)).foregroundColor(cSubtle)
            VStack(alignment: .leading, spacing: 4) {
                Text("Username").font(.system(size: 10.5, weight: .medium)).foregroundColor(cMuted)
                TextField("Your campus username", text: $model.username)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                    .foregroundColor(cText)
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .background(fieldStyle)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("Password").font(.system(size: 10.5, weight: .medium)).foregroundColor(cMuted)
                SecureField(model.savedPassword.isEmpty ? "Your campus password" : "Saved password will be used", text: $model.password)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                    .foregroundColor(cText)
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .background(fieldStyle)
                Text(model.savedPassword.isEmpty ? "Saved on this computer only." : "Leave blank to use the saved password.")
                    .font(.system(size: 10)).foregroundColor(cSubtle)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cSurface)
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(cBorder, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var actions: some View {
        HStack(spacing: 8) {
            Button(action: { model.connect() }) {
                Text("Connect").font(.system(size: 13, weight: .medium)).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(cAccent)
            .foregroundColor(.white)
            .disabled(model.busy)

            Button(action: { model.logout() }) {
                Text("Log out").font(.system(size: 13, weight: .medium)).frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(cMuted)
            .foregroundColor(cText)
            .disabled(model.busy)
        }
    }

    private var autoCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: Binding(get: { model.auto }, set: { model.setAuto($0) })) {
                Text("Auto-login").font(.system(size: 13, weight: .medium)).foregroundColor(cText)
            }
            .toggleStyle(.switch)
            .tint(cAccent)
            Text("Signs in every minute when the session drops.")
                .font(.system(size: 10.5)).foregroundColor(cSubtle)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cSurface)
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(cBorder, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var footer: some View {
        HStack {
            Text("~/.config/wifey/config.txt")
                .font(.system(size: 9.5, design: .monospaced)).foregroundColor(cSubtle)
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }
                .buttonStyle(.plain)
                .font(.system(size: 10.5)).foregroundColor(cSubtle)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = Model()
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let hosting = NSHostingController(rootView: WifeyView(model: model))
        let pop = NSPopover()
        pop.behavior = .transient
        pop.animates = true
        pop.contentViewController = hosting
        pop.contentSize = NSSize(width: 324, height: 446)
        popover = pop

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(togglePopover(_:))
            button.toolTip = "Wifey"
        }
        model.onIconChange = { [weak self] name in self?.updateIcon(name) }
        updateIcon(model.iconName)
        model.start()
    }

    private func updateIcon(_ name: String) {
        guard let button = statusItem.button else { return }
        let img = NSImage(systemSymbolName: name, accessibilityDescription: "Wifey")
            ?? NSImage(systemSymbolName: "wifi", accessibilityDescription: "Wifey")
        img?.isTemplate = true
        button.image = img
    }

    @objc private func togglePopover(_ sender: Any?) {
        if popover.isShown {
            popover.performClose(sender)
        } else if let button = statusItem.button {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
            model.refresh()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.stop()
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
