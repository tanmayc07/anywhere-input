import Cocoa

final class FloatingMicrophone: NSPanel {
  private let button = MicrophoneButton(frame: NSRect(x: 0, y: 0, width: 64, height: 64))

  override var canBecomeKey: Bool { false }
  override var canBecomeMain: Bool { false }

  init(target: AnyObject, action: Selector) {
    super.init(contentRect: button.frame, styleMask: [.borderless, .nonactivatingPanel],
               backing: .buffered, defer: false)
    isOpaque = false
    backgroundColor = .clear
    hasShadow = false
    hidesOnDeactivate = false
    level = .statusBar
    collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    button.target = target
    button.action = action
    button.isBordered = false
    button.title = ""
    contentView = button
    if let area = NSScreen.main?.visibleFrame {
      setFrameOrigin(NSPoint(x: area.maxX - frame.width - 16, y: area.minY + 16))
    }
  }

  func update(_ state: State) {
    let recording = state == .recording
    button.isEnabled = recording || state.canStart
    button.recording = recording
    let label = recording ? "Stop recording" : state.canStart ? "Start recording" : state.rawValue
    button.setAccessibilityLabel(label)
    button.toolTip = label + " · Drag to move"
    button.needsDisplay = true
  }
}

private final class MicrophoneButton: NSButton {
  var recording = false
  override var isFlipped: Bool { false }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  override func draw(_ dirtyRect: NSRect) {
    let circle = NSBezierPath(ovalIn: bounds.insetBy(dx: 10, dy: 10))
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = recording ? NSColor.systemRed : NSColor.black.withAlphaComponent(0.35)
    shadow.shadowBlurRadius = recording ? 10 : 5
    shadow.shadowOffset = .zero
    shadow.set()
    (recording ? NSColor.systemRed : NSColor(white: 0.13, alpha: 0.96)).setFill()
    circle.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSColor.white.withAlphaComponent(0.28).setStroke()
    circle.stroke()

    let name = recording ? "stop.fill" : isEnabled ? "mic.fill" : "hourglass"
    let config = NSImage.SymbolConfiguration(pointSize: 18, weight: .medium)
      .applying(.init(paletteColors: [.white]))
    if let icon = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
      .withSymbolConfiguration(config) {
      icon.draw(at: NSPoint(x: bounds.midX - icon.size.width / 2,
                            y: bounds.midY - icon.size.height / 2), from: .zero,
                operation: .sourceOver, fraction: 1)
    }
  }

  // Distinguish moving the panel from toggling dictation on release.
  private var start: NSEvent?
  override func mouseDown(with event: NSEvent) { start = event }
  override func mouseDragged(with event: NSEvent) {
    guard let start else { return }
    let p = event.locationInWindow
    let origin = start.locationInWindow
    guard hypot(p.x - origin.x, p.y - origin.y) > 4 else { return }
    self.start = nil
    window?.performDrag(with: start)
  }
  override func mouseUp(with event: NSEvent) {
    defer { start = nil }
    if start != nil && isEnabled && bounds.contains(convert(event.locationInWindow, from: nil)) {
      sendAction(action, to: target)
    }
  }
}
