import AmikaCore
import CallKit
import CoreLocation
import Foundation
import MapKit
import UIKit
import UserNotifications

// docs/briefs/reach.md step 2: the iPhone's end of the reach asks (AmikaCore Reach.read, ReachDesk): calls and texts
// HandsCompose does not read, reading what the people she answers wrote, her held reply sent on a yes, Maps opened
// with the way there, the parked spot, and one offer after a call. PhoneHands.line runs it ahead of her-messages'
// command, behind the same doors (never an App Intent's turn; a flagged turn is care's; the turn's verdict first).
// Nothing here dials or sends by itself: a call is iOS's own prompt, a text is the message sheet's Send, their Amika
// Send shortcut (She Sends for Me, their choice), or a yes to her question (ReachDesk.take). Asked from the Watch with
// the iPhone not in front, the Watch is handed what to open and asks them there (ReachLinkMessage).
// Step 3 (the lead's ruling, 2026-12-24): nothing here opens Maps or Settings. A places answer leaves a button under
// her line (`offer`, ReachButton) and only their tap on it opens anything (ReachButtonRow; on the Watch, its own row).
// Times and distances are MapKit's (MKDirections.calculateETA, CLLocation.distance); none is hers.

@MainActor
final class PhoneReach {
    static let shared = PhoneReach()

    /// What waits on their next word, and the last place Maps found. Memory only: gone with the app, and Delete All.
    var desk = ReachDesk()
    /// This turn came from the Watch (PhoneHands.line sets it as the turn begins; PhoneCompose reads it).
    var fromWatch = false
    /// The button under her line, by turn (ReachButtonRow reads it). Memory only: gone with the app, and Delete All.
    private(set) var buttons = ReachButtons()
    private var locator: LocationOnce?
    private var pin: ReachFix?

    enum Turn: Equatable {
        case answer(ReachDesk.Answer)
        case ask(ReachAsk)
    }

    /// The reach turn in their words, or nil. Whatever they said, nothing waits on the desk afterwards.
    func reads(_ text: String, now: Date = Date()) -> Turn? {
        if let answer = desk.take(text, now: now) { return .answer(answer) }
        let her = PhoneHerMessages.shared.state.settings
        return Reach.read(text, contacts: her.enabled ? her.contacts : [], now: now, calendar: .current).map(Turn.ask)
    }

    /// The ask a turn would run, for AGENT.md's gate and the care episode (Reach.door); nil for a yes or a no to her
    /// own question about a text (her-messages' own settings rule those).
    static func asked(_ turn: Turn) -> ReachAsk? {
        switch turn {
        case .ask(let ask), .answer(.run(let ask)): ask
        case .answer(.order(let order)): order.kind == .message ? .tell(who: order.to, body: order.body ?? "") : .call(order, also: nil)
        case .answer(.send(let to, let body)): .tell(who: to, body: body)
        case .answer(.sendHeld), .answer(.declined): nil
        }
    }

    var inFront: Bool { UIApplication.shared.applicationState == .active }

