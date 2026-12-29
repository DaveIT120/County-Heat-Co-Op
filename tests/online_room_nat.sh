#!/bin/bash
# Dasselbe wie online_room.sh, aber Host und Mitspieler sitzen hinter zwei getrennten Routern (Netzwerk-Namensräume, root nötig).
# Von außen lassen beide Router nur Antworten durch, wie zu Hause.  MODE=strict: Router des Gastes würfelt je Ziel einen Port.
cd "$(dirname "$0")/.."; G=${GODOT:-godot}; D=$(mktemp -d); O=${1:-$D}
for n in wan ra rb ha hb; do ip netns del $n 2>/dev/null; ip netns add $n; ip netns exec $n ip link set lo up; done
ip netns exec wan ip link add br0 type bridge; ip netns exec wan ip addr add 203.0.113.1/24 dev br0; ip netns exec wan ip link set br0 up
i=10; for s in a b; do
  ip link add w$s type veth peer name o$s; ip link set w$s netns wan; ip link set o$s netns r$s
  ip netns exec wan ip link set w$s master br0 up
  ip netns exec r$s ip addr add 203.0.113.$i/24 dev o$s; ip netns exec r$s ip link set o$s up
  ip link add l$s type veth peer name e$s; ip link set l$s netns r$s; ip link set e$s netns h$s
  ip netns exec r$s ip addr add 192.168.1.1/24 dev l$s; ip netns exec r$s ip link set l$s up
  ip netns exec h$s ip addr add 192.168.1.5$i/24 dev e$s 2>/dev/null || ip netns exec h$s ip addr add 192.168.1.$((50+i))/24 dev e$s
  ip netns exec h$s ip link set e$s up; ip netns exec h$s ip route add default via 192.168.1.1
  ip netns exec r$s sysctl -qw net.ipv4.ip_forward=1
  R=; [ "$MODE" = strict ] && [ $s = b ] && R=--random-fully
  ip netns exec r$s iptables -t nat -A POSTROUTING -o o$s -j MASQUERADE $R
  ip netns exec r$s iptables -A FORWARD -i o$s -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
  ip netns exec r$s iptables -A FORWARD -i o$s -j DROP
  ip netns exec r$s iptables -A INPUT -i o$s -j DROP
  i=$((i+10)); done
ip netns exec wan python3 tests/room_broker.py 18830 34780 & B=$!; sleep 0.5
export ONLINE_TEST=18830,34780,203.0.113.1 ROOM_DIR=$D NAT=1
run() { ROLE=$2 XDG_DATA_HOME=$D/$2 timeout 300 ip netns exec $1 $G --headless --path . -s res://tests/online_room.gd > $O/nat_$2.log 2>&1; }
echo x > $D/old_done
run ha host & H=$!; run hb guest; [ "$MODE" = strict ] && kill $H; wait $H
kill $B; for r in host guest; do echo "== $r"; grep -a "^PASS\|^FAIL\|failures\|^SCRIPT" -A1 $O/nat_$r.log; done
for n in wan ra rb ha hb; do ip netns del $n; done
