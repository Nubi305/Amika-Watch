#!/usr/bin/env python3
"""Makes the uploaded builds installable by the account holder from the TestFlight app, through the App Store Connect
API, so no step is left on App Store Connect's website (docs/TESTFLIGHT_DAY.md steps 9 and 10):

  1. export compliance: each processed build still waiting for the answer gets "no non-exempt encryption" (Amika's
     only encryption is Apple's own: HTTPS and CryptoKit; the account holder's go-ahead, D-70001);
  2. an internal tester group with access to every build, made when the app has none;
  3. the account holder in that group (an internal tester must be a user of the team; the account holder is one).

    python3 .github/scripts/asc_testers.py <bundle id> <key id> <issuer id> <.p8 path> [--apply]

Without --apply it only reads and says what it would do. The log is public: it prints build numbers, states and
counts, never an e-mail address, a name or an App Store Connect ID. testflight.yml runs it when its mode is "testers".
Standard library and openssl only; the token comes from asc_check.py and is never printed.
"""
from __future__ import annotations

import json
import sys
import urllib.error
import urllib.parse
import urllib.request

import asc_check

GROUP_NAME = "Amika testers"


class ApiError(Exception):
    """An App Store Connect refusal: its HTTP status and the error codes it named (never its detail text, which can
    hold an e-mail address)."""

    def __init__(self, status: int, codes: list[str]):
        super().__init__(f"{status} {','.join(codes)}")
        self.status, self.codes = status, codes


