import SwiftUI
import ServiceManagement
import AVFoundation
import Cocoa

extension Controller: NSMenuDelegate {
  func menuNeedsUpdate(_ menu: NSMenu) { draw() }
  func draw() {
    bar.button?.title = "🎙︎ " + (!shortcut.registered && state.canStart ? "Error" : state.rawValue)
    menu.removeAllItems()
    func row(_ label: String, _ action: Selector? = nil, _ enabled: Bool = true) {
      let item = menu.addItem(withTitle: label, action: action, keyEquivalent: "")
      item.target = self
      item.isEnabled = enabled && action != nil
      item.toolTip = label
    }
    if !shortcut.registered { row("Shortcut unavailable. Free ⌃⌥Space and retry.") }
    row(detail)
    row(backend)
    if accessAllowed(kAXTrustedCheckTargetAllApplications as String) {
      row("Accessibility allowed for all apps")
    } else {
      row("Open Privacy & Security → System & App Protection Override…", #selector(openPrivacy))
    }
    if let app = NSWorkspace.shared.frontmostApplication, !canControl(app) {
      row("Paste access needed for " + (app.localizedName ?? "focused app"))
    }
    menu.addItem(.separator())
    row(
      state == .recording ? "Stop recording" : "Start recording", #selector(toggle),
      state.canStart || state == .recording)
    row("Cancel recording", #selector(cancel), state == .recording)
    row("Copy last transcript", #selector(copyLast), !last.isEmpty)
    row("Retry initialization", #selector(retry), state.canStart)
    menu.addItem(.separator())
    row("Settings…", #selector(showSettings))
    menu.items.last?.keyEquivalent = ","
    row("Quit", #selector(quit))
  }
  @objc func openPrivacy() {
    NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
    NSWorkspace.shared.open(
      URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension")!)
  }
}

extension Controller {
  func makeSettingsWindow() -> NSWindow {
    let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(controller: self)))
    window.title = "anywhere-input Settings"
    window.styleMask = [.titled, .closable]
    window.isReleasedWhenClosed = false
    window.center()
    return window
  }

  @objc func showSettings() {
    NSApp.activate()
    settingsWindow.makeKeyAndOrderFront(nil)
  }
}


private typealias ViewState<Value> = SwiftUI.State<Value>
private struct SettingsView: View {
  unowned let controller: Controller
  @ViewState private var login = SMAppService.mainApp.status
  @ViewState private var microphone = AVCaptureDevice.authorizationStatus(for: .audio)
  @ViewState private var globalAccess = false
  @ViewState private var message = ""
  @ViewState private var busy = false

  private func refresh() {
    login = SMAppService.mainApp.status
    microphone = AVCaptureDevice.authorizationStatus(for: .audio)
    globalAccess = accessAllowed(kAXTrustedCheckTargetAllApplications as String)
  }

  var body: some View {
    Form {
      Section("General") {
        Toggle("Open at login", isOn: Binding(get: {
          login == .enabled || login == .requiresApproval
        }, set: { enabled in
          do {
            if enabled { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
          } catch { message = error.localizedDescription }
          refresh()
        }))
        if login == .requiresApproval {
          Button("Approve in Login Items…") { SMAppService.openSystemSettingsLoginItems() }
        }
      }
      Section("Permissions") {
        LabeledContent("Microphone") {
          Button(microphone == .notDetermined ? "Request access…" :
                   microphone == .authorized ? "Allowed · Manage…" : "Open Microphone Settings…") {
            if microphone == .notDetermined {
              AudioCapture.requestPermission { _ in refresh() }
            } else {
              NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")!)
            }
          }
        }
        LabeledContent("Automatic paste") {
          Button(globalAccess ? "All apps · Manage…" : "Manage app access…") { controller.openPrivacy() }
        }
        Text("In Privacy & Security → System & App Protection Override, add anywhere-input and choose which apps can receive dictation.")
          .font(.callout).foregroundStyle(.secondary)
      }
      Section("Updates") {
        LabeledContent("Version \(Release.current)") {
          Button(busy ? "Checking…" : "Check for Updates…") {
            busy = true
            Task { await check() }
          }.disabled(busy)
        }
        Link("GitHub Releases", destination: URL(string: Release.page)!)
      }
    }
    .formStyle(.grouped)
    .frame(width: 490, height: 485)
    .onAppear { refresh() }
    .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in refresh() }
    .alert("anywhere-input", isPresented: Binding(get: { !message.isEmpty }, set: { _ in message = "" })) {
      Button("OK") { message = "" }
    } message: { Text(message) }
  }

  private func check() async {
    defer { busy = false }
    do {
      guard let release = try await Release.latest() else {
        message = "No stable release is available on GitHub yet."
        return
      }
      guard try Release.version(Release.current).lexicographicallyPrecedes(Release.version(release.tag_name)) else {
        message = "You’re up to date."
        return
      }
      guard let digest = release.assets.first(where: { $0.name == "anywhere-input.zip" })?.digest else {
        message = "Version \(release.tag_name) is available. See GitHub Releases for installation options."
        return
      }
      let installed = Bundle.main.bundleURL
      let alert = NSAlert()
      alert.messageText = "Install \(release.tag_name) and restart?"
      alert.informativeText = "Download from tanmayc07/anywhere-input on GitHub and replace \(installed.path). The developer identity is unverified. Copy any needed transcript before restarting."
      alert.addButton(withTitle: "Install and Restart")
      alert.addButton(withTitle: "Cancel")
      guard alert.runModal() == .alertFirstButtonReturn else { return }
      let files = FileManager.default
      let folder = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      try files.createDirectory(at: folder, withIntermediateDirectories: false)
      defer { try? files.removeItem(at: folder) }
      let source = try await release.download(into: folder, digest: digest)
      let version = try localBuild(source)
      guard controller.state.canStart else {
        message = "Finish dictation before updating."
        return
      }
      try installBuild(source, version, at: installed)
      controller.shortcut.unregister()
      let config = NSWorkspace.OpenConfiguration()
      config.createsNewApplicationInstance = true
      NSWorkspace.shared.openApplication(at: installed, configuration: config) { _, error in
        DispatchQueue.main.async {
          if error != nil {
            controller.shortcut.register()
            self.message = "Update installed. Quit and reopen anywhere-input."
          }
          else { controller.quit() }
        }
      }
    } catch { message = error.localizedDescription }
  }
}
