extends Node
## Spielt die drei Musikspuren synchron ab und liefert den Takt für das Spiel.

## Werte passend zu audio/make_audio.mjs und audio/make_techno.mjs.
## step = Samples je Sechzehntel. Mit "cut_stems" spielt die Sichel Spuren des Stücks statt eigener Geräusche.
const STYLES := {
	"techno": {"n": "Techno", "prefix": "techno_", "step": 4272, "swing": 0.0, "bars": 16, "cut_stems": 13, "stems": ["atmo", "kick", "bass", "stab", "acid0", "acid1", "acid2", "drop0", "drop1", "drop2", "drop3", "riser", "build0", "build1", "impact0", "impact1"]},
	"lofi": {"n": "Lo-Fi", "prefix": "", "step": 7200, "swing": 0.15, "bars": 32, "cut_stems": 0, "stems": ["keys", "beat", "lead"]}}
const REF_STEP := 7200.0 / 44100.0   ## Tempo, für das die Balance gemacht ist
## Reihenfolge, in der Schnitte in den Takt kommen: erst Viertel, dann Achtel, dann Sechzehntel.
const ORDER := [0, 8, 4, 12, 14, 6, 10, 2, 7, 15, 3, 11, 13, 5, 9, 1]
## Lautstärke der Spuren aus "stems" je Stimmung
const MOOD := {
	"lofi": {"menu": [0.0, -60.0, -3.0], "play": [0.0, 0.0, 0.0], "shop": [0.0, -9.0, -60.0], "pause": [-5.0, -60.0, -60.0]},
	"techno": {"menu": {"atmo": 0.0}, "play": {"atmo": -6.0, "kick": -5.5, "bass": -5.0, "stab": -1.5, "acid0": 1.5, "acid1": 1.5, "acid2": 1.5, "drop0": 0.0, "drop1": 0.0, "drop2": 0.0, "drop3": 0.0, "build0": 3.0, "build1": 3.0, "impact0": 2.0, "impact1": 2.0}, "shop": {"atmo": -3.0, "kick": -11.0, "bass": -14.0}, "pause": {"atmo": -5.0}}}
## Tonspuren: ab welcher Beat-Energie sie laufen und ab welchem Spieltag es sie gibt
const LEVELS := [0.0, 0.15, 0.4, 0.7]
const LAYER_DAY := [1, 1, 2, 5]
const STEM_LAYER := {"bass": 1, "stab": 2, "acid0": 3, "acid1": 3, "acid2": 3}
const BUILD := 32.0  ## Länge des Aufbaus in Sechzehnteln, passend zu techno_build.wav
const HOLE := 4.0    ## davon Stille am Ende
const VOICES := ["chop", "hoov", "scream"]
## Grenzfrequenz des Musikfilters; im Techno-Hofladen klingt es wie vor der Clubtür
const CUTOFF := {"pause": 700.0, "shop": 900.0}

var style := ""
var STEP := REF_STEP
var SWING := 0.0
var STEPS := 512
var LENGTH := STEP * STEPS
var _hold := 0.0  ## nach einem Sprung kurz nicht nachregeln
var mood := "menu"
var pos := 0.0   ## aktuelle Stelle im Stück in Sekunden
var _player := AudioStreamPlayer.new()
var _sync: AudioStreamSynchronized
var _vol := []
var cuts := 0        ## Schnitte je Takt am laufenden Erntetag, sonst 0
var hit := false     ## liegt gerade etwas Reifes im Kreis?
var kill := false    ## würde der nächste Schnitt etwas ernten?
var energy := 0.0    ## Beat-Energie 0..1, wächst mit der Ernte
var voice := 0       ## Klang der Ernte: 0 Synth-Bass, 1 Hoover, 2 Scream
var knob := 0.5      ## Mausposition links/rechts dreht am Acid-Filter
var squeeze := false ## rechte Maustaste: alles dumpf, beim Loslassen knallt es auf
var drop_step := -1  ## Schritt, auf dem der nächste Drop einschlägt; -1 = keiner geplant
var frenzy := false  ## nach dem Drop: alle Spuren plus Hardcore-Kick
var _impact := 0.0
var _part := 0       ## auf welchem der vier Takte der Drop einschlägt, wählt die passend versetzte Spur
var tempo := 1.0     ## Zieltempo, im Afterhour-Modus macht der Rausch langsamer oder schneller
var rate := 1.0      ## tatsächliches Tempo, gleitet wie ein Plattenspieler
var trip := 0.0      ## 0..1 Phaser für den Pilztrip
var _phaser := AudioEffectPhaser.new()
var _groups := {}
var tension := 0.0   ## steigt in den letzten Sekunden des Tages auf 1 (Trommelwirbel)
var _filter := AudioEffectLowPassFilter.new()

func _ready() -> void:
	for b in ["Music", "Sfx"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	_filter.cutoff_hz = 18000
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), _filter)
	_phaser.rate_hz = 0.35
	_phaser.feedback = 0.6
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), _phaser)
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Music"), 1, false)
	_player.bus = "Music"
	add_child(_player)

