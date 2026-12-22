import AmikaCore
import Foundation

// docs/briefs/errands.md step 6: a quick fact from Wikipedia's REST API (free, no account, no key). What leaves the
// phone: the words looked up, and a User-Agent naming only the app (HandsFacts.userAgent). No location, no memory, no
// identifier of theirs; an ephemeral session keeps no cookies or cache. The page text is data: AmikaCore cuts and
// screens it (HandsFacts.line) before she says it as "Wikipedia says…".

@MainActor
enum PhoneFacts {
    static let timeout: TimeInterval = 8
    private static let session = URLSession(configuration: .ephemeral)

    /// The lead's review, SHOULD 2: an answer or a refusal, and the page's words marked as fetched.
    static func result(_ ask: FactAsk) async -> HandsErrandResult { HandsFacts.result(await line(ask)) }

    static func line(_ ask: FactAsk) async -> String {
        guard let search = HandsFacts.searchURL(ask) else { return HandsFacts.unavailable }
        switch await fetch(search) {
        case .failed: return HandsFacts.unavailable
        case .missing: return HandsFacts.line(ask, summary: nil)
        case .ok(let found):
            guard let key = HandsFacts.pageKey(found) else { return HandsFacts.line(ask, summary: nil) }
            guard let page = HandsFacts.summaryURL(key: key) else { return HandsFacts.unavailable }
            switch await fetch(page) {
            case .failed: return HandsFacts.unavailable
            case .missing: return HandsFacts.line(ask, summary: nil)
            case .ok(let summary): return HandsFacts.line(ask, summary: summary)
            }
        }
    }

    private enum Fetched { case ok(Data), missing, failed }

    private static func fetch(_ url: URL) async -> Fetched {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        request.setValue(HandsFacts.userAgent, forHTTPHeaderField: "User-Agent")
        request.httpShouldHandleCookies = false
        let asked = request
        let answer = await Deadline.value(within: AwaitBound.web) { @MainActor () async -> Handed<(Data, URLResponse)>? in
            (try? await session.data(for: asked)).map { Handed($0) }
        }
        guard let (data, response) = answer?.value,
              let status = (response as? HTTPURLResponse)?.statusCode else { return .failed }
        if status == 404 { return .missing }
        return status == 200 ? .ok(data) : .failed
    }
}
