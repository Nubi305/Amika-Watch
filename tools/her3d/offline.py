"""Keeps the 3D factory offline (D-009): once `lock()` ran, this Python process can't open a socket, look up a host or
start another program, which could do either. It can't be undone. A plain fork is allowed, for the work done on every
core: the child is this same process copied, lock included, and it can't start another program either. Native code goes round Python's hooks, so
test_offline.py also runs the whole factory under a kernel filter that kills it at the first socket call.
"""
import sys

PROGRAMS = {"subprocess.Popen", "os.system", "os.exec", "os.posix_spawn", "os.spawn", "os.forkpty",
            "pty.spawn", "os.startfile"}


def _refuse(event: str, _args) -> None:
    if event.startswith("socket.") or event in PROGRAMS:
        raise PermissionError(f"tools/her3d works offline and alone: {event} refused")


def lock() -> None:
    sys.addaudithook(_refuse)
