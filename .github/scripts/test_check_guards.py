"""check_guards: each guard passes on the repository and fails on a violation planted in a temp copy of it."""
import shutil
from pathlib import Path

import pytest

import check_guards as g

ROOT = Path(__file__).resolve().parents[2]
COPY = ["AmikaWatch", "AmikaComplication", "Shared", "AmikaPhone", "AmikaWidgets", "AmikaShare", "AmikaCore/Sources",
        "AmikaCore/Package.swift", "AmikaVoiceKit/Package.swift", "Config", "project.yml", "amika-watch-bridge/bridge", "amika-watch-bridge/main.py",
        "amika-watch-bridge/requirements.txt", "amika-watch-bridge/requirements-dev.txt"]


@pytest.fixture
def repo(tmp_path: Path) -> Path:
    for item in COPY:
        src, dst = ROOT / item, tmp_path / item
        dst.parent.mkdir(parents=True, exist_ok=True)
        if src.is_dir():
            shutil.copytree(src, dst, ignore=shutil.ignore_patterns("*.xcassets", "__pycache__", "*.png"))
        else:
            shutil.copy(src, dst)
    return tmp_path


def plant(root: Path, path: str, text: str) -> None:
    f = root / path
    f.parent.mkdir(parents=True, exist_ok=True)
    f.write_text((f.read_text() if f.exists() else "") + "\n" + text + "\n")


def edit(root: Path, path: str, old: str, new: str) -> None:
    f = root / path
    text = f.read_text()
    assert old in text, f"{old!r} not in {path}: update this test"
    f.write_text(text.replace(old, new, 1))


def test_the_repository_passes_every_guard():
    assert g.run(ROOT) == []


def test_the_copy_passes_too(repo):
    assert g.run(repo) == []


# --- lexer -----------------------------------------------------------------------------------------------------------

def test_lexer_drops_comments_and_keeps_strings_apart():
    lexed = g.lex_swift('let a = "http://x" // URLSession here\n/* AVCapture /* nested */ */ let b = 1')
    assert "URLSession" not in lexed.code and "AVCapture" not in lexed.code and "http" not in lexed.code
    assert (1, "http://x") in lexed.strings
    assert "let b = 1" in lexed.code


def test_lexer_follows_interpolation_with_quotes_inside():
    lexed = g.lex_swift('trace("type=\\(reply["type"] as? String ?? "?")") ; URLSession.shared')
    assert "URLSession.shared" in lexed.code
    assert "reply[" in lexed.code  # interpolated code is code


def test_lexer_reads_raw_and_multiline_strings():
    lexed = g.lex_swift('let r = #"a "quoted" http://b"#\nlet m = """\nURLSession\n"""\nNWConnection()')
    assert "NWConnection" in lexed.code and "URLSession" not in lexed.code
    assert any("http://b" in s for _, s in lexed.strings)


def test_a_comment_mentioning_a_banned_api_is_fine(repo):
    plant(repo, "AmikaWatch/Extra.swift", "// We never use URLSession or AVCaptureSession here, see spec 2.2.")
    assert g.no_network_on_watch(repo) == [] and g.no_camera_on_watch(repo) == []


# --- one planted violation per guard ---------------------------------------------------------------------------------

@pytest.mark.parametrize("folder", ["AmikaWatch", "AmikaComplication", "Shared"])
def test_camera_in_a_watch_target_fails(repo, folder):
    plant(repo, f"{folder}/Cam.swift", "import AVFoundation\nlet s = AVCaptureSession()")
    assert any("Cam.swift" in p for p in g.no_camera_on_watch(repo))


def test_camera_on_the_iphone_is_fine(repo):
    plant(repo, "AmikaPhone/Cam2.swift", "let s = AVCaptureSession()")
    assert g.no_camera_on_watch(repo) == []


@pytest.mark.parametrize("line", ["let t = URLSession.shared.dataTask(with: u)", "let c = NWConnection(host: h, port: p, using: .tcp)",
                                  "var w: URLSessionWebSocketTask?", 'let u = URL(string: "http://192.168.1.10:8000")',
                                  "let c = try BridgeClient(baseURL: u, apiKey: k, transport: URLSessionTransport())"])
def test_network_in_a_watch_target_fails(repo, line):
    plant(repo, "AmikaWatch/Net.swift", line)
    assert any("Net.swift" in p for p in g.no_network_on_watch(repo))


@pytest.mark.parametrize("line", ['req.setValue(k, forHTTPHeaderField: "X-API-Key")', "let q: [String: Any] = [kSecClass as String: 1]",
                                  "SecItemCopyMatching(q as CFDictionary, &out)", "var apiKey = \"\""])
