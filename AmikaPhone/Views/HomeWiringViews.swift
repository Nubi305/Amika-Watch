// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// phone-wiring: Home's Talk button and its "still nothing after 10 s" row. Rules and text: AmikaCore PhoneWiring.swift.
import SwiftUI
import AmikaCore

/// Spec 4.2 screen 1: Talk on the iPhone. Tap, speak, she answers through the Bridge's /audio turn (the same path
/// as a wake on the iPhone). Hidden while the iPhone's Always Listening holds the microphone.
struct PhoneTalkButton: View {
    let model: PhoneModel
    /// Home's messaging bar (phone-amika): a 44 pt round mic named for VoiceOver; its problem line is
    /// PhoneTalkProblem, above the bar. False: the full button with its title, and the problem under it.
    var compact = false
    /// The compact button's side: 44 pt, bigger at the accessibility sizes (app-pro: Home's bar).
    var side: CGFloat = AmikaSpacing.minTap
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let talk = model.wiring.talk
        let symbol = talk.state == .listening ? AmikaSymbol.stop : AmikaSymbol.talk
        if !model.listening.phoneEnabled {
            if compact {
                Button { model.wiring.talkTapped() } label: {
                    Image(systemName: symbol)
                        .font((side > 50 ? Font.title2 : Font.body).weight(.semibold))
                        .foregroundStyle(Color(palette.onAccent))
                        .frame(width: side, height: side)
                        .background(Color(palette.accentFill).opacity(talk.canTap ? 1 : 0.45), in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(!talk.canTap)
                .accessibilityLabel(talk.buttonTitle)
                .accessibilityShowsLargeContentViewer { Label(talk.buttonTitle, systemImage: symbol) }
                .accessibilityIdentifier("phoneTalkButton")
            } else {
                VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
                    AmikaButton(talk.buttonTitle, systemImage: symbol) {
                        model.wiring.talkTapped()
                    }
                    .disabled(!talk.canTap)
                    .accessibilityIdentifier("phoneTalkButton")
                    PhoneTalkProblem(model: model)
                }
            }
        }
    }
}

/// What went wrong with the last Talk ("I didn't catch that", mic denied), on its own surface: on Home it lies over
/// her picture (phone-amika).
struct PhoneTalkProblem: View {
    let model: PhoneModel
    @Environment(\.amikaPalette) var palette

    var body: some View {
        if !model.listening.phoneEnabled, let problem = model.wiring.talk.problem {
            Text(problem).amikaFont(AmikaType.phoneCaption).foregroundStyle(palette.colors.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, AmikaSpacing.s)
                .padding(.vertical, AmikaSpacing.xs)
                .background(palette.colors.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                // app-pro step 2: it stayed for good. A miss goes by itself; a denied microphone stays (PhoneTalk).
                .task(id: problem) {
                    try? await Task.sleep(for: .seconds(PhoneTalk.problemStays))
                    if !Task.isCancelled { model.wiring.talkProblemShown() }
                }
        }
    }
}

/// Spec 19.4 Home Loading / Empty: a skeleton while the digest loads; after 10 s with nothing, "No messages yet -
/// Amika is listening" and "Tap to retry". (Home's error banner is HomeView's own.)
struct HomeWaiting: View {
    let model: PhoneModel
    @State private var attempt = 0
    @State private var waited: TimeInterval = 0
    @State private var fetching = false

    var body: some View {
        // A VStack, not a Group: the two tasks below belong to one view that stays, so a change from the skeleton
        // to the banner does not start them again (review of e6503ba).
        VStack(spacing: 0) {
            switch HomeDigestState.of(hasDigest: model.digest != nil, error: model.digestError, waited: waited) {
            case .loading:
                SkeletonRow(lines: 1)
            case .waitedTooLong:
                Banner(.info, title: HomeText.homeEmpty, actionTitle: HomeText.tapToRetry) { attempt += 1 }
            case .error, .ready:
                EmptyView()
            }
        }
        .task(id: attempt) {
            fetching = true
            await model.refreshDigest(force: attempt > 0)
            fetching = false
        }
        .task(id: attempt) {
            waited = 0
            try? await Task.sleep(for: .seconds(ErrorMatrix.spinnerTimeout))
            // The Bridge client gives up at about this moment too: let its answer land first, so this row does
            // not flash before Home's error banner.
            for _ in 0..<15 where fetching && !Task.isCancelled { try? await Task.sleep(for: .milliseconds(100)) }
            if !Task.isCancelled { waited = ErrorMatrix.spinnerTimeout }
        }
    }
}
