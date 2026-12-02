# Bark: Amika's alerts when the iPhone app is closed (v1.5, D-005)

Without a paid Apple Developer account the Bridge cannot send APNs pushes itself. [Bark](https://github.com/Finb/Bark)
is a free iOS app that receives pushes from a small server (`bark-server`) through Apple's APNs on its own developer
account. The Bridge posts Amika's alerts to that server; Bark shows them even when the Amika app is closed.

The Amika app's own channel (`app`) always runs too: the iPhone fetches `GET /alerts?since=` on launch, on each
return to the foreground and at its hourly background refresh, and posts each new alert as a local notification
with its actions (Reply, Mark Done, Approve, Hear Result). Bark is the channel that arrives at once.

## Choose a server

| | Self-hosted `bark-server` (recommended) | Public `https://api.day.app` |
|---|---|---|
| Who sees the push | Your PC, then APNs | Bark's operator, then APNs |
| Without an encryption key | full title and body | **only "Amika: \<kind\>"** (the Bridge strips the text) |
| With an encryption key | nothing readable outside the iPhone | nothing readable outside the iPhone |

Self-hosted, next to the Bridge (Docker):

```
docker run -d --name bark-server -p 8080:8080 -v ./bark-data:/data finab/bark-server
```

In the Bark app: Settings, Servers, add `http://<your PC's LAN or Tailscale address>:8080`. Copy the device key it
shows (the part after the server address in the test URL).

## Turn on encryption (recommended on any server)

1. In the Bark app: Settings, Encryption Settings. Algorithm **AES-256** (or 128/192), mode **CBC** (or **GCM**),
   a key of exactly 32 characters (16 for AES-128, 24 for AES-192), and an IV of 16 characters (12 for GCM). Save.
2. In the Bridge's `.env`, the same key and mode. The Bridge makes a fresh random IV for every push and sends it
   with the ciphertext, so the IV saved in the app does not matter.

```
ALERT_CHANNELS=app,bark
BARK_SERVER=http://127.0.0.1:8080      # or: public
BARK_DEVICE_KEY=<the key from the Bark app>
BARK_ENCRYPTION_KEY=<16, 24 or 32 characters>
BARK_ENCRYPTION_MODE=cbc               # or gcm
```

Write the public server as `public` or by its name (`https://api.day.app`). The Bridge recognizes it by host name, so an IP address or another DNS name for the same server would be treated as self-hosted and get the full text in clear (review docs/reviews/v15-alerts-r2.md, re-review note 1). Whether the public server answers on its IP is not measured.

With a key set, everything (title, body, level, group, `call`, the deep link) is inside the ciphertext: the request
is `POST {server}/push` with `{"device_key", "ciphertext", "iv"}` only. ECB is not offered (it leaks patterns).

The Bridge checks this at start: an unknown channel, a missing server or device key, a key of the wrong length or
an unknown mode is a startup error. `apns` is refused with "needs a paid Apple Developer account".

## What each kind does

| Alert kind | Bark | Used for |
|---|---|---|
| `call` | `level=timeSensitive`, `call=1` (rings about 30 s) | an approval waiting, a job done / failed / asking |
| `notify` | `level=active` | her proactive turns (capped at 2 a day), scheduled tasks |
| `passive` | `level=passive` (no sound) | `deliver: digest` tasks, and anything downgraded twice |

Quiet hours (Bridge settings) and a Focus sent to `POST /alerts/focus` lower one step. The iPhone does not report
its Focus yet (the Focus status API needs a paid Apple Developer account), so in practice this is quiet hours; the route
is there for a paid account or a Shortcuts automation. One step:
`call` to `notify`, `notify` to `passive`. Time Sensitive on the iPhone needs Bark's own entitlement; the Amika app's
local notifications show it as active on a free Apple ID (F-hourly-01).

Her own proactive turns are not sent during quiet hours at all (they stay in Chat history) and do not use one of the
2 daily slots. Every push asks Bark not to archive it (`isArchive=0`): Bark's own history would otherwise keep alerts
beyond the Bridge's 7 days and beyond Delete All.

## Check it

`POST /alerts/test` (with the Bridge token) sends a test alert through every channel and returns each channel's
status (`sent`, `unreachable`, `http_<code>`, `refused`). `GET /alerts/channels` shows which are on and whether
the payload is encrypted.

## Not measured

Delivery through a real `bark-server` or `api.day.app` to a real iPhone has not been tried: the tests use a fake
transport, and the encryption is checked against an independent AES decryption and an `openssl` test vector, not
against the Bark app itself. Screenshots of a delivered notification cannot be taken on CI.