def test_a_key_or_keychain_in_a_watch_target_fails(repo, line):
    plant(repo, "Shared/Key.swift", line)
    assert any("Key.swift" in p for p in g.no_keys_on_watch(repo))


def test_a_token_field_in_a_wc_payload_fails(repo):
    edit(repo, "AmikaCore/Sources/AmikaCore/WCMessage.swift", "public struct TextRequest: Sendable, Equatable {\n",
         "public struct TextRequest: Sendable, Equatable {\n    public var bridgeToken: String\n")
    assert any("TextRequest.bridgeToken" in p for p in g.no_keys_in_wc_messages(repo))


def test_a_secret_in_a_nested_wc_payload_type_fails(repo):
    edit(repo, "AmikaCore/Sources/AmikaCore/WCMessage.swift", "public struct WatchContext: Sendable, Equatable {\n",
         "public struct WatchContext: Sendable, Equatable {\n    public var apiKey: String?\n")
    assert any("WatchContext.apiKey" in p for p in g.no_keys_in_wc_messages(repo))


def test_a_secret_wire_key_fails(repo):
    edit(repo, "AmikaCore/Sources/AmikaCore/WCMessage.swift", '"bridge_url": m.bridgeURL,',
         '"bridge_url": m.bridgeURL, "api_key": "x",')
    assert any('"api_key"' in p for p in g.no_keys_in_wc_messages(repo))


def test_a_remote_package_in_project_yml_fails(repo):
    edit(repo, "project.yml", "packages:\n", "packages:\n  Sentry:\n    url: https://github.com/getsentry/sentry-cocoa\n"
         "    from: 8.0.0\n")
    problems = g.no_remote_packages_or_analytics(repo)
    assert any("remote package Sentry" in p for p in problems) and any("Sentry (no analytics" in p for p in problems)


def test_a_remote_package_in_package_swift_fails(repo):
    edit(repo, "AmikaCore/Package.swift", "targets:", 'dependencies: [.package(url: "https://example.com/x.git", from: "1.0.0")],\n    targets:')
    assert any("Package.swift" in p for p in g.no_remote_packages_or_analytics(repo))


def test_fluidaudio_is_allowed_only_with_an_exact_pin(repo):
    assert g.no_remote_packages_or_analytics(repo) == []
    edit(repo, "AmikaVoiceKit/Package.swift", 'exact: "0.18.5"', 'from: "0.18.5"')
    assert any("must be pinned with exact:" in p for p in g.no_remote_packages_or_analytics(repo))


def test_swift_crypto_is_allowed_only_with_an_exact_pin(repo):
    edit(repo, "AmikaCore/Package.swift", 'exact: "4.5.2"', 'from: "4.5.2"')
    assert any("swift-crypto.git must be pinned with exact:" in p for p in g.no_remote_packages_or_analytics(repo))


def test_an_analytics_import_fails(repo):
    plant(repo, "AmikaPhone/Track.swift", "import FirebaseAnalytics")
    assert any("Track.swift" in p for p in g.no_remote_packages_or_analytics(repo))


@pytest.mark.parametrize("first", ["import Foundation", "import os", "@preconcurrency import AVFoundation", "public import AmikaCore"])
@pytest.mark.parametrize("line", ["import FirebaseAnalytics", "@preconcurrency import Sentry", "private import KSCrashSinks",
                                  "import class KSCrashInstallations.CrashInstallation"])
def test_a_forbidden_import_fails_on_any_line(repo, first, line):
    # The second of two import lines was swallowed by a \s that crossed the newline (review-58).  (plant adds an empty first line.)
    plant(repo, "AmikaPhone/Track.swift", f"{first}\n{line}\nimport UIKit\n")
    assert any("Track.swift:3:" in p for p in g.no_remote_packages_or_analytics(repo))


def test_a_forbidden_import_after_a_semicolon_fails(repo):
    plant(repo, "AmikaPhone/Track.swift", "import Foundation; import Sentry")
    assert any("Track.swift:" in p for p in g.no_remote_packages_or_analytics(repo))


def test_kscrash_is_pinned_to_the_version_that_was_read(repo):
    assert g.no_remote_packages_or_analytics(repo) == []
    pin = "KSCrash.git\n    exactVersion: 2.6.1"
    for other, said in [("from: 2.6.1", "KSCrash must be pinned"), ("branch: master", "KSCrash must be pinned"),
                        ("majorVersion: 2.6.1", "KSCrash must be pinned"), ("exactVersion: 2.6.2", "KSCrash must stay at 2.6.1")]:
        edit(repo, "project.yml", pin, f"KSCrash.git\n    {other}")
        assert any(said in p for p in g.no_remote_packages_or_analytics(repo)), other
        edit(repo, "project.yml", f"KSCrash.git\n    {other}", pin)


