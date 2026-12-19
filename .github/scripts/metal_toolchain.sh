#!/usr/bin/env bash
# Her skinned arms are a Metal shader (AmikaPhone/Pet/ArmSkin.metal, docs/ALIVE.md). Xcode 26 ships the Metal
# toolchain as a separate component that a runner's Xcode may not have: compile a one-line shader, and download the
# component only when that fails.
set -u
probe=$(mktemp -d)
echo 'kernel void probe() {}' > "$probe/probe.metal"
if xcrun metal -c "$probe/probe.metal" -o "$probe/probe.air" 2>/dev/null; then
  echo "Metal toolchain: present"
  exit 0
fi
echo "Metal toolchain: missing, downloading"
xcodebuild -downloadComponent MetalToolchain
xcrun metal -c "$probe/probe.metal" -o "$probe/probe.air" && echo "Metal toolchain: installed"
