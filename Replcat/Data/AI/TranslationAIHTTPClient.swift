//
//  TranslationAIHTTPClient.swift
//  Replcat
//

import Foundation

enum TranslationAIHTTPClient {
  static func data(
    for request: URLRequest,
    provider: ReplcatTranslationAIPreferences.Provider,
    session: URLSession = .shared
  ) async throws -> Data {
    let providerName = provider.displayName
    if let url = request.url {
      try TranslationAIOutboundURLPolicy.validate(url, for: provider)
    }
    do {
      let (data, response) = try await session.data(for: request)
      guard let http = response as? HTTPURLResponse else {
        throw TranslationAIError.decodingFailed(providerName)
      }
      guard (200 ... 299).contains(http.statusCode) else {
        let body = String(data: data, encoding: .utf8) ?? ""
        throw TranslationAIError.httpStatus(
          http.statusCode,
          body: TranslationAIResponseSanitizer.sanitizeHTTPBody(body),
          providerName: providerName
        )
      }
      return data
    } catch let error as TranslationAIError {
      throw error
    } catch {
      throw TranslationAIError.transport(error, providerName: providerName)
    }
  }
}