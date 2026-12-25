#!/usr/bin/env bash
# Corre todas las pruebas sin pantalla. GODOT=/ruta/a/godot tests/run_all.sh
set -u; cd "$(dirname "$0")/.."; G=${GODOT:-godot}; rc=0
timeout -s KILL 60 "$G" --headless --path . -s tests/unit.gd || rc=1
timeout -s KILL 110 "$G" --headless --fixed-fps 60 --path . -s tests/touch.gd || rc=1
timeout -s KILL 110 "$G" --headless --fixed-fps 60 --path . -s tests/guide.gd || rc=1
exit $rc
