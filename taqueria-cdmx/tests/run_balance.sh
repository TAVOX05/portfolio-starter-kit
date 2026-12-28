#!/usr/bin/env bash
# Corre los tres tipos de jugador en paralelo. Uso: GODOT=... tests/run_balance.sh [semillas] [dias]
cd "$(dirname "$0")/.." || exit 1
G=${GODOT:-godot}; T=$(mktemp -d)
for k in ${BOTS:-machacador aprendiz maestro}; do
  "$G" --headless --path . -s tests/balance.gd -- "${1:-20}" "${2:-10}" $k >"$T/$k" 2>&1 &
done; wait
grep -hE "==|turno|compras|final|ERROR|SCRIPT" "$T"/* | grep -v "still in use"
