"""`python -m bridge.eyes login [url]`: open her browser for the person to sign in to their sites, once.
`python -m bridge.eyes logout`: remove her browser profile (every sign-in in it) from this Mac."""
from __future__ import annotations

import asyncio
import shutil
import sys

from .browser import PlaywrightBrowser, profile_dir, removable


def main(argv: list[str]) -> int:
    command = argv[0] if argv else ""
    if command == "login":
        url = argv[1] if len(argv) > 1 else "https://x.com/login"
        print(f"Her browser opens on {url}. Sign in to each site you want her to read (X, Reddit, YouTube, "
              "news), then close the window. Your passwords go to the sites, never to Amika.")
        asyncio.run(PlaywrightBrowser().open_for_login(url))
        print("Saved on this Mac only:", profile_dir())
        return 0
    if command == "logout":
        path = profile_dir()
        if not path.exists():
            print("Her browser has no sign-ins on this Mac.")
            return 0
        if not removable(path):
            print(f"I won't remove {path}: it isn't her browser's folder where I expect it. Nothing was removed.")
            return 1
        shutil.rmtree(path)
        print("Her browser's sign-ins are removed from this Mac.")
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":  # pragma: no cover
    sys.exit(main(sys.argv[1:]))
