"""Crisis screen load, one fresh process: time to the screen being on, time to its routes being on, resident memory
(Linux: /proc). Run from amika-watch-bridge: .venv/bin/python tools/measure_screen_load.py <screen folder> 0|1|2
(0: no route; 1: the default routes; 2 needs CRISIS_SCREEN_CANDIDATE=r8-dual)."""
import sys, time
t0 = time.perf_counter()
sys.path[:0] = ["."]
from pathlib import Path
from bridge import crisis_model as cm
def rss(): return int(next(l for l in open("/proc/self/status") if l.startswith("VmRSS")).split()[1]) / 1024
base = Path(sys.argv[1]); n = sys.argv[2]
m = cm.ScreenModel.load(base, routes=False); t_on = time.perf_counter() - t0; r_on = rss()
if n != "0": m.attach_routes(base)
t_r = time.perf_counter() - t0
assert (m.route is not None) == (n != "0") and (getattr(m, "closer", None) is not None) == (n == "2")
print(f"routes {n}: on {t_on:.2f} s; routes on {t_r:.2f} s; rss at on {r_on:.0f} MB; rss final {rss():.0f} MB")
