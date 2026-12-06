"""Swift against Python on the blind set. Usage: python3 compare.py <out dir>"""
import json, pathlib, sys
OUT = pathlib.Path(sys.argv[1]); P = json.loads((OUT / "py.json").read_text()); W = json.loads((OUT / "swift.json").read_text())
d = [k for k in P["res"] if any(P["res"][k][f] != W["res"].get(k, {}).get(f) for f in ("whole", "fired", "stream", "sfired", "tones"))]
g = [k for k in P["gates"] if P["gates"][k] != W["gates"].get(k)]
l = [k for k in P["lives"] if P["lives"][k] != W["lives"].get(k)]
print(f"ports differ: replies {len(d)} of {len(P['res'])}; gate {len(g)} of {len(P['gates'])}; live {len(l)} of {len(P['lives'])}", d[:5], g[:5], l[:5])
