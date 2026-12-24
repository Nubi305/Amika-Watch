import AmikaCore
import CoreLocation
import Foundation
import MapKit

// docs/briefs/errands.md step 4: places near them and how long to get somewhere, from Apple's MapKit on the iPhone
// (no account, no key). It needs the location, and only once iOS allows it (LocationOnce, DayContextRelay.swift: one
// reduced-accuracy fix). MapKit sends Apple the words looked for and the area searched, as Apple Maps does; nothing
// else of theirs. She reads names, distances and times; she never starts navigation or opens Maps by herself.
// Her line is built in AmikaCore (HandsPlaces.nearLine, routeLine), names screened there.

@MainActor
enum PhonePlaces {
    private static var locator: LocationOnce?

    /// The lead's review, SHOULD 2: an answer or a refusal, and Maps' names marked as fetched.
    static func result(_ ask: PlaceAsk) async -> HandsErrandResult { HandsPlaces.result(await line(ask)) }

    /// What Maps gave. `line` says it; the checkup's rows read it (PhoneHandsDevice).
    enum Answer {
        case near([PlaceFound])
        /// The nearest place by that name, and the way there; `why`: what stopped the travel time.
        case route(place: String, seconds: TimeInterval?, meters: Double?, why: HandsFailure?)
    }

    /// Her line for the ask: what Maps found, or one plain sentence on why there is nothing.
    static func line(_ ask: PlaceAsk) async -> String {
        let metric = Locale.current.measurementSystem != .us
        do {
            switch try await answer(ask) {
            case .near(let found): return HandsPlaces.nearLine(ask, found: found, metric: metric)
            case .route(let place, let seconds, let meters, _):
                return HandsPlaces.routeLine(ask, place: place, seconds: seconds, meters: meters, metric: metric)
            }
        } catch HandsFailure.refused {
            return HandsPlaces.locationDenied
        } catch HandsFailure.noFix {
            return HandsPlaces.noLocation
        } catch HandsFailure.nothingFound {
            return ask.kind == .near ? HandsPlaces.nearLine(ask, found: [], metric: metric)
                : HandsPlaces.routeLine(ask, place: nil, seconds: nil, meters: nil, metric: metric)
        } catch {
            return HandsPlaces.unavailable
        }
    }

    /// Maps' answer to the ask, or a HandsFailure: `refused` (no location allowed), `noFix`, `nothingFound`, `noAnswer`
    /// (review-62: none in time), or MapKit's own error.
    static func answer(_ ask: PlaceAsk) async throws -> Answer {
        let finder = locator ?? LocationOnce()
        locator = finder
        if finder.denied { throw HandsFailure.refused }
        guard let fix = await finder.fix() else {
            throw finder.denied ? HandsFailure.refused : HandsFailure.noFix
        }
        let here = CLLocation(latitude: fix.0, longitude: fix.1)
        func meters(_ item: MKMapItem) -> Double {
            here.distance(from: item.location)  // iOS 26: MKMapItem.location (MKPlacemark is deprecated)
        }
        func around(_ radius: Double) -> MKCoordinateRegion {
            MKCoordinateRegion(center: here.coordinate, latitudinalMeters: radius * 2, longitudinalMeters: radius * 2)
        }
        let region = around(ask.kind == .near ? HandsPlaces.nearMeters : HandsPlaces.routeMeters)
        switch ask.kind {
        case .near:
            return .near(try await search(ask.what, .pointOfInterest, in: region).map { PlaceFound(name: $0.name ?? "", meters: meters($0)) })
        case .route:
            // The nearest place by that name ("the airport": the closest airport). Over the whole reach Maps may give none
            // where there are some near them, with addresses in the search or without (Compiles 51562499848, 51585095433:
            // a "coffee" near them, and no way to one). So the search the near ask makes comes before "nothing".
            func nearest(_ types: MKLocalSearch.ResultType, in area: MKCoordinateRegion) async throws -> MKMapItem? {
                do {
                    return try await search(ask.what, types, in: area).filter { meters($0) <= HandsPlaces.routeMeters }
                        .min { meters($0) < meters($1) }
                } catch HandsFailure.nothingFound { return nil }
            }
            var found = try await nearest([.pointOfInterest, .address], in: region)
            if found == nil { found = try await nearest(.pointOfInterest, in: around(HandsPlaces.nearMeters)) }
            guard let target = found else { throw HandsFailure.nothingFound }
            return await route(ask, from: here, to: target)
        }
    }

    /// One Maps search, bounded.
    private static func search(_ what: String, _ types: MKLocalSearch.ResultType, in region: MKCoordinateRegion) async throws -> [MKMapItem] {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = what
        request.resultTypes = types
        request.region = region
        let asked = Handed(request)
        let answer = await Deadline.value(within: AwaitBound.maps) { @MainActor () async -> Handed<Result<[MKMapItem], any Error>>? in
            do { return Handed(.success(try await MKLocalSearch(request: asked.value).start().mapItems)) } catch { return Handed(.failure(error)) }
        }
        switch answer?.value {
        case nil: throw HandsFailure.noAnswer
        case .success(let found)?: return found
        case .failure(let error)?:
            // MapKit's "no results" is an error too: say nothing was found rather than that Maps failed.
            if (error as? MKError)?.code == .placemarkNotFound { throw HandsFailure.nothingFound }
            throw HandsFailure(error)
        }
    }

    /// The travel time to a place Maps found, bounded.
    private static func route(_ ask: PlaceAsk, from here: CLLocation, to target: MKMapItem) async -> Answer {
        let directions = MKDirections.Request()
        directions.source = MKMapItem(location: here, address: nil)  // the same reduced fix
        directions.destination = target
        directions.transportType = ask.walking ? .walking : .automobile
        let route = Handed(directions)
        let eta = await Deadline.value(within: AwaitBound.travelTime) { @MainActor () async -> Handed<Result<MKDirections.ETAResponse, any Error>>? in
            do { return Handed(.success(try await MKDirections(request: route.value).calculateETA())) } catch { return Handed(.failure(error)) }
        }
        let place = target.name ?? ask.what
        switch eta?.value {
        case .success(let found)?: return .route(place: place, seconds: found.expectedTravelTime, meters: found.distance, why: nil)
        case .failure(let error)?: return .route(place: place, seconds: nil, meters: nil, why: HandsFailure(error))
        case nil: return .route(place: place, seconds: nil, meters: nil, why: .noAnswer)
        }
    }
}
