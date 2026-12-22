"""Apps, Shortcuts, files and Notes on the Mac. No Accessibility clicking (out of scope for now).

- apps_open       (apps.open, ask first, always confirmed): open an installed app by name, found only in
                  /Applications, /Applications/Utilities, /System/Applications(/Utilities) and ~/Applications; the
                  bundle's own path is what `open` gets (never a name `open -a` would look up elsewhere).
- shortcuts_run   (shortcuts.run, ask first): run one of the person's Shortcuts by name (`shortcuts run`), with
                  optional text input, shown in the ask; only a Shortcut that `shortcuts list` names.
- files_search    (files.search, on): Spotlight (`mdfind -name`, inside the home folder) for a file by name, with an
                  optional kind; file names come back untrusted. Only a search on the person's own turn is kept for
                  files_open; Delete All forgets it.
- files_open      (files.open, on): open or reveal in Finder a file the last search on their turn found. Opening
                  checks the resolved target (symlinks followed): a regular file of a listed kind (KINDS), in the home
                  folder, not executable, never a folder or bundle. Revealing it in Finder runs nothing.
- notes_read      (notes.read, ask first): notes whose title has the words, with the first one's text (untrusted).
- notes_add       (notes.add, ask first): a new note in Notes.

Every command is a fixed argv with no shell; AppleScript gets the person's words only through `osascript` (bridge/
hands), and a value that could be read as an option (a leading "-") is refused (`no_option`).
"""
from __future__ import annotations

import os
import stat
import tempfile
from pathlib import Path
from typing import Mapping, Optional

from . import Result, Tool, ToolContext, ToolError, no_option, osascript, schema

KINDS = {
    "document": (".pages", ".doc", ".docx", ".txt", ".rtf", ".md", ".odt", ".key", ".numbers", ".xlsx", ".xls",
                 ".pptx", ".csv", ".pdf"),
    "pdf": (".pdf",),
    "image": (".jpg", ".jpeg", ".png", ".heic", ".gif", ".tiff", ".webp"),
    "audio": (".m4a", ".mp3", ".wav", ".aiff", ".aac", ".flac"),
    "video": (".mov", ".mp4", ".m4v"),
    "spreadsheet": (".numbers", ".xlsx", ".xls", ".csv"),
    "presentation": (".key", ".pptx"),
}
OPENABLE = frozenset(x for kinds in KINDS.values() for x in kinds)
# .pages, .numbers and .key can be packages (folders) on disk: they still open, as the listed kinds they are.
PACKAGE_DOCS = frozenset({".pages", ".numbers", ".key"})
APP_DIRS = ("/Applications", "/Applications/Utilities", "/System/Applications", "/System/Applications/Utilities")
MAX_FOUND = 10

NOTES_READ = """on run argv
  set want to arg(argv, 1)
  set out to ""
  tell application "Notes"
    set found to (notes whose name contains want)
    repeat with i from 1 to (count of found)
      if i > 10 then exit repeat
      set out to out & (name of item i of found) & (character id 31)
      if i is 1 then set out to out & (plaintext of item 1 of found)
      set out to out & (character id 30)
    end repeat
  end tell
  return out
end run"""

NOTES_ADD = """on run argv
  tell application "Notes"
    make new note at folder "Notes" with properties {name:arg(argv, 1), body:arg(argv, 2)}
  end tell
  return "made"
end run"""


# ---- apps ----

def app_dirs(ctx: ToolContext) -> list[Path]:
    given = ctx.state.get("app_dirs")
    if given is not None:
        return [Path(p) for p in given]
    return [Path(d) for d in APP_DIRS] + [Path(ctx.home) / "Applications"]


def find_app(ctx: ToolContext, name: str) -> Path:
    """The bundle `<name>.app` in one of the app folders, by its exact name (any case); nothing else."""
    want = name.strip()
    if want.lower().endswith(".app"):
        want = want[:-4]
    if not want or "/" in want or want.startswith(".") or want.startswith("-"):
        raise ToolError(f"I can only open an app by its name.")
    for folder in app_dirs(ctx):
        try:
            entries = list(folder.iterdir())
        except OSError:
            continue
        for entry in entries:
            if entry.suffix == ".app" and entry.stem.lower() == want.lower() and entry.is_dir() and \
                    not entry.is_symlink():
                return entry
    raise ToolError(f"I couldn't find an app called {name} in your Applications.")


