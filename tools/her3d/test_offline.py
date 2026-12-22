"""The factory runs on a private design, so it must open no network connection (D-009): not from Python, and not from
the native code under numpy, scipy and Pillow either."""
import platform
import subprocess
import sys
from pathlib import Path

import pytest

HERE = Path(__file__).resolve().parent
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
linux = pytest.mark.skipif(sys.platform != "linux" or platform.machine() not in ("x86_64", "aarch64"),
                           reason="the kernel filter is Linux's")


def run(*args):
    return subprocess.run([sys.executable, *map(str, args)], capture_output=True, text=True, timeout=600)


@linux
def test_the_whole_command_makes_no_network_call_even_from_native_code(tmp_path):
    out = tmp_path / "a.vrm"
    r = run("-c", KERNEL, sys.executable, HERE / "make.py", "--design", HERE / "standin", "--out", out)
    assert r.returncode == 0, r.stderr
    assert out.read_bytes()[:4] == b"glTF"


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
    "import os; os.fork()",
    "import os; os.execv('/bin/true', ['true'])",
])
def test_the_lock_refuses(act):
    r = run("-c", LOCKED + act)
    assert r.returncode == 1 and "tools/her3d works offline and alone" in r.stderr, r.stderr


def test_make_locks_before_any_library_loads(tmp_path):
    """A stand-in numpy that opens a socket on import is refused, so nothing imported later gets out either."""
    (tmp_path / "numpy.py").write_text("import socket\nsocket.socket()\n")
    code = f"import runpy, sys; sys.path.insert(0, {str(tmp_path)!r}); runpy.run_path({str(HERE / 'make.py')!r}, run_name='__main__')"
    r = run("-c", code)
    assert r.returncode == 1 and "socket.__new__ refused" in r.stderr, r.stderr