    /// Delete All: what waited, the last place, and where they parked.
    func wipe() {
        desk.clear()
        buttons.clear()
        fromWatch = false
        try? FileManager.default.removeItem(at: Self.parkedFile)
        Task {  // an offer after a call, still waiting or shown
            let center = UNUserNotificationCenter.current()
            let waiting = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(CallAfter.idPrefix) }
            let shown = await center.deliveredNotifications().map(\.request.identifier).filter { $0.hasPrefix(CallAfter.idPrefix) }
            center.removePendingNotificationRequests(withIdentifiers: waiting)
            center.removeDeliveredNotifications(withIdentifiers: shown)
        }
    }

    // MARK: the turn

    /// Her line for the turn, or nil: a name that is no contact of theirs ("call the shots"), so it is talk and every
    /// other reader goes on.
    func run(_ turn: Turn, fromWatch: Bool) async -> HandsErrandResult? {
        switch turn {
        case .answer(.declined): return .answered(Reach.notSent)
        case .answer(.order(let order)):
            return order.kind == .message ? await text(order.to, order.body ?? "", fromWatch: fromWatch) : await call(order, also: nil, fromWatch: fromWatch)
        case .answer(.sendHeld(let id, let name)): return await sendHeld(id, name, fromWatch: fromWatch)
        case .answer(.send(let to, let body)): return await text(to, body, fromWatch: fromWatch)
        case .answer(.run(let ask)), .ask(let ask): return await run(ask, fromWatch: fromWatch)
        }
    }

    private func run(_ ask: ReachAsk, fromWatch: Bool) async -> HandsErrandResult? {
        let her = PhoneHerMessages.shared
        let now = Date()
        switch ask {
        case .call(let order, let also): return await call(order, also: also, fromWatch: fromWatch)
        case .callBack:
            desk.ask(.whoToCall, now: now)
            return .answered(Reach.whoToCall)
        case .callFact(let fact): return .answered(Reach.fact(fact))
        case .read(let who?, let side):
            guard let contact = HerMessages.contact(named: who, in: her.state.settings.contacts) else { return .answered(Reach.notChosen(who)) }
            return Reach.readLine(contact, thread: her.state.threads[contact.id], side: side, now: now)
        case .read(nil, _): return Reach.readAll(her.state, now: now)
        case .readNotChosen(let name): return .answered(Reach.notChosen(name))
        case .answerThat:
            switch Reach.held(her.state, now: now) {
            case .offer(let id, let name, let line):
                desk.ask(.sendHeld(id: id, name: name), now: now)
                return .answered(line, filed: Reach.heldHistory(name))
            case .waiting(let line): return .answered(line, filed: "I told them a text is waiting for their own answer.")
            case .none: return .answered(Reach.nothingWaiting)
            }
        case .tell(let who, let body): return await text(who, body, fromWatch: fromWatch)
        case .arrival(let who): return await arrival(who)
        case .pause, .resume:
            guard her.state.settings.enabled else { return .answered(Reach.replyOff) }
            her.setPaused(ask == .pause)
            return .answered(ask == .pause ? Reach.paused : Reach.resumed)
        case .status:
            let s = her.state
            return .answered(Reach.wayInLine(s.ledger, enabled: s.settings.enabled, paused: s.settings.paused, chosen: s.settings.contacts.count, now: now))
        case .go(let target, let mode): return await go(target, mode, fromWatch: fromWatch)
        case .around: return await around()
        case .route(let what, let mode): return await route(what, mode)
        case .near(let kind): return await PhonePlaces.result(PlaceAsk(kind: .near, what: kind))
        case .whereAmI: return await whereAmI()
        case .park(let note): return await park(note)
        case .parked:
            let spot = Self.parked
            var meters: Double?
            if let spot, let lat = spot.latitude, let lon = spot.longitude, let here = await precise() {
                meters = CLLocation(latitude: here.0, longitude: here.1).distance(from: CLLocation(latitude: lat, longitude: lon))
            }
            return .answered(Reach.parkedLine(spot, meters: meters, now: Date(), metric: Locale.current.measurementSystem != .us),
                             filed: "I told them where they parked.")
        case .unpark:
            try? FileManager.default.removeItem(at: Self.parkedFile)
            return .answered(Reach.spotForgotten)
        }
    }

    // MARK: calls and texts

    /// A call her own forms read: only for a name in their contacts, and iOS (or the Watch) asks before it dials.
    private func call(_ order: ComposeOrder, also: String?, fromWatch: Bool) async -> HandsErrandResult? {
        let match: HandsCompose.Match?
        do { match = try await PhoneCompose.lookUp(order.to) } catch { return .failed(HandsCompose.contactsSlow) }
        guard let match else { return .failed(HandsCompose.contactsDenied) }
        guard Reach.known(match) else { return nil }
        self.fromWatch = fromWatch
        let got = await PhoneCompose.result(order)  // the prompt, "which one?" (kept on the desk there), or the Watch
        guard !got.failed, also != nil, got.line == HandsCompose.callAsked || got.line == Reach.onWrist else { return got }
        return .answered(Reach.callAlso(got.line))
    }

    /// A text in their words, now: She Sends for Me on, their Amika Send shortcut takes it; off, the message sheet,
    /// and their Send. From the Watch with the iPhone not in front, the Watch's own Messages gets it for their Send.
    private func text(_ who: String, _ body: String, fromWatch: Bool) async -> HandsErrandResult {
        let her = PhoneHerMessages.shared
        self.fromWatch = fromWatch
        if her.state.settings.sendsForMe, inFront || !fromWatch {
            let line = await her.queueSend(Reach.sendNow(to: who, text: body))
            let refused = [HerMessages.pausedLine, HandsCompose.contactsSlow, HandsCompose.contactsDenied, HandsCompose.several(who), HandsCompose.notFound(who), ""]
            if refused.contains(line) { return line.isEmpty ? .failed(HandsCompose.cannotText) : .failed(line) }
            // iOS runs the Send shortcut only with Amika in front: said as it is
            return .answered(inFront ? line : Reach.queuedForLater(who))
        }
        // a person she answers has a number of their own; anyone else is looked up in their contacts by PhoneCompose
        let chosen = HerMessages.contact(named: who, in: her.state.settings.contacts)?.handles.first { HandsCompose.number($0) != nil }
        return await PhoneCompose.result(ComposeOrder(kind: .message, to: chosen ?? who, body: body))
    }

    /// Their yes to her held reply. Her-messages decides again whether it may go as it is (`offerable`, `approve`).
    private func sendHeld(_ id: String, _ name: String, fromWatch: Bool) async -> HandsErrandResult {
        let her = PhoneHerMessages.shared
        guard let held = her.state.held.first(where: { $0.id == id }), HerMessages.offerable(held, now: Date()),
              let draft = held.draft, let sender = held.sender else { return .answered(Reach.draftGone) }
        if her.state.settings.sendsForMe {
            her.approveAndSend(id)
            return .answered(inFront ? Reach.sending(name) : Reach.queuedForLater(name))
        }
        guard HandsCompose.number(sender) != nil else { return .failed(Reach.sheetOnPhone(name)) }
        self.fromWatch = fromWatch
        let got = await PhoneCompose.result(ComposeOrder(kind: .message, to: sender, body: draft))
        return got.failed || got.line == Reach.onWrist ? got : .answered(Reach.heldInSheet)
    }

    /// "Tell Rowan when I'll be there": Maps' time to the last place found, worded, and asked before anything goes.
    private func arrival(_ who: String) async -> HandsErrandResult {
        let now = Date()
        guard let place = desk.there(now: now) else { return .answered(Reach.whereTo) }
        if HerMessages.contact(named: who, in: PhoneHerMessages.shared.state.settings.contacts) == nil {
            let match: HandsCompose.Match?
            do { match = try await PhoneCompose.lookUp(who) } catch { return .failed(HandsCompose.contactsSlow) }
            switch match {
            case nil: return .failed(HandsCompose.contactsDenied)
            case .none?: return .failed(HandsCompose.notFound(who))
            case .several(let names)?: return .answered(HandsCompose.several(who, names), filed: HandsCompose.severalHistory(who))
            case .one?, .number?: break
            }
        }
        guard let here = await rough() else { return noFix() }
        let to = MKMapItem(location: CLLocation(latitude: place.latitude, longitude: place.longitude), address: nil)
        guard let seconds = await eta(from: here, to: to, .drive) else { return .failed(Reach.noArrival) }
        let body = Reach.arrivalBody(place: place.name, seconds: seconds)
        desk.ask(.send(to: who, body: body), now: Date())
        return .answered(Reach.arrivalAsk(to: who, body: body), filed: Reach.arrivalHistory(who))
    }

    /// PhoneCompose, for a Watch ask with the iPhone not in front: the Watch asks them (tel: or sms:, its own confirm).
    func wrist(call number: String) -> HandsErrandResult {
        guard let digits = ReachLinkMessage.digits(number) else { return .failed(HandsCompose.cannotCall) }
        PhoneConnectivityManager.shared.send(.reach(.call(id: UUID().uuidString, timestamp: Date().timeIntervalSince1970, number: digits)))
        return .answered(Reach.onWrist)
    }

    func wrist(message number: String, body: String) -> HandsErrandResult {
        guard let digits = ReachLinkMessage.digits(number) else { return .failed(HandsCompose.cannotText) }
        PhoneConnectivityManager.shared.send(.reach(.message(id: UUID().uuidString, timestamp: Date().timeIntervalSince1970, number: digits, body: body)))
        return .answered(Reach.onWrist)
    }

    // MARK: places

    /// The button for this turn's line: kept for the row under it, and handed to the Watch for an ask from the wrist
    /// (the Watch shows its own button; nothing opens there without their tap either). Nothing after Stop.
    func offer(_ button: ReachButton) {
        guard let turn = TurnAtWork.id, !PhoneHands.shared.stoppedHere, !PhoneIntentDoor.deleting else { return }
        buttons.set(button, turn: turn)
        if fromWatch, let link = button.link(id: UUID().uuidString, timestamp: Date().timeIntervalSince1970) {
            PhoneConnectivityManager.shared.send(.reach(link))
        }
    }

    /// -AmikaUITest -AmikaSeedPlace: the button of a made-up place under a seeded line (PhoneModel.seedPlaceForUITest).
    func seedForUITest(_ button: ReachButton, turn: String) { buttons.set(button, turn: turn) }

    /// The button under the line of turn `turn`, if that turn left one.
    func button(turn: String?) -> ReachButton? { buttons.button(turn: turn) }

    /// iOS has not allowed Amika their location: said as that, with the switch one tap away. Never a Mac's job.
    func locationOff() -> HandsErrandResult {
        offer(.locationSettings)
        return .failed(Reach.locationOffLine(onWatch: fromWatch && !inFront))
    }

    private func noFix() -> HandsErrandResult {
        (locator?.denied ?? false) ? locationOff() : .failed(HandsPlaces.noLocation)
    }

    /// The same one reduced-accuracy fix every place lookup uses (LocationOnce).
    private func rough() async -> CLLocation? {
        let finder = locator ?? LocationOnce()
        locator = finder
        guard !finder.denied, let fix = await finder.fix() else { return nil }
        return CLLocation(latitude: fix.0, longitude: fix.1)
    }

    /// One precise fix, for the parked spot alone; nil when iOS gives Amika only their approximate location.
    private func precise() async -> (Double, Double)? {
        let finder = pin ?? ReachFix()
        pin = finder
        return await finder.fix()
    }

    /// The nearest place by that name, as PhonePlaces' route finds it.
    private func find(_ what: String, near here: CLLocation) async -> Result<MKMapItem?, PlaceError> {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = what
        request.resultTypes = [.pointOfInterest, .address]
        request.region = MKCoordinateRegion(center: here.coordinate, latitudinalMeters: HandsPlaces.routeMeters * 2, longitudinalMeters: HandsPlaces.routeMeters * 2)
        let asked = Handed(request)
        let answer = await Deadline.value(within: AwaitBound.maps) { @MainActor () async -> Handed<Result<[MKMapItem], any Error>>? in
            do { return Handed(.success(try await MKLocalSearch(request: asked.value).start().mapItems)) } catch { return Handed(.failure(error)) }
        }
        switch answer?.value {
        case nil: return .failure(.unavailable)
        case .failure(let error)?: return (error as? MKError)?.code == .placemarkNotFound ? .success(nil) : .failure(.unavailable)
        case .success(let items)?:
            return .success(items.filter { here.distance(from: $0.location) <= HandsPlaces.routeMeters }
                .min { here.distance(from: $0.location) < here.distance(from: $1.location) })
        }
    }

    enum PlaceError: Error { case unavailable }

    private func eta(from here: CLLocation, to target: MKMapItem, _ mode: ReachAsk.Mode) async -> Double? {
        let directions = MKDirections.Request()
        directions.source = MKMapItem(location: here, address: nil)
        directions.destination = target
        directions.transportType = mode == .walk ? .walking : mode == .transit ? .transit : .automobile
        let route = Handed(directions)
        return await Deadline.value(within: AwaitBound.travelTime) { @MainActor () async -> Handed<MKDirections.ETAResponse>? in
            (try? await MKDirections(request: route.value).calculateETA()).map { Handed($0) }
        }?.value.expectedTravelTime
    }

    /// Home or work as they set it (PhonePlaceReminders' anchors), or the place Maps finds by the name.
    private func target(_ what: String, near here: CLLocation) async -> Result<(MKMapItem, String), HandsErrandResult> {
        if what == "home" || what == "work" {
            let anchors = PhonePlaceReminders.shared.anchors
            guard let spot = what == "home" ? anchors.home : anchors.work else { return .failure(.answered(Reach.noAnchor(what))) }
            return .success((MKMapItem(location: CLLocation(latitude: spot.latitude, longitude: spot.longitude), address: nil), what))
        }
        switch await find(what, near: here) {
        case .failure: return .failure(.failed(HandsPlaces.unavailable))
        case .success(nil): return .failure(.answered("I couldn't find \(what) near you."))
        case .success(let item?): return .success((item, Reach.placeName(item.name, or: what)))
        }
    }

    /// "How long to the airport by transit", "how long to get home": MapKit's time, said with how.
    private func route(_ what: String, _ mode: ReachAsk.Mode) async -> HandsErrandResult {
        guard let here = await rough() else { return noFix() }
        switch await target(what, near: here) {
        case .failure(let line): return line
        case .success(let (item, name)):
            desk.found(ReachDesk.Place(name: name, latitude: item.location.coordinate.latitude, longitude: item.location.coordinate.longitude, at: Date()))
            let seconds = await eta(from: here, to: item, mode)
            offer(.maps(name: name, latitude: item.location.coordinate.latitude, longitude: item.location.coordinate.longitude, mode: mode))
            return .answered(Reach.routeLine(to: name, seconds: seconds, mode: mode), from: HandsErrandResult.maps)
        }
    }

    /// "Take me there", "take me to the airport", "directions to the pharmacy": Maps' time for the way, and the Open
    /// in Maps button under her line. She opens nothing: the tap is theirs (ReachButtonRow; the Watch's own row).
    private func go(_ what: String?, _ mode: ReachAsk.Mode, fromWatch: Bool) async -> HandsErrandResult {
        var place: (name: String, latitude: Double, longitude: Double)
        var here: CLLocation?
        if what == "my car" {
            guard let spot = Self.parked, Date().timeIntervalSince(spot.at) <= ParkedSpot.keeps else { return .answered(Reach.noSpot) }
            guard let lat = spot.latitude, let lon = spot.longitude else {
                return .answered(Reach.parkedLine(spot, meters: nil, now: Date(), metric: true))
            }
            place = ("your car", lat, lon)
        } else if let what {
            guard let fix = await rough() else { return noFix() }
            here = fix
            switch await target(what, near: fix) {
            case .failure(let line): return line
            case .success(let (item, name)): place = (name, item.location.coordinate.latitude, item.location.coordinate.longitude)
            }
        } else {
            guard let there = desk.there(now: Date()) else { return .answered(Reach.whereToWay) }
            place = (there.name, there.latitude, there.longitude)
        }
        desk.found(ReachDesk.Place(name: place.name, latitude: place.latitude, longitude: place.longitude, at: Date()))
        // the time is Maps'; without a fix (location off, or none just now) the place and the button are still theirs
        var seconds: Double?
        if here == nil { here = await rough() }
        if let here {
            seconds = await eta(from: here, to: MKMapItem(location: CLLocation(latitude: place.latitude, longitude: place.longitude), address: nil), mode)
        }
        guard !PhoneHands.shared.stoppedHere else { return .failed(Reach.wayStopped) }  // Stop: no button after it
        self.fromWatch = fromWatch
        offer(.maps(name: place.name, latitude: place.latitude, longitude: place.longitude, mode: mode))
        return .answered(Reach.wayLine(to: place.name, seconds: seconds, mode: mode, onWatch: fromWatch && !inFront),
                         from: what == "my car" ? nil : HandsErrandResult.maps)
    }

    /// "Where am I": the street and town Maps gives for one fix of the phone's own location (MKReverseGeocodingRequest,
    /// iOS 26: `init?(location:)`, `getMapItems(completionHandler:)`, `MKMapItem.address?.shortAddress`,
    /// `addressRepresentations?.cityName`, Apple's docs 2026-12-24). The fix goes to Apple Maps for the lookup, as
    /// any Maps search does; neither it nor the answer is kept anywhere. With only their approximate location
    /// allowed, the town alone. What `shortAddress` holds for a given spot: not verified against Apple's docs
    /// beyond "such as its street address and city" (Reach.street reads it).
    private func whereAmI() async -> HandsErrandResult {
        let finder = pin ?? ReachFix()
        pin = finder
        if finder.denied { return locationOff() }
        var spot: CLLocation?
        var exact = false
        if let fix = await finder.fix() {
            (spot, exact) = (CLLocation(latitude: fix.0, longitude: fix.1), true)
        } else if !finder.denied {
            spot = await rough()
        }
        guard let spot else { return finder.denied || (locator?.denied ?? false) ? locationOff() : .failed(HandsPlaces.noLocation) }
        guard let request = MKReverseGeocodingRequest(location: spot) else { return .failed(HandsPlaces.unavailable) }
        let asked = Handed(request)
        let found = await Deadline.value(within: AwaitBound.maps) { @MainActor () async -> Handed<(String?, String?)>? in
            await withCheckedContinuation { (done: CheckedContinuation<Handed<(String?, String?)>?, Never>) in
                asked.value.getMapItems { items, _ in
                    done.resume(returning: items?.first.map { Handed(($0.address?.shortAddress, $0.addressRepresentations?.cityName)) })
                }
            }
        }
        guard let (short, town) = found?.value else { return .failed(HandsPlaces.unavailable) }
        // her history keeps that she told them, never the street
        return .answered(Reach.hereLine(street: Reach.street(inShort: short, town: town), town: town, precise: exact), filed: Reach.hereHistory)
    }

    /// "What's around here": Maps' points of interest within a kilometer, nearest first.
    private func around() async -> HandsErrandResult {
        guard let here = await rough() else { return noFix() }
        let asked = Handed(MKLocalPointsOfInterestRequest(center: here.coordinate, radius: 1000))
        let answer = await Deadline.value(within: AwaitBound.maps) { @MainActor () async -> Handed<Result<[MKMapItem], any Error>>? in
            do { return Handed(.success(try await MKLocalSearch(request: asked.value).start().mapItems)) } catch { return Handed(.failure(error)) }
        }
        let metric = Locale.current.measurementSystem != .us
        switch answer?.value {
        case nil: return .failed(HandsPlaces.unavailable)
        case .failure(let error)?:
            return (error as? MKError)?.code == .placemarkNotFound ? .answered(Reach.aroundLine([], metric: metric)) : .failed(HandsPlaces.unavailable)
        case .success(let items)?:
            let found = items.map { PlaceFound(name: $0.name ?? "", meters: here.distance(from: $0.location)) }
            // the button is for the nearest one she can name (Maps' names are screened as HandsPlaces screens them)
            if let nearest = items.filter({ HandsPlaceRemind.screenedName($0.name ?? "") != nil })
                .min(by: { here.distance(from: $0.location) < here.distance(from: $1.location) }),
               let name = HandsPlaceRemind.screenedName(nearest.name ?? "") {
                offer(.maps(name: name, latitude: nearest.location.coordinate.latitude, longitude: nearest.location.coordinate.longitude, mode: .walk))
            }
            return .answered(Reach.aroundLine(found, metric: metric), from: HandsErrandResult.maps)
        }
    }

    // MARK: the parked spot

    static var parkedFile: URL {
        let folder = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        return folder.appendingPathComponent("reach-parked.json")
    }

    static var parked: ParkedSpot? {
        (try? Data(contentsOf: parkedFile)).flatMap { try? JSONDecoder().decode(ParkedSpot.self, from: $0) }
    }

    /// "Remember where I parked": one precise fix and their own words, in a file on this iPhone; nowhere else.
    private func park(_ note: String?) async -> HandsErrandResult {
        let wipes = PhoneNeedsYou.shared.wipes
        let fix = await precise()
        guard fix != nil || note != nil else {
            if pin?.denied == true { return locationOff() }
            return .failed(pin?.approximate == true ? Reach.parkApprox : Reach.parkNeedsWords)
        }
        let spot = ParkedSpot(latitude: fix?.0, longitude: fix?.1, note: note, at: Date())
        // a Delete All while the fix was awaited: nothing is kept after it
        guard wipes == PhoneNeedsYou.shared.wipes, !PhoneIntentDoor.deleting, let data = try? JSONEncoder().encode(spot),
              (try? data.write(to: Self.parkedFile, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])) != nil else {
            return .failed("I couldn't save that.")
        }
        var file = Self.parkedFile  // a place of theirs: out of iCloud and computer backups
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? file.setResourceValues(values)
        return .answered(Reach.parkSaved(spot), filed: "I saved where they parked.")
    }
}

