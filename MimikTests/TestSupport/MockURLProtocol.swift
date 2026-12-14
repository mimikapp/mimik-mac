import Foundation

final class MockURLProtocol: URLProtocol {
  struct Response {
    let statusCode: Int
    let headers: [String: String]
    let body: Data

    init(statusCode: Int = 200, headers: [String: String] = ["Content-Type": "application/json"], body: Data = Data()) {
      self.statusCode = statusCode
      self.headers = headers
      self.body = body
    }
  }

  static var handler: ((URLRequest) throws -> Response)?

  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

  override func startLoading() {
    do {
      guard let handler = Self.handler else { throw URLError(.resourceUnavailable) }
      let response = try handler(request)
      let httpResponse = HTTPURLResponse(
        url: request.url!,
        statusCode: response.statusCode,
        httpVersion: nil,
        headerFields: response.headers
      )!
      client?.urlProtocol(self, didReceive: httpResponse, cacheStoragePolicy: .notAllowed)
      client?.urlProtocol(self, didLoad: response.body)
      client?.urlProtocolDidFinishLoading(self)
    } catch {
      client?.urlProtocol(self, didFailWithError: error)
    }
  }

  override func stopLoading() {}

  static func reset() { handler = nil }
}
