#!/bin/bash
# A real online duel on this machine: the server and two copies of the game.
# Usage: tools/online_test.sh   (PYTHON and GODOT may name other programs)
cd "$(dirname "$0")/.." || exit 1
dir=$(mktemp -d); port=${PORT:-8791}
(cd backend && exec "${PYTHON:-python3}" -m uvicorn main:app --port "$port" --log-level warning) & server=$!
trap 'kill $server; rm -rf "$dir"' EXIT
export MAHAYUDHA_BACKEND_URL=http://127.0.0.1:$port no_proxy=127.0.0.1
sleep 2
for side in host guest; do
	timeout 100 "${GODOT:-godot4}" --headless --path godot --script res://tests/online_test.gd -- $side "$dir/code" > "$dir/$side" 2>&1 & pids+=($!)
done
bad=0; for p in "${pids[@]}"; do wait "$p" || bad=1; done
grep -hE "PASS|FAIL|ONLINE|SCRIPT ERROR|at: .*\.gd" "$dir/host" "$dir/guest"
exit $bad
