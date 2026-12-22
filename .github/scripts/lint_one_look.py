"""Fails when an app, widget, Watch or Mac target shows Amika from anything but the one source of her look
(HerLookSource, Shared/HerLook.swift; docs/briefs/one-look.md). The user, 2026-12-22: "delete that drawing artwork that
we have because you keep giving me the wrong one every time you do an update or some type of new ability you add the
wrong artwork." Her look is her imported 3D model, else her imported art pack, else a soft glow that is no character.

Read: every Swift file of every shipping target of project.yml (test bundles are not), and AmikaCore's sources, with
comments and string literals left out. A problem is:
  1. a name of the deleted drawing (BodyCanvas, AmikaFace, BodyFigure, ...), anywhere;
  2. a piece that decides on or draws her look (her pack's pictures, the sprite player, the 3D and Live2D stages) used
     outside the files listed for it in PIECES: a surface shows AmikaAvatar, AliveBodyView, AmikaStill or HerLookStage;
  3. code that could draw a character of our own (Canvas, Path, Shape, Ellipse, Core Graphics, SceneKit, generated
     meshes) outside the files listed for it in DRAWING, each with its reason;
  4. her eyes or mouth read from the life layer (PetLook, .eyeOpenness, ...) outside the art's players;
  5. a view given her state (a PetState property) that shows none of the one source's views;
  6. a picture or model file in a shipping target that is not listed in PICTURES (nothing of hers is ever bundled, D-009).
What it cannot see: a face put together from plain Circles in a view that is never given her state.

    python3 .github/scripts/lint_one_look.py [repo root]     exit 1 with file:line and what to use instead
"""
import re
import sys
from pathlib import Path

import yaml

DELETED = ("BodyCanvas", "AmikaFace", "AmikaDrawing", "AliveFace", "AmikaPetGallery", "BodyFigure", "BodyPalette",
           "DrawnMouth", "PetFrame", "VScene", "VShape", "VPath", "VCommand", "Look3DSwitch")

SOURCE = "Shared/HerLook.swift"
STAGE = "AmikaPhone/Pet/Live2DStage.swift"  # HerLookStage: the iPhone's view of the one source
# What decides on or draws her look: regex -> the only files that may use it.
PIECES = {
    r"\bHerLook\s*\.\s*pick\b": {SOURCE},
    r"\bAliveArtLibrary\s*\.\s*shared\s*\.\s*(art|fullBody)\b": {SOURCE, "AmikaMac/MacArt.swift"},  # MacArt: Status text
    r"\bAliveArtSet\s*\.\s*load\w*": {SOURCE, "Shared/ArtPackDisplay.swift"},
    r"\bHerLookSource\s*\.\s*model3D\s*=": {"AmikaPhone/Services/PhoneCrashShield.swift"},
    r"\bAliveSpritePlayer\s*\(": {"Shared/AmikaAvatar.swift", "Shared/AliveBodyView.swift"},
    r"\bAliveLayers\s*\(": {SOURCE, "Shared/AliveAvatar.swift"},
    r"\bAliveComposite\s*\(": {SOURCE},
    r"\bBodySprites\s*\.": {SOURCE, "Shared/AliveBodyView.swift"},
    r"\bHerFigureView\s*\(": {SOURCE, "Shared/AliveBodyView.swift", "AmikaPhone/Float/FloatRenderer.swift"},
    r"\bHer(Glow|Placeholder)\s*\(": {SOURCE, "Shared/AmikaAvatar.swift", "Shared/AliveBodyView.swift"},
    r"\bLive3DStage\s*\(": {STAGE},
    r"\bLive2DStage\s*\(": {STAGE},
}
# Code that can draw a character: file -> (what it may use, why).
DRAWING = {
    SOURCE: ("Canvas", "puts her pack's own body parts on screen"),
    "Shared/AliveBodyView.swift": ("Path", "clips and fades her pack's pictures"),
    "Shared/HerLookTestPack.swift": ("CGContext", "the tests' made-up pack; compiled out of device builds"),
    "AmikaPhone/Services/ArtPackSync.swift": ("UIGraphicsImageRenderer fillEllipse", "the tests' grey pack; compiled out of device builds"),
    "AmikaPhone/Services/PhoneServices.swift": ("UIGraphicsImageRenderer", "resizes the person's photo"),
    "AmikaPhone/Float/FloatRenderer.swift": ("CGContext", "copies the rendered frame into a video buffer"),
    "AmikaPhone/Live3D/Live3DClip.swift": ("CGContext", "puts two recorded frames of her 3D model side by side"),
}
TEST_PACKS = ("Shared/HerLookTestPack.swift", "AmikaPhone/Services/ArtPackSync.swift")
PRIMITIVES = re.compile(r"\b(Canvas)\s*(?:\(|\{)|\b(Path)\s*(?:\(|\{)|:\s*(?:\w+\s*,\s*)*(?:Insettable)?(Shape)\s*(?:,|\{)|"
                        r"\b(Ellipse)\s*\(|\b(UIBezierPath|NSBezierPath|CAShapeLayer|CGMutablePath|MeshResource|MeshDescriptor|"
                        r"UIGraphicsImageRenderer|UIGraphicsBeginImageContext|SCNNode|SKShapeNode|SKSpriteNode)\b|"
                        r"\b(CGContext)\s*\(|\.\s*(fillEllipse)\s*\(")
