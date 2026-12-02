"""Connect Gmail / Outlook to the Bridge, on the PC (spec 6.3, 16.6). The tokens never leave this PC.

    python -m bridge.connect gmail                 browser sign-in on this PC (loopback redirect)
    python -m bridge.connect outlook               device code: open the link shown, type the code
    python -m bridge.connect disconnect gmail      delete the token (Google: also revoked)
    python -m bridge.connect status

Needs BRIDGE_TOKEN_KEY in .env (the tokens are stored encrypted in bridge.db); `disconnect` works without it (it
then cannot revoke Google's access, and says so). The running Bridge picks a new
connection up at its next digest refresh; no restart. Tokens are never printed.
"""
from __future__ import annotations

import asyncio
import sys
from datetime import datetime, timezone
from typing import Any, Callable

import httpx

from .config import ConfigError, Settings, load_settings
from .storage import Storage
from .tokens import (GMAIL_SCOPES, GOOGLE_TOKEN_URL, OUTLOOK_SCOPES, SOURCES, TokenKeyError, TokenRecord, TokenStore,
                     delete_token_row, revoke_google)

GMAIL_PROFILE_URL = "https://gmail.googleapis.com/gmail/v1/users/me/profile"
USAGE = __doc__.split("\n\n")[1]

Printer = Callable[[str], None]
GmailFlow = Callable[[str, str], dict[str, Any]]
OutlookFlow = Callable[[str, str, Printer], dict[str, Any]]


class ConnectFailed(Exception):
    pass


def run_gmail_flow(client_id: str, client_secret: str) -> dict[str, Any]:
    """Google's installed-app flow: a browser opens on this PC, the answer comes back to a local port."""
    from google_auth_oauthlib.flow import InstalledAppFlow

    config = {"installed": {"client_id": client_id, "client_secret": client_secret,
                            "auth_uri": "https://accounts.google.com/o/oauth2/auth", "token_uri": GOOGLE_TOKEN_URL,
                            "redirect_uris": ["http://localhost"]}}
    flow = InstalledAppFlow.from_client_config(config, scopes=GMAIL_SCOPES)
    # prompt=consent: Google only returns a refresh token on consent; access_type=offline is the library default.
    creds = flow.run_local_server(host="localhost", port=0, open_browser=True, prompt="consent")
    if not creds.refresh_token:
        raise ConnectFailed("Google did not return a refresh token. Remove the app at your Google Account's "
                            "third-party access page and run this again.")
    expiry = creds.expiry.replace(tzinfo=timezone.utc).timestamp() if creds.expiry else 0.0
    return {"access_token": creds.token, "refresh_token": creds.refresh_token, "expires_at": expiry,
            "scopes": list(creds.scopes or GMAIL_SCOPES)}


def run_outlook_flow(client_id: str, tenant: str, out: Printer) -> dict[str, Any]:
    """MSAL device-code flow (public client: no secret). Prints Microsoft's 'go to ... enter code ...' line."""
    import msal

    app = msal.PublicClientApplication(client_id, authority=f"https://login.microsoftonline.com/{tenant or 'common'}")
    flow = app.initiate_device_flow(scopes=OUTLOOK_SCOPES)
    if "user_code" not in flow:
        raise ConnectFailed(f"Microsoft refused to start the sign-in ({flow.get('error', 'unknown error')}). "
                            "Check OUTLOOK_CLIENT_ID and that 'Allow public client flows' is on in the app registration.")
    out(str(flow["message"]))
    result = app.acquire_token_by_device_flow(flow)  # waits until you finish in the browser
    if "access_token" not in result:
        raise ConnectFailed(f"Microsoft sign-in did not finish ({result.get('error', 'unknown error')}).")
    if not result.get("refresh_token"):
        raise ConnectFailed("Microsoft did not return a refresh token, so the Bridge could not stay connected.")
    claims = result.get("id_token_claims") or {}
    return {"access_token": result["access_token"], "refresh_token": result["refresh_token"],
            "expires_at": datetime.now(timezone.utc).timestamp() + float(result.get("expires_in", 3600)),
            "account_email": str(claims.get("preferred_username") or claims.get("email") or ""),
            "scopes": list(OUTLOOK_SCOPES)}


