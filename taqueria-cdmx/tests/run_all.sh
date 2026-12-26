#!/usr/bin/env bash
# Corre todas las pruebas sin pantalla, a la vez. GODOT=/ruta/a/godot tests/run_all.sh
# Cada una usa su propia carpeta de datos: ni se estorban ni tocan tu partida guardada.
set -u; cd "$(dirname "$0")/.."; G=${GODOT:-godot}; rc=0; pids=(); T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
run() { local n=$1; shift; XDG_DATA_HOME="$T/$n" timeout -s KILL 170 "$G" --headless --fixed-fps 60 --path . -s "tests/$n.gd" >"$T/$n.txt" 2>&1; local e=$?; cat "$T/$n.txt"; grep -q "SCRIPT ERROR" "$T/$n.txt" && e=1; echo "== $n: salida $e"; return $e; }
for n in unit touch zones guide menu people boot; do run $n & pids+=($!); done
DIA=6 run follow & pids+=($!)
for p in "${pids[@]}"; do wait "$p" || rc=1; done
exit $rc
