import ChessmirrorKit
import Foundation
import Testing

/// Answers requests to `stub.invalid` from the path alone, in-process: the real fetcher's
/// `URLSession.shared` call goes through it, so what the fetcher makes of each answer is tested
/// without a network. Every other host is left to the system, so nothing else is intercepted.
private final class StubAnswers: URLProtocol, @unchecked Sendable {
    static let host = "stub.invalid"
    static let registered: Void = { URLProtocol.registerClass(StubAnswers.self) }()

    override class func canInit(with request: URLRequest) -> Bool {
        request.url?.host == host
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let client, let url = request.url else { return }
        func answer(_ status: Int, _ body: Data) {
            let response = HTTPURLResponse(
                url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: nil)!
            client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client.urlProtocol(self, didLoad: body)
            client.urlProtocolDidFinishLoading(self)
        }
        switch url.path {
        case "/ok": answer(200, Data("1. e4 e5 *".utf8))
        case "/forbidden": answer(403, Data())
        case "/binary": answer(200, Data([0xFF, 0xFE, 0xC3]))
        case "/plain":
            let response = URLResponse(
                url: url, mimeType: "text/plain", expectedContentLength: 0, textEncodingName: nil)
            client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client.urlProtocolDidFinishLoading(self)
        default: client.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
        }
    }

    override func stopLoading() {}
}

private func fetchResult(_ path: String) async -> Result<String, PGNImport.Error> {
    _ = StubAnswers.registered
    let url = URL(string: "https://\(StubAnswers.host)\(path)")!
    do {
        return .success(try await URLSessionPGNFetcher().fetch(url))
    } catch let error as PGNImport.Error {
        return .failure(error)
    } catch {
        Issue.record("not a PGNImport.Error: \(error)")
        return .failure(.network("?"))
    }
}

@Suite struct URLSessionPGNFetcherTests {
    @Test func aSuccessfulDownloadIsItsText() async {
        #expect(await fetchResult("/ok") == .success("1. e4 e5 *"))
    }

    @Test func aRefusedStatusIsTheStatusStory() async {
        #expect(await fetchResult("/forbidden") == .failure(.http(403)))
    }

    @Test func aDownloadThatIsNotUTF8WasNeverAPGN() async {
        #expect(await fetchResult("/binary") == .failure(.notPGN))
    }

    @Test func anAnswerThatIsNotHTTPIsANetworkFailure() async {
        #expect(await fetchResult("/plain") == .failure(.network(localized("import.network.notHTTP"))))
    }

    @Test func aFailedRequestIsANetworkFailure() async {
        guard case .failure(.network(let message)) = await fetchResult("/unreachable") else {
            Issue.record("expected a network failure")
            return
        }
        #expect(message != localized("import.network.notHTTP"))
    }
}
