"""`python -m studio ...` from amika-watch-bridge/ (the amika-studio wrappers call this)."""
import sys

from .cli import main

sys.exit(main())
