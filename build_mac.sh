#!/bin/bash
# macOS-Bau: ./build_mac.sh -> build/Ernteglueck.app
# Godot-Pfad über GODOT überschreibbar, Standard: /Applications/Godot.app
cd "$(dirname "$0")" && mkdir -p build
GODOT=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
APP=build/Ernteglueck.app

# Klänge erzeugen, falls sie fehlen (liegen nicht im Repo)
if ! ls farm/audio/*.wav >/dev/null 2>&1; then
  node farm/audio/make_audio.mjs >/dev/null && node farm/audio/make_techno.mjs >/dev/null || { echo "Klänge erzeugen fehlgeschlagen"; exit 1; }
fi
"$GODOT" --headless --path farm --import >/dev/null 2>&1

rm -rf "$APP"
LOG=$("$GODOT" --headless --path farm --export-release macOS ../$APP 2>&1 | grep -E 'ERROR|at:' | grep -v file_access_unix)
if [ -n "$LOG" ] || [ ! -d "$APP" ]; then echo "$LOG"; echo "BAU FEHLGESCHLAGEN"; exit 1; fi

# codesign kommt mit dem Umlaut im Programmnamen nicht klar: Programm und .pck umbenennen
C="$APP/Contents"
for f in "$C"/MacOS/*; do [ "$(basename "$f")" != Ernteglueck ] && mv "$f" "$C/MacOS/Ernteglueck"; done
for f in "$C"/Resources/*.pck; do [ "$(basename "$f")" != Ernteglueck.pck ] && mv "$f" "$C/Resources/Ernteglueck.pck"; done
plutil -replace CFBundleExecutable -string Ernteglueck "$C/Info.plist"
codesign --force -s - "$APP" 2>/dev/null && codesign -v "$APP" || { echo "SIGNIEREN FEHLGESCHLAGEN"; exit 1; }
du -sh "$APP"
