"""lint_one_look.py: the real tree is clean, and each way her drawing could come back is caught: the deleted names, a
surface that draws its own face or picks its own art, a view that is given her state and shows something else, a bundled
picture of her, and a new target nobody told the lint about."""
import shutil
from pathlib import Path

import pytest

import lint_one_look as lint

ROOT = Path(__file__).resolve().parents[2]


def problems(body: str, rel: str = "AmikaWidgets/NewCard.swift") -> list[str]:
    return [what for _, what in lint.problems_in(rel, body)]


def test_this_repository_shows_her_from_the_one_source_only():
    assert lint.problems(ROOT) == []


def test_every_target_that_shows_her_is_read():
    read = {p.relative_to(ROOT).as_posix().split("/")[0] for p in lint.files(ROOT) if p.suffix == ".swift"}
    assert {"AmikaPhone", "AmikaWatch", "AmikaMac", "AmikaWidgets", "AmikaComplication", "Shared", "AmikaCore"} <= read


# What a later update could put on a Lock Screen, a Home Screen widget, the Dynamic Island or a watch face instead of her
# (review-68's SHOULD 1: the lint caught 3 of 14 made-up offenders). Each is one line in a widget's file.
OFFENDERS = {
    "a face symbol": 'Image(systemName: "face.smiling")',
    "a person symbol": 'Label("Amika", systemImage: "person.crop.circle.fill")',
    "a figure symbol": 'Image(systemName: "figure.wave")',
    "a symbol kept in a constant": 'let icon = "person.fill"',
    "Face ID's face": 'Image(systemName: "faceid")',
    "an animal symbol": 'Image(systemName: "cat.fill")',
    "an emoji": 'Text("\U0001F471\u200d\u2640\ufe0f")',
    "an emoji in a sentence": 'Text("Amika says hi \U0001F60A")',
    "an emoji by its number": r'Text("\u{1F469}")',
    "an old text symbol": 'Text("\u263a")',
    "a text face": 'Text("Hi :)")',
    "a drawn text face": 'Text("(^_^)")',
    "a bundled picture": 'Image("AmikaWidget")',
    "a decorative picture": 'Image(decorative: "her")',
    "a picture from the App Group": "Image(uiImage: UIImage(contentsOfFile: path)!)",
    "a picture from the web": "AsyncImage(url: address)",
    "a label's picture": 'Label("Amika", image: "her")',
    "two dots and a line": "ZStack { Circle().fill(.pink); Capsule().frame(width: 8, height: 2) }",
    "a glow of its own": "RadialGradient(colors: [.pink, .clear], center: .center, startRadius: 0, endRadius: 40)",
    "a moving avatar of the apps": "AmikaAvatar(state: .idle, size: 40)",
    "a drawing": "Canvas { context, size in }",
}


def extension_problems(line: str) -> list[str]:
    body = f"struct NewCard: View {{\n    var body: some View {{\n        {line}\n    }}\n}}\n"
    shared = frozenset({"AmikaAvatar", "AmikaStill"})
    rel = "AmikaWidgets/NewCard.swift"
    return problems(body, rel) + [what for _, what in lint.problems_in_extension(rel, body, shared)]


@pytest.mark.parametrize("offender", OFFENDERS)
def test_each_made_up_offender_in_a_widget_is_caught(offender):
    assert extension_problems(OFFENDERS[offender])


def test_plain_widget_content_is_not_caught():
    for line in ('Image(systemName: "bell.fill")', 'Text("Amika · Your day")', 'Text("Sending to Amika…")', 'Text("São João, 3pm")',
                 "AmikaStill(state: .idle, size: 44)", 'Text("\\(hour): \\(names.count) need you")', 'Image(systemName: "hand.raised.fill")',
                 'Text("a") // a face :) here, person.fill', 'Label("Done", systemImage: "checkmark")'):
        assert extension_problems(line) == [], line


def test_a_shape_is_allowed_only_as_often_as_it_is_counted():
    rel = "AmikaComplication/AmikaComplication.swift"
    line = "Circle().frame(width: 8)\n"
    assert lint.problems_in_extension(rel, line) == [] and len(lint.problems_in_extension(rel, line * 3)) == 2