LIFE = re.compile(r"\bPetLook\b|\.\s*(eyeOpenness|mouthOpen|mouthShape|blushOpacity)\b|\bAliveEyes\b")
LIFE_FILES = {SOURCE, "Shared/AliveAvatar.swift", "Shared/AliveBodyView.swift", "Shared/ArtPackDisplay.swift",
              "AmikaPhone/Live3D/Live3DClip.swift",  # measures the recorded 3D model's mouth
              "AmikaMac/MacVoice.swift"}             # her voice's loudness, handed to the model
ONE_SOURCE_VIEWS = re.compile(r"\b(AmikaAvatar|AliveBodyView|AmikaStill|HerLookStage|HomeAvatar|HerLookSource|HerPlaceholder|HerGlow)\b")
STATE_VIEW = re.compile(r"\b(?:let|var)\s+\w+\s*:\s*PetState\b(?!\s*\{)")
VIEW_TYPE = re.compile(r"\bstruct\s+(\w+)[^{]*?:\s*[^{]*\b(?:View|UIViewRepresentable|NSViewRepresentable)\b[^{]*\{")
# The players themselves: given what to draw by the one source.
PLAYERS = {("Shared/AliveAvatar.swift", "AliveSpritePlayer"), ("AmikaPhone/Live3D/Live3DStage.swift", "Live3DStage")}

PICTURE_TYPES = {".png", ".jpg", ".jpeg", ".heic", ".webp", ".gif", ".svg", ".pdf", ".vrm", ".glb", ".gltf", ".usdz",
                 ".reality", ".riv", ".mov", ".mp4", ".moc3"}
PICTURES = {
    "AmikaPhone/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png": "the app's icon: a heart in a speech bubble",
    "AmikaWatch/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png": "the app's icon: a heart in a speech bubble",
    "tools/live3d/TestHumanoid.vrm": "the tests' made-up model; excluded from Release",
    "tools/live3d/TestRig.vrm": "the tests' made-up model; excluded from Release",
}
IGNORED = {"PrivateAssets.xcassets"}  # git-ignored: a local build's private art (D-009), read as an art pack
USE = "show AmikaAvatar, AliveBodyView, AmikaStill or (iPhone) HerLookStage, which ask HerLookSource"


def code_only(text: str) -> str:
    """The text with comments and string literals blanked, line numbers kept. Code inside "\\(...)" is blanked too."""
    pattern = re.compile(r'/\*.*?\*/|//[^\n]*|#+".*?"#+|"""(?:\\.|.)*?"""|"(?:\\.|[^"\\\n])*"', re.DOTALL)
    return pattern.sub(lambda m: re.sub(r"[^\n]", " ", m.group(0)), text)


