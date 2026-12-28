import Cocoa

enum State: String {
  case ready = "Ready"
  case manual = "Copy needed"
  case loading = "Loading"
  case asking = "Microphone"
  case recording = "Recording"
  case finishing = "Finishing"
  case error = "Error"
  var canStart: Bool { self == .loading || self == .ready || self == .manual || self == .error }
}
let clock = { ProcessInfo.processInfo.systemUptime }
final class Controller: NSObject, NSApplicationDelegate {
  let bar = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  let menu = NSMenu()
  lazy var settingsWindow = makeSettingsWindow()
  private lazy var microphonePanel = FloatingMicrophone(target: self, action: #selector(toggle))
  var state = State.loading {
    didSet { microphonePanel.update(state) }
  }
  var detail = "Control–Option–Space"
  var backend = "Loading"
  var last = ""
  let shortcut = Shortcut()
  private var capture: AudioCapture?
  private var id: Int32 = 1
  private var stopped = 0.0
  private var destination: Destination?
  private var pasteIssue = ""

  func launch() {
    menu.delegate = self
    bar.menu = menu
    menu.autoenablesItems = false
    retry()
    microphonePanel.orderFrontRegardless()
  }
  @objc func retry() {
    guard state.canStart else { return }
    shortcut.register()
    state = .loading
    detail = "Control–Option–Space"
    boot(engineReport)
    draw()
  }
  @objc func copyLast() {
    if copyTranscript(last), state == .manual {
      state = .ready
      detail = "Copied to clipboard"
      draw()
    }
  }
  @objc func quit() {
    NSApp.terminate(nil)
  }
  func applicationWillTerminate(_ notification: Notification) {
    cancel()
    shutdown_engine()
  }
  func receive(_ ticket: Int32, _ message: String) {
    if ticket == 0 {
      backend = message
      if state == .loading || state == .ready { state = message == "Loading" ? .loading : .ready }
    } else if ticket == -1 {
      backend = "Unavailable"
      if state.canStart {
        fail(message)
        return
      }
    } else if abs(ticket) == id {
      if ticket < 0 {
        backend = "Unavailable"
        fail(message)
        return
      }
      guard state == .finishing else { return }
      last = message
      state = .ready
      if last.isEmpty {
        detail = "No speech detected. Record again."
      } else if let target = destination, paste(last, into: target) {
        detail = String(format: "Paste sent in %.0f ms", (clock() - stopped) * 1000)
      } else {
        state = .manual
        if let destination {
          detail =
            destination.valid()
            ? "Clipboard or paste event unavailable." : "Focus changed before paste."
        } else {
          detail = pasteIssue
        }
      }
      destination = nil
    }
    draw()
  }
  @objc func toggle() {
    if state == .recording {
      stop()
      return
    }
    guard state.canStart else { return }
    state = .asking
    draw()
    AudioCapture.requestPermission { error in
      if let error { self.fail(error) } else { self.record() }
    }
  }

  private func record() {
    let microphone = AudioCapture()
    if let error = microphone.startCapture(
      onSamples: samples,
      onEnd: { [weak self] error in
        if let error { self?.fail(error) } else { self?.stop() }
      })
    {
      fail(error)
      return
    }
    capture = microphone
    id += 1
    state = .recording
    begin_audio(id)
    detail = "⌃⌥Space to finish · \(AudioCapture.minutes) min maximum"
    draw()
  }
  func stop() {
    if let issue = capture?.captureIssue() {
      fail(issue)
      return
    }
    stopped = clock()
    state = .finishing
    capture?.stop()
    capture = nil
    destination = Destination(failure: &pasteIssue)
    finish_audio()
    detail = "Finishing transcription"
    draw()
  }
  @objc func cancel() {
    guard state == .recording else { return }
    id += 1
    capture?.stop()
    capture = nil
    cancel_audio()
    state = backend == "Loading" ? .loading : .ready
    detail = "Cancelled"
    draw()
  }
  func fail(_ message: String) {
    cancel()
    destination = nil
    state = .error
    detail = message
    draw()
  }
}
