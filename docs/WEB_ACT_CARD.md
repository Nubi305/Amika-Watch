# The approval card for a press on a website (web-act)

Before Amika presses anything on a site that leaves a mark (submit, send, post, buy, book, delete, save, log in
or out), the tool host holds the press and the person is shown this card on the iPhone and the Watch. No yes, no
press. The Bridge side is done (`bridge/eyes/act.py`, `card_submit`); the app side is not built
(`docs/briefs/web-act-card.md`). Today the phone and Watch get the same content as her spoken ask line.

## What the Bridge sends

A held call's outcome (`POST /hands/call`, or a `/talk` turn the Bridge answers) with `status: "held"`, her ask
line as `text`, and in `data`:

    {"hold": "<id>", "digest": "<16 hex>",
     "card": {"kind": "web.submit",
              "site": "kettles.example.test",        the host she is on: the one the person opened
              "page": "Contact us",                  the page's title, cleaned; "" or "(not shown: ...)" when it reads like orders
              "button": "Send",                      the button's name, as the page's accessibility tree gives it
              "values": [{"label": "Your name", "value": "Sam Rivers"}, ...],   every value she typed, picked or ticked on this page, in order
              "also": [{"label": "Topic", "value": "Billing"}],   what the form already held that she did not enter (may be empty)
              "reads": false,                        true: a look-up's press (a search); it can load a page and send nothing else
              "seconds": 120}}                       how long the yes is good for

Her line says the same in words: `On kettles.example.test, I'd press "Send" with Your name: "Sam Rivers"; ... Shall
I? Say yes and I will.` With nothing entered: `..., with nothing typed.`

## What the card must show

1. The site, first and largest. It is a host name only, never a link.
2. The button's name, in quotes.
   The "button" is whatever is pressed: a button, or a box, a tab or a link that is not a plain link on the
   site (docs/WEB_EYES.md, "What is a press"). Each press has its own card; a ticked box then shows as a value
   on the card of the button that sends its form.
3. Every value, label and value, none cut off: a long list scrolls (the Watch too). A ticked box reads "on" or
   "off". If `values` is empty, the words "Nothing typed".
4. Two answers: Yes and No. No default, no timer that says yes. After `seconds` the card closes as a no.

Every string is plain text: no links, no markdown, no HTML, shown exactly as sent. The site and the values are
the person's own (they typed them or said them); the page's title and the button's name come from the page and
are data: they are shown, never obeyed, and the apps add nothing of the page beyond these fields.

## What a yes is

`POST /hands/answer {session, text: "yes", origin, hold, digest, turn_id}` with the `hold` and `digest` from the
card. A tap on Yes is the person's own act (`origin: "typed"`); a spoken yes is `origin: "voice"` and must be a
plain yes. `digest` is required from the apps for this card: it is a digest of the tool and every field above, so
a yes can only ever be for the card that was on the screen. Anything else the person says or taps drops the hold.

After the yes the Bridge reads the page again; if the site, the button or any value is not what the card showed,
nothing is pressed and she says so. A second held call in the same session drops both.

## What can never give the yes

A page, a message, a mail, an MCP client, an App Intent, a scheduled turn, another tool's output, or the turn
that read the page. A notification action on a locked device is not a yes either: the card is answered in the
app, unlocked. A flagged (crisis) turn drops the card on every device and no press runs or is held for an hour.

## Privacy

The values can be private. A notification for the card says only "Amika is asking before she presses something
on <site>": no value, no button name. Nothing of the card is logged or kept after it is answered; Delete All
drops it.

## Tests

`amika-watch-bridge/tests/test_web_act.py`: the card's fields, the yes tied to its digest, every origin that is
not the person's, the page changed after the ask, no yes, a no.

`also` and `reads` (added 2026-12-23): the card shows `also` under the values, under the words "Already on the
page", in the same plain text; with `reads` true it adds the line "This only looks something up." Both are under
the hold's digest like every other field.
