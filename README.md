# Ernteglück

Ein Incremental-Game über einen kleinen Acker, der zum Rave wird. Die Sichel schneidet im Takt der
Musik, Ernteserien schalten Bass, Synth und Acid frei, und wenn der Pegel voll ist, zündest du den Drop.

Gebaut mit Godot 4.8 (GDScript). Modelle, Musik und Geräusche entstehen komplett aus Code.

**Achtung:** Die Lichtshow enthält Lichtblitze. Sie lässt sich im Hauptmenü abschalten.

## Modi

- **Normal:** vom kleinen Acker zum Traumhof, etwa 45 Minuten
- **Freier Modus:** der ganze Skilltree ist freigeschaltet
- **Afterhour:** Rauschpflanzen mit eigenen Wirkungen, Mischungen und Kater

## Bauen (Windows, Git Bash)

Nötig sind [Node.js](https://nodejs.org) und [Godot 4.8](https://godotengine.org) samt Export-Vorlagen.
Die Skripte erwarten `tools/godot/Godot_v4.8-stable_win64_console.exe`.

```bash
# 1. Klänge erzeugen (liegen nicht im Repo)
node farm/audio/make_audio.mjs
node farm/audio/make_techno.mjs
# 2. Importieren
tools/godot/Godot_v4.8-stable_win64_console.exe --headless --path farm --import
# 3. Bauen, ergibt build/Ernteglueck.exe
bash build.sh farm
```

## Bauen (macOS)

Nötig sind Node.js, `/Applications/Godot.app` und die passenden Export-Vorlagen
(Editor → Editor → Export-Vorlagen verwalten). Anderer Godot-Pfad: `GODOT=/pfad/zu/Godot ./build_mac.sh`.

```bash
./build_mac.sh   # erzeugt Klänge falls nötig, importiert und baut build/Ernteglueck.app
```

`check.sh` prüft, ob alle Skripte laden. `test.sh` testet die gebaute EXE: Balance, Bedienung, Bilder und Ton.

## Steuerung

Maus bewegen: ernten · Klick oder Leertaste: Drop zünden · Esc: Pause · M: Ton · F11: Vollbild