/// One precise location fix, for the parked spot (LocationOnce's is reduced on purpose: a place search needs no more).
@MainActor
final class ReachFix: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var waiting: CheckedContinuation<(Double, Double)?, Never>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
    }

    var denied: Bool { [.denied, .restricted].contains(manager.authorizationStatus) }
    /// They gave Amika only their approximate location: a parked spot cannot be pinned with it.
    var approximate: Bool { manager.accuracyAuthorization == .reducedAccuracy }

    func fix() async -> (Double, Double)? {
        guard waiting == nil, !denied else { return nil }
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        let timer = Task { @MainActor [weak self] in
            try? await Task.sleep(for: LocationOnce.timeout)
            if !Task.isCancelled { self?.finish(nil) }
        }
        defer { timer.cancel() }
        return await withCheckedContinuation { continuation in
            waiting = continuation
            manager.requestLocation()
        }
    }

    private func finish(_ value: (Double, Double)?) {
        waiting?.resume(returning: value)
        waiting = nil
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let last = locations.last.map { ($0.coordinate.latitude, $0.coordinate.longitude, $0.horizontalAccuracy) }
        Task { @MainActor in
            // a fix too wide to find a car by is no fix
            guard let last, last.2 >= 0, last.2 <= 100, !self.approximate else { return self.finish(nil) }
            self.finish((last.0, last.1))
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        Task { @MainActor in self.finish(nil) }
    }
}

