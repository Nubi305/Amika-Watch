# watch-mind (Fable research): a small brain on the Apple Watch itself, for when the iPhone isn't there

Fable 5.2 researches (R-013). No app code: a design and a feasibility verdict. Commit only this branch's notes and,
if you want, a design doc at docs/research/WATCH_MIND.md on this branch. Final message is the report.

## Why

Today the Watch talks to the iPhone (the goal: no Bridge in between). When the phone is out of reach the Watch can
only queue. steal-sweep row 12 says Apple's Foundation Models lists watchOS 27.0 and the MCP Swift SDK says its
integration does too. If true, she could answer short things, set a timer or reminder, and take a Quick Idea on the
wrist alone, with the crisis screen running on the Watch first.

## What to find out (cite Apple's own pages; mark anything unverified)

1. Is the on-device foundation model actually available on watchOS 27, on which Watch models, with what context
   length, speed and memory? Does it need Apple Intelligence on the paired iPhone? Free (R-001)?
2. Any other free model that fits on a Watch (Core ML, a tiny GGUF) and its real numbers.
3. The crisis screen on the Watch: what runs there today (the phrase screen? idea-care's path?), what would have to
   run before any Watch-only answer, and how to keep no-regression (R-022) when the bundled crisis model can't fit.
4. A design: when the Watch answers alone, what it may do, how turns sync back to the iPhone's memory without
   doubling (watch-link's ids), late flags, battery.
5. A verdict: build now / build later / not possible, with the smallest first step and its bar.
