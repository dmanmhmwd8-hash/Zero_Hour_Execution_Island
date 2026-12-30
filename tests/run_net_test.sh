#!/usr/bin/env bash
# Runs a real 4-process ENet LAN test on 127.0.0.1: 1 host + 3 clients (headless).
# Usage: tests/run_net_test.sh [port]
set -u
GODOT="${GODOT:-./.tools/Godot_v4.3-stable_linux.x86_64}"
PORT="${1:-24790}"
DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$DIR" || exit 2
LOGDIR="$DIR/.net_test_logs"
mkdir -p "$LOGDIR"
rm -f "$LOGDIR"/*.log

run() {
	local role="$1" name="$2" log="$3"
	timeout 120 "$GODOT" --headless --path "$DIR" res://tests/net_test.tscn -- --mode="$role" --port="$PORT" --name="$name" > "$LOGDIR/$log" 2>&1
	echo $? > "$LOGDIR/$log.code"
}

run host "المضيف" host.log &
sleep 1.5
run client "يوسف" client1.log &
run client "سلمان" client2.log &
run client "طارق" client3.log &
wait

FAIL=0
for f in host client1 client2 client3; do
	code=$(cat "$LOGDIR/$f.log.code" 2>/dev/null || echo 99)
	line=$(grep "NET_RESULT" "$LOGDIR/$f.log" | tail -1)
	echo "== $f (exit $code): ${line:-NO RESULT LINE}"
	grep -E "\[NET\]\[FAIL\]|SCRIPT ERROR|ERROR:" "$LOGDIR/$f.log" | grep -v "mesh_get_surface_count\|Parameter \"m\"" | head -12
	if [ "$code" != "0" ] || ! echo "$line" | grep -q "NET_RESULT PASS"; then
		FAIL=1
	fi
done
if [ "$FAIL" = "0" ]; then
	echo "NET TEST: ALL 4 PROCESSES PASSED"
else
	echo "NET TEST: FAILED (logs in $LOGDIR)"
fi
exit $FAIL
