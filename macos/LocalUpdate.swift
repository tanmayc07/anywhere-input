import Foundation
import Security

func localBuild(_ url: URL) throws -> Int {
  let data = try Data(contentsOf: url.appendingPathComponent("Contents/Info.plist"))
  let info = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
  guard info?["CFBundleIdentifier"] as? String == "local.anywhere-input",
        info?["CFBundleExecutable"] as? String == "anywhere-input",
        let build = info?["CFBundleVersion"] as? String, let version = Int(build)
  else { throw CocoaError(.fileReadCorruptFile) }
  return version
}

func installBuild(_ source: URL, _ version: Int, at destination: URL) throws {
  let files = FileManager.default
  let temp = try files.url(for: .itemReplacementDirectory, in: .userDomainMask,
                           appropriateFor: destination, create: true)
  defer { try? files.removeItem(at: temp) }
  let staged = temp.appendingPathComponent("anywhere-input.app")
  try files.copyItem(at: source, to: staged)
  var code: SecStaticCode?
  guard try localBuild(staged) == version,
        try staged.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == false,
        SecStaticCodeCreateWithPath(staged as CFURL, [], &code) == errSecSuccess,
        let code, SecStaticCodeCheckValidity(code, [], nil) == errSecSuccess
  else { throw CocoaError(.fileReadCorruptFile) }
  guard renamex_np(staged.path, destination.path, UInt32(RENAME_SWAP)) == 0 else {
    throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
  }
}
