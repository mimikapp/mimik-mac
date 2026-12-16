import Foundation

final class TemporaryGitRepository {
  let url: URL

  init() throws {
    url = FileManager.default.temporaryDirectory
      .appendingPathComponent("ReplcatTests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    try run(["init"])
  }

  deinit {
    try? FileManager.default.removeItem(at: url)
  }

  @discardableResult
  func run(_ arguments: [String]) throws -> String {
    let process = Process()
    let output = Pipe()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
    process.currentDirectoryURL = url
    process.arguments = arguments
    process.standardOutput = output
    process.standardError = output
    try process.run()
    process.waitUntilExit()
    let data = output.fileHandleForReading.readDataToEndOfFile()
    let text = String(data: data, encoding: .utf8) ?? ""
    guard process.terminationStatus == 0 else {
      throw NSError(domain: "TemporaryGitRepository", code: Int(process.terminationStatus), userInfo: [NSLocalizedDescriptionKey: text])
    }
    return text
  }

  func write(_ data: Data, at relativePath: String) throws {
    let fileURL = url.appendingPathComponent(relativePath)
    try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
    try data.write(to: fileURL)
  }

  func commit(message: String = "test") throws {
    try run(["config", "user.email", "tests@example.com"])
    try run(["config", "user.name", "Replcat Tests"])
    try run(["add", "-A"])
    try run(["commit", "-m", message])
  }
}
