#!/usr/bin/env bash
# Prueba online de extremo a extremo con procesos reales:
# 1 servidor dedicado + 2 clientes (crear / unirse) + 1 intruso.
# Uso: tests/run_net_test.sh [ruta_a_godot]
set -u
GODOT="${1:-godot}"
DIR="$(cd "$(dirname "$0")/.." && pwd)"
PORT="${CVJ_TEST_PORT:-17777}"
OUT="$(mktemp -d)"
CODE="$OUT/code.txt"

"$GODOT" --headless --path "$DIR" -- --server --port=$PORT >"$OUT/server.log" 2>&1 &
SERVER=$!
sleep 2
"$GODOT" --headless --path "$DIR" res://tests/net_test_client.tscn -- --role=create --code-file="$CODE" --port=$PORT >"$OUT/create.log" 2>&1 &
C1=$!
"$GODOT" --headless --path "$DIR" res://tests/net_test_client.tscn -- --role=join --code-file="$CODE" --port=$PORT >"$OUT/join.log" 2>&1 &
C2=$!
"$GODOT" --headless --path "$DIR" res://tests/net_test_client.tscn -- --role=intruder --code-file="$CODE" --port=$PORT >"$OUT/intruder.log" 2>&1 &
C3=$!

wait $C1; R1=$?
wait $C2; R2=$?
wait $C3; R3=$?
kill $SERVER 2>/dev/null; wait $SERVER 2>/dev/null

for f in server create join intruder; do
  echo "===== $f ====="
  grep -v "^\s*$" "$OUT/$f.log" | grep -v "Godot Engine v" | tail -n 40
done
echo "Códigos de salida: create=$R1 join=$R2 intruder=$R3 (logs en $OUT)"
if [ $R1 -eq 0 ] && [ $R2 -eq 0 ] && [ $R3 -eq 0 ]; then
  echo "NET_TEST: OK"; exit 0
fi
echo "NET_TEST: FAIL"; exit 1