def prepare_app(args: dict, ctx: ToolContext) -> dict:
    app = find_app(ctx, args["name"])
    return {**args, "name": app.stem, "path": str(app)}


def open_app(args: Mapping, ctx: ToolContext) -> Result:
    if "path" not in args:
        raise ToolError("I didn't open it: I hadn't found the app first.")
    ran = ctx.run(["/usr/bin/open", args["path"]], timeout=20)
    if ran.ok:
        return Result(f"{args['name']} is open.", {"app": args["name"]})
    raise ToolError(f"macOS couldn't open {args['name']}.")


# ---- Shortcuts ----

def shortcut_names(ctx: ToolContext) -> list[str]:
    ran = ctx.run(["/usr/bin/shortcuts", "list"], timeout=20)
    if not ran.ok:
        raise ToolError("Shortcuts didn't list your shortcuts.")
    return [line.strip() for line in ran.out.splitlines() if line.strip()]


def prepare_shortcut(args: dict, ctx: ToolContext) -> dict:
    want = no_option(args["name"])
    names = {n.lower(): n for n in shortcut_names(ctx)}
    name = names.get(want.lower())
    if name is None or name.startswith("-"):
        raise ToolError(f"You don't have a shortcut called {want}.")
    return {**args, "name": name, "known": True}


def ask_shortcut(args: Mapping) -> str:
    given = f" with \u201c{args['input']}\u201d" if args.get("input") else ""
    return f"Run your shortcut {args['name']}{given}? Say yes and I will."


def run_shortcut(args: Mapping, ctx: ToolContext) -> Result:
    if not args.get("known"):
        args = prepare_shortcut(dict(args), ctx)
    name = args["name"]
    argv = ["/usr/bin/shortcuts", "run", name]
    text = args.get("input")
    handed = None
    if text:  # the input as a file of its own, removed once the shortcut is done
        fd, handed = tempfile.mkstemp(prefix="amika-shortcut-", suffix=".txt")
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        argv += ["--input-path", handed]
    try:
        ran = ctx.run(argv, timeout=120)
    finally:
        if handed:
            os.unlink(handed)
    if not ran.ok:
        raise ToolError(f"Shortcuts said {name} didn't finish.")
    said = ran.out.strip()
    return Result(f"{name} ran." + (" It said something back." if said else ""),
                  {"shortcut": name, "output": said[:2000] if said else None}, untrusted=bool(said))


# ---- files ----

def search_files(args: Mapping, ctx: ToolContext) -> Result:
    query = no_option(args["name"])
    kind = args.get("kind")
    ran = ctx.run(["/usr/bin/mdfind", "-onlyin", str(ctx.home), "-name", query], timeout=20)
    if not ran.ok:
        raise ToolError("Spotlight didn't answer just now.")
    found: list[str] = []
    for line in ran.out.splitlines():
        path = line.strip()
        if not path:
            continue
        p = Path(path)
        if kind == "folder":
            if not p.is_dir() or p.suffix:
                continue
        elif kind and p.suffix.lower() not in KINDS.get(kind, ()):
            continue
        if any(part.startswith(".") for part in p.parts) or "/Library/" in path:
            continue
        found.append(path)
        if len(found) >= MAX_FOUND:
            break
    if ctx.trusted_turn:  # a search not on their own turn is never what files_open may open later
        ctx.state["files_found"] = list(found)
    if not found:
        return Result(f"Spotlight found nothing called {query}.", {"files": []})
    names = ", ".join(Path(f).name for f in found[:3])
    return Result(f"Spotlight found {len(found)}: {names}" + ("..." if len(found) > 3 else "."),
                  {"files": [{"path": f, "name": Path(f).name} for f in found]}, untrusted=True)


def openable(path: Path, home: Path) -> Optional[Path]:
    """The resolved target when it may be opened: in the home folder, a listed kind, a regular file that isn't
    executable (or a Pages, Numbers or Keynote package). None otherwise."""
    try:
        target = path.resolve(strict=True)
        target.relative_to(Path(home).resolve())
        info = target.stat()
    except (OSError, ValueError, RuntimeError):
        return None
    suffix = target.suffix.lower()
    if suffix not in OPENABLE:
        return None
    if stat.S_ISDIR(info.st_mode):
        return target if suffix in PACKAGE_DOCS and not (target / "Contents" / "MacOS").exists() else None
    return target if stat.S_ISREG(info.st_mode) and not info.st_mode & 0o111 else None


