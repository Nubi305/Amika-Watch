import json, re, wave
import numpy as np, onnx, onnxruntime
from misaki import espeak
SENTENCES = ["Oh, you're back! I was hoping you would be.",
 "So, I kept thinking about what you said this morning.",
 "You wanted one quiet weekend, and you never really get one, do you?",
 "Here's what I would do.",
 "First, we sleep in. Then a slow breakfast, maybe pancakes, and after that, nothing at all.",
 "I don't know if that sounds silly.",
 "But honestly, I think you've earned it, and the dishes can wait.",
 "I'd love to hear about the rest of your day, too.",
 "What was the best part?"]
m = onnx.load("m/onnx/model.onnx")
m.graph.output.append(onnx.helper.make_tensor_value_info("/encoder/Clip_output_0", onnx.TensorProto.FLOAT, None))
sess = onnxruntime.InferenceSession(m.SerializeToString(), providers=["CPUExecutionProvider"])
vocab = json.load(open("m/tokenizer.json", encoding="utf-8"))["model"]["vocab"]
style = np.fromfile("m/voices/af_heart.bin", dtype=np.float32).reshape(-1, 1, 256)
g2p = espeak.EspeakG2P(language="en-us")
audio, timings, t0 = [], [], 0.0
def step(): return 0.3
for s in SENTENCES:
    # espeak drops the marks: each clause on its own, its mark put back
    ph = ""
    for part, mark in re.findall(r"([^,.!?]+)([,.!?])\s*", s): ph += str(g2p(part.strip()) if isinstance(g2p(part.strip()), str) else g2p(part.strip())[0]).strip() + mark + " "
    ph = ph.strip()
    toks = [p for p in ph if p in vocab]
    ids = [vocab[p] for p in toks]
    wav, dur = sess.run(None, {"input_ids": np.array([[0, *ids, 0]], dtype=np.int64), "style": style[len(ids)], "speed": np.ones(1, dtype=np.float32)})
    wav = np.asarray(wav, np.float32).reshape(-1); dur = np.asarray(dur).reshape(-1)
    unit = len(wav) / dur.sum() / 24000
    print(s, "|", ph, len(wav) / 24000)
    t = t0
    for p, d in zip(["^", *toks, "$"], dur):
        timings.append({"p": "" if p in "^$" else p, "s": round(float(t), 4), "e": round(float(t + d * unit), 4)}); t += d * unit
    audio += [wav, np.zeros(int(0.15 * 24000), np.float32)]
    timings.append({"p": " ", "s": round(float(t), 4), "e": round(float(t + 0.15), 4)})
    t0 = float(sum(map(len, audio)) / 24000)
wav = np.concatenate(audio)
pcm = np.clip(np.rint(wav * 32767), -32767, 32767).astype("<i2")
with wave.open("reply30.wav", "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(24000); w.writeframes(pcm.tobytes())
json.dump({"text": " ".join(SENTENCES), "seconds": len(wav) / 24000, "timings": timings}, open("reply30.json", "w"), ensure_ascii=False)
print(len(wav) / 24000, "s, peak", np.abs(wav).max())
