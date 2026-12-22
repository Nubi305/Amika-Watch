"""Runs one of these scripts with the network shut by the operating system, and proves first that it is shut:

    python3 tools/her3d/sealed.py make.py --design <folder> --out <file.vrm>

Linux: a seccomp filter this process sets on itself and can't take off. The kernel kills it, and anything it starts, at
the first socket(), connect() or io_uring_setup(), whoever calls: Python, numpy or any native library.
macOS: the system's own sandbox, with every network operation denied (sandbox-exec).
Any other system: refused. Nothing here needs an extra package or a network.
"""
import os
import platform
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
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
# A call out from native code, past Python's own lock: to this machine's port 9, so even an open network hears nothing.
CALL = """
import ctypes, struct, sys
c = ctypes.CDLL(None, use_errno=True)
print("up", flush=True)
s = c.socket(2, 1, 0)
at = struct.pack("BB" if sys.platform == "darwin" else "H", *((16, 2) if sys.platform == "darwin" else (2,))) + b"\\0\\x09\\x7f\\0\\0\\1" + bytes(8)
r = c.connect(s, at, 16)
print("refused by the system" if s < 0 or ctypes.get_errno() == 1 else "through")
"""


def wall() -> list[str]:
    """What to put before a command so that it runs without a network; nothing where this system has no such wall."""
    if LINUX:
        return [sys.executable, "-c", KERNEL]
    if sys.platform == "darwin":
        return ["/usr/bin/sandbox-exec", "-p", "(version 1)(allow default)(deny network*)"]
    return []


def proof() -> str:
    """Tries to call out from native code behind the wall. How the system stopped it, or an error."""
    r = subprocess.run([*wall(), sys.executable, "-c", CALL], capture_output=True, text=True)
    if LINUX and (r.returncode, r.stdout) == (-31, "up\n"):
        return "the kernel killed it (SIGSYS)"
    if sys.platform == "darwin" and r.returncode == 0 and r.stdout == "up\nrefused by the system\n":
        return "the sandbox refused it"
    raise SystemExit(f"The network is NOT shut here; nothing was run. {r.returncode} {r.stdout!r} {r.stderr[-300:]}")


def main() -> None:
    if len(sys.argv) < 2 or not (HERE / sys.argv[1]).is_file():
        raise SystemExit(__doc__)
    if not wall():
        raise SystemExit("No way to shut the network is known for this system: turn it off by hand and run the script itself.")
    print("sealed: a test call from native code was tried and", proof(), flush=True)
    command = [*wall(), sys.executable, str(HERE / sys.argv[1]), *sys.argv[2:]]
    os.execv(command[0], command)


if __name__ == "__main__":
    main()
