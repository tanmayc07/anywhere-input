import Cocoa

func runChecks() {
  do {
    let newer = try Release.version("v0.10.0")
    let older = try Release.version("0.9.9")
    precondition(older.lexicographicallyPrecedes(newer))
    precondition((try? Release.version("v1.0.0-beta")) == nil)
    precondition((try? Release.version("../latest")) == nil)
    let bundle = Bundle.main.bundleURL
    let version = try localBuild(bundle)
    let files = FileManager.default
    let copy = files.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".app")
    try files.createDirectory(at: copy, withIntermediateDirectories: false)
    defer { try? files.removeItem(at: copy) }
    try installBuild(bundle, version, at: copy)
    let installed = try localBuild(copy)
    precondition(installed == version)
    do {
      try installBuild(bundle, version + 1, at: copy)
      preconditionFailure("Accepted a changed build")
    } catch CocoaError.fileReadCorruptFile {}
    let unchanged = try localBuild(copy)
    precondition(unchanged == version)
  } catch { fatalError("Local update check failed: \(error)") }
  let app = NSApplication.shared
  let settingsOwner = Controller()
  precondition(settingsOwner.settingsWindow.styleMask.contains(.closable))
  let panel = FloatingMicrophone(target: app, action: #selector(NSApplication.hide(_:)))
  precondition(!panel.canBecomeKey && !panel.canBecomeMain && !panel.hidesOnDeactivate)
  let button = panel.contentView as! NSButton
  precondition(!button.isFlipped, "Point-based symbol drawing needs upright coordinates")
  func glowIsRed() -> Bool {
    let bitmap = button.bitmapImageRepForCachingDisplay(in: button.bounds)!
    button.cacheDisplay(in: button.bounds, to: bitmap)
    let color = bitmap.colorAt(x: bitmap.pixelsWide / 8, y: bitmap.pixelsHigh / 2)!
      .usingColorSpace(.deviceRGB)!
    return color.alphaComponent > 0.05 && color.redComponent > color.greenComponent + 0.2
  }
  panel.update(.recording)
  precondition(glowIsRed())
  precondition(button.isEnabled && button.accessibilityLabel() == "Stop recording")
  panel.update(.finishing)
  precondition(!button.isEnabled && !glowIsRed())
  panel.update(.ready)
  precondition(button.isEnabled && button.accessibilityLabel() == "Start recording")
  precondition(!State.finishing.canStart && !State.recording.canStart && State.loading.canStart)
  precondition(State.manual.canStart && State.manual.rawValue != State.ready.rawValue)
  precondition(!canControl(nil))
  precondition(!AudioCapture.expired(299.99) && AudioCapture.expired(300))
  precondition(AudioCapture.frameLimit == 4_800_000)
  let a = AXUIElementCreateApplication(getpid())
  let b = AXUIElementCreateSystemWide()
  precondition(sameFocus(a, a, false) && !sameFocus(a, b, false))
  precondition(!sameFocus(a, a, true) && !sameFocus(a, nil, false))
  let board = NSPasteboard.withUniqueName()
  board.setString("old", forType: .string)
  let saved = snapshot(board)!
  let count = board.clearContents()
  board.setString("new", forType: .string)
  restore(board, count, saved)
  precondition(board.string(forType: .string) == "old")
  precondition(copyTranscript("later", to: board))
  restore(board, count, saved)
  precondition(board.string(forType: .string) == "later")
  board.releaseGlobally()
}