def open_file(args: Mapping, ctx: ToolContext) -> Result:
    """Opens the target that was checked (resolved), never the path as given: a link swapped in after the check
    opens nothing new."""
    path = args["path"]
    if path not in ctx.state.get("files_found", []):
        raise ToolError("I can only open a file I found for you; ask me to look for it first.")
    p = Path(path)
    if not p.is_absolute():
        raise ToolError("I can only open a file I found for you.")
    reveal = bool(args.get("reveal"))
    target = openable(p, Path(ctx.home))
    if not reveal and target is None:
        raise ToolError("I won't open that one: it could run a program. I can show it to you in Finder instead.")
    ran = ctx.run(["/usr/bin/open", "-R", path] if reveal else ["/usr/bin/open", str(target)], timeout=20)
    if not ran.ok:
        raise ToolError("macOS couldn't open that file.")
    return Result(("It's showing in Finder: " if reveal else "Opened ") + p.name + ".", {"path": path})


def forget_found(ctx: ToolContext) -> None:
    ctx.state.pop("files_found", None)


# ---- Notes ----

def read_notes(args: Mapping, ctx: ToolContext) -> Result:
    ran = osascript(ctx, NOTES_READ, args["title"], timeout=30)
    if not ran.ok:
        raise ToolError("Notes didn't answer just now.")
    notes = []
    for record in ran.out.split("\x1e"):
        if not record.strip("\n"):
            continue
        title, _, body = record.partition("\x1f")
        notes.append({"title": title.strip(), "text": body.strip()[:4000] or None})
    if not notes:
        return Result(f"No note called {args['title']}.", {"notes": []})
    return Result(f"{len(notes)} note{'s' if len(notes) > 1 else ''}: " + ", ".join(n["title"] for n in notes[:3]) + ".",
                  {"notes": notes}, untrusted=True)


def add_note(args: Mapping, ctx: ToolContext) -> Result:
    ran = osascript(ctx, NOTES_ADD, args["title"], args.get("body", ""), timeout=30)
    if ran.ok and "made" in ran.out:
        return Result(f"Notes has a new note, {args['title']}.", {"title": args["title"]})
    raise ToolError("Notes didn't make the note.")


NAME = {"type": "string", "minLength": 1, "maxLength": 120}
TOOLS = (
    Tool("apps_open", "apps.open", "Open an installed app on the Mac by name.", open_app,
         schema({"name": NAME}, ["name"]), kind="launch", confirm=True, title="Open an app", prepare=prepare_app,
         ask_line=lambda a: f"Open {a['name']}? Say yes and I will."),
    Tool("shortcuts_run", "shortcuts.run", "Run one of your Shortcuts on the Mac by name.", run_shortcut,
         schema({"name": NAME, "input": {"type": "string", "maxLength": 4000}}, ["name"]), kind="act",
         confirm=True, title="Run a shortcut", prepare=prepare_shortcut, ask_line=ask_shortcut),
    Tool("files_search", "files.search", "Find a file on the Mac by name with Spotlight.", search_files,
         schema({"name": NAME, "kind": {"type": "string", "enum": sorted(KINDS) + ["folder"]}}, ["name"]),
         title="Find a file"),
    Tool("files_open", "files.open", "Open a file found by files_search, or show it in Finder.", open_file,
         schema({"path": {"type": "string", "minLength": 1, "maxLength": 1024}, "reveal": {"type": "boolean"}},
                ["path"]), kind="act", title="Open a file", opens_found=True),
    Tool("notes_read", "notes.read", "Read notes in Notes whose title has these words.", read_notes,
         schema({"title": NAME}, ["title"]), title="Read your notes", permission="automation",
         ask_line=lambda a: f"Read your notes about {a['title']}? Say yes and I will."),
    Tool("notes_add", "notes.add", "Make a new note in Notes.", add_note,
         schema({"title": NAME, "body": {"type": "string", "maxLength": 10000}}, ["title"]), kind="act",
         title="Make a note", permission="automation",
         ask_line=lambda a: f"Make a note called {a['title']}? Say yes and I will."),
)
