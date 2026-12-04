#if DEBUG
import Foundation
import ScheduleCore

final class FixtureTransport: URLProtocol {
    private static let data = ProcessInfo.processInfo.environment["SCHEDULE_TEST_HTML"].flatMap {
        Data(base64Encoded: $0)
    }
    static let source: RsreuSource? = {
        guard data != nil else { return nil }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FixtureTransport.self]
        return RsreuSource(session: URLSession(configuration: configuration))
    }()
    static let date = ISO8601DateFormatter().date(from: "2026-11-29T21:00:00Z")!
    static let defaults = UserDefaults(suiteName: "schedule-ui-tests.\(UUID())")!
    static let cache = ScheduleCache(file: FileManager.default.temporaryDirectory
        .appendingPathComponent("schedule-ui-tests.\(UUID()).json"))

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url, let fixture = Self.data,
              let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil,
                                             headerFields: ["Content-Type": "text/html; charset=utf-8"]) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: fixture)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
#endif
