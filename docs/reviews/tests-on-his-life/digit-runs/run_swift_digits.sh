#!/bin/bash
# run_swift_digits.sh <AmikaCore dir> <scratch build dir> <dir with cases.json> <out name>
# Runs FableDigitRunTests until every case has a line or a trap; each trap: "<id>\t<stage>" in <out>.trapped and
# the crash's log in <out>.crash-<n>.log.
export PATH=/opt/swift/usr/bin:$PATH
cd "$1" || exit 1
n=0
while :; do
  AMIKA_D_DIR="$3" AMIKA_D_OUT="$4" AMIKA_DD_DIR="$6" AMIKA_DD_OUT="$4" swift test --skip-build --scratch-path "$2" --filter "${5:-FableDigitRun}" > "$3/$4.last.log" 2>&1
  [ -f "$3/$4.at" ] || break
  n=$((n+1)); cat "$3/$4.at" >> "$3/$4.trapped"; echo >> "$3/$4.trapped"; mv "$3/$4.at" "$3/$4.at.old"; cp "$3/$4.last.log" "$3/$4.crash-$n.log"
  [ $n -gt 950 ] && break
done
echo "finished traps $n" > "$3/$4.done"
