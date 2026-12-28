import Cocoa

func runChecks() {
  let app = NSApplication.shared
  let panel = FloatingMicrophone(target: app, action: #selector(NSApplication.hide(_:)))
  precondition(!panel.canBecomeKey && !panel.canBecomeMain && !panel.hidesOnDeactivate)
  let button = panel.contentView as! NSButton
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
