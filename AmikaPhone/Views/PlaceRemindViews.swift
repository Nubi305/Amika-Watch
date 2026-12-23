// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// docs/briefs/place-remind.md: Settings for place reminders. Home and work (set once: the address, found with Maps,
// saved on their tap), the places she watches now (each can be removed), why they cannot ring when something is wrong
// (permission off, region monitoring unavailable, the limit: PlaceReminders.status, in her words, never silent), and
// one paragraph on the Shortcuts fallback (PlaceReminders.shortcutsHelp).
import SwiftUI
import AmikaCore

struct PlaceRemindersScreen: View {
    @State private var anchors = PlaceAnchors()
    @State private var watches: [PlaceWatch] = []
    @State private var status: String?

    var body: some View {
        Form {
            if let status {
                Section {
                    Text(status)
                        .foregroundStyle(.amikaText)
                        .accessibilityIdentifier("places.status")
                }
            }
            AwakeSections { reload() }  // awake-2: wakes when they move (the switch), and what she learned of home and work
            Section {
                PlaceAnchorRow(place: .home, spot: anchors.home) { reload() }
                PlaceAnchorRow(place: .work, spot: anchors.work) { reload() }
            } header: {
                Text("Home and work")
                    .foregroundStyle(.amikaText)
            } footer: {
                Text("She asks for these the first time you say \"when I get home\" or \"when I get to work\". Kept only on this iPhone.")
                    .foregroundStyle(.amikaText)
            }
            Section {
                if watches.isEmpty {
                    Text("Nothing yet. Say \"remind me to call Jo when I get home\".")
                        .foregroundStyle(.amikaText)
                }
                ForEach(watches) { watch in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("When you \(HandsPlaceRemind.whereSaid(watch.order.ask.trigger, watch.order.ask.place, watch.order.label))")
                        Text(watch.order.ask.what ?? "your reminder").font(.footnote).foregroundStyle(.amikaText)
                    }
                    .accessibilityElement(children: .combine)
                }
                .onDelete { offsets in
                    let ids = offsets.map { watches[$0].id }
                    Task {
                        for id in ids { await PhonePlaceReminders.shared.remove(id) }
                        reload()
                    }
                }
            } header: {
                Text("Watching (\(watches.count) of \(PlaceReminders.regionLimit))")
                    .foregroundStyle(.amikaText)
            } footer: {
                Text("Each rings once, then she stops watching it. She keeps no record of where you go.")
                    .foregroundStyle(.amikaText)
            }
            Section {
                Text(PlaceReminders.shortcutsHelp)
                    .foregroundStyle(.amikaText)
                    .accessibilityIdentifier("places.shortcutsHelp")
            } header: {
                Text("If one doesn't ring")
                    .foregroundStyle(.amikaText)
            }
        }
        .amikaScreenBackground()
        .navigationTitle("Place reminders")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { reload() }
    }

    private func reload() {
        let core = PhonePlaceReminders.shared.core
        anchors = core.anchors
        watches = core.watches
        Task { status = await PhonePlaceReminders.shared.status() }
    }
}

/// Home or work: shown as set, or an address to find with Maps and save.
private struct PlaceAnchorRow: View {
    let place: PlaceRemindAsk.Place
    let spot: PlaceSpot?
    let changed: () -> Void
    @State private var address = ""
    @State private var found: PlaceSpot?
    @State private var note: String?
    @State private var finding = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(place == .home ? "Home" : "Work").font(.headline)
            if let spot {
                HStack {
                    Text(spot.name).foregroundStyle(.amikaText)
                    Spacer()
                    Button("Clear", role: .destructive) {
                        PhonePlaceReminders.shared.setAnchor(place, nil)
                        changed()
                    }
                    .accessibilityIdentifier("places.\(place.rawValue).clear")
                }
            } else {
                TextField("Address", text: $address)
                    .textContentType(.fullStreetAddress)
                    .accessibilityIdentifier("places.\(place.rawValue).address")
                if let found {
                    HStack {
                        Text(found.name).foregroundStyle(.amikaText)
                        Spacer()
                        Button("Save") {
                            PhonePlaceReminders.shared.setAnchor(place, found)
                            self.found = nil
                            address = ""
                            changed()
                        }
                        .accessibilityIdentifier("places.\(place.rawValue).save")
                    }
                } else {
                    Button(finding ? "Finding…" : "Find") {
                        let words = address.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !words.isEmpty else { return }
                        finding = true
                        Task {
                            found = await PhonePlaceReminders.shared.find(address: words)
                            note = found == nil ? HandsPlaceRemind.notFound(words) : nil
                            finding = false
                        }
                    }
                    .disabled(finding || address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("places.\(place.rawValue).find")
                }
                if let note { Text(note).font(.footnote).foregroundStyle(.amikaText) }
            }
        }
    }
}
