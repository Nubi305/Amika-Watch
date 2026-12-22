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


def test_check_all_and_ci_run_it():
    for path in (".github/scripts/check_all.sh", ".github/workflows/ci.yml"):
        assert "python3 .github/scripts/lint_one_look.py" in (ROOT / path).read_text(encoding="utf-8")