func set_style(id: String) -> void:
	if not STYLES.has(id): id = "techno"
	if id == style: return
	style = id
	var st: Dictionary = STYLES[id]
	STEP = st.step / 44100.0
	SWING = st.swing
	STEPS = st.bars * 16
	LENGTH = STEP * STEPS
	_sync = AudioStreamSynchronized.new()
	_groups.clear()
	var kinds: Array = ["cut"] + VOICES if st.cut_stems else []
	_sync.stream_count = st.stems.size() + kinds.size()
	_vol.resize(st.stems.size())
	for i in st.stems.size():
		_sync.set_sync_stream(i, _loop(st, st.stems[i], {"riser": 16, "build": 32, "impact": 32, "drop": 64}.get(st.stems[i].rstrip("0123"), STEPS)))
		_sync.set_sync_stream_volume(i, -60.0)
		_vol[i] = -60.0
	# Die Stimmen der Sichel: je Klang eine Gruppe mit einer Spur pro Schnittplatz im Takt
	for k in kinds.size():
		var g := AudioStreamSynchronized.new()
		g.stream_count = st.cut_stems
		for i in st.cut_stems:
			g.set_sync_stream(i, _loop(st, kinds[k] + str(i), 16))
			g.set_sync_stream_volume(i, -80.0)
		_sync.set_sync_stream(st.stems.size() + k, g)
		_groups[kinds[k]] = g
	_player.stream = _sync
	_player.play()
	pos = 0.0
	_hold = 0.15

func _loop(st: Dictionary, file: String, steps: int) -> AudioStreamWAV:
	var w: AudioStreamWAV = load("res://audio/%s%s.wav" % [st.prefix, file])
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = steps * int(st.step)
	return w

## Techno: Das Stück setzt mit dem Erntetag neu ein, Bassdrum und erster Schnitt auf der Eins.
func begin_day() -> void:
	if not cuts_in_music(): return
	_player.play()
	pos = 0.0
	_hold = 0.15
	for i in _vol.size(): _vol[i] = _target(i)

## Läuft Tonspur i (0 Kick, 1 Bass, 2 Synth, 3 Acid)? Davon hängen auch die Ernteboni ab.
func layer(i: int) -> bool:
	return S.rave_day() >= LAYER_DAY[i] and (frenzy or energy >= LEVELS[i])

func steps_to_drop() -> float:
	if drop_step < 0: return -1.0
	var left := fposmod(drop_step - pos / STEP, STEPS)
	return left if left < STEPS - 4 else 0.0  # eben erst vorbei

## Phasen vor dem Drop: 0 keine (oder nur vorgemerkt), 1 Aufbau, 2 Stille direkt davor
func phase() -> int:
	if drop_step < 0: return 0
	var left := steps_to_drop()
	return 0 if left > BUILD else (1 if left > HOLE else 2)

func _target(i: int) -> float:
	if style != "techno": return MOOD[style][mood][i]
	var stem: String = STYLES.techno.stems[i]
	var vol: float = MOOD.techno[mood].get(stem, -60.0)
	if mood != "play": return vol
	# Kurz vor der Eins umschalten, damit der Einschlag vollständig zu hören ist
	if frenzy or (drop_step >= 0 and steps_to_drop() * STEP <= 0.045):  # der Drop ist ein eigenes Stück, alles andere schweigt
		var on: bool = stem == "atmo" or stem == "drop%d" % _part or (stem == "impact%d" % (_part % 2) and _impact > 0.0)
		return vol if on else -60.0
	# Die Spur des Aufbaus ist vor ihrem ersten Schlag still und geht deshalb etwas früher auf, so fehlt nichts
	var soon := drop_step >= 0 and steps_to_drop() <= BUILD + 0.7
	if stem.begins_with("build"): return vol if soon and stem == "build%d" % (_part % 2) else -60.0
	if soon and stem != "atmo": return -60.0
	if STEM_LAYER.has(stem) and not layer(STEM_LAYER[stem]): return -60.0
	if stem.begins_with("acid"):
		var near := clampf(1.0 - absf(knob * 2.0 - int(stem.right(1))), 0.0, 1.0)
		vol = maxf(-60.0, vol + linear_to_db(sqrt(near) + 0.0001))
	return -60.0 if stem.begins_with("drop") or stem.begins_with("impact") or phase() == 2 else vol

func cuts_in_music() -> bool:
	return STYLES[style].cut_stems > 0

## Die Stimmen der Sichel: Hi-Hats bei jedem Schnitt (leise bei Luftschnitten), dazu der Synth-Bass,
## voll bei einer Ernte und leiser, wenn eine Pflanze nur angeschnitten wird. Klingende Schläge bleiben unangetastet, deshalb wird nur vorab geregelt.
func _mix_cuts() -> void:
	var st: Dictionary = STYLES[style]
	var user := linear_to_db(clampf(S.vol_sfx / 0.7, 0.0001, 1.5)) - (5.0 if frenzy else 0.0)
	for i in st.cut_stems:
		if fposmod(pos / STEP - ORDER[i], 16.0) < 2.5: continue
		var on: bool = mood == "play" and i < cuts and phase() == 0
		_groups.cut.set_sync_stream_volume(i, ((0.0 if hit else -9.0) + user) if on else -80.0)
		for v in VOICES.size():
			_groups[VOICES[v]].set_sync_stream_volume(i, ((3.0 if kill else -10.0) + user) if on and hit and v == voice else -80.0)

