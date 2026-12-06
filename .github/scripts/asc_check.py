#!/usr/bin/env python3
"""Before the hour-long archive, asks App Store Connect whether the paid team can upload Amika at all: the app
record for <prefix>.amikawatch exists in this team, which means the team holds that bundle ID. testflight.yml's
upload job runs it right after the API key is written. Bundle IDs are unique across all of Apple's teams, and a free
team that installed Amika before holds com.amika26698.* (Apple's forums; Apple states no way to move it), so the
answer when it is taken is always the same: a new AMIKA_BUNDLE_PREFIX. docs/TESTFLIGHT_DAY.md.

    python3 .github/scripts/asc_check.py <bundle id> <key id> <issuer id> <.p8 path>     exit 1 with words

The token is an ES256 JWT signed with the runner's openssl (no package to install); it is never printed. Reads only
(GET /v1/apps, GET /v1/bundleIds); registers and changes nothing. Standard library and openssl only.
"""
from __future__ import annotations

import base64
import json
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

API = "https://api.appstoreconnect.apple.com"
NEW_PREFIX = ("set the repository variable AMIKA_BUNDLE_PREFIX to a new prefix (for example com.amika plus new random "
              "digits), create the app record with <new prefix>.amikawatch, and run the workflow again")


def b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def der_to_raw(der: bytes, size: int = 32) -> bytes:
    """An ECDSA signature as openssl writes it (DER SEQUENCE of two INTEGERs) to JWT's r || s."""
    if len(der) < 8 or der[0] != 0x30:
        raise ValueError("not a DER signature")
    pos = 2 if der[1] < 0x80 else 2 + (der[1] & 0x7F)
    out = b""
    for _ in range(2):
        if der[pos] != 0x02:
            raise ValueError("not a DER INTEGER")
        length = der[pos + 1]
        number = der[pos + 2:pos + 2 + length].lstrip(b"\0")
        if len(number) > size:
            raise ValueError("an INTEGER longer than the curve")
        out += number.rjust(size, b"\0")
        pos += 2 + length
    return out


def token(key_path: str, key_id: str, issuer: str, now: int | None = None) -> str:
    now = int(time.time()) if now is None else now
    header = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
    payload = {"iss": issuer, "iat": now, "exp": now + 1200, "aud": "appstoreconnect-v1"}
    signing = f"{b64url(json.dumps(header, separators=(',', ':')).encode())}." \
              f"{b64url(json.dumps(payload, separators=(',', ':')).encode())}"
    der = subprocess.run(["openssl", "dgst", "-sha256", "-sign", key_path], input=signing.encode(),
                         capture_output=True, check=True, timeout=60).stdout
    return f"{signing}.{b64url(der_to_raw(der))}"


class Refused(Exception):
    def __init__(self, status: int):
        super().__init__(status)
        self.status = status


def http_get(path: str, bearer: str) -> dict:
    request = urllib.request.Request(API + path, headers={"Authorization": f"Bearer {bearer}"})
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        raise Refused(error.code) from None


def check(bundle_id: str, get) -> tuple[bool, str]:
    """(ready, the line to print). get(path) returns the API's JSON or raises Refused."""
    quoted = urllib.parse.quote(bundle_id)
    try:
        apps = get(f"/v1/apps?filter[bundleId]={quoted}&fields[apps]=bundleId,name").get("data", [])
        if any(a.get("attributes", {}).get("bundleId") == bundle_id for a in apps):
            return True, f"App Store Connect has this team's app record for {bundle_id}: the upload can go there"
        ids = get(f"/v1/bundleIds?filter[identifier]={quoted}&fields[bundleIds]=identifier").get("data", [])
    except Refused as refused:
        if refused.status == 401:
            return False, ("App Store Connect refused the API key (401): check the secrets ASC_KEY_ID, ASC_ISSUER_ID "
                           "and ASC_KEY_P8_BASE64 (the whole .p8, as base64)")
        if refused.status == 403:
            return False, ("The API key may not read apps (403): make a key with the Admin role (Users and Access > "
                           "Integrations > Team Keys) and replace the three secrets")
        return False, f"App Store Connect answered {refused.status}: try again later; nothing was built"
    if any(i.get("attributes", {}).get("identifier") == bundle_id for i in ids):
        return False, (f"{bundle_id} is registered to this team but has no app record: App Store Connect > Apps > + > "
                       f"New App, with this bundle ID (docs/TESTFLIGHT_DAY.md, step 4)")
    return False, (f"No app record for {bundle_id} in this team, and the team doesn't hold that bundle ID. If New App "
                   f"doesn't offer it and Identifiers says it is not available, another team holds it (a free Apple "
                   f"ID that installed Amika does): {NEW_PREFIX}")


def main(argv: list[str]) -> int:
    if len(argv) != 5:
        print(__doc__.split("\n\n")[1])
        return 2
    bundle_id, key_id, issuer, key_path = argv[1:]
    bearer = token(key_path, key_id, issuer)
    ready, line = check(bundle_id, lambda path: http_get(path, bearer))
    print(line)
    return 0 if ready else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