/// After a call (AmikaCore CallAfter): CallKit says a call began, connected and ended, never who it was with. One
/// offer, through the proactive gate (the day's budget, quiet hours, a care episode), as a notification. Whether iOS
/// delivers these changes while Amika is suspended: not verified against Apple's docs; with Amika not running, no.
@MainActor
final class PhoneCallsAfter: NSObject, CXCallObserverDelegate {
    static let shared = PhoneCallsAfter()
    private let observer = CXCallObserver()
    private var log = CallAfter.Log()
    private var started = false

    func start() {
        guard !started else { return }
        started = true
        observer.setDelegate(self, queue: .main)
    }

    nonisolated func callObserver(_ callObserver: CXCallObserver, callChanged call: CXCall) {
        let (id, outgoing, connected, ended) = (call.uuid.uuidString, call.isOutgoing, call.hasConnected, call.hasEnded)
        Task { @MainActor in await PhoneCallsAfter.shared.changed(id: id, outgoing: outgoing, connected: connected, ended: ended) }
    }

    private func changed(id: String, outgoing: Bool, connected: Bool, ended: Bool, now: Date = Date()) async {
        guard let offer = log.changed(id: id, outgoing: outgoing, connected: connected, ended: ended, at: now) else { return }
        guard !PhoneIntentDoor.deleting, let settings = PhoneIntentDoor.model?.settings else { return }
        let item = ProactiveItem(id: CallAfter.id(id), kind: .followUp, topic: CallAfter.topic, text: CallAfter.line(offer), at: now)
        let verdict = PhoneProactive.admit(item, settings: settings, careEpisode: SpeaksFirstPhone.book.careEpisode(turn: nil, at: now), now: now)
        guard case .pass(let at, let level, _) = verdict.decision else { return }
        let keepOff = UserDefaults.standard.bool(forKey: LockScreenWords.keepOffKey)
        var note = ReminderNotification(identifier: item.id, fireDate: max(at, now.addingTimeInterval(2)), title: CallAfter.title,
                                        body: LockScreenWords.body(item.text, keepOff: keepOff))
        note.interruption = level
        let (content, trigger) = ReminderBooking.request(note, tag: nil)
        _ = await PhoneProactive.book(UNNotificationRequest(identifier: note.identifier, content: content, trigger: trigger))
        if PhoneIntentDoor.deleting { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [item.id]) }
    }
}
