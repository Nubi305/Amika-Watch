# Motion spec: how she moves like a real person

The person's ask (2026-12-18): she must move like a real person, not just stand there. This spec turns the
research on real human idle and conversation behaviour into numbers the app and the art tools are held to.

How sure each line is:
- No mark: the number comes from the paper named in Sources.
- **[U]**: a secondary source gives it and the paper itself was not read (fetching the papers was blocked from the
  cloud session).
- **[D]**: a design value worked out here, not measured.

## Body at rest

| What | Spec | Source |
|---|---|---|
| Postural sway | Never fully still: 2–3 noise channels at 0.05–0.5 Hz on hips and torso, not a sine | Duarte & Zatsiorsky 1999 |
| Posture changes | About 2 a minute [U]. Fidget (out and back, most common) every 10–40 s; full weight shift every 20–60 s; slow drift rarer still [D] | Duarte & Zatsiorsky 1999 |
| Weight shift shape | Anticipation (unweight one foot first), easing; hips lead, shoulders counter [D] | animation craft |
| Breathing | 12–20 breaths a minute, visible in chest and shoulders; inhale shorter than exhale [U] | physiology |
| Self-touch | Face, hair or hand touch every 1–4 minutes (people average about 23 face touches an hour) | Kwok 2015 |
| Variants | Quirks (hair tuck, hand rub, look around, stretch) are occasional variants, never the base idle; no variant twice within 5 min [D] | studio talks |

## Eyes and head

| What | Spec | Source |
|---|---|---|
| Blink rate | About 17 a minute at rest, 26 talking, 4.5 in focused tasks; gaps random (0–2× the mean), never periodic | Bentivoglio 1997 |
| Blink length | 100–400 ms [U]; a listener's long blink (≥ 410 ms) with a nod means "got it" | Hömke 2018 |
| Blink with gaze | A blink comes with gaze shifts over about 15–17° | Evinger 1994 |
| Saccades | Eyes jump, never glide: 20–30 ms + 2–2.7 ms per degree; about 14 ± 9° while listening [U], larger speaking; the head follows large shifts | Lee, Badler & Badler 2002 |
| Speaking head | Head pitch and roll follow her own voice's pitch and loudness | Munhall 2004 |

## Conversation

| What | Spec | Source |
|---|---|---|
| Gaze while listening | Eyes on the person 70–80% of the time (reported range 30–80%) [U] | Argyle 1975, via review |
| Gaze while speaking | Starts most turns looking away, looks back near the end; mutual gaze about 2.4 s before handing the turn back | Kendon 1967 (disputed by Beattie 1978) |
| Thinking | Looks away more as the question gets harder | Glenberg 1998; Doherty-Sneddon 2005 |
| Staring | Mutual gaze held past 3–5 s becomes uncomfortable [U] | |
| Nods | About 7 a minute (4.8–10) [U]; a nod about 700 ms after a low-pitch stretch (≥ 110 ms) in the person's speech [U on 700 ms] | Ward & Tsukahara 2000 |
| Turn gap | About 200 ms between turns [U]. Within 200–250 ms of the person stopping she shows she's about to answer (an inhale, a glance away), which also covers model latency [D] | Levinson & Torreira 2015 |
| Mouth timing | The mouth moves 100–300 ms before the voice | Chandrasekaran 2009 |
| Gestures | A gesture starts a median 0.75 s before its word, never after; a beat's peak lands on the stressed syllable's pitch peak | Morrel-Samuels & Krauss 1992 |

## Hair and skirt [D]

About 0.6 m of hair swings like a pendulum with a period of about 1.2–1.6 s. The tips lag the head by
100–250 ms and settle after 1–3 overshoots. The order of motion is hips, then chest, then head, then hair and
skirt tips. Never rigid, never zero lag. (Measured on the v6 chain prototype: tips up to 29 px, hem up to 14 px
on the phone-full canvas; the lag itself is not measured yet.)

## What breaks believability

