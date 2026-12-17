"""Apps, Shortcuts, files and Notes on the Mac. No Accessibility clicking (out of scope for now).

- apps_open       (apps.open, on): open an app by name (`open -a`).
- shortcuts_run   (shortcuts.run, ask first): run one of the person's Shortcuts by name (`shortcuts run`), with
                  optional text input; only a Shortcut that `shortcuts list` names.
- files_search    (files.search, on): Spotlight (`mdfind -name`, inside the home folder) for a file by name, with an
                  optional kind (document, image, pdf, audio, video, folder...); file names come back untrusted.
- files_open      (files.open, on): open or reveal in Finder a file the last search found (never any other path,
                  never an app, script or installer).
- notes_read      (notes.read, ask first): notes whose title has the words, with the first one's text (untrusted).
- notes_add       (notes.add, ask first): a new note in Notes.

Every command is a fixed argv with no shell; AppleScript gets the person's words as argv.
"""
from __future__ import annotations

import os
import tempfile
from pathlib import Path
from typing import Mapping

from . import PermissionMissing, Ran, Result, Tool, ToolContext, ToolError, schema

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
# Never opened by her: they run code.
RUNS_CODE = (".app", ".command", ".sh", ".bash", ".zsh", ".tool", ".terminal", ".workflow", ".pkg", ".mpkg",
             ".scpt", ".applescript", ".scptd", ".action", ".prefpane", ".kext", ".dmg", ".py", ".rb", ".pl", ".jar",
             ".webloc", ".inetloc", ".fileloc", ".shortcut")
MAX_FOUND = 10

NOTES_READ = """on run argv
  set want to item 1 of argv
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
    make new note at folder "Notes" with properties {name:(item 1 of argv), body:(item 2 of argv)}
  end tell
  return "made"
end run"""


def _automation(ran: Ran) -> None:
    if not ran.ok and ("-1743" in ran.err or "not allowed" in ran.err.lower()):
        raise PermissionMissing("automation")


def open_app(args: Mapping, ctx: ToolContext) -> Result:
    name = args["name"].strip()
    ran = ctx.run(["/usr/bin/open", "-a", name], timeout=20)
    if ran.ok:
        return Result(f"{name} is open.", {"app": name})
    raise ToolError(f"macOS couldn't open {name}; I don't think it's installed.")


def shortcut_names(ctx: ToolContext) -> list[str]:
    ran = ctx.run(["/usr/bin/shortcuts", "list"], timeout=20)
    if not ran.ok:
        raise ToolError("Shortcuts didn't list your shortcuts.")
    return [line.strip() for line in ran.out.splitlines() if line.strip()]


def run_shortcut(args: Mapping, ctx: ToolContext) -> Result:
    want = args["name"].strip()
    names = {n.lower(): n for n in shortcut_names(ctx)}
    name = names.get(want.lower())
    if name is None:
        raise ToolError(f"You don't have a shortcut called {want}.")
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


def search_files(args: Mapping, ctx: ToolContext) -> Result:
    query = args["name"].strip()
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
            if not p.is_dir():
                continue
        elif kind and p.suffix.lower() not in KINDS.get(kind, ()):
            continue
        if any(part.startswith(".") for part in p.parts) or "/Library/" in path:
            continue
        found.append(path)
        if len(found) >= MAX_FOUND:
            break
    ctx.state["files_found"] = list(found)
    if not found:
        return Result(f"Spotlight found nothing called {query}.", {"files": []})
    names = ", ".join(Path(f).name for f in found[:3])
    return Result(f"Spotlight found {len(found)}: {names}" + ("..." if len(found) > 3 else "."),
                  {"files": [{"path": f, "name": Path(f).name} for f in found]}, untrusted=True)


def open_file(args: Mapping, ctx: ToolContext) -> Result:
    path = args["path"]
    if path not in ctx.state.get("files_found", []):
        raise ToolError("I can only open a file I found for you; ask me to look for it first.")
    p = Path(path)
    if p.suffix.lower() in RUNS_CODE or any(part.lower().endswith(RUNS_CODE) for part in p.parts):
        raise ToolError("That one runs a program, so I won't open it; you can open it yourself in Finder.")
    try:
        p.resolve().relative_to(Path(ctx.home).resolve())
    except ValueError:
        raise ToolError("I only open files in your home folder.") from None
    reveal = bool(args.get("reveal"))
    ran = ctx.run(["/usr/bin/open", "-R", path] if reveal else ["/usr/bin/open", path], timeout=20)
    if not ran.ok:
        raise ToolError("macOS couldn't open that file.")
    return Result(("It's showing in Finder: " if reveal else "Opened ") + p.name + ".", {"path": path})


def read_notes(args: Mapping, ctx: ToolContext) -> Result:
    ran = ctx.run(["/usr/bin/osascript", "-e", NOTES_READ, args["title"]], timeout=30)
    _automation(ran)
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
    ran = ctx.run(["/usr/bin/osascript", "-e", NOTES_ADD, args["title"], args.get("body", "")], timeout=30)
    _automation(ran)
    if ran.ok and "made" in ran.out:
        return Result(f"Notes has a new note, {args['title']}.", {"title": args["title"]})
    raise ToolError("Notes didn't make the note.")


NAME = {"type": "string", "minLength": 1, "maxLength": 120}
TOOLS = (
    Tool("apps_open", "apps.open", "Open an app on the Mac by name.", open_app, schema({"name": NAME}, ["name"]),
         kind="act", title="Open an app"),
    Tool("shortcuts_run", "shortcuts.run", "Run one of your Shortcuts on the Mac by name.", run_shortcut,
         schema({"name": NAME, "input": {"type": "string", "maxLength": 4000}}, ["name"]), kind="act",
         title="Run a shortcut", ask_line=lambda a: f"Run your shortcut {a['name']}? Say yes and I will."),
    Tool("files_search", "files.search", "Find a file on the Mac by name with Spotlight.", search_files,
         schema({"name": NAME, "kind": {"type": "string", "enum": sorted(KINDS) + ["folder"]}}, ["name"]),
         title="Find a file"),
    Tool("files_open", "files.open", "Open a file found by files_search, or show it in Finder.", open_file,
         schema({"path": {"type": "string", "minLength": 1, "maxLength": 1024}, "reveal": {"type": "boolean"}},
                ["path"]), kind="act", title="Open a file"),
    Tool("notes_read", "notes.read", "Read notes in Notes whose title has these words.", read_notes,
         schema({"title": NAME}, ["title"]), title="Read your notes", permission="automation",
         ask_line=lambda a: f"Read your notes about {a['title']}? Say yes and I will."),
    Tool("notes_add", "notes.add", "Make a new note in Notes.", add_note,
         schema({"title": NAME, "body": {"type": "string", "maxLength": 10000}}, ["title"]), kind="act",
         title="Make a note", permission="automation",
         ask_line=lambda a: f"Make a note called {a['title']}? Say yes and I will."),
)
