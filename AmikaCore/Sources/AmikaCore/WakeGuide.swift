import Foundation

/// her-morning step 3: the one-screen guide to her morning with no app open (AmikaPhone WakeGuideScreen shows it). The
/// Shortcuts steps are as iOS 26 names them in published guides, not read on Apple's page or on a phone: the screen
/// says that names may differ.
public enum WakeGuide {
    public static let title = "Good morning when you wake"
    public static let intro = "Amika can greet you as you get up, without opening the app."
    public static let hersTitle = "An alarm you ask Amika for"
    public static let hers = "In the morning it has an “I'm up” button beside Stop. Tap it and her greeting comes. There's nothing to set up."
    public static let clockTitle = "Your Clock alarm"
    public static let clockSteps = [
        "Open the Shortcuts app and tap Automation.",
        "Tap +, then Alarm.",
        "Choose Is Stopped, and the alarm you wake to.",
        "Choose Run Immediately, then Next.",
        "Search for Amika and pick I'm Up.",
    ]
    public static let nightTitle = "While you sleep"
    public static let nightSteps = [
        "Amika gets tomorrow ready at night while your iPhone charges, when iOS lets her.",
        "To be sure of it, add one more automation: Charger, Is Connected, Run Immediately, then Amika's Tidy Her Memory.",
        "Her checkup in Settings, About shows when she last did it.",
    ]
    public static let focus = "To have her say less in a Focus, open iOS Settings, Focus, pick one, and add Amika's filter. "
        + "Alarms and reminders you set always come through."
    public static let footer = "Names in Shortcuts may differ a little on your iPhone. Your quiet hours still count: "
        + "if you're up inside them, she waits until they end. She says nothing when the day is empty."
}
