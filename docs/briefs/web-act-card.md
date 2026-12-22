# Brief (follow-up, not started): the web-act approval card on the iPhone and the Watch

From web-act (`docs/briefs/web-act.md`, step 2). The contract is `docs/WEB_ACT_CARD.md`; the Bridge sends it now.
This needs app code (AmikaPhone, AmikaWatch, AmikaCore), so it waits for the lead.

The apps already have an approvals inbox, and the card should ride it rather than be a second door:
`amika-watch-bridge/bridge/approvals.py` (`ApprovalsService.create`, `register_handler`, `decide`; source `bridge`),
`AmikaCore/Sources/AmikaCore/Approvals.swift` (`Approval`, `ApprovalQueue`, `ApprovalHold`, `ApprovalsPush`),
`AmikaPhone/Views/ApprovalsView.swift` (`ApprovalsView`, `SparksModel.decide`) and
`AmikaWatch/Views/ApprovalCard.swift` (`ApprovalsWatchModel.showNextIfIdle`, `decide`). Today a held hands call
(`web_submit` among them) is not in that inbox: the phone and Watch only speak and show her ask line, and a yes is
the person's next spoken or typed turn.

What the apps need, by file:
- **Bridge, no app code** (`bridge/approvals.py`, `bridge/schemas.py`, `bridge/eyes/routes.py`): `Approval` gains an
  optional `card` (the object of docs/WEB_ACT_CARD.md); a held `web_submit` is filed with
  `ApprovalsService.create("web.submit", title, detail, payload={session, hold, digest}, card=...)`, and a handler
  registered with `register_handler("web.submit", ...)` answers it through `Hands.answer(turn, hold, digest)` with a
  trusted turn (`origin: "typed"`, text "yes") on approve, and drops the hold on deny. `DETAIL_MAX` (160) must not
  cut a value: the values go in `card`, never only in `detail`. Expiry is the card's `seconds`, not `BRIDGE_TTL_S`.
- **AmikaCore** (`Approvals.swift`): `Approval.card: WebActCard?` (new `struct WebActCard: Codable, Sendable,
  Equatable { kind, site, page, button, values: [WebActValue], seconds }`), decoded with an unknown `kind` as nil;
  `ApprovalsPush` and `approvalsDictionary()` / `approvalsMessage(type:_:)` carry it to the Watch;
  `ApprovalNotification` gives the wording with no value and no button name. Fixtures shared with
  `bridge/schemas.py`.
- **AmikaPhone** (`Views/ApprovalsView.swift`): when `approval.card != nil`, a `WebActCardView(card:)` in place of
  title and detail: site first, then the button, then every value, none cut off (scrolls); Approve and Deny are
  the existing buttons (`SparksModel.decide`). `Services/PhoneNeedsYou.swift`: no approve action on the lock
  screen for this kind.
- **AmikaWatch** (`Views/ApprovalCard.swift`): `ApprovalsWatchModel.showChanged` and the card's `body` show the same
  three parts, scrolling with the crown; the hold-to-approve (`ApprovalHold`) stays the only yes; the card closes
  as a deny after `seconds`.
- **AmikaMac** (Settings): a list of the sites turned on, written to `WEB_SITES.txt` beside AGENT.md (one host a
  line; `bridge/eyes/act.py` `allowed_sites` reads it), empty at first; the four AGENT.md lines show by
  themselves once `AgentPolicy.tools` has them (`AmikaPhone/Views/SoulViews.swift` lists that table).

What it must do, whoever builds it:

1. Decode `card` on a held outcome (`kind: "web.submit"`; an unknown `kind` shows her line only, as today).
2. A card view on the iPhone and on the Watch: the site first, the button, every value (scrolling, none cut
   off), Yes and No, closing as a no after `seconds`. Plain text only.
3. Yes sends `/hands/answer` with the card's `hold` and `digest`, `origin: "typed"`, and the turn's `turn_id`.
   The apps do not call `/hands/answer` today (a yes goes through `/talk`); either that route learns to carry
   the digest or the apps call `/hands/answer` for this card.
4. The notification wording in the contract (no value, no button name), and no yes from the lock screen.
5. Tests: the card shows every value it was sent; a card answered after `seconds` sends no yes; a yes carries
   the digest it was shown with; VoiceOver reads site, button and values in that order.
6. Settings on the Mac (AmikaMac): the list of sites the person turned on, empty at first. The four AGENT.md
   lines (`web.open`, `web.look`, `web.step`, `web.submit`) are in the policy table now.
