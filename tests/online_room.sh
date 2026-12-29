#!/bin/bash
# Online-Koop auf einem Rechner prüfen: Vermittler und STUN sind nachgestellt (tests/room_broker.py).
cd "$(dirname "$0")/.."; G=${GODOT:-godot}; D=$(mktemp -d); O=${1:-$D}
python3 tests/room_broker.py 18830 34780 & B=$!; sleep 0.5
export ONLINE_TEST=18830,34780 ROOM_DIR=$D
run() { ROLE=$1 XDG_DATA_HOME=$D/$1 timeout 420 $G --headless --path . -s res://tests/online_room.gd > $O/room_$1.log 2>&1; }
run host & H=$!; run old; run guest; wait $H
kill $B; for r in host old guest; do echo "== $r"; grep -a "^PASS\|^FAIL\|failures\|^SCRIPT\|^ERROR" -A1 $O/room_$r.log; done
