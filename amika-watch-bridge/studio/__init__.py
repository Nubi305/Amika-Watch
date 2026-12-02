"""Amika Studio: the heavy, private jobs that run on the user's own PC (docs/STUDIO.md).

`amika-studio voice|lipsync|motion|all` (or `python -m studio ...` from amika-watch-bridge/):

- voice: Genie-TTS converts her GPT-SoVITS v2ProPlus model (from OpenAmika's install) to ONNX, a CPU fallback in her
  own voice that the Bridge uses when OpenAmika's voice server is down (D-32).
- lipsync: calibrates the uLipSync vowel profile from her voice and writes the LipSyncProfile JSON the alive runtime
  loads (D-32).
- motion: an image-to-video model (Wan 2.2 TI2V-5B, Apache-2.0) turns the locked look into short loops and gestures
  that start and end on the same rest pose, encoded per device, plus the amika-motion/1 manifest (D-27).

Privacy (D-009): every job reads the private look and her voice from local paths the user gives and writes to a
folder outside the repository (default ~/AmikaStudio). Nothing is committed, uploaded or sent to any service; the
only network use is downloading pinned model files.
"""

__version__ = "1"