def test_every_extension_view_must_lead_to_her_still_or_be_listed():
    hers = "struct Card: View { var body: some View { AmikaStill(state: s) } }\nstruct W: Widget { var b: some X { Card() } }\n"
    assert lint.types_without_her({"AmikaWidgets/A.swift": hers}) == []
    other = "struct Hello: View { var body: some View { Text(name) } }\n"
    assert len(lint.types_without_her({"AmikaWidgets/A.swift": hers, "AmikaWidgets/B.swift": other})) == 1
    assert lint.types_without_her({"AmikaWidgets/B.swift": other.replace("Hello", "TalkControl")}) == []


def test_the_extensions_own_files_are_the_ones_held_to_it():
    own = lint.extension_files(ROOT)
    assert {"AmikaWidgets/AmikaWidgets.swift", "AmikaWidgets/AmikaLiveActivity.swift", "AmikaComplication/AmikaComplication.swift"} <= own
    assert not any(p.startswith("Shared/") for p in own)


@pytest.mark.parametrize("rel, data, said", [
    ("AmikaPhone/Assets.xcassets/Her.imageset/her.avif", b"x", "nobody listed"),
    ("AmikaPhone/Views/notes.txt", b"x", "nobody listed"),
    ("Shared/her.dat", b"x", "nobody listed"),
    ("PhoneModels/phone_models.json", b"\x89PNG\r\n", "another name"),
    ("AmikaCore/Sources/AmikaCore/Resources/soul_text.json", b'{"her": "' + b"iVBORw0KGgo" * 200 + b'"}', "as text"),
    ("AmikaPhone/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png", b"\x89PNG another", "changed"),
])
def test_a_file_that_is_not_listed_as_it_is_is_caught(tmp_path, rel, data, said):
    path = tmp_path / rel
    path.parent.mkdir(parents=True)
    path.write_bytes(data)
    assert said in lint.file_problem(path, rel)


def test_a_picture_written_into_code_is_caught():
    assert any("as text" in p for p in problems(f'let her = "{"iVBORw0KGgo" * 200}"\n', "AmikaPhone/New.swift"))


@pytest.mark.parametrize("name", lint.DELETED)
def test_a_name_of_the_deleted_drawing_is_caught_in_apps_and_core(name):
    assert any("deleted drawing" in p for p in problems(f"struct Card {{ let x = {name}(state: .idle) }}\n"))
    assert problems(f"public struct {name} {{}}\n", "AmikaCore/Sources/AmikaCore/New.swift")


@pytest.mark.parametrize("drawing", [
    "Canvas { context, size in }", "Path { p in p.addArc() }", "Ellipse().fill(.pink)", "struct Hair: Shape { }",
    "struct Hair: Sendable, InsettableShape { }", "let p = UIBezierPath()", "let l = CAShapeLayer()",
    "UIGraphicsImageRenderer(size: s).image { _ in }", "MeshResource.generateSphere(radius: 1)", "SCNNode()"])
def test_drawing_code_in_a_surface_is_caught(drawing):
    assert any("can draw a character" in p for p in problems(drawing + "\n"))


@pytest.mark.parametrize("piece", [
    "AliveArtLibrary.shared.art", "AliveArtSet.load(targets: t)", "AliveSpritePlayer(state: s, size: 4, art: a)",
    "HerLook.pick(kept, on: .widget)", "Live3DStage(state: s, size: 4)", "HerLookSource.model3D = { true }",
    "BodySprites.resolve(art: a, frame: f)", "HerGlow(size: 4, frame: f)"])
def test_a_surface_that_decides_for_itself_is_caught(piece):
    assert any("outside the one source" in p for p in problems(f"func f() {{ _ = {piece} }}\n".replace("_ = HerLookSource", "HerLookSource")))


def test_reading_her_eyes_or_mouth_is_caught():
    assert problems("let shut = frame.eyeOpenness < 0.2\n") and problems("switch PetLook.of(state).mouth { }\n")


def test_a_view_given_her_state_must_show_the_one_source():
    circles = "struct Face: View {\n    let state: PetState\n    var body: some View { ZStack { Circle(); Circle() } }\n}\n"
    assert len(problems(circles)) == 1
    assert problems(circles.replace("ZStack { Circle(); Circle() }", "AmikaStill(state: state)")) == []


def test_words_in_comments_and_strings_are_not_code():
    assert problems('// the old AmikaFace used a Canvas {\nlet s = "Path { BodyCanvas }"\n/* PetLook */\n') == []


