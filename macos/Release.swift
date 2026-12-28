import Foundation
import CryptoKit

struct Release: Decodable {
  struct Asset: Decodable {
    let name: String
    let digest: String?
  }
  let tag_name: String
  let assets: [Asset]
  static let page = "https://github.com/tanmayc07/anywhere-input/releases"
  static let current = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""

  enum Failure: String, LocalizedError {
    case unavailable = "GitHub could not provide the release. Try again later."
    case invalid = "The release version or app is invalid."
    case damaged = "The update failed verification. The installed app was left unchanged."
    var errorDescription: String? { rawValue }
  }

  static func version(_ tag: String) throws -> [Int] {
    let parts = tag.dropFirst(tag.hasPrefix("v") ? 1 : 0).split(separator: ".", omittingEmptySubsequences: false)
    guard parts.count == 3 else { throw Failure.invalid }
    return try parts.map {
      guard let n = Int($0), String(n) == $0, n >= 0 else { throw Failure.invalid }
      return n
    }
  }

  static func latest() async throws -> Release? {
    let url = URL(string: "https://api.github.com/repos/tanmayc07/anywhere-input/releases/latest")!
    let (data, response) = try await URLSession.shared.data(for: URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData))
    let status = (response as? HTTPURLResponse)?.statusCode
    if status == 404 { return nil }
    guard status == 200 else { throw Failure.unavailable }
    return try JSONDecoder().decode(Release.self, from: data)
  }

  func download(into directory: URL, digest: String) async throws -> URL {
    _ = try Self.version(tag_name)
    let url = URL(string: "\(Self.page)/download/\(tag_name)/anywhere-input.zip")!
    let (file, response) = try await URLSession.shared.download(from: url)
    guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw Failure.unavailable }
    return try unpack(file, into: directory, digest: digest)
  }

  func unpack(_ file: URL, into directory: URL, digest: String) throws -> URL {
    let expected = try Self.version(tag_name)
    let hash = SHA256.hash(data: try Data(contentsOf: file, options: .mappedIfSafe))
    guard digest == "sha256:" + hash.map({ String(format: "%02x", $0) }).joined() else {
      throw Failure.damaged
    }
    let unzip = Process()
    unzip.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
    unzip.arguments = ["-x", "-k", file.path, directory.path]
    try unzip.run()
    unzip.waitUntilExit()
    let app = directory.appendingPathComponent("anywhere-input.app")
    guard unzip.terminationStatus == 0,
          let version = Bundle(url: app)?.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
          try Self.version(version) == expected else { throw Failure.invalid }
    return app
  }
}