def http(method: str, path: str, bearer: str, body: dict | None = None) -> dict:
    data = None if body is None else json.dumps(body).encode()
    request = urllib.request.Request(asc_check.API + path, data=data, method=method,
                                     headers={"Authorization": f"Bearer {bearer}", "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            raw = response.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as error:
        codes: list[str] = []
        try:
            codes = [str(e.get("code", "")) for e in json.loads(error.read() or b"{}").get("errors", [])]
        except (ValueError, AttributeError):
            pass
        raise ApiError(error.code, codes) from None


def run(bundle_id: str, call, apply: bool) -> tuple[int, list[str]]:
    """(exit code, lines to print). call(method, path, body) returns the API's JSON or raises ApiError."""
    lines: list[str] = []
    q = urllib.parse.quote
    apps = call("GET", f"/v1/apps?filter[bundleId]={q(bundle_id)}&fields[apps]=bundleId", None).get("data", [])
    app = next((a for a in apps if a.get("attributes", {}).get("bundleId") == bundle_id), None)
    if app is None:
        return 1, ["No app record for this bundle ID in this team: docs/TESTFLIGHT_DAY.md step 4."]
    app_id = app["id"]

    # 1. export compliance on the processed builds that still wait for it
    builds = call("GET", f"/v1/builds?filter[app]={q(app_id)}&sort=-uploadedDate&limit=20"
                         "&fields[builds]=version,processingState,usesNonExemptEncryption,expired", None).get("data", [])
    valid = []
    for b in builds:
        a = b.get("attributes", {})
        number, state, answer, expired = a.get("version"), a.get("processingState"), a.get("usesNonExemptEncryption"), a.get("expired")
        if expired:
            lines.append(f"build {number}: expired"); continue
        if state != "VALID":
            lines.append(f"build {number}: {state} (not processed yet: nothing to answer)"); continue
        valid.append(b)
        if answer is None:
            if apply:
                call("PATCH", f"/v1/builds/{q(b['id'])}",
                     {"data": {"type": "builds", "id": b["id"], "attributes": {"usesNonExemptEncryption": False}}})
                lines.append(f"build {number}: export compliance answered (no non-exempt encryption)")
            else:
                lines.append(f"build {number}: waits for the export compliance answer (would answer: no non-exempt encryption)")
        else:
            lines.append(f"build {number}: export compliance already answered ({'uses' if answer else 'no'} non-exempt encryption)")
    if not builds:
        lines.append("no builds uploaded yet")

    # 2. an internal group with every build
    groups = call("GET", f"/v1/apps/{q(app_id)}/betaGroups?limit=50"
                         "&fields[betaGroups]=name,isInternalGroup,hasAccessToAllBuilds", None).get("data", [])
    internal = [g for g in groups if g.get("attributes", {}).get("isInternalGroup")]
    group = next((g for g in internal if g.get("attributes", {}).get("hasAccessToAllBuilds")), None) or \
        (internal[0] if internal else None)
    if group is None:
        if not apply:
            lines.append(f"no internal tester group (would make \"{GROUP_NAME}\" with every build)")
            return 0, lines
        group = call("POST", "/v1/betaGroups", {"data": {
            "type": "betaGroups",
            "attributes": {"name": GROUP_NAME, "isInternalGroup": True, "hasAccessToAllBuilds": True},
            "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})["data"]
        lines.append(f"internal tester group made (\"{GROUP_NAME}\", every build)")
    else:
        every = group.get("attributes", {}).get("hasAccessToAllBuilds")
        lines.append(f"internal tester group found ({'every build' if every else 'chosen builds'})")
        if not every and valid:
            have = {d["id"] for d in call("GET", f"/v1/betaGroups/{q(group['id'])}/relationships/builds?limit=200",
                                          None).get("data", [])}
            missing = [b for b in valid if b["id"] not in have]
            if missing and apply:
                call("POST", f"/v1/betaGroups/{q(group['id'])}/relationships/builds",
                     {"data": [{"type": "builds", "id": b["id"]} for b in missing]})
                lines.append(f"{len(missing)} processed build(s) added to the group")
            elif missing:
                lines.append(f"{len(missing)} processed build(s) not in the group (would add them)")

    # 3. the account holder in it
    users = call("GET", "/v1/users?limit=200&fields[users]=username,firstName,lastName,roles", None).get("data", [])
    holders = [u for u in users if "ACCOUNT_HOLDER" in (u.get("attributes", {}).get("roles") or [])]
    if not holders:
        return 1, lines + ["no account holder among the team's users that this key can read: add yourself in "
                           "App Store Connect > TestFlight > Internal Testing (docs/TESTFLIGHT_DAY.md step 10)"]
    in_group = {(t.get("attributes", {}).get("email") or "").lower()
                for t in call("GET", f"/v1/betaGroups/{q(group['id'])}/betaTesters?limit=200&fields[betaTesters]=email",
                              None).get("data", [])}
    for holder in holders:
        a = holder.get("attributes", {})
        email = (a.get("username") or "").strip()
        if not email:
            lines.append("the account holder has no sign-in address this key can read"); continue
        if email.lower() in in_group:
            lines.append("account holder: already a tester in the group"); continue
        if not apply:
            lines.append("account holder: not in the group (would add)"); continue
        call("POST", "/v1/betaTesters", {"data": {
            "type": "betaTesters",
            "attributes": {"email": email, "firstName": a.get("firstName") or "", "lastName": a.get("lastName") or ""},
            "relationships": {"betaGroups": {"data": [{"type": "betaGroups", "id": group["id"]}]}}}})
        lines.append("account holder: added to the group; TestFlight on the iPhone lists Amika for that Apple Account")
    return 0, lines


def main(argv: list[str]) -> int:
    args = [a for a in argv if a != "--apply"]
    if len(args) != 4:
        print("usage: asc_testers.py <bundle id> <key id> <issuer id> <.p8 path> [--apply]")
        return 2
    bundle_id, key_id, issuer, key_path = args
    bearer = asc_check.token(key_path, key_id, issuer)
    try:
        code, lines = run(bundle_id, lambda m, p, b: http(m, p, bearer, b), apply="--apply" in argv)
    except ApiError as error:
        print(f"App Store Connect refused a request: {error.status} {' '.join(error.codes) or ''}".rstrip())
        return 1
    print("\n".join(lines))
    return code


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
