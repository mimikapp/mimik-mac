import Foundation

final class TestDefaults {
  let suiteName: String
  let defaults: UserDefaults

  init() {
    suiteName = "ReplcatTests.\(UUID().uuidString)"
    defaults = UserDefaults(suiteName: suiteName)!
  }

  deinit {
    defaults.removePersistentDomain(forName: suiteName)
  }
}
