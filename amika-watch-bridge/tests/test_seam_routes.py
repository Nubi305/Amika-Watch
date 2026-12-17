"""Seam (docs/SEAMS.md): the Bridge's routes and the Swift client that calls them. Each side has its own tests against
a stand-in of the other (the Bridge's TestClient, AmikaCore's fake transport), and tests/test_contract.py pins the JSON
of a list of routes. Nothing checked that every route the Swift client names is one the real app serves, with that
method. This reads every `"METHOD", "path"` call in AmikaCore's sources and looks it up in the real app's router."""
import re
from pathlib import Path

from starlette.routing import Route

SOURCES = Path(__file__).resolve().parents[2] / "AmikaCore" / "Sources" / "AmikaCore"
# send("GET", "digest/sources") and send("GET", "art/file/\(name)"): the method, then the path up to an interpolation or a query
CALL = re.compile(r'"(GET|POST|PUT|DELETE|PATCH)",\s*"/?([A-Za-z0-9_\-./]*)')
# a path built first: let path = "digest/" + ..., or "jobs/\(id)/stop"
STREAMS = re.compile(r'"/?((?:talk|audio)/stream)"')
# Clients of her brain on the Mac, not of the Bridge: amika-brain's tests hold their routes to the brain's router
# (test_soul_brain.py `test_every_route_the_mac_soul_client_names_is_served_by_her_brain`).
BRAIN_CLIENTS = {"BrainSoulClient.swift"}


def swift_calls() -> set[tuple[str, str, str]]:
    calls = set()
    for file in sorted(SOURCES.rglob("*.swift")):
        if file.name in BRAIN_CLIENTS:
            continue
        text = file.read_text(encoding="utf-8")
        for method, path in CALL.findall(text):
            if path:
                calls.add((method, path, file.name))
        for path in STREAMS.findall(text):
            calls.add(("POST", path, file.name))
    return calls


def served(client) -> list[tuple[set[str], re.Pattern, str]]:
    return [(route.methods or set(), route.path_regex, route.path) for route in client.app.routes if isinstance(route, Route)]


def test_every_route_the_swift_client_names_is_served_by_the_real_app(client):
    calls = swift_calls()
    assert len(calls) >= 40, f"the Swift client's calls were not found: {sorted(calls)[:5]}"
    routes = served(client)
    missing = []
    for method, path, file in sorted(calls):
        whole = any(method in methods and regex.match("/" + path.rstrip("/")) for methods, regex, _ in routes)
        # "art/file/" + a name, "approvals/" + an id + "/approve": the literal part is the start of a served path
        start = path.endswith("/") and any(method in methods and served_path.startswith("/" + path) for methods, _, served_path in routes)
        if not (whole or start):
            missing.append(f"{method} /{path} ({file})")
    assert not missing, f"the Swift client calls routes the Bridge does not serve: {missing}"


def test_the_talk_doors_the_iphone_uses_are_the_ones_the_talk_path_tests_cover(client):
    """tests/test_seam_talk_paths.py runs every rule through these doors; a door the client gains must join that list."""
    from test_seam_talk_paths import DOORS

    talk_calls = {path for _, path, _ in swift_calls() if path.split("/")[0] in ("talk", "audio")} - {"talk/stop", "talk/confirm"}  # Stop and listen-ahead's confirm start no turn
    covered = {door.values[1].strip("/") for door in DOORS}
    assert talk_calls and talk_calls <= covered, f"not covered: {talk_calls - covered}"
