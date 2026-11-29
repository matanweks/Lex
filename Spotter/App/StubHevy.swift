import Foundation
import SpotterCore

/// For the simulator: launch with -SpotterStubHevy YES and Spotter talks to a pretend Hevy
/// account (SpotterCore's SampleData) instead of api.hevyapp.com. Nothing reaches a real account.
enum StubHevy {
    static var isOn: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "SpotterStubHevy")
        #else
        false
        #endif
    }

    nonisolated(unsafe) static let server = HevyStub()

    static func session() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        return URLSession(configuration: config)
    }

    /// What was posted to the pretend Hevy, newest last (for checking the upload in the simulator).
    static func postedBodies() -> [String] {
        server.posted.map { String(decoding: $0, as: UTF8.self) }
    }
}

final class StubURLProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { request.url?.host == "api.hevyapp.com" }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        var body = request.httpBody
        if body == nil, let stream = request.httpBodyStream {
            stream.open()
            var data = Data()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable {
                let n = stream.read(&buffer, maxLength: buffer.count)
                if n <= 0 { break }
                data.append(buffer, count: n)
            }
            stream.close()
            body = data
        }
        let (status, data) = StubHevy.server.respond(method: request.httpMethod ?? "GET", url: request.url!,
                                                     apiKey: request.value(forHTTPHeaderField: "api-key"), body: body)
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
