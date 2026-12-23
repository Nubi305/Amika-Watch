# design-audit (Fable): an expert's reading of the app as it is, the references worth taking from, and the rubric

Branch `claude/v15-design-audit`, from `claude/v15-batch68`. One session. You change no app code. Your pages are what
the builder app-pro (`claude/v15-app-pro`, `docs/briefs/app-pro.md`) builds from, and your rubric is what its result is
scored with, blind, by you.

## Why

The person, 2026-12-23: "Let's make this application look amazing as well … a top quality application … Have another
team of experts look into that … Look at any repos that you think we should take ideas from or steal." (R-27810, R-27807, R-019,
D-27810, R-017: ideas, not code.)

## What to do

1. **See the app.** Pictures of every screen exist in CI logs, printed as base64: the release screens job of the last
   candidate (job 158556315892; `gh api repos/Nubi305/Amika-Watch/actions/jobs/158556315892/logs`, then
   `.github/scripts/screens_from_log.py`), and the probes of Compile runs 51364160223 and 51404824691 (the `amika-ci`
   skill reads a run). Those are simulators with a stand-in for her art. The lead's facts from the person's real phone
   are in `docs/briefs/app-pro.md` (nine of them): take them as given. Read the SwiftUI for what pictures cannot show
   (`AmikaPhone/Views`, `AmikaWatch`, the widgets).
2. **Read it as four experts would**, each with their own method, and keep their findings apart:
   an iOS interface designer (Apple's Human Interface Guidelines for the current iOS: layout, navigation, type,
   materials, the keyboard, sheets); a product designer of companion and chat apps (what the first five seconds, the
   hundredth open and a quiet day look like; where the character lives on screen; how proactive things arrive); an
   accessibility specialist (Dynamic Type through the largest size, VoiceOver order, contrast, touch targets, reduced
   motion); a motion designer (what moves, when, with what timing; what should and does not).
3. **The audit** (`docs/design/AUDIT.md`): every screen with its picture names, its faults ranked by what a person
   loses, each with the fix in one or two sentences. Mark each fault MUST (a person cannot do or see what they came
   for), SHOULD or polish.
4. **The spec** (`docs/design/SPEC.md`): what Home, Chat, the tab set, Settings, first run, the crisis card's place, the
   Watch's main screens and the widgets should be, as layouts described precisely enough to build (regions, what is
   pinned, what scrolls, sizes relative to the screen, states), with one ASCII sketch a screen. Home is the heart: her
   figure stays in view during a conversation; what she has for the person today has one place. Where two good designs
   exist, pick one and say why.
5. **The reference board** (`docs/design/REFERENCES.md`): 15 to 25 things worth taking from, each with what exactly to
   take and why it fits her: Apple's own guidance and sample code, open-source SwiftUI apps known for craft (chat
   input bars, message lists, settings, onboarding), character and companion apps' patterns, motion references. Public
   pages and public repositories only (you can read GitHub and search the web; clone into a scratch folder outside the
   repo, never copy code or assets in, note each licence). Say what NOT to take and why (dark patterns, streak
   pressure, anything that fakes feeling).
6. **The rubric** (`docs/design/RUBRIC.md`): ten heuristics a screen is scored on from pictures, 0 to 4 each, with what
   each score looks like, written so a second reader would score the same; then today's score for every screen. You
   will rescore app-pro's result with it without being told which pictures are new.

## Rules

No app code changes; docs under `docs/design/` only. Her art is not yours to judge or replace (R-27806, R-27808: the
drawn Amika is the one look, the person approves each drawing); judge how the app frames and moves her. The crisis
card's content and timing are fixed (R-022): judge its place and reachability only. Made-up people in every example
(D-009); they/them for the person (R-2201). Commit and push after every page (`[skip ci]`, "docs only, no gate run" in
the subject). You cannot message the lead: your report is your final text and your commit subjects.

## Your final text

The ten worst faults in one line each; the spec's Home in five lines; the five references that matter most and what to
take from each; today's scores; what you could not see.
