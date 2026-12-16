import XCTest
@testable import Replcat

final class GitVCSUnitTests: XCTestCase {
  func testRepositoryLifecycleAndStatus() throws {
    let repository = try TemporaryGitRepository()
    XCTAssertTrue(GitCommandRunner.isInsideWorkTree(at: repository.url))
    XCTAssertFalse(GitCommandRunner.hasCommits(at: repository.url))
    XCTAssertEqual(GitCommandRunner.changedFileCount(at: repository.url), 0)
    XCTAssertEqual(GitCommandRunner.remoteSyncState(at: repository.url), .noRemote)

    try repository.write(Data("hello".utf8), at: "nested/file.txt")
    XCTAssertTrue(try GitCommandRunner.hasStagedOrUnstagedChanges(at: repository.url))
    XCTAssertEqual(GitCommandRunner.changedFileCount(at: repository.url), 1)
    try repository.commit(message: "Initial")

    XCTAssertTrue(GitCommandRunner.hasCommits(at: repository.url))
    XCTAssertFalse(try GitCommandRunner.hasStagedOrUnstagedChanges(at: repository.url))
    XCTAssertNotNil(GitCommandRunner.currentBranch(at: repository.url))
    XCTAssertEqual(GitCommandRunner.log(at: repository.url, limit: 1).first?.subject, "Initial")
  }

  func testFileContentsPreservesBinaryAndLargeData() throws {
    let repository = try TemporaryGitRepository()
    var bytes = Data(repeating: 0xA5, count: 128 * 1024)
    bytes[0] = 0
    bytes[1] = 0xFF
    try repository.write(bytes, at: "assets/blob.bin")
    try repository.commit(message: "Binary fixture")

    let contents = try XCTUnwrap(GitCommandRunner.fileContents(at: repository.url, revision: "HEAD", path: "assets/blob.bin"))
    XCTAssertEqual(contents, bytes)
    XCTAssertNil(GitCommandRunner.fileContents(at: repository.url, revision: "HEAD", path: "missing.bin"))
  }

  func testTrackedFilesAndRemoteConfiguration() throws {
    let repository = try TemporaryGitRepository()
    try repository.write(Data("one".utf8), at: "one.txt")
    try repository.write(Data("two".utf8), at: "nested/two.txt")
    try repository.commit()

    XCTAssertEqual(try GitCommandRunner.listTrackedFiles(at: repository.url, revision: "HEAD", under: "nested"), ["nested/two.txt"])
    XCTAssertNil(GitCommandRunner.remoteURL(at: repository.url))
    try GitCommandRunner.setRemoteOrigin(at: repository.url, url: "https://example.invalid/replcat.git")
    XCTAssertEqual(GitCommandRunner.remoteURL(at: repository.url), "https://example.invalid/replcat.git")
    try GitCommandRunner.setRemoteOrigin(at: repository.url, url: "https://example.invalid/updated.git")
    XCTAssertEqual(GitCommandRunner.remoteURL(at: repository.url), "https://example.invalid/updated.git")
    try GitCommandRunner.removeRemoteOrigin(at: repository.url)
    XCTAssertNil(GitCommandRunner.remoteURL(at: repository.url))
  }

  func testRepositoryStatusReportsDirtyAndCleanStates() throws {
    let repository = try TemporaryGitRepository()
    let initial = GitCommandRunner.repositoryStatus(rootURL: repository.url)
    XCTAssertTrue(initial.isGitRepository)
    XCTAssertFalse(initial.hasCommits)
    XCTAssertFalse(initial.isDirty)

    try repository.write(Data("draft".utf8), at: "draft.txt")
    let dirty = GitCommandRunner.repositoryStatus(rootURL: repository.url)
    XCTAssertTrue(dirty.isDirty)
    XCTAssertEqual(dirty.changedFileCount, 1)
  }

  func testNonRepositoryOperationsReturnSafeResults() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }

    XCTAssertFalse(GitCommandRunner.isInsideWorkTree(at: directory))
    XCTAssertFalse(GitCommandRunner.hasCommits(at: directory))
    XCTAssertNil(GitCommandRunner.currentBranch(at: directory))
    XCTAssertEqual(GitCommandRunner.changedFileCount(at: directory), 0)
    XCTAssertTrue(GitCommandRunner.log(at: directory).isEmpty)
    XCTAssertEqual(GitCommandRunner.remoteSyncState(at: directory), .noRemote)
    XCTAssertNil(GitCommandRunner.fileContents(at: directory, revision: "HEAD", path: "file"))
  }
}
