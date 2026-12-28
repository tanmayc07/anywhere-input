import Cocoa

func canControl(_ target: NSRunningApplication?) -> Bool {
  guard let id = target?.bundleIdentifier else { return false }
  return accessAllowed(id)
}

func accessAllowed(_ id: String) -> Bool {
  let options: [String: Any] = [
    kAXTrustedCheckOptionTargetBundleIdentifier as String: id
  ]
  return AXIsProcessTrustedWithOptions(options as CFDictionary)
}

private func attribute(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
  var value: CFTypeRef?
  guard AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success else {
    return nil
  }
  return value
}

func sameFocus(_ original: AXUIElement, _ current: CFTypeRef?, _ changed: Bool) -> Bool {
  guard !changed, let current else { return false }
  return CFEqual(original, current)
}

final class Destination {
  let pid: pid_t
  let app: AXUIElement
  let field: AXUIElement
  private var observer: AXObserver?
  private var activation: NSObjectProtocol?
  var changed = false

  init?(failure: inout String) {
    failure = "No frontmost app detected."
    guard let front = NSWorkspace.shared.frontmostApplication else { return nil }
    failure = "Accessibility unavailable for " + (front.localizedName ?? "this app") + "."
    guard canControl(front) else { return nil }
    failure = "Cannot identify the focused field."
    pid = front.processIdentifier
    app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.15)
    guard let item = attribute(app, kAXFocusedUIElementAttribute),
      CFGetTypeID(item) == AXUIElementGetTypeID()
    else { return nil }
    field = item as! AXUIElement
    failure = "Focused field is protected or lacks text selection."
    var writable = DarwinBoolean(false)
    let editable =
      AXUIElementIsAttributeSettable(field, kAXSelectedTextAttribute as CFString, &writable)
      == .success && writable.boolValue
    guard let role = attribute(field, kAXRoleAttribute) as? String,
      editable || ["AXTextField", "AXTextArea", "AXComboBox"].contains(role),
      (attribute(field, kAXSubroleAttribute) as? String) != "AXSecureTextField",
      attribute(field, kAXSelectedTextRangeAttribute) != nil
    else { return nil }
    failure = "This app cannot report focus changes."
    guard
      AXObserverCreate(
        pid,
        { _, _, _, ptr in
          if let ptr { Unmanaged<Destination>.fromOpaque(ptr).takeUnretainedValue().changed = true }
        }, &observer) == .success, let observer
    else { return nil }
    guard
      AXObserverAddNotification(
        observer, app, kAXFocusedUIElementChangedNotification as CFString,
        Unmanaged.passUnretained(self).toOpaque()) == .success
    else { return nil }
    CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
    activation = NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
    ) { [weak self] _ in self?.changed = true }
  }
  deinit {
    if let activation { NSWorkspace.shared.notificationCenter.removeObserver(activation) }
    if let observer {
      CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
    }
  }
  func valid() -> Bool {
    guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
      let now = attribute(app, kAXFocusedUIElementAttribute)
    else { return false }
    return sameFocus(field, now, changed) && attribute(field, kAXSelectedTextRangeAttribute) != nil
  }
}
