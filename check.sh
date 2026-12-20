#!/bin/bash
# Prüft in wenigen Sekunden, ob alle Skripte der Farm fehlerfrei laden.
cd "$(dirname "$0")"
OUT=$(timeout 30 tools/godot/Godot_v4.8-stable_win64_console.exe --headless --path farm --quit-after 5 2>&1 | grep -E 'SCRIPT|ERROR|at: GD' | grep -v 'still in use' | head -20)
[ -z "$OUT" ] && echo "Skripte in Ordnung" || { echo "$OUT"; exit 1; }
