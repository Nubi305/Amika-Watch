#!/bin/sh
# Amika's device walk on the plugged-in iPhone (docs/PHONE_EYES.md): one command the lead runs on the Mac.
#
#   ~/Amika-Private/device-walk/walk.sh                 the walk; screenshots and report in ~/Amika-Private/device-walk/<date>/
#   ~/Amika-Private/device-walk/walk.sh --plan          the steps; touches nothing
#   ~/Amika-Private/device-walk/walk.sh --help          every option
#
# This folder is self-contained: copy tools/device/ to ~/Amika-Private/device-walk and run it from there; no checkout
# of the repository is needed. It needs python3 (Pillow, if there, adds the "her face is drawn" pixel check) and iph
# at ~/Amika-Private/iphone-cli/bin/iph (tools/device/install_iphone_cli.sh). The app's bundle id is
# AMIKA_BUNDLE_PREFIX + ".amikawatch": set AMIKA_BUNDLE_PREFIX from the repository variable, or have gh signed in.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
PYTHON=${PYTHON:-python3}
# No -I (it would hide a user-installed Pillow); the current folder is taken off the import path instead.
exec "$PYTHON" -c '
import importlib.util, sys
sys.path[:] = [p for p in sys.path if p not in ("", ".")]
here = sys.argv.pop(1)
spec = importlib.util.spec_from_file_location("amika_device_walk", here + "/__init__.py",
                                              submodule_search_locations=[here])
pkg = importlib.util.module_from_spec(spec)
sys.modules["amika_device_walk"] = pkg
spec.loader.exec_module(pkg)
from amika_device_walk.__main__ import main
sys.exit(main(sys.argv[1:], prog="walk.sh"))
' "$here" "$@"
