# Real-time companion avatars that move like real people (2026-12)

The question: how do the best real-time character products get lifelike motion, and which of those approaches
can we ship on iPhone first and Apple Watch second? Every runtime piece has to be free or open (R-001). This is
research, not a decision; the decision is the person's.

How sure each line is: features and licenses come from READMEs and docs; a line marked "not verified" was seen only
in search snippets or was not checked first-hand.

## Bottom line

Motion that looks like a real person comes from motion-capture clips on a 3D skeleton. On top go spring bones for
hair and skirt, procedural layers (breath, gaze, blinks), visemes timed to speech, and beat gestures. A drawn 2D
rig can't reach that. Moving her from a drawing to a 3D model goes against R-015 (a drawn character) and D-478 (our
own look by default), so it is the person's call.

## Ranked

1. **iPhone: a 3D VRM model in RealityKit with VRMKit (MIT).** The README lists VRM 0.x and 1.0, spring bones
   with colliders and limits, blend shapes, look-at, and .vrma retargeting. It needs iOS 18 and is marked
   experimental.
   - **The model:** one VRoid Studio model matched to her look. VRoid is free, and we set the terms for our own
     model; the only ban is avatar-generator apps. Hair and skirt get spring chains, with colliders on the legs.
   - **Clips:** 20–40 of them: breathing, weight-shift, look-around and fidget idles, listening, and about 10
     gestures. They come from Mixamo or our own capture. Mixamo allows commercial use inside an app, but not
     redistributing the raw files or training AI on them (Adobe's FAQ as quoted; the live FAQ was not opened).
   - **Runtime:** RealityKit has BlendTreeAnimation (iOS 15) and full-body IK (IKRig, iOS 18). Upper-body masks
     and additive layers are not confirmed, so plan our own per-bone blend for idle crossfades, breath, gestures,
     look-at and face.
   - **Effort (estimate):** model 1–2 weeks, clips 1 week, runtime 3–4 weeks. Frame rate and heat: not measured.
   - **Fallback engine:** Unity 6 Personal as a library, with UniVRM, uLipSync and Animation Rigging. It is free
     under $200k of revenue and funding, and its splash screen is optional. It is the most mature toolchain, but
     it is a second runtime and has no watchOS.
2. **Live2D Cubism:** the best 2D anime look, with pendulum physics for hair and skirt.
   - **License:** the SDK is free under ¥10M a year in sales, excludes apps where users load their own models,
     and requires notifying Live2D above ¥20M (not verified; live2d.com is unreachable from the cloud session).
   - **Platforms:** iOS with Metal; no watchOS support found.
   - **Ceiling:** turns are limited and every arm pose is drawn art, so it is still a puppet. It needs a
     professional rigger.
3. **Our current 2D layer rig** (F-art-24): the Watch and the fallback; the lowest ceiling.
4. **Excluded:**
   - Spine: its runtimes need a paid Editor license.
   - Inochi2D: its runtime says not to use it in production, and there is no iOS evidence.
   - EMAGE: research only, and SMPL-X needs a commercial license.
   - Audio2Face: NVIDIA's license and TensorRT.

## Apple Watch

Apple's docs list no RealityKit or Metal on watchOS. SceneKit is there but soft-deprecated as of OS 26. The plan:
render her clips into sprite atlases at build time and play them in SpriteView, with breathing and hair sway from
SKWarpGeometryGrid and viseme sprites for the mouth. Frame rate and battery: not measured.

## Lip sync and face

- **Our own voice already gives the timing:** KokoroSpeech returns per-token phonemes with durations
  (AmikaVoiceKit). Map them to VRM's 5 vowels or the 15 Oculus visemes and crossfade between them, as
  TalkingHead (MIT) does.
- **System voice fallback:** AVSpeechSynthesizer's `write(_:toBufferCallback:toMarkerCallback:)` returns markers.
  Whether they include phonemes is not verified; word markers plus loudness are the floor.
- **Audio only:** match MFCC vowels with vDSP (the uLipSync method).
- **Blinks and gaze:** procedural, per docs/research/MOTION_SPEC.md.

## Gestures

- **Rule-based, as in BEAT (Cassell 2001):** the model tags each sentence's intent and emotion, and that picks a
  clip (wave, shrug, open palms, nod).
- **Beat gestures:** small gestures on stressed words, stroke slightly before the word.
- **Blending:** additive on the upper body, over the idle.
- **Learned gesture models:** none has been shown on a phone, and their data licenses block shipping.

## Products

- **Grok's Ani** (iOS, July 2025): a real-time avatar with lip sync and a dress that moves. Her engine and rig are
  not public.
- **Replika:** its engine is not confirmed.
- **Open-source references:** TalkingHead, ChatVRM, AIRI.

## Sources

github.com/tattn/VRMKit · Apple developer docs (RealityView, IKRig, BlendTreeAnimation, SceneView, SCNSkinner,
SpriteView, SKWarpGeometryGrid, AVSpeechSynthesizer) · vroid.com/en/studio/guidelines ·
helpx.adobe.com/creative-cloud/faq/mixamo-faq.html · unity.com/products/unity-personal · github.com/hecomi/uLipSync
· help.live2d.com/en/?p=2558 · esotericsoftware.com/spine-runtimes-license · github.com/Inochi2D/inox2d ·
github.com/PantoMatrix/PantoMatrix · smpl-x.is.tue.mpg.de/modellicense.html · github.com/met4citizen/TalkingHead ·
github.com/moeru-ai/airi · media.mit.edu/gnl/publications/siggraph2001.pdf · arxiv.org/pdf/2604.10927
