"""The factory runs on a private design, so it must open no network connection (D-009): not from Python, and not from
the native code under numpy, scipy and Pillow either."""
import json
import platform
import subprocess
import sys
from pathlib import Path

import numpy as np
import pytest
from scipy import ndimage

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import movement  # noqa: E402
import preview  # noqa: E402
import render  # noqa: E402
import tune  # noqa: E402

LOCKED = f"import sys; sys.path.insert(0, {str(HERE)!r}); import offline; offline.lock(); "

# A seccomp filter, set by the process on itself and kept across exec: the kernel kills it at socket(), connect() or
# io_uring_setup(), whoever calls them. sys.argv[1:] is the command to run under it.
KERNEL = """
import ctypes, os, struct, sys
calls = {"x86_64": (41, 42, 425), "aarch64": (198, 203, 425)}[os.uname().machine]
op = lambda code, jt, jf, k: struct.pack("HBBI", code, jt, jf, k)
code = op(0x20, 0, 0, 0)
for n in calls:
    code += op(0x15, 0, 1, n) + op(0x06, 0, 0, 0x80000000)
code += op(0x06, 0, 0, 0x7FFF0000)
buf = ctypes.create_string_buffer(code, len(code))
class Prog(ctypes.Structure):
    _fields_ = [("len", ctypes.c_ushort), ("filter", ctypes.c_void_p)]
libc = ctypes.CDLL(None, use_errno=True)
prog = Prog(len(code) // 8, ctypes.addressof(buf))
word = ctypes.c_ulong
if libc.prctl(38, word(1), word(0), word(0), word(0)) or libc.prctl(22, word(2), ctypes.byref(prog)):
    sys.exit("no seccomp: " + os.strerror(ctypes.get_errno()))
os.execv(sys.argv[1], sys.argv[1:])
"""
LINUX = sys.platform == "linux" and platform.machine() in ("x86_64", "aarch64")
linux = pytest.mark.skipif(not LINUX, reason="the kernel filter is Linux's")


def run(*args):
    return subprocess.run([sys.executable, *map(str, args)], capture_output=True, text=True, timeout=600)


@pytest.fixture(scope="module")
def made(tmp_path_factory):
    """From the drawings to a tuned model, then its pictures and the likeness report: what a private design goes through."""
    at, design = tmp_path_factory.mktemp("made"), HERE / "standin_drawn"
    watch = ["-c", KERNEL, sys.executable] if LINUX else []
    r = run(*watch, HERE / "make.py", "--design", design, "--out", at / "a.vrm")
    assert r.returncode == 0, r.stderr
    look = run(*watch, HERE / "preview.py", at / "a.vrm", "--out", at / "look", "--design", design, "--only", "likeness", "views")
    assert look.returncode == 0, look.stderr
    return at, r.stdout


@linux
def test_the_whole_command_makes_no_network_call_even_from_native_code(made):
    at, said = made
    assert (at / "a.vrm").read_bytes()[:4] == b"glTF" and '"springs"' in said
    assert (at / "look/likeness.png").exists() and (at / "look/body.png").exists()


def test_the_finished_model_comes_close_to_the_drawings_in_every_view(made):
    report = json.loads((made[0] / "look/likeness.json").read_text())
    for view in ("front", "side", "back"):
        assert report[view]["silhouette"] >= 0.92 and report[view]["colour"] <= 13, (view, report[view])


def test_at_most_a_few_springs_miss_a_bar(made):
    missed = json.loads(made[1].strip().splitlines()[-1])["springs"]
    assert len(missed) <= 7, missed  # by tune.passes: springcheck's own bars for the skirt, others for hair


@pytest.mark.parametrize("way,degrees", [("x", 15), ("x", -15), ("z", 15), ("z", -15)])
def test_held_hair_falls_straight_within_half_a_second(made, way, degrees):
    """It once stood out 20 degrees from her back for as long as she held a lean. Colliders off: her back, which leans
    too, holds a lock up in a forward lean, and that is no fault of the spring's."""
    m = render.Model(made[0] / "a.vrm")
    for seconds, most in ((0.5, 7.0), (2.0, 5.0)):
        off = movement.lean(m, degrees, way, seconds, free=True)
        assert len(off) >= 5 and max(off.values()) <= most, (seconds, off)


