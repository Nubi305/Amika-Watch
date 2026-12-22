import AmikaCore
import Foundation

// docs/briefs/errands.md step 3: the weather they asked for, asked of Open-Meteo by the iPhone itself (free, no
// account, no key). What leaves the phone: the location, rounded to about 1 km (HandsWeather.url), and only after iOS
// allows it (LocationOnce, DayContextRelay.swift: one reduced-accuracy fix, given up after 15 s). Nothing else: no
// words of theirs, no memory, no identifier. A denied permission gets one plain line, never a second prompt.
// Her line is built in AmikaCore (HandsWeather.line) from the forecast's numbers and codes only.

@MainActor
enum PhoneWeather {
    /// Open-Meteo answers in well under a second; past this she says it could not be reached.
    static let timeout: TimeInterval = 8

    private static var locator: LocationOnce?
    /// No cookies, no cache, no stored credentials: nothing of a past ask rides on the next.
    private static let session = URLSession(configuration: .ephemeral)

    /// The lead's review, SHOULD 2: an answer or a refusal, and the forecast's words marked as fetched.
    static func result(_ ask: WeatherAsk) async -> HandsErrandResult { HandsWeather.result(await line(ask)) }

    /// Her line for the ask: the forecast, or one plain sentence on why there is none.
    static func line(_ ask: WeatherAsk) async -> String {
        let finder = locator ?? LocationOnce()
        locator = finder
        if finder.denied { return HandsWeather.locationDenied }
        guard let fix = await finder.fix() else {
            return finder.denied ? HandsWeather.locationDenied : HandsWeather.noLocation
        }
        let fahrenheit = Locale.current.measurementSystem == .us
        guard let url = HandsWeather.url(latitude: fix.0, longitude: fix.1, fahrenheit: fahrenheit) else {
            return HandsWeather.unavailable
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        request.httpShouldHandleCookies = false
        let asked = request
        let answer = await Deadline.value(within: AwaitBound.web) { @MainActor () async -> Handed<(Data, URLResponse)>? in
            (try? await session.data(for: asked)).map { Handed($0) }
        }
        guard let (data, response) = answer?.value, (response as? HTTPURLResponse)?.statusCode == 200 else { return HandsWeather.unavailable }
        return HandsWeather.line(ask, forecast: data)
    }
}