def shipping_paths(root: Path) -> list[Path]:
    """Every file or folder a shipping target compiles or bundles, and AmikaCore."""
    project = yaml.safe_load((root / "project.yml").read_text(encoding="utf-8"))
    found = {root / "AmikaCore" / "Sources"}
    for target in project["targets"].values():
        if target["type"].startswith("bundle."):
            continue
        for source in target.get("sources", []):
            found.add(root / (source if isinstance(source, str) else source["path"]))
    return sorted(found)


def files(root: Path) -> list[Path]:
    out = set()
    for path in shipping_paths(root):
        out.update(p for p in path.rglob("*") if p.is_file()) if path.is_dir() else out.add(path)
    return sorted(p for p in out if p.exists() and not IGNORED & set(p.parts))


def body_of(code: str, start: int) -> str:
    """From just after a type's "{" to its "}"."""
    depth = 1
    for i in range(start, len(code)):
        depth += {"{": 1, "}": -1}.get(code[i], 0)
        if depth == 0:
            return code[start:i]
    return code[start:]


def outside_debug(code: str) -> str:
    """The code with every `#if DEBUG` / `#if DEBUG || targetEnvironment(simulator)` block blanked."""
    out, skipping, depth = [], False, 0
    for line in code.split("\n"):
        s = line.strip()
        if skipping:
            depth += s.startswith("#if") - s.startswith("#endif")
            if depth == 0 or (depth == 1 and s.startswith(("#else", "#elseif"))):
                skipping = False
            out.append("")
            continue
        if re.fullmatch(r"#if DEBUG(\s*\|\|\s*targetEnvironment\(simulator\))?", s):
            skipping, depth = True, 1
            out.append("")
            continue
        out.append(line)
    return "\n".join(out)


def problems_in(rel: str, text: str) -> list[tuple[int, str]]:
    code = code_only(text)
    found: list[tuple[int, str]] = []

    def add(at: int, what: str) -> None:
        found.append((code.count("\n", 0, at) + 1, what))

    for m in re.finditer(r"\b(" + "|".join(DELETED) + r")\b", code):
        add(m.start(), f"{m.group(1)} is the deleted drawing: {USE}")
    if rel.startswith("AmikaCore/"):
        return found
    for pattern, allowed in PIECES.items():
        if rel not in allowed:
            for m in re.finditer(pattern, code):
                add(m.start(), f"{' '.join(m.group(0).split())} decides or draws her look outside the one source: {USE}")
    may = DRAWING.get(rel, ("", ""))[0].split()
    for m in PRIMITIVES.finditer(code):
        name = next(g for g in m.groups() if g)
        if name not in may:
            add(m.start(), f"{name} can draw a character of our own: {USE}; if it draws something else, list the file in DRAWING with why")
    if rel in TEST_PACKS:
        for m in PRIMITIVES.finditer(outside_debug(code)):
            found.append((outside_debug(code).count("\n", 0, m.start()) + 1, "draws the tests' made-up pack outside #if DEBUG"))
    if rel not in LIFE_FILES:
        for m in LIFE.finditer(code):
            add(m.start(), f"{m.group(0).strip()} is her eyes or mouth, for her art's players only: {USE}")
    for m in VIEW_TYPE.finditer(code):
        body = body_of(code, m.end())
        if STATE_VIEW.search(body) and not ONE_SOURCE_VIEWS.search(body) and (rel, m.group(1)) not in PLAYERS:
            add(m.start(), f"{m.group(1)} is given her state but shows none of the one source's views: {USE}")
    return found


def problems(root: Path) -> list[str]:
    out = []
    for path in files(root):
        rel = path.relative_to(root).as_posix()
        if path.suffix.lower() in PICTURE_TYPES and rel not in PICTURES:
            out.append(f"{rel}: a picture or model in a shipping target; nothing of hers is bundled (D-009). If it is "
                       "not of a character, list it in PICTURES with what it is")
        elif path.suffix == ".swift":
            out += [f"{rel}:{line}: {what}" for line, what in problems_in(rel, path.read_text(encoding="utf-8", errors="replace"))]
    return out


def main(argv: list[str]) -> int:
    root = Path(argv[0]).resolve() if argv else Path(__file__).resolve().parents[2]
    found = problems(root)
    for line in found:
        print(line)
    print(f"lint_one_look: {len(found)} problem(s)")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