def test_an_analytics_python_package_fails(repo):
    plant(repo, "amika-watch-bridge/requirements.txt", "sentry-sdk==2.0.0")
    assert any("sentry-sdk" in p for p in g.no_remote_packages_or_analytics(repo))


def test_aps_environment_fails(repo):
    edit(repo, "Config/Entitlements/AmikaPhone.entitlements", "<dict>",
         "<dict>\n\t<key>aps-environment</key>\n\t<string>development</string>")
    assert any("AmikaPhone.entitlements" in p for p in g.no_push_entitlement(repo))


@pytest.mark.parametrize("call", ["session.sendMessage(d, replyHandler: nil) { _ in }",
                                  "session.sendMessage(d, replyHandler: nil, errorHandler: nil)",
                                  "session.sendMessage(d, replyHandler: nil, errorHandler: { [weak self] _ in })",
                                  "WCSession.default.sendMessageData(data, replyHandler: nil)",
                                  "session.sendMessage(d, replyHandler: { r in\n    print(r)\n})"])
def test_a_send_without_a_real_error_handler_fails(repo, call):
    plant(repo, "AmikaWatch/Send.swift", f"func f() {{\n    {call}\n}}")
    assert any("Send.swift" in p for p in g.wc_send_has_error_handler(repo))


@pytest.mark.parametrize("call", ["session.sendMessage(d, replyHandler: nil) { error in log(error) }",
                                  "session.sendMessage(d, replyHandler: nil, errorHandler: onError)",
                                  "session.sendMessage(d, replyHandler: { _ in }, errorHandler: { e in\n    retry(e)\n})"])
def test_a_send_with_an_error_handler_passes(repo, call):
    plant(repo, "AmikaWatch/Send.swift", f"func f() {{\n    {call}\n}}")
    assert g.wc_send_has_error_handler(repo) == []


@pytest.mark.parametrize("call", ["connectivity.send(.talkStart(id: i, sessionId: s, timestamp: 0)) { _ in }",
                                  "connectivity.send(m, onError: { _ in })"])
def test_an_empty_on_error_to_the_watch_send_fails(repo, call):
    plant(repo, "AmikaWatch/Send.swift", f"func f() {{\n    {call}\n}}")
    assert any("Send.swift" in p and "empty onError" in p for p in g.wc_send_has_error_handler(repo))


def test_a_logged_on_error_to_the_watch_send_passes(repo):
    plant(repo, "AmikaWatch/Send.swift", 'func f() {\n    connectivity.send(m, onError: AmikaLog.sendFailed("x"))\n'
          '    connectivity.send(m) { [weak self] e in self?.retry(e) }\n}')
    assert g.wc_send_has_error_handler(repo) == []


def test_a_digest_sent_by_send_message_fails(repo):
    plant(repo, "AmikaPhone/Extra.swift", "func f() { session.sendMessage(WCMessage.digestPush(p).dictionary(), "
          "replyHandler: nil) { e in log(e) } }")
    assert any("digest_push sent by ['sendMessage']" in p for p in g.wc_channels(repo))


def test_settings_by_transfer_user_info_fails(repo):
    plant(repo, "AmikaPhone/Extra.swift", "func f() { WCSession.default.transferUserInfo(WCMessage.settings(s).dictionary()) }")
    assert any("settings sent by ['transferUserInfo']" in p for p in g.wc_channels(repo))


def test_application_context_with_another_message_fails(repo):
    plant(repo, "AmikaPhone/Extra.swift", "func f() { try? WCSession.default.updateApplicationContext(msg.dictionary()) }")
    assert any("carries settings only" in p for p in g.wc_channels(repo))


def test_the_setup_stage_through_setup_wire_context_is_fine(repo):
    plant(repo, "AmikaPhone/Extra.swift", "func f() {\n    try? WCSession.default.updateApplicationContext("
          "SetupWire.context(previous: previous, settings: nil, setup: wire))\n}")
    assert not any("Extra.swift" in p for p in g.wc_channels(repo))


@pytest.mark.parametrize("call", [
    "updateApplicationContext(SetupWire.context(previous: previous, settings: nil, setup: wire).merging(extra) { a, _ in a })",
    "updateApplicationContext(SetupWire.context(previous: previous, settings: nil, setup: other))",
    "updateApplicationContext(SetupWire.context(previous: [:], settings: nil, setup: wire))",
    "updateApplicationContext(SetupWire.context(previous: previous, settings: payload, setup: wire))",
    "updateApplicationContext([\"setup\": wire, \"look\": x])",
    "updateApplicationContext(payload); _ = SetupWire.context(previous: previous, settings: nil, setup: wire)",
])
def test_any_other_payload_on_an_application_context_line_still_fails(repo, call):
    plant(repo, "AmikaPhone/Extra.swift", f"func f() {{\n    try? WCSession.default.{call}\n}}")
    assert any("Extra.swift" in p and "carries settings only" in p for p in g.wc_channels(repo))


