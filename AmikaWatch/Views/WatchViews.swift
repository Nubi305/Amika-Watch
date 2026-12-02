// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import SwiftUI
import AmikaCore

private let pink = Color(red: 1, green: 0x6F / 255, blue: 0xAE / 255)  // spec 19.1 #FF6FAE

// Amika herself: AmikaAvatar (Shared/AmikaFace.swift): the PNG set when the asset catalog has it, else the drawn face.

/// Screen 1: Amika home (spec 4.1).
struct AmikaHomeView: View {
    @Bindable var model: WatchViewModel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    TimelineView(.everyMinute) { context in
                        VStack(spacing: 0) {
                            Text(context.date, style: .time).font(.system(size: 40, weight: .bold, design: .rounded))
                            Text(TimeText.shortDate(context.date, calendar: .current, locale: .current))
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    if let banner = model.banner {
                        Text(banner).font(.footnote).foregroundStyle(.yellow).multilineTextAlignment(.center)
                    }
                    NavigationLink { TalkView(model: model) } label: {
                        AmikaAvatar(state: model.petState, size: 110)
                            .onChange(of: model.petState, initial: true) { model.publishPet() }
                    }
                    .buttonStyle(.plain)
                    PetCycleButton()
                    Text(model.lastAmikaText).font(.system(size: 14, design: .rounded)).lineLimit(2)
                    NavigationLink { TalkView(model: model) } label: {
                        Label("Tap to Talk", systemImage: "mic.fill").frame(maxWidth: .infinity, minHeight: 60)
                    }
                    .tint(pink)
                    .accessibilityLabel("Talk, double-tap to talk to Amika")
                    HStack {
                        NavigationLink { DigestListView(model: model) } label: {
                            Label("\(model.needsReplyCount)", systemImage: "envelope.fill")
                        }
                        .accessibilityLabel("Digest, \(model.needsReplyCount) need reply")
                        NavigationLink { LookView(model: model) } label: { Image(systemName: "eye.fill") }
                            .accessibilityLabel("Look, double-tap to let Amika see")
                        NavigationLink { WatchSettingsView(model: model) } label: { Image(systemName: "gearshape.fill") }
                            .accessibilityLabel("Settings")
                    }
                }
                .padding(8)
            }
        }
    }
}

/// Screen 3: Talk (spec 4.1). Every waiting state has text and a timeout (spec 16.10).
struct TalkView: View {
    @Bindable var model: WatchViewModel

