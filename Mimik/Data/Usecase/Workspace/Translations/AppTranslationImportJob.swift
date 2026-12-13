import Foundation

struct AppTranslationImportProgress: Sendable, Equatable {
  let processed: Int
  let total: Int?
  var fractionCompleted: Double? {
    guard let total, total > 0 else { return nil }
    return Double(processed) / Double(total)
  }
}

enum AppTranslationImportJobError: LocalizedError {
  case cancelled
  case stagingUnavailable

  var errorDescription: String? {
    switch self {
    case .cancelled: return "The translation import was cancelled."
    case .stagingUnavailable: return "The translation import staging store is unavailable."
    }
  }
}
