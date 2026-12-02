"""Writes the speech fixture the macOS host test checks the Core ML model against (SpeechGateCoreMLTests).

    espeak-ng -w hey.wav "Hey Amika"     # any 16-bit mono WAV of speech
    python tools/silero_vad/make_fixture.py hey.wav

Writes AmikaCore/Tests/AmikaCoreTests/Fixtures/silero/hey_amika_16k.pcm (0.5 s of silence as pre-roll, then the
speech, resampled to 16 kHz, little-endian Int16) and expected.json: the probability per 32 ms chunk from the
PyTorch model (checked against Silero's own first), windowed exactly as AmikaCore SpeechGate.windows does.
"""

from __future__ import annotations

import json
import sys
import wave
from pathlib import Path

import numpy as np
import torch

sys.path.insert(0, str(Path(__file__).resolve().parent))
from convert_silero_vad import CHUNK, CONTEXT, HIDDEN, REPO, SileroVAD16k, check_against_silero, safetensors_path  # noqa: E402

OUT = REPO / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures" / "silero"


def main() -> None:
    from safetensors.torch import load_file

    with wave.open(sys.argv[1]) as w:
        if w.getsampwidth() != 2 or w.getnchannels() != 1:
            sys.exit("need 16-bit mono")
        rate = w.getframerate()
        x = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(np.float64)
    n = int(len(x) * 16_000 / rate)
    x = np.interp(np.arange(n) * rate / 16_000, np.arange(len(x)), x)
    pcm = np.concatenate([np.zeros(8_000), x]).round().clip(-32768, 32767).astype("<i2")

    model = SileroVAD16k(load_file(str(safetensors_path())))
    if check_against_silero(model) > 1e-4:
        sys.exit("the rebuilt model does not match Silero's own model")
    audio = torch.tensor(pcm.astype(np.float32) / 32768).unsqueeze(0)
    h, c = torch.zeros(1, HIDDEN), torch.zeros(1, HIDDEN)
    previous = torch.zeros(1, CONTEXT)
    probabilities = []
    for start in range(0, audio.shape[1], CHUNK):
        chunk = audio[:, start:start + CHUNK]
        chunk = torch.nn.functional.pad(chunk, (0, CHUNK - chunk.shape[1]))
        with torch.no_grad():
            p, h, c = model(torch.cat([previous, chunk], dim=1), h, c)
        previous = chunk[:, -CONTEXT:]
        probabilities.append(round(p.item(), 6))

    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "hey_amika_16k.pcm").write_bytes(pcm.tobytes())
    (OUT / "expected.json").write_text(json.dumps({
        "source": "espeak-ng 1.51 \"Hey Amika\", 0.5 s silence pre-roll, 16 kHz Int16 LE",
        "probabilities": probabilities,
    }, indent=1) + "\n")
    print(f"{len(probabilities)} chunks, {sum(p >= 0.5 for p in probabilities)} at or above 0.5")


if __name__ == "__main__":
    main()
