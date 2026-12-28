import Cocoa

func runChecks() {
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
