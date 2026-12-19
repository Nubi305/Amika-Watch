"""lint_intent_text.py: the sentence that got builds 15 to 21 dropped by App Store Connect is caught, and so is each
other place an App Intent's text lives; the app's own view text, test files and type names are left alone."""
from pathlib import Path

import lint_intent_text

ROOT = Path(__file__).resolve().parents[2]


def tree(tmp_path, body, name="AmikaWatch/Interaction/Intents.swift", imports=True):
    f = tmp_path / name
    f.parent.mkdir(parents=True, exist_ok=True)
    f.write_text(("import AppIntents\n" if imports else "import SwiftUI\n") + body, encoding="utf-8")
    return tmp_path


def test_the_sentence_apple_refused_is_caught(tmp_path):
    root = tree(tmp_path, 'struct S: AppIntent {\n'
                '    static var description: IntentDescription { IntentDescription("Saves an idea for Amika. It is sent to your iPhone when it is near.") }\n}\n')
    found = lint_intent_text.problems(root)
    assert len(found) == 1 and "Intents.swift:3" in found[0] and "'iPhone'" in found[0]


def test_every_kind_of_intent_text_is_read(tmp_path):
    body = '''struct A: AppIntent {
    static var title: LocalizedStringResource { "Ask Siri for Amika" }
    @Parameter(title: "Your iPad name", requestValueDialog: "Which Apple device?")
    var device: String
}
struct P: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: A(), phrases: [
            "Talk to \\(.applicationName)",
            "Use \\(.applicationName) on iOS"
        ], shortTitle: "Talk on watchOS", systemImageName: "mic")
    }
}
struct E: AppEntity {
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "On macOS") }
}
'''
    found = "\n".join(lint_intent_text.problems(tree(tmp_path, body)))
    for word in ("'Siri'", "'iPad'", "'Apple'", "'iOS'", "'watchOS'", "'macOS'"):
        assert word in found, word


def test_view_text_tests_comments_and_type_names_are_left_alone(tmp_path):
    tree(tmp_path, 'struct V: View { var body: some View { Text("Change settings on your iPhone.") } }\n',
         name="AmikaWatch/Views/WatchViews.swift", imports=False)
    tree(tmp_path, 'struct SiriAddReminderIntent: AppIntent {\n'
                   '    static var title: LocalizedStringResource { "Add a Reminder" }  // asked through Siri on the iPhone\n'
                   '    func perform() async throws -> some IntentResult & ProvidesDialog { .result(dialog: "Sent to your iPhone") }\n}\n',
         name="AmikaPhone/Intents/SiriToolIntents.swift")
    tree(tmp_path, 'struct T { let s = IntentDescription("on the iPhone") }\n', name="AmikaPhoneTests/ITests.swift")
    assert lint_intent_text.problems(tmp_path) == []


def test_the_repo_has_none():
    assert lint_intent_text.problems(ROOT) == []
