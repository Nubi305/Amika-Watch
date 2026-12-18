#!/usr/bin/env bash
# Builds iphone-cli (`iph`) for Amika's device check and her phone eyes, the way docs/reports/iphone-cli.md recommends:
# the pinned tag v0.1.17 from source with `cargo build --locked`, its config set to restart_accessibility = false and
# idle_exit_secs = 300, USB only. Everything goes under ~/Amika-Private/iphone-cli: no sudo, no PATH change, nothing
# global. It never runs iph itself and never touches the phone. Run it only after the person said yes.
#
#   tools/device/install_iphone_cli.sh --dry-run      print every step and do nothing
#   tools/device/install_iphone_cli.sh                print each step, then do it
#   [--prefix DIR]                                    another folder instead of ~/Amika-Private/iphone-cli
#
# Rust (cargo, rustc 1.88 or newer) must already be there: installing it is the person's own decision (rustup.rs).
# cargo keeps its download cache of the crates in ~/.cargo, as it always does.
set -euo pipefail

TAG="v0.1.17"
COMMIT="a614a2c7d4a56486157457bfe466f3c6a76b7a64"
REPO_URL="https://github.com/HyunSeob/iphone-cli.git"
MIN_RUST="1.88"

DRY=0
PREFIX="${HOME}/Amika-Private/iphone-cli"
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY=1 ;;
    --prefix) shift; PREFIX="${1:?--prefix needs a folder}" ;;
    -h|--help) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $1 (try --help)" >&2; exit 64 ;;
  esac
  shift
