"""Converts Silero VAD (MIT, https://github.com/snakers4/silero-vad) to Core ML for the Watch's speech gate.

docs/REUSE.md section 1 item 3, docs/ALWAYS_LISTENING.md "Speech gate". The model is rebuilt in plain PyTorch from
the MIT `silero_vad_16k.safetensors` shipped in the pinned `silero-vad` wheel (sha256 checked), with the LSTM state
(h, c) as model inputs and outputs, so the Watch keeps the state itself and no MLState is needed. Before converting,
the rebuilt model is checked against Silero's own TorchScript model on the same audio, chunk by chunk.

    pip install --require-hashes --no-deps -r tools/silero_vad/requirements.lock   # macOS arm64; or requirements.txt
    python tools/silero_vad/convert_silero_vad.py            # writes AmikaWatch/Models/SileroVAD.mlpackage
    python tools/silero_vad/convert_silero_vad.py --check    # CI: converts again and compares with the committed one

One call = one 32 ms chunk: 64 samples of context (the end of the previous chunk) + 512 new samples at 16 kHz, floats
in -1...1. Output: the speech probability and the new (h, c).
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import shutil
import sys
import tempfile
import warnings
from pathlib import Path

import numpy as np
import torch
from torch import nn
from torch.nn import functional as F

warnings.filterwarnings("ignore")

REPO = Path(__file__).resolve().parents[2]
OUTPUT = REPO / "AmikaWatch" / "Models" / "SileroVAD.mlpackage"
MANIFEST = REPO / "tools" / "silero_vad" / "manifest.json"
# silero-vad 6.3 on PyPI, data/silero_vad_16k.safetensors (MIT). Change both together, never one.
SILERO_VERSION = "6.3"
SAFETENSORS_SHA256 = "64cf7fecff23d5f1c4053940a94290b21959efae78b32b6e535f69758591797d"

SAMPLE_RATE = 16_000
CHUNK = 512
CONTEXT = 64
HIDDEN = 128


class SileroVAD16k(nn.Module):
    """Silero VAD v5+ (16 kHz) with the recurrent state passed in and out."""

    def __init__(self, weights: dict[str, torch.Tensor]):
        super().__init__()
        self.stft_conv = nn.Conv1d(1, 258, kernel_size=256, stride=128, padding=0, bias=False)
        self.conv1 = nn.Conv1d(129, 128, kernel_size=3, stride=1, padding=1)
        self.conv2 = nn.Conv1d(128, 64, kernel_size=3, stride=2, padding=1)
        self.conv3 = nn.Conv1d(64, 64, kernel_size=3, stride=2, padding=1)
        self.conv4 = nn.Conv1d(64, 128, kernel_size=3, stride=1, padding=1)
        self.lstm_cell = nn.LSTMCell(HIDDEN, HIDDEN)
        self.final_conv = nn.Conv1d(HIDDEN, 1, 1)
        self.load_state_dict(weights, strict=True)
        self.eval()

    def forward(self, audio: torch.Tensor, h: torch.Tensor, c: torch.Tensor):
        x = F.pad(audio, (0, 64), mode="reflect").unsqueeze(1)
        x = self.stft_conv(x)
        x = torch.sqrt(x[:, :129, :] ** 2 + x[:, 129:, :] ** 2)
        x = F.relu(self.conv1(x))
        x = F.relu(self.conv2(x))
        x = F.relu(self.conv3(x))
        x = F.relu(self.conv4(x)).squeeze(-1)
        # LSTMCell written out (traced LSTMCell uses unsafe_chunk, which coremltools does not convert).
        gates = F.linear(x, self.lstm_cell.weight_ih, self.lstm_cell.bias_ih) + \
            F.linear(h, self.lstm_cell.weight_hh, self.lstm_cell.bias_hh)
        i = torch.sigmoid(gates[:, 0:HIDDEN])
        f = torch.sigmoid(gates[:, HIDDEN:2 * HIDDEN])
        g = torch.tanh(gates[:, 2 * HIDDEN:3 * HIDDEN])
        o = torch.sigmoid(gates[:, 3 * HIDDEN:4 * HIDDEN])
        c = f * c + i * g
        h = o * torch.tanh(c)
        p = torch.sigmoid(self.final_conv(F.relu(h.unsqueeze(-1))))
        return p.squeeze(1).mean(dim=1, keepdim=True), h, c


def safetensors_path() -> Path:
    import silero_vad

    path = Path(silero_vad.__file__).parent / "data" / "silero_vad_16k.safetensors"
    digest = hashlib.sha256(path.read_bytes()).hexdigest()
    if digest != SAFETENSORS_SHA256:
        sys.exit(f"silero_vad_16k.safetensors sha256 {digest} is not the pinned {SAFETENSORS_SHA256}")
    return path


def test_audio(seconds: float = 3.0) -> list[np.ndarray]:
    """Deterministic test signals: noise, a hum with harmonics, a chirp and a voiced buzz (formant-like)."""
    rng = np.random.default_rng(7)
    t = np.arange(int(SAMPLE_RATE * seconds)) / SAMPLE_RATE
    hum = sum(0.1 / k * np.sin(2 * math.pi * 120 * k * t) for k in range(1, 6))
    chirp = 0.3 * np.sin(2 * math.pi * (200 + 600 * t) * t)
    pulses = (np.sin(2 * math.pi * 140 * t) > 0.95).astype(float)
    buzz = np.convolve(pulses, np.exp(-np.arange(80) / 12) * np.sin(2 * math.pi * 700 * np.arange(80) / SAMPLE_RATE),
                       mode="same")
    return [0.05 * rng.standard_normal(t.size), hum, chirp, 0.5 * buzz / max(1e-9, np.abs(buzz).max())]


def check_against_silero(model: SileroVAD16k) -> float:
    """Largest probability difference between the rebuilt model and Silero's TorchScript model, chunk by chunk."""
    from silero_vad import load_silero_vad

    reference = load_silero_vad()
    worst = 0.0
    for signal in test_audio():
        reference.reset_states()
        h = torch.zeros(1, HIDDEN)
        c = torch.zeros(1, HIDDEN)
        context = torch.zeros(1, CONTEXT)
        for start in range(0, signal.size - CHUNK + 1, CHUNK):
            chunk = torch.tensor(signal[start:start + CHUNK], dtype=torch.float32).unsqueeze(0)
            expected = reference(chunk, SAMPLE_RATE).item()
            with torch.no_grad():
                p, h, c = model(torch.cat([context, chunk], dim=1), h, c)
            context = chunk[:, -CONTEXT:]
            worst = max(worst, abs(p.item() - expected))
    return worst


