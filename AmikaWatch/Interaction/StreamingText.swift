// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
import SwiftUI
import AmikaCore

/// Her reply as it streams in (steal list #4): text grows with a blinking cursor until `text_is_final`. Long answers
/// scroll with the Digital Crown (#35): the ScrollView takes Crown focus and follows the newest text.
struct StreamingTextView: View {
    let text: StreamingText
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // Run 47061241966 (MainStallWatch): main froze for good within 250 ms of the second chunk, the first change of
        // the text while this view was on screen, which was when `onChange` called `proxy.scrollTo("end")`. So no
        // programmatic scroll: the scroll view keeps to its bottom as the text grows (as Talk's transcript does), and
        // the cursor keeps its width when it blinks off (drawn clear, not removed), so a blink never re-wraps the text.
        ScrollView {
            // Paused once the reply is final (no cursor left to blink) or with Reduce Motion: no ticking for nothing.
            TimelineView(.animation(minimumInterval: StreamingText.blinkPeriod / 2, paused: text.isFinal || reduceMotion)) { context in
                let lit = StreamingText.cursorVisible(elapsed: context.date.timeIntervalSinceReferenceDate, reduceMotion: reduceMotion)
                let cursor = Text(text.isFinal ? "" : StreamingText.cursor).foregroundStyle(lit ? Color.primary : Color.clear)
                Text("\(text.text)\(cursor)")
                    .font(.system(size: 15, design: .rounded))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel(text.accessibilityText)
                    .accessibilityIdentifier("streamingText")
            }
        }
        .defaultScrollAnchor(.bottom)
        .focusable()  // the Crown scrolls this text
    }
}

/// "Send to Phone" (#35): pushes the answer to the iPhone's Chat, clipboard and a notification.
struct SendToPhoneButton: View {
    let text: String
    let send: (String) -> Void

    var body: some View {
        Button { send(text) } label: {
            Label("Send to Phone", systemImage: "iphone.and.arrow.forward")
                .accessibilityLabel(AccessibilityText.label(.sendToPhone))
        }
        .font(.footnote)
        .disabled(text.isEmpty)
        .accessibilityIdentifier("sendToPhoneButton")
    }
}
