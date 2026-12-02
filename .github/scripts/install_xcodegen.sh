#!/bin/bash
# Installs a pinned XcodeGen release and checks its SHA-256 (docs/REUSE.md "Fix first" 3: an unpinned
# `brew install xcodegen` picks up whatever release is newest, and the Nov 2026 releases changed defaults).
# 2.48.0 is the version every CI run used until now. To update: download the new xcodegen.zip, check its
# changelog, and replace both lines below.
set -euo pipefail
XCODEGEN_VERSION="2.48.0"
XCODEGEN_SHA256="620c9f0dc10849f94728ab5df52d225ebab8187439dd6fee1925e59e80dff892"

PREFIX="${1:-$HOME/.local/xcodegen}"
TMP=$(mktemp -d)
curl -fsSL --retry 3 -o "$TMP/xcodegen.zip" \
  "https://github.com/yonaskolb/XcodeGen/releases/download/${XCODEGEN_VERSION}/xcodegen.zip"
echo "${XCODEGEN_SHA256}  $TMP/xcodegen.zip" | shasum -a 256 -c -
unzip -q "$TMP/xcodegen.zip" -d "$TMP"
mkdir -p "$PREFIX"
cp -R "$TMP/xcodegen/bin" "$TMP/xcodegen/share" "$PREFIX/"
rm -rf "$TMP"
"$PREFIX/bin/xcodegen" --version
if [ -n "${GITHUB_PATH:-}" ]; then echo "$PREFIX/bin" >> "$GITHUB_PATH"; fi
