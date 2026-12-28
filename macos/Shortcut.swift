import Carbon

final class Shortcut {
  private var hotkey: EventHotKeyRef?
  private let installed: Bool
  var registered: Bool { hotkey != nil }
  init() {
    var event = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    let result = InstallEventHandler(
      GetApplicationEventTarget(),
      { _, _, _ in
        controller.toggle()
        return noErr
      }, 1, &event, nil, nil)
    installed = result == noErr

  }
  func unregister() {
    if let hotkey { UnregisterEventHotKey(hotkey) }
    hotkey = nil
  }
  func register() {
    if installed && hotkey == nil {
      let code = RegisterEventHotKey(
        UInt32(kVK_Space), UInt32(controlKey | optionKey),
        EventHotKeyID(signature: 0x414E_5949, id: 1), GetApplicationEventTarget(), 0, &hotkey)
      if code != noErr { hotkey = nil }
    }
  }
}