done
case "$PREFIX" in /*) ;; *) echo "--prefix must be an absolute path" >&2; exit 64 ;; esac

SRC="$PREFIX/src/iphone-cli"
TARGET="$PREFIX/target"
BIN="$PREFIX/bin/iph"
REAL="$PREFIX/libexec/iph"
CONFIG_DIR="$PREFIX/config"
STATE_DIR="$PREFIX/state"
CONFIG="$CONFIG_DIR/config.toml"

n=0
say() { n=$((n + 1)); printf '\n[%d] %s\n' "$n" "$1"; }
show() { printf '    $'; printf ' %q' "$@"; printf '\n'; }
# One step: say what it is, show the command, then run it (not in a dry run).
step() { local what="$1"; shift; say "$what"; show "$@"; if [ "$DRY" -eq 0 ]; then "$@"; fi; }
# A file this script writes: say where, show its whole text, then write it (not in a dry run).
write_file() {
  local what="$1" path="$2" mode="$3" text="$4"
  say "$what"
  printf '    write %s (mode %s):\n' "$path" "$mode"
  printf '%s\n' "$text" | sed 's/^/      | /'
  if [ "$DRY" -eq 0 ]; then
    if [ -e "$path" ] && ! printf '%s\n' "$text" | cmp -s - "$path"; then
      local keep="$path.before-$(date +%Y%m%d%H%M%S)"
      mv "$path" "$keep"
      echo "    (the file that was there is kept as $keep)"
    fi
    (umask 077; printf '%s\n' "$text" > "$path")
    chmod "$mode" "$path"
  fi
}
stop() { echo "Stopped: $1" >&2; exit "${2:-1}"; }

check_tools() {
  [ "$(uname -s)" = "Darwin" ] || stop "this is for the person's Mac (macOS); nothing was changed." 3
  command -v git >/dev/null || stop "git is missing (Xcode's command line tools give it: xcode-select --install)." 3
  command -v cargo >/dev/null && command -v rustc >/dev/null \
    || stop "Rust is missing. Installing it is the person's decision (https://rustup.rs); then run this again." 3
  local have
  have="$(rustc --version | awk '{print $2}')"
  [ "$(printf '%s\n%s\n' "$MIN_RUST" "$have" | sort -V | head -1)" = "$MIN_RUST" ] \
    || stop "rustc $have is older than $MIN_RUST, which iphone-cli $TAG needs (rustup update)." 3
  echo "    git, cargo and rustc $have are here."
}

check_source() {
  local head
  head="$(git -C "$SRC" rev-parse HEAD)"
  [ "$head" = "$COMMIT" ] || stop "$SRC is at $head, not the pinned $COMMIT. Nothing was built; look before removing it."
  echo "    $SRC is at the pinned commit $COMMIT."
}

CONFIG_TEXT="# iphone-cli for Amika (tools/device/install_iphone_cli.sh, docs/reports/iphone-cli.md).
[daemon]
# Never kill the phone's accessibility daemon when screen reads stall.
restart_accessibility = false
# The resident process (and its socket) goes 5 minutes after the last call, not 30.
idle_exit_secs = 300
# No screen video while sending input.
screen_video = false"

WRAPPER_TEXT="#!/bin/sh
# iph for Amika: its config and state under $PREFIX, USB only.
# Made by tools/device/install_iphone_cli.sh; the build itself is $REAL ($TAG, $COMMIT).
first=''
skip=''
for arg in \"\$@\"; do
  case \"\$arg\" in
    --fix-wifi|--ip|--ip=*) echo 'iph for Amika is USB only: Wi-Fi pairing and Wi-Fi debugging are not used.' >&2; exit 64 ;;
  esac
  if [ -n \"\$skip\" ]; then skip=''; continue; fi
  case \"\$arg\" in
    --udid) skip=1 ;;
    -*) ;;
    *) [ -z \"\$first\" ] && first=\"\$arg\" ;;
  esac
done
case \"\$first\" in
  connect) echo 'iph for Amika is USB only: Wi-Fi pairing and Wi-Fi debugging are not used.' >&2; exit 64 ;;
esac
IPH_CONFIG_DIR='$CONFIG_DIR' IPH_STATE_DIR='$STATE_DIR' exec '$REAL' \"\$@\""

echo "iphone-cli $TAG for Amika, under $PREFIX$([ "$DRY" -eq 1 ] && echo ' (dry run: nothing is done)')"

say "Check this is the Mac and git, cargo and rustc $MIN_RUST or newer are installed"
show uname -s
show rustc --version
if [ "$DRY" -eq 0 ]; then check_tools; fi

step "Make the private folders (owner only)" mkdir -p -m 700 "$PREFIX" "$PREFIX/src" "$PREFIX/bin" "$PREFIX/libexec" "$CONFIG_DIR" "$STATE_DIR"

if [ "$DRY" -eq 0 ] && [ -d "$SRC/.git" ]; then
  say "The source is already there: check it is the pinned commit"
  show git -C "$SRC" rev-parse HEAD
  check_source
else
  step "Fetch the source at the pinned tag $TAG only" git clone --quiet --depth 1 --branch "$TAG" -c advice.detachedHead=false "$REPO_URL" "$SRC"
  say "Check the tag is the pinned commit $COMMIT (stop if not)"
  show git -C "$SRC" rev-parse HEAD
  if [ "$DRY" -eq 0 ]; then check_source; fi
fi

step "Build it from the lockfile, nothing newer (a few minutes)" env CARGO_TARGET_DIR="$TARGET" cargo build --release --locked --manifest-path "$SRC/Cargo.toml"
step "Put the build in place" install -m 755 "$TARGET/release/iph" "$REAL"
write_file "Write iph's config" "$CONFIG" 600 "$CONFIG_TEXT"
write_file "Write the iph command Amika uses (config and state here, USB only)" "$BIN" 755 "$WRAPPER_TEXT"

say "Done$([ "$DRY" -eq 1 ] && echo ' (dry run)'). Nothing has touched the phone. Next, with the iPhone on the cable (docs/PHONE_EYES.md):"
cat <<EOF
    $BIN doctor --no-touch-test
    python3 -m tools.device --plan
    python3 -m tools.device --iph $BIN
  Her phone eyes on the Bridge find $BIN by themselves (or set AMIKA_IPH to it).
EOF