def gmail_account(access_token: str, transport: httpx.BaseTransport | None = None) -> str:
    with httpx.Client(transport=transport, timeout=15) as client:
        response = client.get(GMAIL_PROFILE_URL, headers={"Authorization": f"Bearer {access_token}"})
    response.raise_for_status()
    return str(response.json().get("emailAddress") or "")


def _disconnect_without_key(storage: Storage, source: str, out: Printer) -> int:
    removed = delete_token_row(storage, source)
    if not removed:
        out(f"{source} was not connected.")
        return 0
    out(f"{source} disconnected.")
    if source == "gmail":
        out("BRIDGE_TOKEN_KEY is missing or wrong, so I could not revoke Google's access from here: remove the app at "
            "your Google Account's third-party access page.")
    return 0


def main(argv: list[str] | None = None, *, settings: Settings | None = None, storage: Storage | None = None,
         gmail_flow: GmailFlow = run_gmail_flow, outlook_flow: OutlookFlow = run_outlook_flow,
         transport: httpx.BaseTransport | None = None, revoke_transport: httpx.AsyncBaseTransport | None = None,
         out: Printer = print) -> int:
    args = list(sys.argv[1:] if argv is None else argv)
    if not args or args[0] not in ("gmail", "outlook", "disconnect", "status") or (args[0] == "disconnect" and (len(args) != 2 or args[1] not in SOURCES)):
        out(USAGE)
        return 2
    try:
        settings = settings or load_settings()
    except ConfigError as error:
        out(str(error))
        return 2
    storage = storage or Storage(settings.db_path)
    try:
        tokens = TokenStore(storage, settings.bridge_token_key, lambda: datetime.now(timezone.utc))
    except TokenKeyError as error:
        if args[0] == "disconnect":  # deleting needs no key, so a lost key never traps a token here
            return _disconnect_without_key(storage, args[1], out)
        out(str(error))
        return 2

    command = args[0]
    if command == "status":
        for source in SOURCES:
            record = tokens.load(source) if tokens.status(source) == "connected" else None
            account = f" ({record.account_email})" if record and record.account_email else ""
            out(f"{source}: {tokens.status(source)}{account}")
        return 0
    if command == "disconnect":
        source = args[1]
        record = tokens.load(source) if tokens.status(source) == "connected" else None
        if source == "gmail" and record is not None:
            revoked = asyncio.run(revoke_google(record.refresh_token, revoke_transport))
            out("Google access revoked." if revoked else "Could not reach Google to revoke access; the token is deleted here anyway.")
        removed = tokens.delete(source)
        out(f"{source} disconnected." if removed else f"{source} was not connected.")
        if source == "outlook" and removed:
            out("To withdraw the permission at Microsoft too, remove your app registration from your Microsoft account's app permissions.")
        return 0

    try:
        if command == "gmail":
            if not (settings.gmail_client_id and settings.gmail_client_secret):
                out("Set GMAIL_CLIENT_ID and GMAIL_CLIENT_SECRET in .env first (Google Cloud Console -> OAuth client -> Desktop app).")
                return 2
            data = gmail_flow(settings.gmail_client_id, settings.gmail_client_secret)
            if not data.get("account_email"):
                data["account_email"] = gmail_account(str(data["access_token"]), transport)
        else:
            if not settings.outlook_client_id:
                out("Set OUTLOOK_CLIENT_ID in .env first (Azure Portal -> App registrations; allow public client flows).")
                return 2
            data = outlook_flow(settings.outlook_client_id, settings.outlook_tenant, out)
    except ConnectFailed as error:
        out(str(error))
        return 1
    except httpx.HTTPError:
        out("Signed in, but could not read the account address from Google. Try again.")
        return 1
    record = TokenRecord(access_token=str(data["access_token"]), refresh_token=str(data["refresh_token"]),
                         expires_at=float(data.get("expires_at") or 0), account_email=str(data.get("account_email") or ""),
                         scopes=list(data.get("scopes") or []))
    tokens.save(command, record)
    out(f"{command} connected{' for ' + record.account_email if record.account_email else ''}. "
        "Set DIGEST_MODE=live in .env to use it.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
