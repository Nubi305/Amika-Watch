// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
import SwiftUI
import AmikaCore

/// Her reply as it streams in (steal list #4): text grows with a blinking cursor until `text_is_final`. Long answers
/// scroll with the Digital Crown (#35): the ScrollView takes Crown focus and keeps to its bottom as the text grows.
/// `minHeight`: the text always has that much room (three lines or more, WatchTalkLayout); `below` goes under the words
/// in the same scroll (care notes; Send to Phone sits beside her face).
struct StreamingTextView<Below: View>: View {
    let text: StreamingText
    var minHeight: Double = 0
    /// With her voice off, VoiceOver hears her words once they are whole (swiftui-pro round 2): nothing else says so.
    var announcesWhenFinal = false
    @ViewBuilder var below: () -> Below
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Her words grow with the person's text size like every other Watch text (swiftui-pro round 1; was a fixed 15 pt).
    /// `minHeight` stays three lines of the base size: larger text scrolls with the Crown in the same room.
    @ScaledMetric(relativeTo: .body) private var fontSize = CGFloat(WatchTalkLayout.streamFontSize)
    private let uiTest = ProcessInfo.processInfo.arguments.contains("-AmikaUITest")

    var body: some View {
        // Run 47061241966 (MainStallWatch): main froze for good within 250 ms of the second chunk, the first change of
        // the text while this view was on screen, which was when `onChange` called `proxy.scrollTo("end")`. So no
        // programmatic scroll: the scroll view keeps to its bottom as the text grows (as Talk's transcript does), and
        // the cursor keeps its width when it blinks off (drawn clear, not removed), so a blink never re-wraps the text.
        ScrollView {
            VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
                // Paused once the reply is final (no cursor left to blink) or with Reduce Motion: no ticking for nothing.
                TimelineView(.animation(minimumInterval: StreamingText.blinkPeriod / 2, paused: text.isFinal || reduceMotion)) { context in
                    let lit = StreamingText.cursorVisible(elapsed: context.date.timeIntervalSinceReferenceDate, reduceMotion: reduceMotion)
                    let cursor = Text(text.isFinal ? "" : StreamingText.cursor).foregroundStyle(lit ? Color.primary : Color.clear)
                    Text("\(text.text)\(cursor)")
                        .font(.system(size: fontSize, design: .rounded))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .topLeading)
                        // One element the size of the text's area (at least three lines), for VoiceOver and the UI test.
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(text.accessibilityText)
                        .accessibilityAddTraits(.isStaticText)
                        .accessibilityIdentifier("streamingText")
                }
                if uiTest {
                    // UI tests only: the end of her words, to check the scroll keeps them in sight as they grow.
                    Color.clear.frame(height: 1)
                        .accessibilityElement()
                        .accessibilityLabel("end of her words")
                        .accessibilityIdentifier("streamEnd")
                }
                below()
            }
        }
        .frame(minHeight: minHeight)
        .defaultScrollAnchor(.bottom)
        .focusable()  // the Crown scrolls this text
        .onChange(of: text.isFinal) { _, whole in
            if whole, announcesWhenFinal { Announce.queued("Amika: \(text.text)") }
        }
    }
}

/// "Send to Phone" (#35): pushes the answer to the iPhone's Chat, clipboard and a notification.
struct SendToPhoneButton: View {
    let text: String
    /// Icon only, 44 pt square: Talk puts it beside her face, so her words keep the scroll's room (watch-ui-green: in
    /// the scroll, the full button took most of the 40 mm's room once the scroll kept to its bottom, run 47092278555).
    var compact = false
    let send: (String) -> Void

    var body: some View {
        Button { send(text) } label: {
            if compact {
                Image(systemName: "iphone.and.arrow.forward")
                    .frame(minWidth: AmikaSpacing.minTap, minHeight: AmikaSpacing.minTap)
                    .accessibilityLabel(AccessibilityText.label(.sendToPhone))
            } else {
                Label("Send to Phone", systemImage: "iphone.and.arrow.forward")
                    .accessibilityLabel(AccessibilityText.label(.sendToPhone))
            }
        }
        .font(.footnote)
        .disabled(text.isEmpty)
        .accessibilityIdentifier("sendToPhoneButton")
    }
}