def test_the_digest_send_moving_out_of_sight_fails(repo):
    edit(repo, "AmikaPhone/Services/PhoneServices.swift", "transferUserInfo(WCMessage.digestPush(push).dictionary())",
         "transferUserInfo(payload)")
    assert any("no transferUserInfo(... digest_push" in p for p in g.wc_channels(repo))


def test_path_monitoring_on_the_watch_is_fine(repo):
    plant(repo, "AmikaWatch/Path.swift", "let m = NWPathMonitor()")
    assert g.no_network_on_watch(repo) == []


def test_continuous_is_fine_only_while_look_refuses_it(repo):
    assert g.non_goals(repo) == []
    edit(repo, "amika-watch-bridge/bridge/app.py", 'error="not_in_v1"', 'error=""')
    assert any('"continuous" without /look refusing it' in p for p in g.non_goals(repo))


def test_a_dm_source_fails(repo):
    edit(repo, "amika-watch-bridge/bridge/schemas.py", 'MailSource = Literal["gmail", "outlook"]',
         'MailSource = Literal["gmail", "outlook", "whatsapp"]')
    problems = g.non_goals(repo)
    assert any("schemas.py" in p and "mail source ['whatsapp']" in p for p in problems)


def test_a_telegram_client_in_the_app_fails(repo):
    plant(repo, "AmikaPhone/Dm.swift", "struct TelegramSource {}")
    assert any("Dm.swift" in p for p in g.non_goals(repo))


@pytest.mark.parametrize("line", ['let body = ["mode": "continuous"]', 'let body = ["desk_mode": true]'])
def test_desk_mode_fails(repo, line):
    plant(repo, "AmikaPhone/Desk.swift", line)
    assert any("Desk.swift" in p for p in g.non_goals(repo))


def test_the_desk_mode_placeholder_is_fine(repo):
    plant(repo, "AmikaPhone/Desk.swift", 'enum DeskMode { static let title = "Desk Mode" }')
    assert g.non_goals(repo) == []


def test_a_second_persona_prompt_fails(repo):
    plant(repo, "AmikaPhone/Prompt.swift", 'let prompt = "You are Amika, a cheerful companion."')
    plant(repo, "amika-watch-bridge/bridge/prompt.py", 'PROMPT = "You are Amika, a cheerful companion."')
    problems = g.non_goals(repo)
    assert any("Prompt.swift" in p for p in problems) and any("prompt.py" in p for p in problems)


def test_an_llm_session_outside_lite_fails(repo):
    plant(repo, "AmikaWatch/Llm.swift", "let s = LanguageModelSession(instructions: x)")
    assert any("Llm.swift" in p for p in g.non_goals(repo))


def test_the_lite_prompt_is_the_documented_exception(repo):
    plant(repo, "AmikaPhone/Services/LiteAmika.swift", 'let extra = "You are Amika."')
    assert g.non_goals(repo) == []


def test_the_iphone_mind_is_the_other_documented_exception(repo):
    # D-70, docs/PHONE_BRAIN.md: the iPhone's own mind, in its one file; anywhere else in the app it is still refused.
    plant(repo, "AmikaPhone/Services/PhoneBrain.swift", "let s = LanguageModelSession(instructions: x)")
    assert g.non_goals(repo) == []
    plant(repo, "AmikaPhone/Services/OtherBrain.swift", "let s = LanguageModelSession(instructions: x)")
    assert any("OtherBrain.swift" in p and "outside Lite" in p for p in g.non_goals(repo))


def test_ui_snapshot_needs_a_main_actor_function(tmp_path):
    """CI run 47259536886: `try? element.snapshot().frame` in a nested nonisolated func stopped the iPhone UI build."""
    bad = tmp_path / "AmikaPhoneUITests" / "Bad.swift"
    bad.parent.mkdir(parents=True)
    bad.write_text(
        "import XCTest\nfinal class Bad: XCTestCase {\n"
        "    private func reach(_ element: XCUIElement) -> Bool {\n"
        "        func visible() -> Bool {\n"
        "            guard let f = try? element.snapshot().frame else { return false }  // .snapshot() in a comment\n"
        "            return !f.isEmpty\n        }\n        return visible()\n    }\n}\n")
    problems = g.ui_snapshot_on_main_actor(tmp_path)
    assert len(problems) == 1 and "Bad.swift:5" in problems[0]