- **Faces first:** viewers notice face and eye errors even when body errors are large (Hodgins 2010). Eyes,
  blinks and brows come before body polish.
- **Repetition:** repeated motion is spotted more easily than repeated looks (McDonnell 2008). A fixed idle loop
  is the main tell.
- **Look and motion out of step:** a mismatch between how she looks and how she moves is what the brain flags
  (Saygin 2012). Stylised characters get more leeway on motion (Chaminade 2007), and cartoon and very realistic
  looks both appeal more than in-between ones (McDonnell 2012).
- **A frozen face while talking:** brows and lids that don't move while she talks read as uncanny (Tinwell 2011).

## The ten rules, in priority order

1. No fixed loop. A base pose plus additive layers (breath, sway noise, gaze, blink), each on its own random,
   non-repeating timing (Perlin 1995; Egges 2004; Naughty Dog's layered characters).
2. Eyes alive: gaze jumps and holds, blinks are random at the rates above, and a big gaze shift brings a blink.
3. The face moves while talking: brows and lids follow pitch, and the mouth leads the audio by 100–300 ms.
4. Head motion and beat gestures come from her own voice and peak on stressed syllables.
5. Within 250 ms of the person stopping, show she's about to answer; look back before she finishes.
6. Listen actively: eyes on the person 70–80% of the time, nods after their low-pitch pauses, now and then a
   long blink.
7. Weight shifts every 20–60 s, with anticipation and easing.
8. Hair and skirt always lag and overshoot.
9. Rare variants every 1–4 minutes, never repeated back to back.
10. Everything eases in and out and moves in arcs: no linear interpolation, no mirror-image twins.

## Acceptance checks [D thresholds]

A live session or a rendered clip passes when:

- **No repeats:** over 60 s, no time lag between 2 and 60 s where head or hip pose correlates above 0.95, and
  no variant plays twice within 5 minutes.
- **Blinks over 3 minutes:**
  - 12–25 a minute idle and 20–30 talking;
  - gap coefficient of variation above 0.5;
  - each blink 100–400 ms.
- **Gaze:**
  - an idle gaze shift every 2–5 s;
  - saccade durations within ±30% of the rule above;
  - while listening, eyes on the person 60–85% of the time.
- **Weight shifts:** at least one a minute, at most one every 15 s.
- **Breathing:** 12–20 cycles a minute.
- **Hair and skirt:** peak lag behind the head 100–250 ms, settled within 2 s.
- **Lip sync:** mouth onset leads the audio by 100–300 ms.
- **Response:** her first visible reaction comes within 250 ms of the person finishing.
- **Human panel:** a blind A/B against a looped baseline ("alive?", "looped?"). Numeric checks and what people
  see can disagree (the StayStill and GENEA authors say so), so the panel decides.

## Sources

Bentivoglio 1997 (PubMed 9399231); Duarte & Zatsiorsky 1999, Motor Control 3:12; Kwok 2015 (PubMed 25637115);
Hömke 2018 (PMC6291193); Lee, Badler & Badler 2002 "Eyes Alive"; Evinger 1994, Exp Brain Res; Munhall 2004,
Psych Sci; Argyle 1975 and Kendon 1967 via PMC8058470; Andrist 2013, IVA; Ward & Tsukahara 2000; Chandrasekaran
2009 (PMC2700967); Krauss 1998; Stivers 2009 (PMC2705608); Levinson & Torreira 2015; Hodgins 2010, TAP;
McDonnell 2008 "Clone Attack"; Saygin 2012 (PMC3324571); Chaminade 2007 (PMC2569803); McDonnell 2012 "Render me
Real?"; Tinwell 2011; Perlin 1995, IEEE TVCG; Egges 2004, PG; Naughty Dog, "Creating a Character in Uncharted";
Clavet, GDC 2016 "Motion Matching"; Edge/GamesRadar 2015 "the art of just standing around"; Live2D Cubism SDK
eye-blink and breath docs; arXiv 2509.05023; arXiv 2605.13693.
