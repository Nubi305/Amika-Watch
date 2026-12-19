"""asc_testers.py against a made-up App Store Connect (no network): it answers export compliance only on processed
builds still waiting, makes one internal group with every build, adds the account holder once, writes nothing
without --apply, and never prints an e-mail address, a name or an ID."""
import json

import pytest

import asc_testers

BUNDLE = "com.example.amikawatch"
EMAIL, FIRST, LAST = "pat.sample@example.org", "Pat", "Sample"


class FakeAsc:
    def __init__(self, groups=None, testers=None, builds=None, holder=True):
        self.calls = []
        self.builds = builds if builds is not None else [
            {"id": "b21", "attributes": {"version": "21", "processingState": "VALID", "usesNonExemptEncryption": None, "expired": False}},
            {"id": "b20", "attributes": {"version": "20", "processingState": "VALID", "usesNonExemptEncryption": False, "expired": False}},
            {"id": "b22", "attributes": {"version": "22", "processingState": "PROCESSING", "usesNonExemptEncryption": None, "expired": False}},
            {"id": "b10", "attributes": {"version": "10", "processingState": "VALID", "usesNonExemptEncryption": None, "expired": True}},
        ]
        self.groups = groups if groups is not None else []
        self.testers = testers if testers is not None else {}
        roles = ["ACCOUNT_HOLDER", "ADMIN"] if holder else ["ADMIN"]
        self.users = [{"id": "u1", "attributes": {"username": EMAIL, "firstName": FIRST, "lastName": LAST, "roles": roles}},
                      {"id": "u2", "attributes": {"username": "other@example.org", "firstName": "Ola", "lastName": "Other",
                                                  "roles": ["DEVELOPER"]}}]
        self.group_builds = {}

    def __call__(self, method, path, body):
        self.calls.append((method, path, body))
        if method == "GET" and path.startswith("/v1/apps?"):
            return {"data": [{"id": "app1", "attributes": {"bundleId": BUNDLE}}]}
        if method == "GET" and path.startswith("/v1/builds?"):
            return {"data": self.builds}
        if method == "PATCH" and path.startswith("/v1/builds/"):
            bid = path.rsplit("/", 1)[1]
            for b in self.builds:
                if b["id"] == bid:
                    b["attributes"].update(body["data"]["attributes"])
            return {"data": {}}
        if method == "GET" and "/betaGroups?" in path:
            return {"data": self.groups}
        if method == "POST" and path == "/v1/betaGroups":
            g = {"id": "g-new", "attributes": body["data"]["attributes"]}
            self.groups.append(g)
            return {"data": g}
        if method == "GET" and path.startswith("/v1/users"):
            return {"data": self.users}
        if method == "GET" and "/betaTesters" in path:
            gid = path.split("/")[3]
            return {"data": [{"id": "t", "attributes": {"email": e}} for e in self.testers.get(gid, [])]}
        if method == "POST" and path == "/v1/betaTesters":
            gid = body["data"]["relationships"]["betaGroups"]["data"][0]["id"]
            self.testers.setdefault(gid, []).append(body["data"]["attributes"]["email"])
            return {"data": {}}
        if method == "GET" and "/relationships/builds" in path:
            return {"data": [{"id": i} for i in self.group_builds.get(path.split("/")[3], [])]}
        if method == "POST" and "/relationships/builds" in path:
            self.group_builds.setdefault(path.split("/")[3], []).extend(d["id"] for d in body["data"])
            return {}
        raise AssertionError(f"unexpected call {method} {path}")

    def writes(self):
        return [c for c in self.calls if c[0] != "GET"]


def no_private_text(lines):
    text = "\n".join(lines)
    for secret in (EMAIL, FIRST, LAST, "app1", "b21", "g-new", "u1", "other@example.org"):
        assert secret not in text, secret


def test_without_apply_it_writes_nothing_and_says_what_it_would_do():
    asc = FakeAsc()
    code, lines = asc_testers.run(BUNDLE, asc, apply=False)
    assert code == 0 and asc.writes() == []
    assert any("build 21: waits for the export compliance answer" in l for l in lines)
    assert any("would make" in l for l in lines)
    no_private_text(lines)


def test_apply_answers_only_processed_unanswered_unexpired_builds():
    asc = FakeAsc()
    code, lines = asc_testers.run(BUNDLE, asc, apply=True)
    assert code == 0
    patched = [c[1] for c in asc.writes() if c[0] == "PATCH"]
    assert patched == ["/v1/builds/b21"]
    body = [c[2] for c in asc.writes() if c[0] == "PATCH"][0]
    assert body["data"]["attributes"] == {"usesNonExemptEncryption": False}
    assert any("build 22: PROCESSING" in l for l in lines) and any("build 10: expired" in l for l in lines)
    assert any("build 20: export compliance already answered (no" in l for l in lines)
    no_private_text(lines)