def test_ui_snapshot_in_a_main_actor_function_or_type_passes(tmp_path):
    ok = tmp_path / "AmikaWatchUITests" / "Ok.swift"
    ok.parent.mkdir(parents=True)
    ok.write_text(
        "import XCTest\nfinal class Ok: XCTestCase {\n"
        "    @MainActor  // snapshot() is main-actor\n"
        "    func testOrder() throws {\n        let labels = try XCUIApplication().snapshot().label\n    }\n}\n"
        "@MainActor final class AllMain: XCTestCase {\n"
        "    func testIt() throws { _ = try XCUIApplication().snapshot() }\n}\n")
    assert g.ui_snapshot_on_main_actor(tmp_path) == []


def test_an_index_from_a_count_is_refused_in_the_live_chat_tests_only(tmp_path):
    line = "import XCTest\nfunc f(_ q: XCUIElementQuery) {\n    let n = q.count\n    _ = q.element(boundBy: n - 1).label\n" \
           "    _ = q.element(boundBy: 0)  // element(boundBy: n)\n}\n"
    for folder, name in (("AmikaPhoneUITests", "StormBad.swift"), ("AmikaPhoneUITests", "ReleaseProbeUITests.swift"),
                         ("AmikaWatchUITests", "StormWatchBad.swift"), ("AmikaPhoneUITests", "OtherUITests.swift")):
        f = tmp_path / folder / name
        f.parent.mkdir(parents=True, exist_ok=True)
        f.write_text(line)
    problems = g.no_count_then_index_in_live_chat_tests(tmp_path)
    assert len(problems) == 3 and all(":4:" in p for p in problems), problems
    assert not any("OtherUITests" in p for p in problems)


def test_a_second_let_of_one_name_in_one_block_is_caught(tmp_path):
    """CI run 47264856704: a second `let pair` in one UI test stopped the iPhone UI build; a Linux parse passes it."""
    bad = tmp_path / "AmikaPhoneUITests" / "Bad.swift"
    bad.parent.mkdir(parents=True)
    bad.write_text(
        "import XCTest\nfinal class Bad: XCTestCase {\n"
        "    func testPair() {\n"
        "        let pair = XCUIApplication().buttons[\"pair\"]\n"
        "        pair.tap()  // let pair in a comment is not a declaration\n"
        "        print(\"let pair = in a string\")\n"
        "        let pair = XCUIApplication().buttons[\"pair\"]\n"
        "    }\n"
        "    var count = 0\n"
        "    @MainActor\n"
        "    var count: Int { 1 }\n"
        "}\n")
    problems = g.no_redeclared_locals(tmp_path)
    assert len(problems) == 2, problems
    assert "Bad.swift:7: `pair`" in problems[0] and "first at line 4" in problems[0]
    assert "Bad.swift:11: `count`" in problems[1]


def test_shadowing_guards_cases_and_conditions_pass(tmp_path):
    """What Xcode builds: names in an inner block, a guard shadowing a local (BridgeBrowser.swift), one name in each
    case of a switch or branch of an #if, a condition going on over several lines, an attribute on its own line."""
    ok = tmp_path / "AmikaWatch" / "Ok.swift"
    ok.parent.mkdir(parents=True)
    ok.write_text(
        "struct Ok {\n"
        "    @Parameter(title: \"Idea\")\n"
        "    var idea: String\n"
        "    func run(_ state: Int, _ data: Data?) {\n"
        "        let failure: Bool?\n"
        "        switch state {\n"
        "        case 1:\n            let x = 1\n            print(x)\n"
        "        default:\n            let x = 2\n            print(x)\n"
        "        }\n"
        "        failure = nil\n"
        "        guard let failure else { return }\n"
        "        guard let data,\n"
        "              let text = String(data: data, encoding: .utf8),\n"
        "              let first = text.first else { return }\n"
        "        if let text = Optional(\"a\"),\n           let first = text.first { print(first) }\n"
        "        for idea in [1] { let idea = idea + 1; print(idea) }\n"
        "        #if os(watchOS)\n        let side = 1\n        #else\n        let side = 2\n        #endif\n"
        "        let total = 1 +\n            2\n"
        "        print(failure, first, side, total)\n"
        "    }\n"
        "}\n")
    assert g.no_redeclared_locals(tmp_path) == []


