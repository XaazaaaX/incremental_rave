#!/bin/bash
# Testet die gebaute Exe: Balance (3 Läufe), Bedienung und Bildschirmfotos gleichzeitig.
cd "$(dirname "$0")"
P=${1:-farm}; [ "$P" = farm ] && X=build/${2:-Ernteglueck}.exe || X=build/${2:-Grubenglueck}.exe
for i in 1 2 3; do timeout 60 $X --headless -- --sim=$i $([ $i = 3 ] && echo --lofi) > build/sim$i.log 2>&1 & done
timeout 75 $X -- --input > build/input.log 2>&1 &
timeout 90 $X -- --shots > build/shots.log 2>&1 &
[ "$P" = farm ] && timeout 40 $X -- --audio > build/audio.log 2>&1 &
[ "$P" = farm ] && timeout 40 $X -- --audio --lofi > build/audio2.log 2>&1 &
wait
cat build/sim?.log build/input.log build/shots.log build/audio.log build/audio2.log 2>/dev/null | grep -vE '^(Godot Engine|Vulkan|D3D12|\s*$)'
rm -f build/*.log