def test_apply_makes_one_internal_group_with_every_build_and_adds_only_the_account_holder():
    asc = FakeAsc()
    code, lines = asc_testers.run(BUNDLE, asc, apply=True)
    assert code == 0
    made = [c[2] for c in asc.writes() if c[1] == "/v1/betaGroups"]
    assert len(made) == 1
    attrs = made[0]["data"]["attributes"]
    assert attrs["isInternalGroup"] is True and attrs["hasAccessToAllBuilds"] is True
    added = [c[2]["data"]["attributes"]["email"] for c in asc.writes() if c[1] == "/v1/betaTesters"]
    assert added == [EMAIL]
    no_private_text(lines)


def test_a_second_run_changes_nothing():
    asc = FakeAsc()
    asc_testers.run(BUNDLE, asc, apply=True)
    asc.calls.clear()
    code, lines = asc_testers.run(BUNDLE, asc, apply=True)
    assert code == 0 and asc.writes() == []
    assert any("already a tester" in l for l in lines)


def test_an_existing_group_of_chosen_builds_gets_the_processed_builds_it_lacks():
    asc = FakeAsc(groups=[{"id": "g1", "attributes": {"name": "Mine", "isInternalGroup": True, "hasAccessToAllBuilds": False}}],
                  testers={"g1": [EMAIL.upper()]})
    code, lines = asc_testers.run(BUNDLE, asc, apply=True)
    assert code == 0
    added = [d["id"] for c in asc.writes() if "/relationships/builds" in c[1] for d in c[2]["data"]]
    assert sorted(added) == ["b20", "b21"]
    assert not [c for c in asc.writes() if c[1] == "/v1/betaTesters"], "already in it, whatever the case"


def test_an_external_group_is_not_used_for_internal_testing():
    asc = FakeAsc(groups=[{"id": "gx", "attributes": {"name": "Public", "isInternalGroup": False, "hasAccessToAllBuilds": False}}])
    asc_testers.run(BUNDLE, asc, apply=True)
    assert [c for c in asc.writes() if c[1] == "/v1/betaGroups"], "a new internal group is made"
    gids = [c[2]["data"]["relationships"]["betaGroups"]["data"][0]["id"] for c in asc.writes() if c[1] == "/v1/betaTesters"]
    assert gids == ["g-new"]


def test_no_account_holder_stops_with_words():
    code, lines = asc_testers.run(BUNDLE, FakeAsc(holder=False), apply=True)
    assert code == 1 and "step 10" in lines[-1]


def test_no_app_record_stops_with_words():
    def call(method, path, body):
        return {"data": []}
    code, lines = asc_testers.run(BUNDLE, call, apply=True)
    assert code == 1 and "step 4" in lines[0]


def test_a_refusal_prints_its_status_and_codes_never_its_detail(monkeypatch, capsys, tmp_path):
    monkeypatch.setattr(asc_testers.asc_check, "token", lambda *a: "t")

    def refuse(*a, **k):
        raise asc_testers.ApiError(409, ["ENTITY_ERROR.ATTRIBUTE.INVALID"])
    monkeypatch.setattr(asc_testers, "http", refuse)
    assert asc_testers.main([BUNDLE, "k", "i", str(tmp_path / "k.p8"), "--apply"]) == 1
    out = capsys.readouterr().out
    assert "409 ENTITY_ERROR.ATTRIBUTE.INVALID" in out


def test_the_workflow_runs_it_only_in_testers_mode_and_never_uploads_then():
    import yaml
    from pathlib import Path
    wf = yaml.safe_load((Path(__file__).resolve().parents[2] / ".github/workflows/testflight.yml").read_text())
    on = wf.get("on", wf.get(True))
    assert on["workflow_dispatch"]["inputs"]["mode"]["default"] == "upload"
    jobs = wf["jobs"]
    assert "inputs.mode != 'testers'" in jobs["upload"]["if"]
    assert "inputs.mode == 'testers'" in jobs["testers"]["if"] and jobs["testers"]["runs-on"] == "ubuntu-latest"
    text = json.dumps(jobs["testers"])
    assert "asc_testers.py" in text and "--apply" in text and "xcodebuild" not in text
    steps = jobs["testers"]["steps"]
    assert steps[-1]["if"] == "always()" and "rm -f" in steps[-1]["run"]