def test_a_bare_system_voice_in_the_apps_is_caught(tmp_path):
    bad = tmp_path / "AmikaWatch" / "Views" / "Bad.swift"
    bad.parent.mkdir(parents=True)
    bad.write_text("import AVFoundation\n// AVSpeechSynthesizer() in a comment is fine\nlet note = \"AVSpeechSynthesizer()\"\n"
                   "final class V {\n    private let speech = AVSpeechSynthesizer( )\n}\n")
    problems = g.system_voice_moves_her_mouth(tmp_path)
    assert len(problems) == 1 and problems[0].startswith("AmikaWatch/Views/Bad.swift:5:"), problems


def test_mouth_speech_itself_and_mouth_speech_users_pass(tmp_path):
    inner = tmp_path / "Shared" / "MouthSpeech.swift"
    inner.parent.mkdir(parents=True)
    inner.write_text("final class MouthSpeech { let synthesizer = AVSpeechSynthesizer() }\n")
    user = tmp_path / "AmikaPhone" / "Ok.swift"
    user.parent.mkdir(parents=True)
    user.write_text("final class P { private let speech = MouthSpeech()\n var d: AVSpeechSynthesizerDelegate? }\n")
    assert g.system_voice_moves_her_mouth(tmp_path) == []


def test_the_apps_have_no_bare_system_voice():
    assert g.system_voice_moves_her_mouth(ROOT) == []


def test_a_modifier_on_a_view_that_may_render_nothing_is_caught(tmp_path):
    """CI run 47296620287: LinkBanners() (a VStack of `if`s) with .padding and a sort priority made a 40 x 4 pt
    element the audit failed when no banner was up."""
    bad = tmp_path / "AmikaPhone" / "Views" / "Bad.swift"
    bad.parent.mkdir(parents=True)
    bad.write_text(
        "struct Banners: View {\n"
        "    var body: some View {\n"
        "        VStack(spacing: 8) {\n"
        "            if a { Text(\"A\") }\n"
        "            if let b { Text(b) }\n"
        "        }\n"
        "    }\n"
        "}\n"
        "struct Cycle: View {\n"
        "    var body: some View {\n"
        "        if PetDebug.cycling { Button(\"Next\") {} }\n"
        "    }\n"
        "}\n"
        "struct Home: View {\n"
        "    var body: some View {\n"
        "        VStack {\n"
        "            Banners()\n"
        "                .padding(.horizontal, 20)\n"
        "            Cycle().accessibilitySortPriority(2)\n"
        "        }\n"
        "    }\n"
        "}\n")
    problems = g.no_modifiers_on_views_that_may_be_empty(tmp_path)
    assert len(problems) == 2, problems
    assert "Bad.swift:17: .padding on Banners()" in problems[0]
    assert "Bad.swift:19: .accessibilitySortPriority on Cycle()" in problems[1]


def test_views_that_always_render_or_bare_uses_pass(tmp_path):
    """An if with an else, a view with something outside its ifs, and a may-be-empty view used bare in a container
    that carries the modifiers."""
    ok = tmp_path / "AmikaPhone" / "Views" / "Ok.swift"
    ok.parent.mkdir(parents=True)
    ok.write_text(
        "struct Either: View {\n"
        "    var body: some View {\n"
        "        if a { Text(\"A\") } else { Text(\"B\") }\n"
        "    }\n"
        "}\n"
        "struct Some: View {\n"
        "    var body: some View {\n"
        "        VStack {\n"
        "            Text(\"Always\")\n"
        "            if a { Text(\"A\") }\n"
        "        }\n"
        "    }\n"
        "}\n"
        "struct Maybe: View {\n"
        "    var body: some View {\n"
        "        Group { if a { Text(\"A\") } }\n"
        "    }\n"
        "}\n"
        "struct Home: View {\n"
        "    var body: some View {\n"
        "        VStack {\n"
        "            Text(\"Hi\")\n"
        "            Maybe()\n"
        "            Either().padding()\n"
        "            Some().padding()\n"
        "        }\n"
        "        .padding(.horizontal, 20)\n"
        "    }\n"
        "}\n")
    assert g.no_modifiers_on_views_that_may_be_empty(tmp_path) == []


def test_a_will_present_without_the_ui_test_check_is_caught(tmp_path):
    bad = tmp_path / "AmikaPhone" / "Services" / "Bad.swift"
    bad.parent.mkdir(parents=True)
    bad.write_text(
        "extension X: UNUserNotificationCenterDelegate {\n"
        "    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,\n"
        "                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {\n"
        "        completionHandler([.banner])\n"
        "    }\n"
        "}\n")
    problems = g.ui_tests_show_no_notification_banners(tmp_path)
    assert len(problems) == 2, problems
    assert "Bad.swift:2: willPresent" in problems[0]
    assert "no launch path removes" in problems[1]


