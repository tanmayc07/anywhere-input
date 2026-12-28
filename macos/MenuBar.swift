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
    row("Quit", #selector(quit))
  }
  @objc func openPrivacy() {
    NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
    NSWorkspace.shared.open(
      URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension")!)
  }
}
