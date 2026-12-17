#!/bin/bash
# Selects the Xcode a macOS job builds with (ship-27): the newest release Xcode whose version starts with WANT, else the
# newest one that starts with FALLBACK (with a warning that says so), else it fails and lists what the runner has.
#
#   .github/scripts/select_xcode.sh 26            the newest Xcode 26.x on the runner (today's pick)
#   .github/scripts/select_xcode.sh 27 26         Xcode 27 if the runner has one, else Xcode 26, and says so
#   .github/scripts/select_xcode.sh 26.3          the newest Xcode 26.3.x
#
# A release is preferred to a beta or release candidate of the same version (App Store Connect refuses a beta's
# build); a prerelease is used only when no release of that version is there, and a warning names it. It prints the chosen path
# on its last line, writes XCODE_PATH and XCODE_VERSION to $GITHUB_ENV when there is one, and runs
# `sudo xcode-select -s` unless SELECT_XCODE_DRY_RUN is set. XCODE_APPS (default /Applications) is for the tests.
set -euo pipefail
WANT="${1:-}"
FALLBACK="${2:-}"
APPS="${XCODE_APPS:-/Applications}"

valid() { printf '%s' "$1" | grep -Eq '^[0-9]+(\.[0-9]+){0,2}$'; }
valid "$WANT" || { echo "select_xcode.sh: '$WANT' is not a version such as 26 or 26.3" >&2; exit 2; }
[ -z "$FALLBACK" ] || valid "$FALLBACK" || { echo "select_xcode.sh: '$FALLBACK' is not a version" >&2; exit 2; }

# Xcode_<version>.app or Xcode_<version>.<more>.app or Xcode_<version>_<beta|Release_Candidate...>.app; never
# Xcode_260.app for 26. Symlinks such as Xcode.app are left out: they name no version.
pick() {
  local want="$1" all releases
  all=$(cd "$APPS" 2>/dev/null && ls -d Xcode_*.app 2>/dev/null \
    | grep -E "^Xcode_${want//./\\.}([._][^/]*)?\.app$" | sort -V || true)
  [ -n "$all" ] || return 1
  releases=$(printf '%s\n' "$all" | grep -viE '_(beta|rc|release_candidate)' || true)
  if [ -n "$releases" ]; then
    printf '%s/%s\n' "$APPS" "$(printf '%s\n' "$releases" | tail -1)"
  else
    printf '%s/%s\n' "$APPS" "$(printf '%s\n' "$all" | tail -1)"
  fi
}

XCODE=""
if XCODE=$(pick "$WANT"); then
  :
elif [ -n "$FALLBACK" ] && XCODE=$(pick "$FALLBACK"); then
  echo "::warning::Xcode $WANT is not on this runner; using $(basename "$XCODE") (fallback $FALLBACK)"
else
  echo "No Xcode $WANT${FALLBACK:+ or $FALLBACK} on this runner; it has: $(cd "$APPS" 2>/dev/null && ls -d Xcode*.app 2>/dev/null | tr '\n' ' ')" >&2
  exit 1
fi
case "$(basename "$XCODE")" in
  *[Bb]eta*) echo "::warning::$(basename "$XCODE") is a prerelease (a beta): App Store Connect refuses a beta's builds" ;;
  *_RC*|*[Rr]elease_[Cc]andidate*) echo "::warning::$(basename "$XCODE") is a prerelease (a release candidate)" ;;
esac
VERSION=$(basename "$XCODE" .app); VERSION=${VERSION#Xcode_}
if [ -n "${GITHUB_ENV:-}" ]; then
  { echo "XCODE_PATH=$XCODE"; echo "XCODE_VERSION=$VERSION"; } >> "$GITHUB_ENV"
fi
if [ -z "${SELECT_XCODE_DRY_RUN:-}" ]; then
  sudo xcode-select -s "$XCODE"
  xcodebuild -version
fi
echo "$XCODE"