def convert(model: SileroVAD16k, out: Path) -> None:
    import coremltools as ct

    example = (torch.zeros(1, CHUNK + CONTEXT), torch.zeros(1, HIDDEN), torch.zeros(1, HIDDEN))
    with torch.no_grad():
        traced = torch.jit.trace(model, example)
    mlmodel = ct.convert(
        traced,
        convert_to="mlprogram",
        inputs=[ct.TensorType(name="audio", shape=(1, CHUNK + CONTEXT), dtype=np.float32),
                ct.TensorType(name="h", shape=(1, HIDDEN), dtype=np.float32),
                ct.TensorType(name="c", shape=(1, HIDDEN), dtype=np.float32)],
        outputs=[ct.TensorType(name="probability", dtype=np.float32),
                 ct.TensorType(name="h_out", dtype=np.float32),
                 ct.TensorType(name="c_out", dtype=np.float32)],
        compute_precision=ct.precision.FLOAT32,
        minimum_deployment_target=ct.target.watchOS10,
    )
    mlmodel.author = "Silero Team (MIT); converted for Amika Watch by tools/silero_vad/convert_silero_vad.py"
    mlmodel.license = "MIT (https://github.com/snakers4/silero-vad/blob/master/LICENSE)"
    mlmodel.short_description = ("Silero VAD 16 kHz: speech probability for one 32 ms chunk (64 context + 512 new "
                                 "samples); the LSTM state h, c goes in and comes back out.")
    mlmodel.version = f"silero-vad {SILERO_VERSION}"
    if out.exists():
        shutil.rmtree(out)
    out.parent.mkdir(parents=True, exist_ok=True)
    mlmodel.save(str(out))


