# Soul: where it stands (for the lead)

Branch `claude/v15-soul`. Steps 1 and 2 of the lead's order (2026-12-16) are both in, each gated: the full gate
(`bash .github/scripts/check_all.sh`) exited 0 on `4995658`, and again on the commit that adds this note.

## Step 1: the Mac (Python) side

Merging the branch brings it; with no Apple build, `git pull` on the Mac puts it in place. The files:

- `amika-brain/amika_brain/soul.py`: SOUL.md written from the shipped persona on first start, then read from there;
  edits by talking with a closed yes; Undo (10 versions) and Reset; `LOCKED:` lines and the Unlock; the scan for
  hidden or bidi characters and override phrasing (including character-card fields), each refusal one plain sentence.
- `amika-brain/amika_brain/agent_policy.py`: AGENT.md, each tool on, ask first or off.
- `amika-brain/amika_brain/soul_routes.py`, plus `brain.py`, `persona.py` and `__main__.py`: the wiring and routes.
- `amika-brain/tests/test_soul.py` and `test_soul_brain.py`: adversarial souls keep crisis care, honesty and the deed
  rules; 22 injection texts give 0 edits.
- `tools/soul_fixtures.py`.

The Bridge's gates (`amika-watch-bridge/bridge/agent_gate.py` and the routes that call it) are Python too.

## Shared fixtures

The shared fixtures under `AmikaCore/Tests/AmikaCoreTests/Fixtures/soul/` are new on this branch. Every change to them
landed in the same commit as the Swift that reads them, and the Swift parity tests pass on every pushed commit. No
fixture from before this branch was changed.

## Step 2: Swift and the apps (also in)

- `AmikaCore` `Soul.swift`, `AgentPolicy.swift`, `AgentHands.swift` and `BrainSoulClient.swift`.
- The iPhone's Save card and its screens for her soul and tools.
- The Mac app's `MacSoulView.swift`.

## Not measured

Prompt size beyond the cap (shipped soul length × 1.25), and the Intel first sound. The evals were not run; with the
shipped soul the prompt is byte-for-byte today's, which is asserted in Python and in Swift.

## Gaps

- Ask first for the camera is not enforced on the iPhone.
- Alarms and timers are gated on the iPhone only.
- OpenAmika's own reads are not visible to the Bridge.
- The Mac and the iPhone keep separate SOUL.md and AGENT.md files.
