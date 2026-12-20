#!/usr/bin/env bash
# crash-storm soak: while the soak runs, reads the turn StormRealPathUITests is on (/tmp/amika-storm/turn) and prints
# the app's memory at turns 1, 50, 100 and 200: `STORM-FOOTPRINT turn N mb X` (phys_footprint from `footprint` when it
# answers, else the resident size from ps; the line says which).
#   storm_footprint.sh &   (stops when /tmp/amika-storm/stop appears)
set -u
DIR=/tmp/amika-storm
mkdir -p "$DIR"
done_turns=" "
while [ ! -f "$DIR/stop" ]; do
  sleep 2
  turn=$(cat "$DIR/turn" 2>/dev/null || echo 0)
  case "$turn" in 1|50|100|200) ;; *) continue ;; esac
  case "$done_turns" in *" $turn "*) continue ;; esac
  pid=$(pgrep -x Amika | head -1)
  [ -n "$pid" ] || continue
  mb=""; how=""
  if command -v footprint > /dev/null 2>&1; then
    mb=$(footprint "$pid" 2>/dev/null | awk '/[Ff]ootprint:/ { v=$2; u=$3; if (u ~ /^G/) v*=1024; if (u ~ /^K/) v/=1024; print v; exit }')
    how="phys_footprint"
  fi
  if [ -z "$mb" ]; then
    mb=$(ps -o rss= -p "$pid" | awk '{ printf "%.1f", $1/1024 }'); how="rss"
  fi
  echo "STORM-FOOTPRINT turn $turn mb $mb ($how)"
  done_turns="$done_turns$turn "
done
