import AmikaCore
import CoreLocation
import Foundation
import MapKit

// docs/briefs/errands.md step 4: places near them and how long to get somewhere, from Apple's MapKit on the iPhone
// (no account, no key). It needs the location, and only once iOS allows it (LocationOnce, DayContextRelay.swift: one
// reduced-accuracy fix). MapKit sends Apple the words looked for and the area searched, as Apple Maps does; nothing
// else of theirs. She reads names, distances and times; Maps opens only on their tap of the Open in Maps button her
// answer carries (PhoneReach.offer, ReachButtonRow): reach step 3.
// Her line is built in AmikaCore (HandsPlaces.nearLine, routeLine), names screened there.

@MainActor
enum PhonePlaces {
    private static var locator: LocationOnce?

    /// The lead's review, SHOULD 2: an answer or a refusal, and Maps' names marked as fetched.
    static func result(_ ask: PlaceAsk) async -> HandsErrandResult {
        let line = await line(ask)
        // reach step 3: location not allowed is said as that, with the switch one tap away
        return line == HandsPlaces.locationDenied ? PhoneReach.shared.locationOff() : HandsPlaces.result(line)
    }

    /// Her line for the ask: what Maps found, or one plain sentence on why there is nothing.
    static func line(_ ask: PlaceAsk) async -> String {
        let finder = locator ?? LocationOnce()
        locator = finder
        if finder.denied { return HandsPlaces.locationDenied }
        guard let fix = await finder.fix() else {
            return finder.denied ? HandsPlaces.locationDenied : HandsPlaces.noLocation
        }
        let here = CLLocation(latitude: fix.0, longitude: fix.1)
        let metric = Locale.current.measurementSystem != .us
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = ask.what
        request.resultTypes = .pointOfInterest
        let radius = ask.kind == .near ? HandsPlaces.nearMeters : HandsPlaces.routeMeters
        request.region = MKCoordinateRegion(center: here.coordinate, latitudinalMeters: radius * 2, longitudinalMeters: radius * 2)
        if ask.kind == .route { request.resultTypes = [.pointOfInterest, .address] }
        let items: [MKMapItem]
        let asked = Handed(request)
        let answer = await Deadline.value(within: AwaitBound.maps) { @MainActor () async -> Handed<Result<[MKMapItem], any Error>>? in
            do { return Handed(.success(try await MKLocalSearch(request: asked.value).start().mapItems)) } catch { return Handed(.failure(error)) }
        }
        switch answer?.value {
        case nil: return HandsPlaces.unavailable  // review-62: no answer in time
        case .success(let found)?: items = found
        case .failure(let error)?:
            // MapKit's "no results" is an error too: say nothing was found rather than that Maps failed.
            if (error as? MKError)?.code == .placemarkNotFound {
                return ask.kind == .near ? HandsPlaces.nearLine(ask, found: [], metric: metric)
                    : HandsPlaces.routeLine(ask, place: nil, seconds: nil, meters: nil, metric: metric)
            }
            return HandsPlaces.unavailable
        }
        func meters(_ item: MKMapItem) -> Double {
            here.distance(from: item.location)  // iOS 26: MKMapItem.location (MKPlacemark is deprecated)
        }
        switch ask.kind {
        case .near:
            let found = items.map { PlaceFound(name: $0.name ?? "", meters: meters($0)) }
            // reach: "take me there" is the nearest one she just named
            if let first = items.filter({ meters($0) <= HandsPlaces.nearMeters }).min(by: { meters($0) < meters($1) }) {
                let name = Reach.placeName(first.name, or: ask.what)
                PhoneReach.shared.desk.found(ReachDesk.Place(name: name, latitude: first.location.coordinate.latitude,
                                                             longitude: first.location.coordinate.longitude, at: Date()))
                PhoneReach.shared.offer(.maps(name: name, latitude: first.location.coordinate.latitude, longitude: first.location.coordinate.longitude, mode: .drive))
            }
            return HandsPlaces.nearLine(ask, found: found, metric: metric)
        case .route:
            // The nearest place by that name ("the airport": the closest airport).
            guard let target = items.filter({ meters($0) <= HandsPlaces.routeMeters }).min(by: { meters($0) < meters($1) }) else {
                return HandsPlaces.routeLine(ask, place: nil, seconds: nil, meters: nil, metric: metric)
            }
            let name = Reach.placeName(target.name, or: ask.what)
            PhoneReach.shared.desk.found(ReachDesk.Place(name: name, latitude: target.location.coordinate.latitude,
                                                         longitude: target.location.coordinate.longitude, at: Date()))  // reach: "take me there"
            PhoneReach.shared.offer(.maps(name: name, latitude: target.location.coordinate.latitude, longitude: target.location.coordinate.longitude,
                                          mode: ask.walking ? .walk : .drive))
            let directions = MKDirections.Request()
            directions.source = MKMapItem(location: here, address: nil)  // the same reduced fix
            directions.destination = target
            directions.transportType = ask.walking ? .walking : .automobile
            let route = Handed(directions)
            let eta = await Deadline.value(within: AwaitBound.travelTime) { @MainActor () async -> Handed<MKDirections.ETAResponse>? in
                (try? await MKDirections(request: route.value).calculateETA()).map { Handed($0) }
            }?.value
            return HandsPlaces.routeLine(ask, place: target.name ?? ask.what, seconds: eta?.expectedTravelTime,
                                         meters: eta?.distance, metric: metric)
        }
    }
}