def test_will_present_through_the_ui_test_check_and_a_clearing_launch_pass(tmp_path):
    ok = tmp_path / "AmikaPhone" / "Services" / "Ok.swift"
    ok.parent.mkdir(parents=True)
    ok.write_text(
        "final class N {\n"
        "    func attach() {\n"
        "        if UITestIsolation.clearsNotificationsAtLaunch(arguments: ProcessInfo.processInfo.arguments) {\n"
        "            center.removeAllPendingNotificationRequests()\n"
        "            center.removeAllDeliveredNotifications()\n"
        "        }\n"
        "    }\n"
        "}\n"
        "extension N: UNUserNotificationCenterDelegate {\n"
        "    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,\n"
        "                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {\n"
        "        let shown = UITestIsolation.presentsInForeground(true, arguments: [])\n"
        "        completionHandler(shown ? [.banner] : [])\n"
        "    }\n"
        "}\n")
    assert g.ui_tests_show_no_notification_banners(tmp_path) == []


def test_view_that_fits_on_the_iphone_is_flagged(tmp_path):
    bad = tmp_path / "AmikaPhone" / "Views" / "Bad.swift"
    bad.parent.mkdir(parents=True)
    bad.write_text(
        "struct Chips: View {\n"
        "    var body: some View {\n"
        "        ViewThatFits {\n"
        "            HStack { Text(\"a\") }\n"
        "            VStack { Text(\"a\") }\n"
        "        }\n"
        "    }\n"
        "}\n")
    problems = g.no_view_that_fits_on_iphone(tmp_path)
    assert len(problems) == 1 and "Bad.swift:3: ViewThatFits" in problems[0], problems


def test_view_that_fits_in_a_comment_and_a_size_chosen_layout_pass(tmp_path):
    ok = tmp_path / "AmikaPhone" / "Views" / "Ok.swift"
    ok.parent.mkdir(parents=True)
    ok.write_text(
        "struct Chips: View {\n"
        "    @Environment(\\.dynamicTypeSize) private var typeSize\n"
        "    var body: some View {\n"
        "        // Not ViewThatFits: its unchosen copy audits as clipped.\n"
        "        if typeSize >= .xLarge { VStack { Text(\"a\") } } else { HStack { Text(\"a\") } }\n"
        "    }\n"
        "}\n")
    assert g.no_view_that_fits_on_iphone(tmp_path) == []


def test_ui_snapshot_inside_main_actor_assume_isolated_passes(tmp_path):
    """Run 47437996197: scrollIntoReach's callers are nonisolated, so its one snapshot runs in MainActor.assumeIsolated."""
    ok = tmp_path / "AmikaPhoneUITests" / "Ok.swift"
    ok.parent.mkdir(parents=True)
    ok.write_text(
        "import XCTest\nfinal class Ok: XCTestCase {\n"
        "    private func reach(_ element: XCUIElement) -> Bool {\n"
        "        func visible() -> Bool {\n"
        "            let frame: CGRect? = MainActor.assumeIsolated { (try? element.snapshot())?.frame }\n"
        "            return frame != nil\n        }\n        return visible()\n    }\n}\n")
    assert g.ui_snapshot_on_main_actor(tmp_path) == []


def test_ui_snapshot_after_a_closed_assume_isolated_is_still_caught(tmp_path):
    bad = tmp_path / "AmikaPhoneUITests" / "Bad.swift"
    bad.parent.mkdir(parents=True)
    bad.write_text(
        "import XCTest\nfinal class Bad: XCTestCase {\n"
        "    private func reach(_ element: XCUIElement) -> Bool {\n"
        "        MainActor.assumeIsolated { print(1) }; let f = try? element.snapshot().frame\n"
        "        return f != nil\n    }\n}\n")
    problems = g.ui_snapshot_on_main_actor(tmp_path)
    assert len(problems) == 1 and "Bad.swift:4" in problems[0], problems


def test_wait_for_expectations_in_a_ui_test_fails(tmp_path):
    """Probe run 47561575276: DeviceDayUITests' waitForExpectations stopped the Mac compile (F-build-75)."""
    bad = tmp_path / "AmikaPhoneUITests" / "Bad.swift"
    bad.parent.mkdir(parents=True)
    bad.write_text("import XCTest\nfinal class Bad: XCTestCase {\n    func test() {\n"
                   "        expectation(for: NSPredicate(value: true), evaluatedWith: nil)\n"
                   "        waitForExpectations(timeout: 1)\n    }\n}\n")
    problems = g.no_wait_for_expectations_in_ui_tests(tmp_path)
    assert len(problems) == 1 and "Bad.swift:5:" in problems[0], problems


