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
  6. any file in a shipping target that is neither Swift nor listed in FILES (nothing of hers is ever bundled, D-009),
     a listed picture or model whose bytes changed, and a picture written into the code as text;
  7. in the extensions (widgets, Live Activity, complications, controls): an SF Symbol of a face, person or figure, an
     emoji or a text face, any Image but a plain symbol, a shape or gradient not counted in SHAPES, a view of Shared
     other than AmikaStill, and a View, Widget or Control that neither reaches AmikaStill nor is listed in NOT_HERS.
     The Shared files in EXTENSION_SHARED (what the extensions show and the app's showcase screenshots) are held to all
     of this as if they were an extension's own.
What it cannot see:
  - in the apps themselves, a face put together from plain shapes (Circle, Capsule, gradients) in a view that is never
    given her state, or a symbol, an emoji or a text face there: rule 7 is for the extensions only;
  - a picture fetched, built or decoded while the app runs, or one whose name or symbol is put together from pieces;
  - a view that reaches one of the one source's views and draws something of its own beside it;
  - in AmikaCore, anything but the deleted names, listed files and pictures written as text;
  - what a listed picture shows: PICTURES holds it to its bytes, and a person looked at it once.
The proof of what each surface really shows is the pixel tests (OneLookUITests, OneLookSurfacesTests), not this lint.

    python3 .github/scripts/lint_one_look.py [repo root]     exit 1 with file:line and what to use instead
"""
import fnmatch
import hashlib
import re
import sys
import unicodedata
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
    r"\brestingStill\b": {"Shared/ArtPackDisplay.swift"},  # Safe Mode's one still, behind the pack's guard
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

# Every file a shipping target may hold that is not Swift: a path or a pattern -> what it is. Anything else is a problem,
# whatever its type is called: a picture hides under any name.
FILES = {
    "Amika*/Info.plist": "the target's settings",
    "Config/Privacy/*/PrivacyInfo.xcprivacy": "the privacy manifests",
    "Amika*/Assets.xcassets/Contents.json": "the asset catalog's index",
    "Amika*/Assets.xcassets/AppIcon.appiconset/Contents.json": "the icon's index",
    "AmikaPhone/Pet/ArmSkin.metal": "bends her pack's own arm pictures",
    "AmikaWatch/Models/LICENSE-silero-vad.txt": "a licence",
    "AmikaWatch/Models/SileroVAD.mlpackage/Manifest.json": "the voice detector",
    "AmikaWatch/Models/SileroVAD.mlpackage/Data/com.apple.CoreML/model.mlmodel": "the voice detector",
    "AmikaWatch/Models/SileroVAD.mlpackage/Data/com.apple.CoreML/weights/weight.bin": "the voice detector",
    "AmikaCore/Sources/AmikaCore/Resources/given_names.txt": "first names",
    "AmikaCore/Sources/AmikaCore/Resources/soul_text.json": "her words",
    "AmikaCore/MindLlama/Sources/*/module.modulemap": "llama.cpp's module",
    "PhoneModels/.gitignore": "keeps her model files out of git",
    "PhoneModels/phone_models.json": "which model files to download",
    "THIRD_PARTY_NOTICES.md": "the licences",
    "PRIVACY.md": "the privacy policy setup links to: words only",
    "amika-brain/amika_brain/persona/*.md": "her persona's words",
    "amika-brain/amika_brain/persona/*.json": "her persona's words",
    "amika-brain/amika_brain/persona/care_lines.txt": "her careful sentences",
    "tools/live3d/TestRig_tuning.json": "the tests' made-up model's springs; excluded from Release",
}
# The only pictures and models, each by its bytes (SHA-256): the same name with another picture is a problem too.
ICON = "c17821925458838397c82318f5bb8cf3007831d55795546dc51a93ca70fe8aa8"  # a heart in a speech bubble
PICTURES = {
    "AmikaPhone/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png": ICON,
    "AmikaWatch/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png": ICON,
    # the tests' made-up models; excluded from Release
    "tools/live3d/TestHumanoid.vrm": "69d7a754e404ccb5e8315fd51a3a65f9ae8f2418f2d9ec5324d1946ed9e6bab1",
    "tools/live3d/TestRig.vrm": "4d19195d019fedc5fae09db491031e5b03929ba1d006431cf80487c2b45af334",
}
# What a local build adds and git ignores (PhoneModels/.gitignore): model files, never pictures.
DOWNLOADED = ("PhoneModels/voice/",)
# A picture or model as text in the code: this many base64 characters in a row.
AS_TEXT = re.compile(r"[A-Za-z0-9+/=_-]{1500,}")

# Extensions: file -> the plain shapes it may draw, counted.
SHAPES = {"AmikaComplication/AmikaComplication.swift": {"Capsule": 2, "Circle": 1}}  # the badges' backs and the dot
# Extension types that show nothing of hers, and why.
NOT_HERS = {
    "TalkControlPhone": "a Control Center button: a system symbol",
    "TalkControl": "a control: a system symbol",
    "HerPauseControl": "a Control Center switch: a system symbol",
    "ErrandControl": "a control: a system symbol",
    "ReminderCountdownLiveActivity": "their reminder's text and countdown",
    "NextEventComplicationView": "their next event's words",
    "AmikaNextEventComplication": "their next event's words",
    "ShareViewController": "the share sheet's one line of words",
}
# Shared files whose views the extensions draw, so that the app's showcase can screenshot the same ones: held to rule 7
# like an extension's own files.
EXTENSION_SHARED = {"Shared/SurfaceViews.swift", "Shared/HerActivity.swift"}
STILL = "AmikaStill"
SHAPE = re.compile(r"\b(Circle|Capsule|Rectangle|RoundedRectangle|UnevenRoundedRectangle|ContainerRelativeShape|"
                   r"\w*Gradient|\w*Shader\w*)\s*[(.]")
IMAGE = re.compile(r"\b((?!CG)\w*Image|SpriteView|SceneView|RealityView|Model3D|Gauge|Chart)\s*(?:\(\s*(\w+)?|\{)")
LABEL_IMAGE = re.compile(r"[(,]\s*image\s*:")
EXTENSION_TYPE = re.compile(r"\b(?:struct|class|enum|extension)\s+(\w+)[^{]*?:\s*[^{]*\b(View|Widget|ControlWidget|UIViewRepresentable|UIView|UIViewController)\b[^{]*\{")
STRING = re.compile(r'#+"(.*?)"#+|"""((?:\\.|.)*?)"""|"((?:\\.|[^"\\\n])*)"', re.DOTALL)
SYMBOL = re.compile(r"[a-z0-9]+(?:\.[a-z0-9]+)*")
BODY_WORDS = ("face", "person", "figure", "eye", "mouth", "nose", "smil", "head", "brain", "mustache", "theatermask", "teddybear")
ANIMALS = {"cat", "dog", "hare", "tortoise", "bird", "fish", "lizard", "ladybug", "ant", "pawprint"}
NOT_BODY = {"headphones", "header", "headline", "heading"}
TEXT_FACE = re.compile(r"(?:^|\s)[:;=]['^o-]?[)(DPp3](?:$|\s)|\^[_.\-ow]*\^|[ou0-]_[ou0-]|\([^\w\s\\]\s?[_.\-wo]\s?[^\w\s]\)")
IGNORED = {"PrivateAssets.xcassets"}  # git-ignored: a local build's private art (D-009), read as an art pack
USE = "show AmikaAvatar, AliveBodyView, AmikaStill or (iPhone) HerLookStage, which ask HerLookSource"


def code_only(text: str) -> str:
    """The text with comments and string literals blanked, line numbers kept. Code inside "\\(...)" is blanked too."""
    pattern = re.compile(r'/\*.*?\*/|//[^\n]*|#+".*?"#+|"""(?:\\.|.)*?"""|"(?:\\.|[^"\\\n])*"', re.DOTALL)
    return pattern.sub(lambda m: re.sub(r"[^\n]", " ", m.group(0)), text)


def extension_files(root: Path) -> set[str]:
    """The Swift files only an app extension compiles or that it takes by name: every source of its own, not Shared."""
    project = yaml.safe_load((root / "project.yml").read_text(encoding="utf-8"))
    out = set()
    for target in project["targets"].values():
        if "extension" not in target["type"]:
            continue
        for source in target.get("sources", []):
            path = root / (source if isinstance(source, str) else source["path"])
            if path.relative_to(root).parts[0] != "Shared":
                out.update(p.relative_to(root).as_posix() for p in ([path] if path.is_file() else path.rglob("*.swift")))
    return {p for p in out if p.endswith(".swift")}


def shipping_paths(root: Path) -> list[Path]:
    """Every file or folder a shipping target compiles or bundles, and the project's own packages."""
    project = yaml.safe_load((root / "project.yml").read_text(encoding="utf-8"))
    found = {root / p["path"] / "Sources" for p in project.get("packages", {}).values() if "path" in p}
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
    for m in AS_TEXT.finditer(text):
        found.append((text.count("\n", 0, m.start()) + 1, "a picture or model written as text: nothing of hers is bundled (D-009)"))
    if "/Sources/" in rel:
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


def odd_characters(text: str) -> str:
    """What in a string is an emoji or a picture made of characters. Letters of any language, punctuation and · are not."""
    text = re.sub(r"\\u\{([0-9A-Fa-f]{1,6})\}", lambda m: chr(min(int(m.group(1), 16), 0x10FFFF)), text)
    return "".join(c for c in text if ord(c) > 0x7F and (unicodedata.category(c) in ("So", "Sk", "Cn", "Co", "Cs")
                                                          or 0x2500 <= ord(c) <= 0x27BF or ord(c) == 0xFE0F or ord(c) >= 0x1F000))


def problems_in_extension(rel: str, text: str, shared_views: frozenset[str] = frozenset()) -> list[tuple[int, str]]:
    """Rule 7 for one file of a widget, Live Activity, complication or control."""
    code = code_only(text)
    comments = re.sub(r"/\*.*?\*/|(?<![:\"])//[^\n]*", lambda m: re.sub(r"[^\n]", " ", m.group(0)), text, flags=re.DOTALL)
    found: list[tuple[int, str]] = []

    def add(source: str, at: int, what: str) -> None:
        found.append((source.count("\n", 0, at) + 1, f"{what}: {STILL} is the only picture of her here"))

    for m in STRING.finditer(comments):
        words = next((g for g in m.groups() if g is not None), "")
        if SYMBOL.fullmatch(words):
            for part in words.split("."):
                if part in ANIMALS or (part.startswith(BODY_WORDS) and part not in NOT_BODY):
                    add(comments, m.start(), f'"{words}" is a symbol of a face, a person, a figure or an animal')
                    break
        if odd := odd_characters(words):
            add(comments, m.start(), f"{odd!r} is an emoji or a drawn character")
        if TEXT_FACE.search(words):
            add(comments, m.start(), f'"{words}" is a face written in characters')
    for m in IMAGE.finditer(code):
        if not (m.group(1) == "Image" and m.group(2) == "systemName"):
            add(code, m.start(), f"{m.group(1)} shows a picture other than a plain symbol")
    for m in LABEL_IMAGE.finditer(code):
        add(code, m.start(), "image: names a picture")
    left = dict(SHAPES.get(rel, {}))
    for m in SHAPE.finditer(code):
        name = m.group(1)
        if left.get(name, 0) > 0:
            left[name] -= 1
        else:
            add(code, m.start(), f"{name} can be part of a drawn face; if it is not, count it in SHAPES with why")
    for name in sorted(shared_views - {STILL}):
        for m in re.finditer(rf"\b{name}\b", code):
            add(code, m.start(), f"{name} is not for an extension")
    return found


def types_without_her(texts: dict[str, str]) -> list[str]:
    """Every View, Widget and Control of the extensions that never leads to AmikaStill and is not listed in NOT_HERS."""
    where, bodies = {}, {}
    for rel, text in texts.items():
        code = code_only(text)
        for m in EXTENSION_TYPE.finditer(code):
            where.setdefault(m.group(1), f"{rel}:{code.count(chr(10), 0, m.start()) + 1}")
            bodies[m.group(1)] = bodies.get(m.group(1), "") + body_of(code, m.end())
    reach = {name for name, body in bodies.items() if re.search(rf"\b{STILL}\s*\(", body)}
    grew = True
    while grew:
        more = {n for n, body in bodies.items() if n not in reach and any(re.search(rf"\b{r}\s*\(", body) for r in reach)}
        reach, grew = reach | more, bool(more)
    return [f"{where[n]}: {n} shows something in a widget, Live Activity or complication without {STILL}; if it shows nothing "
            "of hers, list it in NOT_HERS with why" for n in sorted(bodies) if n not in reach and n not in NOT_HERS]


def file_problem(path: Path, rel: str) -> str | None:
    if rel in PICTURES:
        same = hashlib.sha256(path.read_bytes()).hexdigest() == PICTURES[rel]
        return None if same else "this picture or model changed; look at it, and if it is not of a character put its new SHA-256 in PICTURES"
    downloaded = rel.startswith(DOWNLOADED)
    if not downloaded and not any(fnmatch.fnmatch(rel, p) and rel.count("/") == p.count("/") for p in FILES):
        return ("a file nobody listed in a shipping target; nothing of hers is bundled (D-009). If it is no picture or model "
                "of a character, list it in FILES with what it is")
    with path.open("rb") as file:
        head = file.read(16)
    picture = head.startswith((b"\x89PNG", b"\xff\xd8\xff", b"GIF8", b"RIFF", b"%PDF", b"glTF")) or head[4:8] == b"ftyp"
    if picture or (head.startswith(b"PK\x03\x04") and not downloaded):
        return "a picture, model or archive under another name; nothing of hers is bundled (D-009)"
    if not downloaded and path.suffix != ".bin" and AS_TEXT.search(path.read_text(encoding="utf-8", errors="replace")):
        return "a picture or model written as text; nothing of hers is bundled (D-009)"
    return None


def problems(root: Path) -> list[str]:
    out, extension, texts, shared = [], extension_files(root), {}, set()
    for path in files(root):
        rel = path.relative_to(root).as_posix()
        if path.suffix != ".swift":
            if what := file_problem(path, rel):
                out.append(f"{rel}: {what}")
            continue
        text = path.read_text(encoding="utf-8", errors="replace")
        out += [f"{rel}:{line}: {what}" for line, what in problems_in(rel, text)]
        if rel in extension or rel in EXTENSION_SHARED:
            texts[rel] = text
        elif rel.startswith("Shared/"):
            shared.update(m.group(1) for m in VIEW_TYPE.finditer(code_only(text)))
    for rel, text in texts.items():
        out += [f"{rel}:{line}: {what}" for line, what in problems_in_extension(rel, text, frozenset(shared))]
    return out + types_without_her(texts)


def main(argv: list[str]) -> int:
    root = Path(argv[0]).resolve() if argv else Path(__file__).resolve().parents[2]
    found = problems(root)
    for line in found:
        print(line)
    print(f"lint_one_look: {len(found)} problem(s)")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
