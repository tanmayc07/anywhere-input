import Cocoa

func copyTranscript(_ text: String, to board: NSPasteboard = .general) -> Bool {
  board.clearContents()
  return board.setString(text, forType: .string)
}

func snapshot(_ board: NSPasteboard) -> [NSPasteboardItem]? {
  var items = [NSPasteboardItem]()
  for original in board.pasteboardItems ?? [] {
    let copy = NSPasteboardItem()
    for type in original.types {
      guard let data = original.data(forType: type), copy.setData(data, forType: type) else {
        return nil
      }
    }
    items.append(copy)
  }
  return items
}

func restore(_ board: NSPasteboard, _ count: Int, _ old: [NSPasteboardItem]) {
  guard board.changeCount == count else { return }
  board.clearContents()
  if !old.isEmpty { board.writeObjects(old) }
}

func paste(_ text: String, into target: Destination) -> Bool {
  let board = NSPasteboard.general
  let before = board.changeCount
  guard target.valid(), let old = snapshot(board),
    let down = CGEvent(keyboardEventSource: nil, virtualKey: 9, keyDown: true),
    let up = CGEvent(keyboardEventSource: nil, virtualKey: 9, keyDown: false),
    target.valid(), board.changeCount == before
  else { return false }
  let count = board.clearContents()
  guard board.setString(text, forType: .string), target.valid(), board.changeCount == count else {
    restore(board, count, old)
    return false
  }
  down.flags = .maskCommand
  up.flags = .maskCommand
  down.postToPid(target.pid)
  up.postToPid(target.pid)
  DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { restore(board, count, old) }
  return true
}
