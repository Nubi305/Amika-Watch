// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
import SwiftUI
import AmikaCore

/// Her reply as it streams in (steal list #4): text grows with a blinking cursor until `text_is_final`. Long answers
/// scroll with the Digital Crown (#35): the ScrollView takes Crown focus and follows the newest text.
struct StreamingTextView: View {
    let text: StreamingText
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                // Paused once the reply is final (no cursor left to blink) or with Reduce Motion: no ticking for nothing.
                TimelineView(.animation(minimumInterval: StreamingText.blinkPeriod / 2, paused: text.isFinal || reduceMotion)) { context in
                    Text(text.display(elapsed: context.date.timeIntervalSinceReferenceDate, reduceMotion: reduceMotion))
                        .font(.system(size: 15, design: .rounded))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityLabel(text.accessibilityText)
                        .accessibilityIdentifier("streamingText")
                }
                Color.clear.frame(height: 1).id("end")
            }
            .focusable()  // the Crown scrolls this text
            .onChange(of: text.text) { proxy.scrollTo("end", anchor: .bottom) }
        }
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