## Schnelleres Tempo heißt mehr Schnitte pro Sekunde; jeder einzelne wiegt dafür weniger.
func cut_scale() -> float:
	return STEP / REF_STEP

func _exit_tree() -> void:
	_player.stop()
	_player.stream = null

func apply_volume() -> void:
	AudioServer.set_bus_mute(0, S.muted)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(0.0001, S.vol_music)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Sfx"), linear_to_db(maxf(0.0001, S.vol_sfx)))

func _process(dt: float) -> void:
	# Eigene Uhr, die sanft der echten Tonausgabe folgt; so ruckelt der Takt nicht.
	rate = move_toward(rate, tempo if mood == "play" else 1.0, dt * 0.45)
	_player.pitch_scale = rate
	pos += dt * rate
	_hold -= dt
	if _sync == null: return
	if _player.playing and _hold <= 0.0:
		var heard := _player.get_playback_position() + AudioServer.get_time_since_last_mix() * rate
		var err := wrapf(heard - pos, -LENGTH / 2, LENGTH / 2)
		pos += err if absf(err) > 0.08 else err * 0.12
	pos = fposmod(pos, LENGTH)
	_impact -= dt * rate
	if drop_step >= 0: _part = drop_step / 16 % 4
	if drop_step >= 0 and steps_to_drop() * STEP <= 0.045 and _impact <= 0.0:
		_impact = STEP * 31.5
		for i in _vol.size(): _vol[i] = _target(i)
	for i in _vol.size():
		var goal := _target(i)
		# Einblenden geht schnell, damit nach dem Drop schon die erste Bassdrum sitzt
		var stem: String = STYLES[style].stems[i]
		var speed := 60.0 if mood != "play" else (900.0 if drop_step >= 0 or goal > _vol[i] else 240.0)
		# Die Musik verklingt unter der Sirene, statt abzureißen: erst Bass, Synth und Säure, die Bassdrum trägt am längsten
		if drop_step >= 0 and phase() < 2 and steps_to_drop() <= BUILD + 0.7: speed = 14.0 if stem == "kick" else (90.0 if stem == "riser" else 30.0)
		_vol[i] = goal if stem.begins_with("build") else move_toward(_vol[i], goal, dt * speed)
		# Zwischen Klick und Aufbau zieht der Wirbel schon an
		if stem == "riser" and mood == "play" and drop_step >= 0 and steps_to_drop() > BUILD + 0.7: _vol[i] = lerpf(-4.0, -16.0, clampf((steps_to_drop() - BUILD) / 17.0, 0.0, 1.0))
		if STYLES[style].stems[i] == "riser" and mood == "play" and tension > 0.0 and _impact <= 0.0 and drop_step < 0: _vol[i] = lerpf(-20.0, 0.0, tension)
		_sync.set_sync_stream_volume(i, _vol[i])
	_mix_cuts()
	_phaser.depth = trip * 1.4
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Music"), 1, trip > 0.02)
	_filter.cutoff_hz = lerpf(_filter.cutoff_hz, _cutoff(), minf(1.0, dt * (14.0 if mood == "play" else 5.0)))

## Im Techno öffnet die Ernte auch den Filter: erst dumpf, dann glasklar.
func _cutoff() -> float:
	if mood == "pause" or (style == "techno" and mood == "shop"): return CUTOFF[mood]
	if mood == "play" and squeeze: return 320.0
	if mood == "play" and drop_step < 0 and not frenzy:
		var open := 5000.0 * pow(3.6, energy) if style == "techno" else 18000.0
		return open
	return 18000.0

## Nummer der laufenden Sechzehntel, inklusive Swing.
func step_at(p: float) -> int:
	var i := int(floor(p / STEP))
	return i - 1 if i % 2 and p / STEP - i < SWING else i

## Wird in diesem Schritt geschnitten, wenn pro Takt "cuts" Schnitte möglich sind?
static func is_cut(step: int, cuts: int) -> bool:
	return ORDER.find(step % 16) < cuts

## Millisekunden zwischen einem jetzt gestarteten Geräusch und dem Schritt, zu dem es gehört.
## Neue Geräusche beginnen mit dem nächsten Mischblock, also genau an der Abspielposition.
func offset_ms(step: int) -> float:
	var start := (step + (SWING if step % 2 else 0.0)) * STEP
	return wrapf(_player.get_playback_position() - start, -LENGTH / 2, LENGTH / 2) * 1000.0

## 1 direkt auf dem Schlag, fällt bis zum nächsten auf 0.
func pulse() -> float:
	return pow(1.0 - fposmod(pos / (STEP * 4.0), 1.0), 3.0)
