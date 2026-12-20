#!/usr/bin/env bash
# crash-storm soak: while the soak runs, reads the turn StormRealPathUITests is on (STORM_DIR/turn, default
# /tmp/amika-storm) and prints the app's memory once the run reaches turns 1, 50, 100 and 200 (the first sample at or
# after each, as the turn file is read every 2 s): `STORM-FOOTPRINT turn N mb X (how)`. X is phys_footprint from
# `footprint` when its line parses ("... Footprint: 250 MB ..."), else the resident size from ps.
# Stops when STORM_DIR/stop appears.
set -u
DIR="${STORM_DIR:-/tmp/amika-storm}"
mkdir -p "$DIR"
next=0
marks=(1 50 100 200)
while [ ! -f "$DIR/stop" ] && [ "$next" -lt ${#marks[@]} ]; do
  sleep "${STORM_FOOTPRINT_POLL:-2}"
  turn=$(cat "$DIR/turn" 2>/dev/null || echo 0)
  [ "$turn" -ge "${marks[$next]}" ] 2>/dev/null || continue
  pid=$(pgrep -x Amika | head -1)
  [ -n "$pid" ] || continue
  mb=""; how=""
  if command -v footprint > /dev/null 2>&1; then
    mb=$(footprint "$pid" 2>/dev/null | awk '{ for (i = 1; i < NF; i++) if ($i == "Footprint:") { v = $(i+1); u = $(i+2);
           if (v !~ /^[0-9.]+$/) next; if (u ~ /^G/) v *= 1024; else if (u ~ /^K/) v /= 1024; printf "%.1f", v; exit } }')
    how="phys_footprint"
  fi
  if ! [[ "$mb" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
    mb=$(ps -o rss= -p "$pid" | awk '{ printf "%.1f", $1/1024 }'); how="rss"
  fi
  echo "STORM-FOOTPRINT turn ${marks[$next]} mb $mb ($how, sampled at turn $turn)"
  next=$((next + 1))
done
