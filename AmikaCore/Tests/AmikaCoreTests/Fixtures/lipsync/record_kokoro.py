"""Record Kokoro-82M (onnx-community export, pinned as amika-brain/amika_brain/onnx_voice.py) saying three sentences,
with the model's own per-token durations (the tensor after /encoder/Clip, exposed as a second output)."""
import json, os, sys, hashlib
import numpy as np, onnx, onnxruntime
from misaki import en, espeak
D="/root/.cache/huggingface/hub/models--onnx-community--Kokoro-82M-v1.0-ONNX/snapshots/1939ad2a8e416c0acfeecc08a694d14ef25f2231"
m = onnx.load(os.path.join(D, "onnx/model.onnx"))
m.graph.output.append(onnx.helper.make_tensor_value_info("/encoder/Clip_output_0", onnx.TensorProto.FLOAT, None))
sess = onnxruntime.InferenceSession(m.SerializeToString(), providers=["CPUExecutionProvider"])
vocab = json.load(open(os.path.join(D, "tokenizer.json"), encoding="utf-8"))["model"]["vocab"]
style = np.fromfile(os.path.join(D, "voices/af_heart.bin"), dtype=np.float32).reshape(-1, 1, 256)
g2p = en.G2P(trf=False, british=False, fallback=espeak.EspeakFallback(british=False))
SENTENCES = ["Good morning! Maybe we can bake some bread, then pick up the big parcel.",
             "Hmm... I'll remember that.",
             "Two messages still need you, but both can wait. Be proud of today."]
GAP = 0.35  # silence between sentences, as the players leave between chunks
audio, timings, t0 = [], [], 0.0
for s in SENTENCES:
    ph, _ = g2p(s)
    toks = [p for p in ph if p in vocab]
    ids = [vocab[p] for p in toks]
    wav, dur = sess.run(None, {"input_ids": np.array([[0, *ids, 0]], dtype=np.int64), "style": style[len(ids)], "speed": np.ones(1, dtype=np.float32)})
    wav = np.asarray(wav, np.float32).reshape(-1); dur = np.asarray(dur).reshape(-1)
    unit = len(wav) / dur.sum() / 24000.0
    print(s, "|", ph, "| tokens", len(ids), "dur sum", dur.sum(), "samples", len(wav), "unit s", unit)
    t = t0
    for p, d in zip(["^", *toks, "$"], dur):
        if p not in "^$": timings.append({"p": p, "s": round(float(t), 4), "e": round(float(t + d * unit), 4)})
        t += d * unit
    audio.append(wav); audio.append(np.zeros(int(GAP * 24000), np.float32))
    t0 += len(wav) / 24000 + GAP; t0 = float(t0)
wav = np.concatenate(audio)
if len(wav) % 2: wav = wav[:-1]
half = wav.reshape(-1, 2).mean(axis=1)                       # the analyser's own 24 -> 12 kHz step
pcm = np.clip(np.rint(half * 32767), -32767, 32767).astype("<i2")
np.save("pcm12k.npy", pcm)
json.dump({"sentences": SENTENCES, "timings": timings, "seconds": len(wav)/24000, "peak": float(np.abs(wav).max())}, open("rec.json", "w"), ensure_ascii=False, indent=0)
print(len(pcm), "samples at 12 kHz", len(wav)/24000, "s; peak", np.abs(wav).max(), "rms dB", 20*np.log10(np.sqrt((wav**2).mean())))