    var body: some View {
        VStack(spacing: 8) {
            ScrollView {
                ForEach(Array(model.transcript.enumerated()), id: \.offset) { _, line in
                    Text(line).font(.footnote).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            AmikaAvatar(state: model.petState, size: 60)
                .onChange(of: model.petState) { model.publishPet() }
            Text(model.talk.state.label).font(.headline).multilineTextAlignment(.center)
                .accessibilityIdentifier("talkStateLabel")
            Button { model.tapTalk() } label: {
                Image(systemName: "mic.fill").font(.title2).frame(maxWidth: .infinity, minHeight: 44)
            }
            .tint(pink)
            .accessibilityIdentifier("talkButton")
            .accessibilityLabel("Talk, double-tap to talk to Amika")
            Button("Stop", role: .destructive) { model.stop() }
        }
        .padding(8)
    }
}

/// Screen 2: Digest (spec 4.1). Crown scrolls the list.
struct DigestListView: View {
    @Bindable var model: WatchViewModel

    var body: some View {
        List {
            Section {
                Picker("Show", selection: $model.filter) {
                    Text("All").tag(DigestFilter.all)
                    Text("Needs Reply").tag(DigestFilter.needsReply)
                    Text("Waiting").tag(DigestFilter.waiting)
                }
            } header: {
                Text(TimeText.digestHeader(at: Date(), needsReply: model.needsReplyCount, calendar: .current,
                                           clock: HourClock.preferred()))
            }
            if let fresh = model.digestFreshness {
                Button("\(fresh) - Tap to retry") { model.refreshDigest() }.font(.footnote)
            }
            if model.visibleItems.isEmpty {
                Text(DigestText.allCaughtUp)
            }
            ForEach(model.visibleItems) { item in
                NavigationLink { ThreadDetailView(model: model, item: item) } label: { DigestRow(item: item) }
            }
            if let more = DigestText.moreLine(model.digest?.moreCount ?? 0) {
                Text(more).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .onAppear { model.refreshDigest() }
    }
}

struct DigestRow: View {
    let item: DigestItem

    var body: some View {
        let pill = DigestText.pill(item.urgency)
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(item.senderName).font(.system(size: 15, weight: item.urgency == .needsReply ? .semibold : .regular))
                Spacer()
                Text(item.receivedDate.map { TimeText.ago($0, now: Date()) } ?? "").font(.caption2)
            }
            Text(item.snippet).font(.system(size: 13)).lineLimit(2)
            Label(pill.label, systemImage: pill.symbol).font(.caption2).foregroundStyle(Color(hex: pill.colorHex))
        }
        .accessibilityElement(children: .combine)
    }
}

struct ThreadDetailView: View {
    @Bindable var model: WatchViewModel
    let item: DigestItem
    @State private var draft = ""
    @State private var confirming = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(item.senderName).font(.headline)
                Text(item.subject).font(.subheadline)
                Text(item.snippet).font(.footnote)
                TextField("Dictate Reply", text: $draft)
                if let suggestion = item.suggestedReply {
                    Button(suggestion) { draft = suggestion }.font(.footnote)
                }
                Button("Send") { confirming = !draft.isEmpty }
                    .disabled(draft.isEmpty)
            }
        }
        // Spec 18.3: a write action needs a Yes.
        .confirmationDialog("Send reply to \(item.senderName.split(separator: " ").first.map(String.init) ?? item.senderName)?",
                            isPresented: $confirming) {
            Button("Yes") { model.reply(to: item, text: draft) }
            Button("No", role: .cancel) {}
        }
    }
}

/// Screen 4: Look (spec 4.1, 4.7). Only the description is kept, never a photo.
struct LookView: View {
    @Bindable var model: WatchViewModel

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "eye.fill").font(.largeTitle).foregroundStyle(pink)
            Text(model.look.label).multilineTextAlignment(.center).font(.footnote)
                .accessibilityIdentifier("lookStateLabel")
            if case .sees(_, let at) = model.look {
                Text(at, style: .time).font(.caption2).foregroundStyle(.secondary)
            }
            Button("Look Now") { model.lookNow() }.tint(pink)
            Button("Look at me") { model.lookNow(camera: .front) }.font(.footnote)
        }
        .padding(8)
    }
}

/// Screen 5: Settings (spec 4.1). The iPhone is the source of truth (spec 4.2), so the Watch shows them.
struct WatchSettingsView: View {
    @Bindable var model: WatchViewModel

    var body: some View {
        let s = model.settings
        List {
            LabeledContent("Hourly Time Voice", value: s.hourlyTimeVoice ? "On" : "Off")
            LabeledContent("Hourly Digest", value: s.hourlyDigest ? "On" : "Off")
            LabeledContent("Voice", value: s.voice ? "On" : "Off")
            LabeledContent("Haptics", value: s.haptics ? "On" : "Off")
            LabeledContent("Quiet Hours", value: "\(s.quietHours.start.text)-\(s.quietHours.end.text)")
            LabeledContent("Manual Look", value: s.manualLook ? "On" : "Off")
            LabeledContent("Auto Look", value: s.autoLook ? "On" : "Off")
            LabeledContent("iPhone", value: model.iPhoneReachable ? "Connected" : "Not connected")
            Text("Change settings in the Amika app on your iPhone.").font(.footnote).foregroundStyle(.secondary)
        }
    }
}

extension Color {
    /// "#RRGGBB"
    init(hex: String) {
        let value = Int(hex.dropFirst(), radix: 16) ?? 0
        self.init(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }
}
