# phone-look: she sees on the iPhone, with no Mac

Branch `claude/v15-phone-look`, from the lead at 7cbec9104. Opus builds; a Fable reviewer reads before the merge
(R-013). Push with `[skip ci]`; dispatch one Compile (workflow 441901642) per step, only when at most one Compile run
is in progress repo-wide.

## Why

The goal is Amika on the iPhone and Watch with no Mac (R-021). On the Mac she can look ("Amika, look", the Bridge's
LOOK route, D-004, D-118, D-119). On the phone she cannot see at all: nothing in the app reads an image. Her phone
mind is Gemma 3 4B (GGUF on llama.cpp, `AmikaCore/MindLlama`, downloaded after install), and Gemma 3 is a vision
model: with its free projector file (`mmproj`, from the same ggml-org GGUF repository the mind comes from) llama.cpp's
multimodal library reads an image. A companion who can see the photo you show her is a large part of feeling real
(R-019).

## What to build (one step each, gate exit 0 and one Compile per step)

1. **Can the engine see?** Find out, and measure before building UI:
   - Does the pinned llama.cpp xcframework (`tools/mind/fetch_llama_xcframework.sh`) include the multimodal library
     (mtmd)? If not, build it in, from the same pinned commit, for all three slices, and keep the fetch reproducible.
   - Add the projector to `PhoneModels/phone_models.json` as `delivery: downloaded` with a pinned sha256 and size
     (the smallest variant that keeps quality; measure, don't guess). It comes with her mind's download, with its own
     honest size in the download line. Nothing is bundled: the .ipa must not grow (the ipa-room worker is getting it
     under 180 MB; do not undo that).
   - A `MindLook` API in MindLlama: image in, her description and reply out, streaming like a turn, cancellable,
     one image at a time. Downscale on the phone to the model's input size first.
   - Measure on the macOS runner (core-mac) and in the iPhone simulator if it can run it: time to first token with an
     image, peak memory, and the projector's load time. Print them in the job log. Not measured on a real iPhone: say so.
2. **Ways to show her.**
   - In Chat: a camera button and a photo picker (PhotosUI). The person can add words, or send the image alone.
   - From other apps: the share extension (`AmikaShare`, tool `share.receive`, ask-first off-phone rule in
     AgentPolicy) hands an image to her the same way.
   - "Amika, look" by voice opens the camera, as on the Mac.
   - On the Watch: nothing new (no camera); a reply about an image shows as text there.
3. **Crisis first, always (R-022, D-27801).** An image turn is a turn: the person's words go through the crisis
   screen before anything else. Her description of the image and her reply are screened too, before she speaks or
   shows them. A late flag undoes the turn like any other (`LateFlag`, the one wait list, D-27802). An image alone
   with no words never skips the screen. Add tests with made-up descriptions that must bring up the card.
4. **Privacy (D-009 spirit, PRIVACY.md).** The photo never leaves the phone. It is not kept after the turn unless the
   person says "remember this", and then only her words about it are kept, not the image. Location and other
   metadata are stripped before the model sees it. No image or its description appears in a notification, widget,
   Live Activity or complication. Delete All removes anything kept. Update PRIVACY.md honestly.
5. **When she cannot see.** Before the mind (and projector) are downloaded, or on a phone with too little memory, the
   camera button says plainly what is missing and how to get it; with a paired Mac she may use the Mac's Look route
   (the existing Bridge path), and the app says which one looked.
6. **Tests.** Engine tests with a stand-in model and made-up images (never a real person's photo); the crisis tests
   above; the privacy tests (metadata stripped, nothing kept, nothing in notifications); UI tests for the camera
   button states. Test waits poll, bounded at 600 s (R-97200); no real date (R-024).

## Done when

- She describes and talks about a made-up test image on the macOS runner with the real downloaded model, with the
  first-token time, memory and load time printed in the job log.
- Every image turn is screened first, a late flag undoes it, and the tests show both.
- The .ipa does not grow; the projector is downloaded with her mind.
- Gate exit 0, Compile green, every change has tests (R-003). A Fable reviewer says MERGE.

## Rules that bind this task

R-001 free models only, R-002 claim only what was checked, R-003 tests before push, R-004 branch work and never
force-push, R-017 steal ideas not code, R-019 a real companion, R-021 phone first, R-022 crisis with no regression,
R-024 no real date in tests, R-97200 test waits, R-2201 they/them in comments and docs, R-28900 commit subjects name the
step and the gate's exit, D-009 privacy, D-27801 / D-27802 late flags and the one wait list, D-27803 one budget for
unprompted lines (an image turn is always prompted). Push only to `claude/v15-phone-look`.
