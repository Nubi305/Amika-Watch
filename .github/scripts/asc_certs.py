"""The signing certificates on the App Store Connect team, and (only when asked) the revoking of the development
certificates that CI runs made.

Each TestFlight run signs its archive on a fresh GitHub Mac, and automatic signing with the API key makes a new Apple
Development certificate there ("Created via API"). Its private key leaves with the runner, so the certificate is of
no further use, and after a few runs the team hits Apple's limit ("Your account has reached the maximum number of
certificates"), which stopped TestFlight run 50429372373.

    asc_certs.py KEY_ID ISSUER_ID KEY_PATH                list them: type, CI-made or not, expiry (no names, ids, serials)
    asc_certs.py KEY_ID ISSUER_ID KEY_PATH --revoke-ci    also revoke the development certificates made via the API

Only DEVELOPMENT and IOS_DEVELOPMENT certificates whose name says "Created via API" are ever revoked: the person's
own Xcode certificates, and every distribution certificate, are left alone. The token is never printed.
"""
from __future__ import annotations

import json
import sys
import urllib.error
import urllib.request

import asc_check

API = asc_check.API
DEV_TYPES = {"DEVELOPMENT", "IOS_DEVELOPMENT"}
CI_MARK = "Created via API"


def http(method: str, path: str, bearer: str) -> dict:
    request = urllib.request.Request(API + path, method=method, headers={"Authorization": f"Bearer {bearer}"})
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            body = response.read()
            return json.loads(body) if body else {}
    except urllib.error.HTTPError as error:
        raise asc_check.Refused(error.code) from None


def made_by_ci(cert: dict) -> bool:
    a = cert.get("attributes", {})
    names = f"{a.get('name') or ''} {a.get('displayName') or ''}"
    return a.get("certificateType") in DEV_TYPES and CI_MARK in names


def run(get, delete, revoke: bool) -> list[str]:
    """The lines to print. get(path) -> JSON; delete(path) -> None. Raises asc_check.Refused on an API refusal."""
    certs = get("/v1/certificates?limit=200&fields[certificates]=certificateType,name,displayName,expirationDate").get("data", [])
    lines = [f"{len(certs)} certificate(s) on the team:"]
    for c in sorted(certs, key=lambda c: (c.get("attributes", {}).get("certificateType") or "",
                                          c.get("attributes", {}).get("expirationDate") or "")):
        a = c.get("attributes", {})
        # No names: the logs of this public repository are public, and a certificate's name can hold a person's name.
        lines.append(f"  {a.get('certificateType')}  {'made by a CI run' if made_by_ci(c) else 'other'}  expires "
                     f"{(a.get('expirationDate') or '?')[:10]}")
    ci = [c for c in certs if made_by_ci(c)]
    if not revoke:
        lines.append(f"{len(ci)} of them were made by CI runs; nothing revoked (run with revoke_ci_dev_certs=yes)")
        return lines
    for c in ci:
        delete(f"/v1/certificates/{c['id']}")
    lines.append(f"revoked {len(ci)} development certificate(s) made by CI runs; nothing else was touched")
    return lines


def main(argv: list[str]) -> int:
    if len(argv) not in (4, 5) or (len(argv) == 5 and argv[4] != "--revoke-ci"):
        print(__doc__.split("\n\n")[2])
        return 2
    key_id, issuer, key_path = argv[1:4]
    bearer = asc_check.token(key_path, key_id, issuer)
    try:
        for line in run(lambda p: http("GET", p, bearer), lambda p: http("DELETE", p, bearer), len(argv) == 5):
            print(line)
    except asc_check.Refused as refused:
        print(f"App Store Connect answered {refused.status} on the certificates (the key may lack the Admin role)")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