def test_xctwaiter_and_a_comment_naming_wait_for_expectations_pass(tmp_path):
    ok = tmp_path / "AmikaWatchUITests" / "Ok.swift"
    ok.parent.mkdir(parents=True)
    ok.write_text("import XCTest\nfinal class Ok: XCTestCase {\n    func test() {\n"
                  "        // XCTWaiter, not waitForExpectations( : F-build-75\n"
                  "        let e = expectation(for: NSPredicate(value: true), evaluatedWith: nil)\n"
                  "        XCTAssertEqual(XCTWaiter.wait(for: [e], timeout: 1), .completed)\n    }\n}\n")
    assert g.no_wait_for_expectations_in_ui_tests(tmp_path) == []


def test_an_int_product_or_shift_past_32_bits_fails(tmp_path):
    bad = tmp_path / "AmikaCore" / "Sources" / "AmikaCore" / "Bad.swift"
    bad.parent.mkdir(parents=True)
    bad.write_text("enum Bad {\n    static func f(_ m: Int) -> Bool { m < 86_400 * 1_000_000 }\n"
                   "    static func g(_ v: Int) -> Double { Double(v) / Double(1 << 53) }\n}\n")
    problems = g.no_int_that_overflows_on_the_watch(tmp_path)
    assert len(problems) == 2 and "Bad.swift:2:" in problems[0] and "Bad.swift:3:" in problems[1], problems


def test_a_64_bit_type_on_the_line_a_small_product_a_float_and_a_comment_pass(tmp_path):
    ok = tmp_path / "Shared" / "Ok.swift"
    ok.parent.mkdir(parents=True)
    ok.write_text("enum Ok {\n    static let a: UInt64 = 2_900 * 1_048_576\n    static let b = Int64(86_400) * 1_000_000\n"
                  "    static let c = 200 * 1_048_576\n    static let d = 0.5 * 3_000_000_000.0\n"
                  "    // 86_400 * 1_000_000 does not fit an Int on the Watch\n    static let e = 1 << 20\n}\n")
    assert g.no_int_that_overflows_on_the_watch(tmp_path) == []


def test_a_start_state_outside_debug_is_flagged(tmp_path):
    bad = tmp_path / "AmikaPhone" / "Bad.swift"
    bad.parent.mkdir(parents=True)
    bad.write_text(
        "#if DEBUG\n"
        "let fine = UITestStartState.named(in: [])\n"
        "#else\n"
        "let wrong = UITestStartState.named(in: [])\n"
        "#endif\n"
        "func launch() { UITestStart.apply() }\n")
    problems = g.start_state_only_in_debug(tmp_path)
    assert len(problems) == 2, problems
    assert "Bad.swift:4: UITestStartState outside #if DEBUG" in problems[0]
    assert "Bad.swift:6: UITestStart outside #if DEBUG" in problems[1]


def test_a_start_state_inside_debug_or_in_a_comment_passes(tmp_path):
    ok = tmp_path / "AmikaPhone" / "Ok.swift"
    ok.parent.mkdir(parents=True)
    ok.write_text(
        "// Debug only: -AmikaStartState, UITestStartState.\n"
        "#if DEBUG\n"
        "#if os(iOS)\n"
        "let a = UITestStartState.named(in: [])\n"
        "#endif\n"
        "enum UITestStart { static func apply() {} }\n"
        "#endif\n"
        "init() {\n"
        "    #if DEBUG\n"
        "    UITestStart.apply()\n"
        "    #endif\n"
        "}\n")
    assert g.start_state_only_in_debug(tmp_path) == []


def test_her_messages_read_on_an_intents_turn_is_caught(tmp_path):
    f = tmp_path / "AmikaPhone" / "Services" / "PhoneHands.swift"
    f.parent.mkdir(parents=True)
    f.write_text(
        "// PhoneHerMessages.shared.command(text) in a comment is fine\n"
        "if let order = PhoneHerMessages.shared.command(text) { }\n"
        "if !notTheirsTurn, let send = PhoneHerMessages.shared.sendOrder(text) { }\n"
        "if let send = PhoneHerMessages.shared.sendOrder(text) { }\n")
    problems = g.her_messages_never_from_an_intents_turn(tmp_path)
    assert len(problems) == 2, problems
    assert "PhoneHands.swift:2: PhoneHerMessages.shared.command" in problems[0]
    assert "PhoneHands.swift:4: PhoneHerMessages.shared.sendOrder" in problems[1]


def test_her_messages_guard_passes_on_the_repository():
    from pathlib import Path
    root = Path(__file__).resolve().parents[2]
    assert g.her_messages_never_from_an_intents_turn(root) == []