def test_the_fringe_stays_on_her_forehead_and_long_hair_off_her_arms(made):
    """The fringe once lifted 36 mm in the turn, the side locks folded over her shoulders, and 198 of the back hair's points went into an arm."""
    for name, r in movement.watch(render.Model(made[0] / "a.vrm"), {"walk": ("walk", 2.0), "turn": ("turn", 4.0)}).items():
        assert r["fringe_gap_mm"] <= 10 and r["fringe_turn"] <= 15 and r["lock_bend"] <= 45 and r["hair_in_arms"] <= 60, (name, r)


def test_her_legs_stay_inside_the_skirt_as_she_walks(made):
    """They once came through a narrow skirt at every step."""
    assert max(legs_through(render.Model(made[0] / "a.vrm"))) < 12


def legs_through(m):
    """Pixels of leg or boot in front of the skirt, through one stride seen from three sides."""
    preview.MODEL[:] = [m, 1.66]
    names = {p["name"] for p in m.parts}
    m.materials[next(p["material"] for p in m.parts if p["name"] == "Skirt")]["double"] = False  # its outside only: below the hem a leg does show before the inside
    legs = {n for n in names if n.startswith(("Leg", "Boot"))}
    assert len(legs) == 4 and "Skirt" in names
    out = []
    for m.R, m.P in preview.play(("walk", [1 + i / 8 for i in range(8)])):
        for yaw in (0.0, 0.55, np.pi / 2):
            cam = render.camera([0, 0.5, 0], yaw, tall=1.1)
            bare, skirt = render.draw(m, cam, 220, 220, hide=names - {"Skirt"}, mask=True, outlines=False, fine=1)
            both = render.draw(m, cam, 220, 220, hide=names - {"Skirt"} - legs, outlines=False, fine=1)
            differs = np.abs(np.asarray(bare, float) - np.asarray(both, float)).max(axis=-1) > 40
            out.append(int((differs & ndimage.binary_erosion(skirt, iterations=3)).sum()))
    return out


@linux
def test_the_kernel_filter_does_kill_a_native_socket_call():
    call = "import ctypes; print('up', flush=True); ctypes.CDLL(None).socket(2, 1, 0); print('through')"
    r = run("-c", KERNEL, sys.executable, "-c", LOCKED + call)
    assert (r.returncode, r.stdout) == (-31, "up\n"), r.stderr  # SIGSYS


@pytest.mark.parametrize("act", [
    "import socket; socket.socket()",
    "import socket; socket.getaddrinfo('localhost', 80)",
    "import urllib.request; urllib.request.urlopen('http://127.0.0.1:9')",
    "import subprocess; subprocess.run(['true'])",
    "import os; os.system('true')",
    "import os; os.posix_spawn('/bin/true', ['true'], {})",
    "import os; os.forkpty()",
    "import os; os.execv('/bin/true', ['true'])",
])
def test_the_lock_refuses(act):
    r = run("-c", LOCKED + act)
    assert r.returncode == 1 and "tools/her3d works offline and alone" in r.stderr, r.stderr


@pytest.mark.parametrize("act", ["import socket; socket.socket()", "import subprocess; subprocess.run(['true'])", "os.execv('/bin/true', ['true'])"])
def test_a_forked_worker_is_locked_too(act):
    r = run("-c", LOCKED + f"""import os
pid = os.fork()
if pid == 0:
    try:
        {act}
    except PermissionError as e:
        os._exit(7 if 'offline and alone' in str(e) else 1)
    os._exit(0)
sys.exit(os.waitstatus_to_exitcode(os.waitpid(pid, 0)[1]))""")
    assert r.returncode == 7, r.stderr


def test_make_locks_before_any_library_loads(tmp_path):
    """A stand-in numpy that opens a socket on import is refused, so nothing imported later gets out either."""
    (tmp_path / "numpy.py").write_text("import socket\nsocket.socket()\n")
    code = f"import runpy, sys; sys.path.insert(0, {str(tmp_path)!r}); runpy.run_path({str(HERE / 'make.py')!r}, run_name='__main__')"
    r = run("-c", code)
    assert r.returncode == 1 and "socket.__new__ refused" in r.stderr, r.stderr
