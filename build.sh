#!/bin/bash
# ./build.sh farm [Name] -> build/Ernteglueck.exe     ./build.sh game -> build/Grubenglueck.exe
# Läuft das Spiel gerade, ist die Exe gesperrt: dann einen anderen Namen angeben.
cd "$(dirname "$0")" && mkdir -p build
P=${1:-farm}; [ "$P" = farm ] && N=${2:-Ernteglueck} || N=${2:-Grubenglueck}
LOG=$(tools/godot/Godot_v4.8-stable_win64_console.exe --headless --path $P --export-release Windows ../build/$N.exe 2>&1 | grep -E 'ERROR|at:')
if [ -n "$LOG" ]; then echo "$LOG"; echo "BAU FEHLGESCHLAGEN"; exit 1; fi
ls -l build/$N.exe
