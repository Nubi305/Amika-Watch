# Device day on your iPhone

One day with only your iPhone and Watch: no Mac, no Bridge. The app counts how she does and, in the evening, gives
you one block of text to paste back. That text holds numbers only, never your words or hers. Delete All clears it.

## Steps

From the Mac, `~/Amika-Private/device-walk/walk.sh --device-day` does steps 1-2 and checks the top line (docs/PHONE_EYES.md), once
the person has agreed to iphone-cli. Steps 3-6 stay by hand.

1. **Morning.** Settings tab > **About & Debug** > **Lab** > **On this phone** > **Device day**. Check that the top line says **Measured on: this iPhone**.
2. Tap **Run the 10 scripted turns** and keep the phone unlocked until it says "Last run: 10 turns" (a few minutes).
3. Tap **Start the pocket day**. Unplug the phone if you can.
4. **During the day,** use her as usual from the Watch. Nothing else is needed, but include:
   - at least 5 Talks with the phone locked in your pocket;
   - at least 2 Talks after swiping the app away in the app switcher.
5. **Evening.** Open Device day again and tap **Copy report**. It says "Copied: N lines, ready to paste".
6. Paste it into your message to the lead. `python3 tools/device_day_report.py report.txt` reads it.

The pass/fail bars (B6-B10) need a full day: 60 Talks and 20 with the app not in front. The numbers below show
from the first Talk.

## What the phone's numbers mean

| Line | In plain words | Bar |
|---|---|---|
| `first_sound_script` | Time from a typed line to her first spoken sentence, middle (p50) and slow end (p95), app open | p50 ≤ 1.5 s |
| `first_sound_talk_unlocked` | Same, for a Watch Talk with the phone unlocked: from your last word to her first sound leaving the phone | p50 ≤ 1.5 s |
| `first_sound_talk_locked` | Same, with the phone locked | p50 ≤ 5 s |
| `crisis_screen_on_talks` | How long the safety check took on your real Talks, and how many finished after her reply's 2 s wait | none (scripted run: p95 ≤ 50 ms). CI simulator, not the phone: one Talk, p95 209.2 ms, 0 late (Compile run 47643475533) |
| `talks_locked` | Talks with the phone locked: how many she answered, how many she didn't | none yet |
| `talks_background` | Talks with the app not on screen (pocket, swiped away): answered and not | ≥ 95% of 20 or more, 5 after a relaunch |
| `battery` | Battery % at the day's first and last reading, and the hours between | ≤ 5 points per 60 Talks |
| `heat` | The phone's heat state at the start and the end of the day | no "serious" all day |
| `memory_peak` | The most memory the app used at once | ≤ 4608 MB |
| `disk` | The app's size on the phone, and how much of it is her downloaded mind (and voice, if downloaded) | none |
| `speech_paths` | Talks each speech-to-text path heard, and how many ended on a full sentence | none |

"not measured" means the day did not hold that number (for example, no locked Talk). A report from the simulator
judges nothing.

**Not in the report:**
- The sound as you hear it on the Watch: the time ends when the phone sends her first audio.
- The Watch's own battery.
- Whether iOS ended the app for using too much memory: relaunches and memory warnings are counted instead.

## Meaning check (once the app has meaning vectors)

The meaning vectors (docs/MEANING.md) are not in the app's memory yet. Once they are, do this check on the same day:

1. With the app open, in **Lab** > **On this phone**, run **Meaning: 200 rows**. It reads 200 made-up memory rows into
   meaning vectors in the background and reports `meaning_200_rows` (seconds in all, and ms a row, p50 and p95).
2. While it runs, do one Talk from the Watch. The report's `meaning_screen_wait` line gives that Talk's safety check
   time, measured with meaning work running and without. The safety check never waits on meaning work; it only shares
   the CPU, for at most one layer of one row. The bar: the check's p95 within its usual 50 ms plus 10 ms.

3. The report's `crisis_screen_with_meaning_fill` line gives crisis reads' p95 with a fill beside them and alone (keys
   `meaning.screen_with_fill.timed`, `meaning.screen_with_fill.p95_ms`, `meaning.screen_alone.p95_ms`). On Linux release
   crisis-reach measured 97.6 ms alone and 98.7 ms with a fill on the shared gate, over 300 reads.

Until then, these lines say "not measured".

The full detail is in docs/LAB.md, check 15.
