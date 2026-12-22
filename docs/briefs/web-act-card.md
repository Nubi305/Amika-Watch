# Brief (follow-up, not started): the web-act approval card on the iPhone and the Watch

From web-act (`docs/briefs/web-act.md`, step 2). The contract is `docs/WEB_ACT_CARD.md`; the Bridge sends it now.
This needs app code (AmikaPhone, AmikaWatch, AmikaCore), so it waits for the lead.

What the apps need:
1. Decode `card` on a held outcome (`kind: "web.submit"`; an unknown `kind` shows her line only, as today).
2. A card view on the iPhone and on the Watch: the site first, the button, every value (scrolling, none cut
   off), Yes and No, closing as a no after `seconds`. Plain text only.
3. Yes sends `/hands/answer` with the card's `hold` and `digest`, `origin: "typed"`, and the turn's `turn_id`.
   The apps do not call `/hands/answer` today (a yes goes through `/talk`); either that route learns to carry
   the digest or the apps call `/hands/answer` for this card.
4. The notification wording in the contract (no value, no button name), and no yes from the lock screen.
5. Tests: the card shows every value it was sent; a card answered after `seconds` sends no yes; a yes carries
   the digest it was shown with; VoiceOver reads site, button and values in that order.
6. Settings on the Mac (AmikaMac): the list of sites the person turned on, empty at first, and the four
   AGENT.md lines (`web.open`, `web.look`, `web.step`, `web.submit`).