def test_the_tests_made_up_pack_may_only_be_drawn_in_debug():
    ok = "#if DEBUG || targetEnvironment(simulator)\nlet c = CGContext(data: nil)\n#endif\n"
    assert problems(ok, "Shared/HerLookTestPack.swift") == []
    assert problems(ok + "let c = CGContext(data: nil)\n", "Shared/HerLookTestPack.swift")
    assert problems("#if DEBUG\n#else\nlet c = CGContext(data: nil)\n#endif\n", "Shared/HerLookTestPack.swift")


def test_a_new_target_and_a_bundled_picture_are_caught(tmp_path):
    """The lint reads project.yml: a target added later is held to the same rule without touching the lint."""
    shutil.copy(ROOT / "project.yml", tmp_path / "project.yml")
    text = (tmp_path / "project.yml").read_text(encoding="utf-8")
    text = text.replace("\ntargets:\n", "\ntargets:\n  AmikaTV:\n    type: application\n    platform: tvOS\n    sources: [AmikaTV]\n", 1)
    (tmp_path / "project.yml").write_text(text, encoding="utf-8")
    (tmp_path / "AmikaTV" / "Assets.xcassets").mkdir(parents=True)
    (tmp_path / "AmikaTV" / "Face.swift").write_text("struct F { var b: some View { Ellipse() } }\n", encoding="utf-8")
    (tmp_path / "AmikaTV" / "Assets.xcassets" / "amika.png").write_bytes(b"x")
    found = lint.problems(tmp_path)
    assert len(found) == 2 and any("amika.png" in f for f in found) and any("Face.swift:1" in f for f in found)
    assert lint.main([str(tmp_path)]) == 1


def small_repo(tmp_path: Path, rel: str, text: str) -> Path:
    """This project's targets with one Swift file in them."""
    shutil.copy(ROOT / "project.yml", tmp_path / "project.yml")
    (tmp_path / rel).parent.mkdir(parents=True)
    (tmp_path / rel).write_text(text, encoding="utf-8")
    return tmp_path


def test_the_whole_run_asks_every_extension_view_for_her_still(tmp_path):
    """Through problems(), so that dropping the call to types_without_her fails here."""
    card = "struct Hello: View { var body: some View { Text(name) } }\n"
    found = lint.problems(small_repo(tmp_path, "AmikaWidgets/NewCard.swift", card))
    assert len(found) == 1 and found[0].startswith("AmikaWidgets/NewCard.swift:1: Hello") and "without AmikaStill" in found[0]


@pytest.mark.parametrize("line, said", [
    ("Text(name)", "without AmikaStill"),
    ("ZStack { AmikaStill(state: s); AmikaAvatar(state: s) }", ""),
    ('ZStack { AmikaStill(state: s); Image(systemName: "face.smiling") }', "symbol of a face"),
    ("ZStack { AmikaStill(state: s); Circle() }", "Circle can be part of a drawn face"),
])
def test_the_whole_run_holds_a_shared_surface_to_the_extensions_rule(tmp_path, line, said):
    """Through problems(): a listed Shared view is no way around rule 7, and an unlisted one stays refused."""
    root = small_repo(tmp_path, "Shared/SurfaceViews.swift", f"struct SurfaceView: View {{ var body: some View {{ {line} }} }}\n")
    (root / "Shared/AmikaAvatar.swift").write_text("struct AmikaAvatar: View { var body: some View { HerLookSource.now() } }\n",
                                                   encoding="utf-8")
    found = lint.problems(root)
    assert len(found) == 1 and found[0].startswith("Shared/SurfaceViews.swift:1") and (said or "not for an extension") in found[0]


def test_the_shared_surfaces_held_to_it_are_there():
    assert all((ROOT / rel).is_file() for rel in lint.EXTENSION_SHARED)


def test_the_whole_run_keeps_safe_modes_still_behind_the_packs_guard(tmp_path):
    """Through problems(), so that dropping restingStill from PIECES fails here."""
    found = lint.problems(small_repo(tmp_path, "AmikaPhone/NewCard.swift", "let her = art.restingStill()\n"))
    assert len(found) == 1 and "restingStill decides or draws her look outside the one source" in found[0]


def test_check_all_and_ci_run_it():
    for path in (".github/scripts/check_all.sh", ".github/workflows/ci.yml"):
        assert "python3 .github/scripts/lint_one_look.py" in (ROOT / path).read_text(encoding="utf-8")