def check_coreml(model: SileroVAD16k, package: Path) -> float | None:
    """On macOS (where Core ML runs): largest difference between the Core ML model and the PyTorch one, chunk by
    chunk with the state carried. None elsewhere: Core ML does not run on Linux."""
    if sys.platform != "darwin":
        return None
    import coremltools as ct

    mlmodel = ct.models.MLModel(str(package), compute_units=ct.ComputeUnit.CPU_ONLY)
    worst = 0.0
    for signal in test_audio():
        h = np.zeros((1, HIDDEN), np.float32)
        c = np.zeros((1, HIDDEN), np.float32)
        th, tc = torch.zeros(1, HIDDEN), torch.zeros(1, HIDDEN)
        context = np.zeros((1, CONTEXT), np.float32)
        for start in range(0, signal.size - CHUNK + 1, CHUNK):
            chunk = signal[start:start + CHUNK].astype(np.float32)[None, :]
            window = np.concatenate([context, chunk], axis=1)
            out = mlmodel.predict({"audio": window, "h": h, "c": c})
            h, c = out["h_out"].astype(np.float32), out["c_out"].astype(np.float32)
            with torch.no_grad():
                p, th, tc = model(torch.from_numpy(window), th, tc)
            context = chunk[:, -CONTEXT:]
            worst = max(worst, abs(float(np.ravel(out["probability"])[0]) - p.item()))
    return worst


def weights_digest(package: Path) -> str:
    """sha256 of the model's weights file: the part that must not drift between conversions."""
    files = sorted(package.rglob("weight.bin"))
    if not files:
        sys.exit(f"no weight.bin in {package}")
    digest = hashlib.sha256()
    for f in files:
        digest.update(f.read_bytes())
    return digest.hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="convert to a temp dir and compare with the committed model")
    args = parser.parse_args()

    from safetensors.torch import load_file

    model = SileroVAD16k(load_file(str(safetensors_path())))
    worst = check_against_silero(model)
    print(f"rebuilt model vs Silero TorchScript: max |dp| = {worst:.2e}")
    if worst > 1e-4:
        sys.exit("the rebuilt model does not match Silero's own model")

    if args.check:
        with tempfile.TemporaryDirectory() as tmp:
            fresh = Path(tmp) / "SileroVAD.mlpackage"
            convert(model, fresh)
            new, committed = weights_digest(fresh), weights_digest(OUTPUT)
        coreml = check_coreml(model, OUTPUT)
        if coreml is None:
            print("Core ML vs PyTorch: not run (Core ML runs on macOS only)")
        else:
            print(f"committed Core ML model vs PyTorch: max |dp| = {coreml:.2e}")
            if coreml > 1e-3:
                sys.exit("the committed Core ML model does not match the PyTorch model")
        manifest = json.loads(MANIFEST.read_text())
        print(f"weights sha256: converted {new}, committed {committed}, manifest {manifest['weights_sha256']}")
        if not (new == committed == manifest["weights_sha256"]):
            sys.exit("the committed SileroVAD.mlpackage is not what the pinned conversion produces")
        return

    convert(model, OUTPUT)
    manifest = {
        "source": f"silero-vad {SILERO_VERSION} (PyPI), data/silero_vad_16k.safetensors",
        "source_sha256": SAFETENSORS_SHA256,
        "license": "MIT, Copyright (c) 2020-present Silero Team (tools/silero_vad/LICENSE-silero-vad)",
        "weights_sha256": weights_digest(OUTPUT),
        "max_abs_diff_vs_silero_torchscript": worst,
        "inputs": {"audio": [1, CHUNK + CONTEXT], "h": [1, HIDDEN], "c": [1, HIDDEN]},
        "outputs": {"probability": [1, 1], "h_out": [1, HIDDEN], "c_out": [1, HIDDEN]},
    }
    MANIFEST.write_text(json.dumps(manifest, indent=2) + "\n")
    print(f"wrote {OUTPUT.relative_to(REPO)} and {MANIFEST.relative_to(REPO)}")


if __name__ == "__main__":
    main()
