import AppKit
import SwiftUI
import ServiceManagement

@MainActor
final class AppModel: ObservableObject {
    @Published var enabled: Bool?
    @Published var busy = false
    @Published var message = ""
    @Published var login = SMAppService.mainApp.status == .enabled
    var onChange: (() -> Void)?
    var onFailure: (() -> Void)?
    private let settings: any UniversalControlSettingsAccess

    init(settings: (any UniversalControlSettingsAccess)? = nil) {
        self.settings = settings ?? UniversalControlSettings()
        refresh()
    }

    func refresh() {
        guard !busy else { return }
        do {
            enabled = try settings.readEnabled()
            message = enabled == true ? "유니버설 컨트롤이 켜져 있습니다." : "유니버설 컨트롤이 꺼져 있습니다."
        } catch {
            enabled = nil
            message = error.localizedDescription
        }
        onChange?()
    }

    func toggle() {
        guard !busy else { return }
        do {
            // Read the actual setting just before toggling, including external changes.
            let desired = try !settings.readEnabled()
            try settings.writeEnabled(desired)
            busy = true
            message = "설정 적용 중…"
            onChange?()
            Task {
                // Let the framework's preference notification reach the system service.
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                busy = false
                refresh()
                if enabled != desired {
                    message = "설정 변경을 확인하지 못했습니다. 다시 시도해주세요."
                    onChange?()
                    onFailure?()
                }
            }
        } catch {
            enabled = nil
            message = error.localizedDescription
            onChange?()
            onFailure?()
        }
    }

    func setLogin(_ value: Bool) {
        do {
            if value { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            login = SMAppService.mainApp.status == .enabled
            if SMAppService.mainApp.status == .requiresApproval {
                message = "시스템 설정의 로그인 항목에서 실행을 허용해주세요."
                SMAppService.openSystemSettingsLoginItems()
            }
        } catch { message = "로그인 항목을 변경하지 못했습니다: \(error.localizedDescription)" }
    }
}

struct SettingsView: View {
    @ObservedObject var model: AppModel
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Universal On/Off", systemImage: "keyboard").font(.headline)
            Text("유니버설 컨트롤 전체 ON/OFF").font(.subheadline).foregroundStyle(.secondary)
            Divider()
            HStack {
                Circle().fill(model.enabled.map { $0 ? Color.green : Color.secondary } ?? Color.orange)
                    .frame(width: 10, height: 10)
                Text(model.enabled.map { $0 ? "ON · 사용 허용" : "OFF · 사용 중지" } ?? "상태 확인 불가").font(.title3)
                Spacer()
                Button(model.busy ? "적용 중…" : (model.enabled == true ? "끄기" : "켜기")) { model.toggle() }
                    .buttonStyle(.borderedProminent).disabled(model.busy || model.enabled == nil)
            }
            Text(model.message).font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("끄면 모든 기기의 연결이 해제됩니다. 켜면 유니버설 컨트롤 사용을 허용하며, 기기 연결은 기존 자동 재연결 설정을 따릅니다.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Divider()
            Toggle("로그인 시 자동 실행", isOn: Binding(get: { model.login }, set: { model.setLogin($0) }))
                .toggleStyle(.switch).controlSize(.small)
            Text("왼쪽 클릭: 전체 ON/OFF · 오른쪽 클릭: 설정")
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Button("상태 새로고침") { model.refresh() }.disabled(model.busy)
                Spacer()
                Button("종료") { NSApp.terminate(nil) }
            }
        }.padding(20).frame(width: 380)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    private var item: NSStatusItem!
    private var settingsWindow: NSWindow!
    private var refreshTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        let menu = NSMenu()
        let application = NSMenuItem()
        application.submenu = NSMenu()
        application.submenu?.addItem(withTitle: "종료", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(application)
        NSApp.mainMenu = menu
        settingsWindow = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 380, height: 300),
            styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        settingsWindow.title = "Universal On/Off 설정"
        settingsWindow.isReleasedWhenClosed = false
        settingsWindow.contentViewController = NSHostingController(rootView: SettingsView(model: model))
        settingsWindow.center()
        model.onChange = { [weak self] in self?.updateIcon() }
        model.onFailure = { [weak self] in self?.showSettings() }
        NotificationCenter.default.addObserver(self, selector: #selector(becameActive), name: NSApplication.didBecomeActiveNotification, object: nil)
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.model.refresh() }
        }
        updateIcon()
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "development"
        if UserDefaults.standard.string(forKey: "lastSettingsVersion") != version || model.enabled == nil {
            UserDefaults.standard.set(version, forKey: "lastSettingsVersion")
            showSettings()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return true
    }

    @objc private func becameActive() { model.refresh() }

    private func updateIcon() {
        let image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: "유니버설 컨트롤 전체 ON/OFF")
        image?.isTemplate = true
        item.button?.image = image
        item.button?.title = model.busy ? " …" : model.enabled.map { $0 ? " ON" : " OFF" } ?? " ?"
        item.button?.toolTip = "Universal On/Off\n\(model.message)\n왼쪽 클릭: 전체 ON/OFF · 오른쪽 클릭: 설정"
    }

    @objc private func clicked() {
        if NSApp.currentEvent?.type == .rightMouseUp || NSApp.currentEvent?.modifierFlags.contains(.option) == true {
            showSettings()
        } else {
            model.toggle()
        }
    }

    private func showSettings() {
        model.refresh()
        model.login = SMAppService.mainApp.status == .enabled
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow.makeKeyAndOrderFront(nil)
    }
}

@main
enum UniversalOnOff {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
