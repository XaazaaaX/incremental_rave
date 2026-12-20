extends Node3D
## Die Farm: Pflanzen, Erntekreis, Love Mobiles, Effekte und Tageslicht.

signal finished
signal floater(pos: Vector3, text: String, col: Color, size: int)

const Models := preload("res://scripts/models.gd")
const Kit := preload("res://scripts/meshkit.gd")
const Dancers := preload("res://scripts/dancers.gd")
const Rave := preload("res://scripts/rave.gd")
const Trip := preload("res://scripts/trip.gd")
const LightShow := preload("res://scripts/lightshow.gd")
const SHOP := Vector3(1.3, 1.3, -5.0)
const PITCH := 6.2
const FIELD_ORDER := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 0), Vector2i(2, 1),
	Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 2),
	Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 0), Vector2i(4, 1), Vector2i(4, 2), Vector2i(4, 3),
	Vector2i(5, 0), Vector2i(5, 1), Vector2i(5, 2), Vector2i(5, 3)]
const MAX_BITS := 900
const TOO_MUCH := 0.6  ## Pegel, ab dem die nächste Dosis den Kater bringt
const SHOUTS := [[10, "FETT!"], [25, "KRASS!"], [50, "MEGA!"], [100, "ABRISS!"], [200, "EKSTASE!"], [400, "VÖLLIG IRRE!"], [800, "GÖTTLICH!"], [1600, "LEGENDE!"]]

class Plant:
	var crop: String
	var drug := ""      ## Rauschpflanze: "peyote", "shroom" oder "coca"
	var pos: Vector3
	var g := 0.0        ## Wachstum 0..1, ab 1 reif
	var hp := 1.0
	var max_hp := 1.0
	var golden := false
	var giant := false
	var node: MeshInstance3D
	var stage := -1
	var punch := 0.0
	var pop := 0.0

var visuals := true
var running := false
var frozen := false
var time_left := 0.0
var time_total := 1.0
var bonus_time := 0.0
var gained := {}
var harvested := 0
var cursor := Vector3(2.5, 0, 2.5)
var plants: Array[Plant] = []
var _grid := {}          ## Pflanzen nach Rasterzelle, damit Umkreissuchen auch bei 24 Feldern schnell sind
var _gusts: Array = []   ## Windstöße, die noch losgehen
var _woods: Array = []   ## [MultiMesh, Plätze] je Baumsorte
var _ring_mesh := TorusMesh.new()
var bounds := Vector2(5, 5)
var cam: Camera3D
var lights: CanvasLayer
var trip: CanvasLayer

var combo := 0           ## Ernteserie der Sichel
var combo_pop := 0.0     ## 1 bei jedem Treffer, fällt ab
var shout := ""          ## großer Zuruf bei Meilensteinen
var shout_t := 9.0
var _combo_t := 0.0
var _next_shout := 0
var _ready_said := false
var auto_drop := false   ## Testläufe zünden den Drop selbst
var frenzy_steps := 0    ## Rest der Ekstase nach dem Drop in Sechzehnteln
var best_today := 0
var _wave := -1.0        ## Radius der Druckwelle, -1 = keine
var _wave_at := Vector3.ZERO
var rave: Node3D
var high := {"peyote": 0.0, "shroom": 0.0, "coca": 0.0}  ## Restzeit je Rausch
var dose := 0.0          ## Pegel 0..1, bei 1 kommt der Kater
var kater := 0.0         ## Restzeit des Katers
var flat := 0.0          ## kurzes Tief nach dem Koka
var fx := {"peyote": 0.0, "shroom": 0.0, "coca": 0.0, "kater": 0.0}  ## weich ein- und ausgeblendet für Bild und Ton
var herbs: Array[Plant] = []
var _herb_t := 2.0
var _orbit := 0.0
var _ghosts: Array[MeshInstance3D] = []
var _halos: Array[MeshInstance3D] = []
var pit := Vector3.ZERO  ## Mitte des Moshpits, dort wo der Aufbau begonnen hat
var _pit_open := false
var _batch: Array = []   ## Ernten dieser Sechzehntel für die Zahlenanzeige
var _batch_sum := 0
var _shake := 0.0
var _hop := 0.0
var cut_log: Array = []  ## nur für den Takttest
var _clock := 0.0
var _step := -1
var _notes := 0
var _swing := 1.0
var _trucks: Array = []
var _meshes := {}
var _gold: StandardMaterial3D
var _flash: StandardMaterial3D
var _ring: MeshInstance3D
var _sickle: MeshInstance3D
var _rotor: MeshInstance3D
var _dancers: Node3D
var _land: Node3D
var _land_fields := -1
var _sun: DirectionalLight3D
var _env: Environment
var _bits: Array = []
var _mm: MultiMesh
var _rings: Array = []
var _cam_goal := Vector3.ZERO
var _cam_size := 14.0
var _cam_now := 14.0
var _time := 0.0
var _water_t := 0.0
var _daylight := 0.35

func _ready() -> void:
	for c in S.CROPS: gained[c] = 0
	if visuals: _build_world()
	prepare()

# ---------- Ablauf ----------

## Baut Felder und Pflanzen passend zu den aktuellen Upgrades auf.
func prepare() -> void:
	for p in plants:
		if p.node: p.node.queue_free()
	plants.clear()
	_grid.clear()
	_gusts.clear()
	herbs.clear()
	_sober()
	for t in _trucks:
		if t.node:
			_dancers.leave(t.node)
			t.node.queue_free()
	_trucks.clear()
	var n := int(S.stat("fields"))
	bounds = Vector2.ZERO
	for i in n: bounds = bounds.max(Vector2(FIELD_ORDER[i]) * PITCH + Vector2(5, 5))
	if visuals:
		_build_land(n)
		_dancers.come_home()
		_dancers.invite(S.guests(), bounds)
		rave.setup(bounds)
	var plan := S.row_plan()
	for i in plan.size():
		var f: Vector2i = FIELD_ORDER[i / S.ROWS]
		for x in 5:
			var p := Plant.new()
			p.crop = plan[i]
			p.pos = Vector3(f.x * PITCH + x + 0.5, 0.13, f.y * PITCH + i % S.ROWS + 0.5)
			if visuals:
				p.node = MeshInstance3D.new()
				p.node.position = p.pos
				p.node.rotation.y = randf() * TAU
				add_child(p.node)
			_sow(p)
			p.g = randf_range(0.55, 1.5)
			if p.g >= 1.0: _ripen(p)
			plants.append(p)
			_grid[Vector2i(floori(p.pos.x), floori(p.pos.z))] = p

## Alle Pflanzen im Umkreis.
func near(at: Vector3, rad: float) -> Array[Plant]:
	var out: Array[Plant] = []
	for x in range(floori(at.x - rad), floori(at.x + rad) + 1):
		for z in range(floori(at.z - rad), floori(at.z + rad) + 1):
			var p: Plant = _grid.get(Vector2i(x, z))
			if p and p.pos.distance_to(at) < rad: out.append(p)
	return out

func start_round() -> void:
	prepare()
	for c in S.CROPS: gained[c] = 0
	harvested = 0
	time_total = S.stat("time")
	time_left = time_total
	bonus_time = 0.0
	_step = -1
	combo = 0
	_next_shout = 0
	_ready_said = false
	best_today = 0
	_calm()
	shout_t = 9.0
	Music.energy = 0.1
	if visuals:
		Music.begin_day()
		if Music.cuts_in_music(): _step = Music.STEPS - 1  # die Eins selbst zählt schon mit
	for i in int(S.stat("tractor")):
		var t := {"pos": Vector3(-1.5, 0, 1.0 + i * 3.0), "dir": 1.0, "node": null}
		if visuals:
			t.node = MeshInstance3D.new()
			t.node.mesh = _meshes["truck"][0]
			add_child(t.node)
			_inst(_meshes["truck"][1], Vector3.ZERO, t.node)
			_dancers.ride(["pig", "cow"][i % 2], t.node, Vector3(0.1, 0.87, 0), 0.62, 1)
			_dancers.ride("chicken", t.node, Vector3(-0.55, 0.87, 0.3), 1.2, 0)
			_dancers.ride("sheep", t.node, Vector3(-0.7, 0.87, -0.2), 0.6, 2)
		_trucks.append(t)
	running = true
	var news := S.rave_news()
	if visuals and not news.is_empty(): _yell(news[0] + "!")

## Beendet Aufbau, Ekstase und Druckwelle.
func _calm() -> void:
	Music.drop_step = -1
	Music.frenzy = false
	frenzy_steps = 0
	_wave = -1.0
	_close_pit()

func _close_pit() -> void:
	_pit_open = false
	if visuals and _dancers: _dancers.mosh = ""

func pit_radius() -> float:
	return 1.6 + 0.07 * S.guests()

# ---------- Afterhour: Rausch, Mischungen und Kater ----------

func on(d: String) -> bool:
	return high[d] > 0.0

func buzz() -> int:
	return int(on("peyote")) + int(on("shroom")) + int(on("coca"))

func _sober() -> void:
	for d in high: high[d] = 0.0
	dose = 0.0
	kater = 0.0
	flat = 0.0
	Music.tempo = 1.0

## Wo die beiden Geistersicheln des Peyote-Rauschs gerade schneiden: sie kreisen um die echte.
func ghosts() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in 2:
		var p := cursor + Vector3(cos(_orbit + PI * i), 0, sin(_orbit + PI * i)) * (radius() * 2.1 + 0.4)
		out.append(Vector3(clampf(p.x, 0, bounds.x), 0, clampf(p.z, 0, bounds.y)))
	return out

## Schnitte je Takt, mit Koka doppelt, im Kater halbiert.
func speed() -> int:
	var n := int(S.stat("speed")) * (2 if on("coca") else 1)
	if kater > 0.0 or flat > 0.0: n /= 2
	return clampi(n, 1, 16)

## Mehr als 16 Schnitte passen nicht in den Takt, der Rest wird zu Kraft.
func _drive_force() -> float:
	return maxf(1.0, S.stat("speed") * 2.0 / 16.0) if on("coca") else 1.0

func _run_highs(dt: float) -> void:
	if Music.phase() > 0: return
	for d in high:
		if high[d] <= 0.0: continue
		high[d] -= dt
		if d == "coca" and high[d] <= 0.0: flat = 2.0
	dose = maxf(0.0, dose - 0.045 * dt)
	kater = maxf(0.0, kater - dt)
	flat = maxf(0.0, flat - dt)
	# Das Tempo bleibt unter 180 Schlägen, damit auch das Licht nie schneller als dreimal pro Sekunde wechselt
	_orbit += dt * 2.6
	Music.tempo = (1.12 if on("coca") else 1.0) if kater <= 0.0 else 0.88 + 0.06 * sin(kater * 4.0)
	_herb_t -= dt
	if _herb_t > 0.0: return
	_herb_t = randf_range(4.0, 7.0)
	if herbs.size() >= 3: return
	var p: Plant = plants.pick_random()
	if p.drug != "": return
	_sow(p)
	p.drug = S.DRUGS.keys().pick_random()
	p.golden = false
	p.giant = false
	p.g = 0.4
	p.max_hp = _power() * Music.cut_scale() * 2.5
	p.hp = p.max_hp
	p.stage = -1
	herbs.append(p)

func _take(p: Plant) -> void:
	gained.herb += 1
	var d: String = p.drug
	herbs.erase(p)
	floater.emit(p.pos + Vector3.UP * 1.2, S.DRUGS[d].n, S.DRUGS[d].col, 40)
	if visuals:
		for i in 40: _burst(p.pos, S.DRUGS[d].col, 1, 8.0)
	_sow(p)
	p.stage = -1
	if kater > 0.0: return  # mit Kater wirkt nichts
	dose += 0.4
	if dose > TOO_MUCH + 0.4:  # lag der Pegel schon über dem Strich, war das eine zu viel
		_sober()
		kater = 5.0
		Music.energy *= 0.3
		_end_combo()
		if visuals:
			_yell("KATER!")
			Sfx.play("kater", -6)
		return
	high[d] = S.DRUGS[d].sec
	if d == "coca": flat = 0.0
	if d == "shroom":
		for q in plants:
			if q.drug == "" and not q.giant and randf() < 0.33: _enlarge(q)
	if not visuals: return
	var mix := "+".join(S.DRUGS.keys().filter(on))
	_yell(S.MIXES.get(mix, S.DRUGS[d].word))
	Sfx.play("herb", -7)

func _enlarge(p: Plant) -> void:
	p.giant = true
	p.max_hp *= 4.0
	p.hp *= 4.0
	p.pop = 1.0

func radius() -> float:
	return S.stat("radius") * (1.12 if Music.layer(3) else 1.0)

func drop_ready() -> bool:
	return running and S.rave("drop") and Music.energy >= 1.0 and not Music.frenzy and Music.drop_step < 0

## Zündet den Drop: Der Beat setzt aus, der Wirbel baut auf, auf einer der nächsten Einsen schlägt es ein.
func try_drop() -> bool:
	if not drop_ready(): return false
	var at := (maxi(_step, 0) / 16 + 1) * 16
	while at - _step < int(Music.BUILD) + 2: at += 16  # der Aufbau muss ganz hineinpassen
	Music.drop_step = at % Music.STEPS
	return true

func _drop() -> void:
	Music.drop_step = -1
	Music.frenzy = true
	frenzy_steps = 64
	if not _pit_open: _open_pit()
	_ready_said = false
	_wave = 0.0
	_wave_at = cursor
	if not visuals: return
	lights.drop()
	rave.confetti()
	rave.blast(cursor)
	_dancers.mosh = "pit"
	_dancers.launch(cursor)
	_shake = 2.7
	_cam_now = _cam_size * 1.16
	_shock(cursor, _wave_end(), 0.9, Color(1.0, 0.75, 0.35, 0.7))
	for i in 70:
		if _bits.size() < MAX_BITS: _bits.append({"p": cursor + Vector3(randf_range(-1, 1), 0.3, randf_range(-1, 1)), "v": Vector3(randf_range(-7, 7), randf_range(5, 13), randf_range(-7, 7)), "c": Color("5a3a24").lightened(randf() * 0.2), "s": randf_range(0.15, 0.42), "t": 1.6, "a": randf() * 6, "kind": "bit"})
	if S.rave("firework"):
		for i in 3: rave.firework()
	if not Music.cuts_in_music(): Sfx.play("win", -7)

## Im Aufbau rennen alle Tiere zur Sichel und bilden einen Kreis.
func _open_pit() -> void:
	_pit_open = true
	pit = cursor
	if not visuals: return
	_dancers.pit = pit
	_dancers.pit_r = pit_radius()
	_dancers.mosh = "gather"

## In der Ekstase krachen sie auf jedem Schlag zusammen und trampeln die Ernte ringsum nieder.
func _run_pit(step: int) -> void:
	if not Music.frenzy or step % 4: return
	for p in near(pit, pit_radius() + 0.3):
		if p.g >= 1.0 and p.drug == "": _damage(p, _power() * 1.5 * Music.cut_scale())
	_flush_gusts()
	if visuals:
		_shake = minf(1.3, _shake + 0.3)
		for i in 14: _burst(pit + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * pit_radius() * 0.6, Color("b98a5a"), 1, 5.0)

## So weit muss die Druckwelle laufen, um den ganzen Hof zu treffen.
func _wave_end() -> float:
	return maxf(24.0, bounds.length() + 2.0)

## Die Druckwelle läuft vom Kreis nach außen und reißt im Takt der Sechzehntel alles aus dem Boden, auch Unreifes.
func _run_wave() -> void:
	if _wave < 0.0: return
	var next := _wave + _wave_end() / 11.0
	for p in plants:
		var d := p.pos.distance_to(_wave_at)
		if d < _wave or d >= next or p.drug != "": continue  # Kräuter bleiben stehen, die Dosis bestimmst du
		if p.g < 1.0: _ripen(p)
		_damage(p, p.hp + 1.0)
	_flush_gusts()
	_wave = next if next < _wave_end() - 0.01 else -1.0

func stop() -> void:
	running = false
	_mute_cuts()
	_calm()
	prepare()

func _mute_cuts() -> void:
	Music.cuts = 0
	Music.tension = 0.0

func tick(dt: float) -> void:
	if not running: return
	if Music.phase() == 0: time_left -= dt # der Aufbau kostet keine Zeit
	elif not _pit_open: _open_pit()
	if S.after_mode: _run_highs(dt)
	if auto_drop or not visuals: try_drop()
	var rad := radius()
	var grow := S.stat("grow") * dt * (1.25 if Music.layer(2) else 1.0)
	var water := S.stat("water")
	var hit := false
	var kill := false
	var voice := 0
	var blow := _power() * Music.cut_scale() * _drive_force()
	for p in plants:
		if p.g >= 1.0:
			if visuals and p.pos.distance_to(cursor) < rad + 0.2:
				hit = true
				if p.hp <= blow:
					kill = true
					voice = maxi(voice, 2 if p.golden or p.crop == "pumpkin" else (1 if p.crop in ["straw", "corn"] else 0))
			continue
		var wet := p.pos.distance_squared_to(cursor) < rad * rad
		p.g += grow / S.CROP[p.crop].grow * (water if wet else 1.0)
		if p.g >= 1.0: _ripen(p)
	if visuals:
		Music.hit = hit or _wave >= 0.0
		Music.kill = kill or _wave >= 0.0
		Music.voice = voice if _wave < 0.0 else 2
		_combo_t -= dt
		if _combo_t <= 0.0: _end_combo()
		Music.cuts = speed() if _wave < 0.0 else 13
		Music.tension = clampf(1.0 - time_left / 3.3, 0.0, 1.0)
	if Music.phase() < 2:
		for t in _trucks: _drive(t, dt)
	_clock = Music.pos if visuals else fposmod(_clock + dt * Music.tempo, Music.LENGTH)
	var now: int = Music.step_at(_clock)
	var passed := posmod(now - _step, Music.STEPS) if _step >= 0 else 0
	if passed <= 6:
		for i in passed: _on_step((_step + 1 + i) % Music.STEPS)
	elif passed < Music.STEPS - 3 and Music.drop_step >= 0: _drop()  # nach einem Hänger nicht den Drop verpassen
	if passed < Music.STEPS - 3: _step = now  # kleine Rücksprünge der Uhr lösen keinen Schritt doppelt aus
	if time_left <= 0.0:
		time_left = 0.0
		running = false
		if visuals:
			_mute_cuts()
			S.best_combo = maxi(S.best_combo, best_today)
		_calm()
		_sober()
		finished.emit()

## Alles, was erntet, passiert auf einer Sechzehntel der Musik.
func _on_step(step: int) -> void:
	_notes = 0
	if step == Music.drop_step: _drop()
	elif Music.phase() == 2: return  # alles hält den Atem an
	_run_wave()
	if Music.is_cut(step, speed()): _cut(step)
	_run_pit(step)
	for t in _trucks: _mow(t)
	_count_frenzy()
	if visuals:
		Sfx.harvest_notes(_notes)
		lights.on_step(step)
		rave.on_step(step)
		_flush_numbers()
		if combo_pop == 1.0 and step % 4 == 0: _shake = minf(1.0, _shake + 0.25)

func _count_frenzy() -> void:
	if frenzy_steps <= 0: return
	frenzy_steps -= 1
	if frenzy_steps == 0:
		Music.frenzy = false
		Music.energy = 0.3
		_close_pit()

## Wenige Ernten zeigen ihre Zahl einzeln, viele auf einmal eine große Summe.
func _flush_numbers() -> void:
	if _batch.is_empty(): return
	if _batch.size() <= 3:
		for b in _batch: floater.emit(b.p, "+%d" % b.n, Color.WHITE, 28)
	else:
		var mid := Vector3.ZERO
		for b in _batch: mid += b.p / _batch.size()
		floater.emit(mid + Vector3.UP * 0.8, "+%s" % S.fmt(_batch_sum), Color("fff6c8"), mini(64, 34 + _batch.size()))
	_batch.clear()
	_batch_sum = 0

func _end_combo() -> void:
	combo = 0
	_next_shout = 0

## Die Sichel füttert den Beat: Ernten füllt die Energie, Luftschnitte leeren sie.
func _feed(kills: int, hits: int, step: int) -> void:
	var per_cut := 1.0 / S.stat("speed")
	if not Music.frenzy and Music.drop_step < 0: Music.energy = clampf(Music.energy + per_cut * (0.30 if kills else (0.10 if hits else -0.22)), 0.0, 1.0)
	if not visuals: return
	if drop_ready() and not _ready_said:
		_ready_said = true
		_yell("KLICK!")
		Sfx.play_styled("shout" if Music.cuts_in_music() else "gold", -9)
	elif Music.energy < 0.8: _ready_said = false
	if kills == 0: return
	combo += kills
	best_today = maxi(best_today, combo)
	combo_pop = 1.0
	_combo_t = 2.6
	_shake = minf(1.0, _shake + 0.12 + 0.03 * kills)
	_hop = 1.0
	var word := ""
	while _next_shout < SHOUTS.size() and combo >= SHOUTS[_next_shout][0]:
		word = SHOUTS[_next_shout][1]
		_next_shout += 1
	if word != "" and _wave < 0.0:
		_yell(word)
		if Music.cuts_in_music(): Sfx.play("techno_horn" if combo >= 100 else "techno_shout", -9)
		else: Sfx.play("gold", -8)

func _yell(word: String) -> void:
	shout = word
	shout_t = 0.0
	rave.confetti()
	for i in 50: _burst(cursor + Vector3.UP * 0.5, LightShow.NEON[i % 6], 1, 8.0)

func _sow(p: Plant) -> void:
	p.g = 0.0
	p.golden = randf() < S.stat("golden")
	p.drug = ""
	p.giant = randf() < S.stat("giant") + (0.33 if on("shroom") else 0.0)
	p.max_hp = S.CROP[p.crop].hp * (4.0 if p.giant else 1.0)
	p.hp = p.max_hp

func _ripen(p: Plant) -> void:
	p.g = 1.0
	p.pop = 1.0

func _power() -> float:
	return S.stat("power") * S.stat("power_mult") * (1.15 if Music.layer(1) else 1.0) * (1.5 if Music.frenzy else 1.0)

func _cut(step: int) -> void:
	var rad := radius()
	var hits := near(cursor, rad + 0.2).filter(func(p): return p.g >= 1.0)
	if on("peyote"):  # Rauschpflanzen lassen die Geister stehen, die Dosis bestimmst du
		for g in ghosts(): hits.append_array(near(g, rad + 0.2).filter(func(p): return p.g >= 1.0 and p.drug == "" and p not in hits))
	_swing = 0.0
	if visuals:
		var on_beat := step % 4 == 0
		if not Music.cuts_in_music(): Sfx.play_styled("cut_on" if on_beat else "cut", (-9.0 if on_beat else -12.0) - (5.0 if hits.is_empty() else 0.0))
		if cut_log.size() < 400: cut_log.append(Music.offset_ms(step))
		lights.slash(cursor, rad, step, not hits.is_empty())
	if hits.is_empty():
		_feed(0, 0, step)
		return
	if visuals:
		for p in hits.slice(0, 3): lights.arc(_sickle.position, p.pos + Vector3.UP * 0.4)
	var before := _notes
	for p in hits: _damage(p, _power() * Music.cut_scale() * _drive_force())
	_flush_gusts()
	_feed(_notes - before, hits.size(), step)
	if randf() < S.stat("bees") * Music.cut_scale(): _call_bees()

func _damage(p: Plant, amount: float) -> void:
	if p.g < 1.0: return
	p.hp -= amount
	p.punch = 1.0
	if visuals: _burst(p.pos, Color("6fae42"), 1, 2.0)
	if p.hp <= 0.0: _harvest(p)

func _harvest(p: Plant) -> void:
	harvested += 1
	if p.drug != "":
		_notes += 1
		_take(p)
		return
	_notes += 1
	var n := 1.0
	if p.giant: n *= 8.0
	if p.golden: n *= S.stat("golden_x")
	if randf() < S.stat("double"): n *= 2.0
	if buzz() >= 2: n *= 4.0 if buzz() == 3 else 2.0  # Mischung
	gained[p.crop] += int(n)
	var special := p.golden or p.giant
	var col: Color = S.CROP[p.crop].col
	if special: floater.emit(p.pos + Vector3.UP * 0.8, "+%d" % int(n), Color("ffe04a") if p.golden else Color.WHITE, 46)
	elif visuals:
		_batch.append({"p": p.pos + Vector3.UP * 0.8, "n": int(n)})
		_batch_sum += int(n)
	if randf() < S.stat("sun") and bonus_time < time_total * 0.5:
		bonus_time += 0.5
		time_left += 0.5
		floater.emit(p.pos + Vector3.UP * 1.5, "+0,5 s", Color("fff3a0"), 24)
	if visuals:
		_burst(p.pos, Color("5f9c3c"), 4, 3.5)
		_burst(p.pos, col, 5, 5.5)
		lights.burst(p.pos, col, 1.0 if special else randf() * 0.5, Music.step_at(Music.pos) % 4 == 0)
		for i in mini(int(n), 7): _loot(p.pos, Color("ffd21f") if p.golden else col)
		Sfx.play_styled("pop", -13)
		if p.golden:
			Sfx.play_styled("gold", -9)
			lights.strike(p.pos)
	var at := p.pos
	_sow(p)
	p.stage = -1
	if randf() < S.stat("gust"): _gusts.append(at)

## Windstöße können weitere auslösen, deshalb der Reihe nach statt ineinander verschachtelt.
func _flush_gusts() -> void:
	while not _gusts.is_empty(): _gust(_gusts.pop_back())

func _gust(at: Vector3) -> void:
	var rad := S.stat("gust_r")
	if visuals:
		_shock(at, rad)
		for i in 10: _burst(at, Color("cfe8a0"), 1, 6.0)
		Sfx.play("wind", -12)
	for p in near(at, rad + 0.2):
		if p.g >= 1.0 and p.drug == "": _damage(p, _power() * S.stat("gust_d"))

func _call_bees() -> void:
	var young := near(cursor, 6.0).filter(func(p): return p.g < 1.0)
	young.sort_custom(func(a, b): return a.pos.distance_squared_to(cursor) < b.pos.distance_squared_to(cursor))
	for i in mini(young.size(), int(S.stat("bees_n"))):
		_ripen(young[i])
		if visuals:
			for j in 3: _bits.append({"p": cursor + Vector3(0, 1.2, 0), "v": Vector3.ZERO, "to": young[i].pos + Vector3(randf_range(-0.3, 0.3), 0.6, randf_range(-0.3, 0.3)),
				"c": Color("ffcc22") if j else Color("3a2a1a"), "s": 0.11, "t": 0.9, "a": 0.0, "kind": "bee"})
	if visuals and not young.is_empty(): Sfx.play("bees", -14)

func _drive(t: Dictionary, dt: float) -> void:
	t.pos.x += t.dir * S.stat("tractor_s") * dt
	if (t.dir > 0 and t.pos.x > bounds.x + 0.6) or (t.dir < 0 and t.pos.x < -0.6):
		t.dir = -t.dir
		t.pos.z += 2.0
		if t.pos.z > bounds.y: t.pos.z = 1.0

func _mow(t: Dictionary) -> void:
	var blade: Vector3 = t.pos + Vector3(t.dir * 1.2, 0, 0)
	for p in near(blade, 1.5):
		if p.g >= 1.0 and p.drug == "" and absf(p.pos.x - blade.x) < 0.75 and absf(p.pos.z - blade.z) < 1.15: _damage(p, _power() * S.stat("tractor_p") * Music.cut_scale())
	_flush_gusts()

# ---------- Darstellung ----------

func _process(dt: float) -> void:
	if not visuals or frozen: return
	_time += dt
	var wind := _time * 1.7
	var party: bool = Music.cuts_in_music() and running
	var beat: float = 1.0 + Music.pulse() * (0.05 + 0.13 * Music.energy if party else 0.035) if running else 1.0
	combo_pop = maxf(0.0, combo_pop - dt * 4.5)
	shout_t += dt
	_shake = maxf(0.0, _shake - dt * 4.0)
	_hop = maxf(0.0, _hop - dt * 5.0)
	for p in plants:
		var st := 2 if p.g >= 1.0 else (1 if p.g > 0.4 else 0)
		if st != p.stage:
			p.stage = st
			p.node.mesh = _meshes[p.drug if p.drug != "" else "%s%d" % [p.crop, st]]
		p.punch = maxf(0.0, p.punch - dt * 6.0)
		p.pop = maxf(0.0, p.pop - dt * 3.5)
		var s := 1.0
		if st == 0: s = 0.45 + p.g * 1.6
		elif st == 1: s = 0.55 + p.g * 0.4
		s *= (1.7 if p.giant else 1.05) * (1.0 + 0.3 * sin(p.pop * PI)) * lerpf(0.8, 1.0, p.hp / p.max_hp)
		p.node.scale = Vector3(s * (1 + p.punch * 0.15), s * beat * (1 - p.punch * 0.22), s * (1 + p.punch * 0.15))
		if p.drug != "": s *= 1.25 + 0.12 * Music.pulse()
		var sway: float = sin(wind + p.pos.x * 0.6 + p.pos.z * 0.35) * (0.05 + 0.2 * fx.shroom)
		p.node.rotation.x = sway
		p.node.rotation.z = sway * 0.7
		p.node.material_overlay = _flash if p.punch > 0.6 else (_gold if p.golden else null)
	var rad := radius()
	_ring.visible = running
	_sickle.visible = running
	_ring.position = cursor + Vector3.UP * 0.25
	_ring.scale = Vector3(rad, 1, rad) * (1.0 + Music.pulse() * 0.06 + _hop * 0.07)
	_sickle.scale = Vector3.ONE * (1.5 + 0.6 * _hop)
	_swing = minf(1.0, _swing + dt * maxf(4.0, S.stat("speed") * 0.6))
	_sickle.position = cursor + Vector3(0.3, 0.9, 0.3)
	_sickle.rotation = Vector3(-0.5, PI * 0.25 + lerpf(1.1, -0.5, ease(_swing, 0.4)), -0.5)
	if running: _water_fx(dt, rad)
	for t in _trucks:
		t.node.position = t.pos + Vector3(-0.55 * t.dir, 0.1 + absf(sin(_time * 14)) * 0.02, 0)
		var thump: float = Music.pulse() * (0.10 if party else 0.03)
		t.node.scale = Vector3(1 + thump * 0.5, 1 - thump, 1 + thump * 0.5) * 1.35
		t.node.rotation.y = lerp_angle(t.node.rotation.y, 0.0 if t.dir > 0 else PI, minf(1, dt * 8))
		if running and randf() < dt * 14: _burst(t.pos + Vector3(0, 2.8, 0), LightShow.NEON[randi() % 6], 1, 4.0)
	_rotor.rotation.z += dt * 1.6
	for d in fx:
		var to := 0.0
		if running: to = float(kater > 0.0) if d == "kater" else float(on(d))
		fx[d] = move_toward(fx[d], to, dt * 1.4)
	Music.trip = fx.shroom
	var spots := ghosts()
	for i in 2:  # Geistersicheln schwingen mit der echten mit
		_ghosts[i].visible = running and fx.peyote > 0.02
		_ghosts[i].scale = _sickle.scale * maxf(0.01, fx.peyote)
		_ghosts[i].position = spots[i] + Vector3(0.3, 0.9, 0.3)
		_ghosts[i].rotation = _sickle.rotation
		_halos[i].visible = _ghosts[i].visible
		_halos[i].position = spots[i] + Vector3.UP * 0.25
		_halos[i].scale = _ring.scale * Vector3(maxf(0.01, fx.peyote), 1, maxf(0.01, fx.peyote))
	trip.show_fx(fx, dt)
	_dancers.grow = 1.0 + 0.9 * fx.shroom
	var crouch := clampf(1.0 - Music.steps_to_drop() / Music.BUILD, 0.0, 1.0) if Music.phase() > 0 else 0.0
	_dancers.dance(dt, Music.energy, party, crouch)
	rave.update(dt, party)
	_update_bits(dt)
	for e in _rings.duplicate():
		e.t += dt / e.dur
		if e.t >= 1.0:
			e.node.queue_free()
			_rings.erase(e)
		else:
			e.mat.albedo_color.a = (1.0 - e.t) * 0.8 * e.alpha
			e.node.scale = Vector3(e.r, 1, e.r) * (0.3 + 0.7 * ease(e.t, 0.4))
	_light(dt)
	_cam_now = lerpf(_cam_now, _cam_size * (1.0 - 0.2 * crouch), minf(1, dt * 3))  # zoomt im Aufbau langsam heran
	cam.size = _cam_now * (1.0 - (0.045 if Music.frenzy else 0.026) * lights.kick * lights.amt)  # Stoß mit der Bassdrum
	cam.h_offset = sin(_time * 71.0) * _shake * _shake * 0.011 * _cam_now
	cam.v_offset = sin(_time * 83.0 + 1.0) * _shake * _shake * 0.011 * _cam_now
	var goal := _cam_goal + Vector3(24, 28.5, 24)
	cam.position = cam.position.lerp(goal, minf(1, dt * 3))

## Morgens kühl, mittags hell, abends golden.
func _light(dt: float) -> void:
	var goal := 1.0 - time_left / maxf(0.01, maxf(time_total, time_left)) if running else 0.4
	_daylight = lerpf(_daylight, goal, minf(1, dt * 2.5))
	var d := _daylight
	_sun.rotation_degrees = Vector3(-lerpf(34, 58, sin(d * PI)), lerpf(20, 100, d), 0)
	var noon := Color("fff6e0")
	_sun.light_color = Color("ffe2b8").lerp(noon, d / 0.4) if d < 0.4 else noon.lerp(Color("ff9a55"), pow((d - 0.4) / 0.6, 2.0))
	_sun.light_energy = lerpf(1.2, 0.95, pow(d, 3))
	_env.ambient_light_color = Color("bcd4f0").lerp(Color("b79ad0"), pow(d, 3))
	# Beim Techno wird es Nacht auf dem Hof, das Licht kommt von der Show
	_sun.light_energy *= 1.0 - 0.72 * lights.amt
	_sun.light_color = _sun.light_color.lerp(Color("8f9cff"), 0.6 * lights.amt)
	_env.ambient_light_color = _env.ambient_light_color.lerp(lights.color.lerp(Color("8f9cff"), 0.45), 0.7 * lights.amt)
	_env.ambient_light_energy = lerpf(0.55, 0.36 + 0.34 * lights.kick, lights.amt)
	_sun.light_energy *= 1.0 - 0.97 * lights.dark
	_env.ambient_light_energy *= 1.0 - 0.86 * lights.dark
	_ring.material_override.albedo_color = Color(Color.WHITE.lerp(lights.color, 0.7 * lights.amt), 0.95)

func _water_fx(dt: float, rad: float) -> void:
	_water_t -= dt
	if _water_t > 0: return
	_water_t = 0.05
	var p: Plant = near(cursor, rad).pick_random()
	if p and p.g < 1.0 and _bits.size() < MAX_BITS:
		_bits.append({"p": p.pos + Vector3(randf_range(-0.3, 0.3), 1.3, randf_range(-0.3, 0.3)), "v": Vector3(0, -2, 0), "c": Color("6cc4f5"), "s": 0.09, "t": 0.4, "a": 0.0, "kind": "bit"})

func aim(screen: Vector2) -> void:
	var o := cam.project_ray_origin(screen)
	var n := cam.project_ray_normal(screen)
	var p := o - n * (o.y / n.y)
	cursor = Vector3(clampf(p.x, 0, bounds.x), 0, clampf(p.z, 0, bounds.y))

func _inst(mesh: Mesh, pos := Vector3.ZERO, parent: Node3D = self) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = pos
	parent.add_child(m)
	return m

func _fx_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _build_world() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color("74ad46")
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_energy = 0.55
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_env.ssao_enabled = true
	_env.ssao_intensity = 1.5
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.shadow_opacity = 0.75
	_sun.directional_shadow_max_distance = 100
	add_child(_sun)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = _cam_size
	cam.far = 120
	add_child(cam)
	trip = Trip.new()
	add_child(trip)
	lights = LightShow.new()
	lights.farm = self
	add_child(lights)
	cam.position = Vector3(26, 28.5, 26)
	cam.look_at(Vector3(2, 0, 2))

	for d in S.DRUGS: _meshes[d] = Models.herb(d)
	for c in S.CROPS:
		for s in 3: _meshes["%s%d" % [c, s]] = Models.plant(c, s)
	_meshes["truck"] = Models.love_mobile()
	_meshes["soil"] = Models.soil(S.ROWS)
	_meshes["sale"] = Models.for_sale()
	_inst(Models.scenery())
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for kind in 15:  # Bäume, Büsche und Blumen: wo Felder hinkommen, werden sie gerodet
		var wood := MultiMesh.new()
		wood.transform_format = MultiMesh.TRANSFORM_3D
		wood.mesh = Models.tree(kind)
		wood.instance_count = 28
		var spots := []
		while spots.size() < 28:
			var p := Vector3(rng.randf_range(-28, 64), 0, rng.randf_range(-28, 52))
			if (p.x > -10.8 and p.x < 14 and p.z > -11.8 and p.z < 12.5) or absf(p.z + 2.9) < 2.6 or (absf(p.x + 3) < 2.2 and p.z > -3): continue
			spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p))
		_woods.append([wood, spots])
		var wi := MultiMeshInstance3D.new()
		wi.multimesh = wood
		wi.custom_aabb = AABB(Vector3(-30, -1, -30), Vector3(96, 8, 84))
		add_child(wi)
	_rotor = _inst(Models.windmill_rotor(), Vector3(-6.4, 5.15, -7.8))
	_dancers = Dancers.new()
	add_child(_dancers)
	rave = Rave.new()
	rave.dancers = _dancers
	add_child(rave)

	var tor := TorusMesh.new()
	tor.inner_radius = 0.94
	tor.outer_radius = 1.0
	tor.rings = 48
	_ring_mesh.inner_radius = 0.82
	_ring_mesh.outer_radius = 1.0
	_ring = _inst(tor)
	var rm := _fx_mat(Color(1, 1, 1, 0.95))
	rm.no_depth_test = true
	_ring.material_override = rm
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var disc := CylinderMesh.new()
	disc.top_radius = 1
	disc.bottom_radius = 1
	disc.height = 0.01
	var dn := _inst(disc, Vector3.ZERO, _ring)
	dn.material_override = _fx_mat(Color(1, 1, 0.8, 0.13))
	dn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sickle = _inst(Models.sickle())
	_sickle.scale = Vector3.ONE * 1.5
	for i in 2:
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.albedo_color = Color(0.35, 1.0, 0.88, 0.75)
		for list in [[_ghosts, Models.sickle()], [_halos, tor]]:
			var n := _inst(list[1])
			n.material_override = gm
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.visible = false
			list[0].append(n)
	_flash = _fx_mat(Color(1, 1, 1, 0.5))
	_gold = _fx_mat(Color(1.0, 0.8, 0.1, 0.6))

	var bm := BoxMesh.new()
	bm.material = Kit.material()
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = bm
	_mm.instance_count = MAX_BITS
	_mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	mi.custom_aabb = AABB(Vector3(-30, -10, -30), Vector3(96, 60, 84))
	add_child(mi)

## Beete, Zaun und freie Bauplätze; nur neu bauen, wenn sich die Feldzahl ändert.
func _build_land(n: int) -> void:
	if n == _land_fields: return
	_land_fields = n
	if _land: _land.queue_free()
	_land = Node3D.new()
	add_child(_land)
	for i in FIELD_ORDER.size():
		var f: Vector2i = FIELD_ORDER[i]
		if i < n or i == n or (f.x * PITCH < bounds.x and f.y * PITCH < bounds.y):
			_inst(_meshes["soil" if i < n else "sale"], Vector3(f.x, 0, f.y) * PITCH, _land)
	_inst(Models.fence(-0.75, -0.75, bounds.x + 0.75, bounds.y + 0.75), Vector3.ZERO, _land)
	for w in _woods:
		var used := 0
		for t in w[1]:
			if t.origin.x > -5 and t.origin.x < maxf(20.5, bounds.x + 5.5) and t.origin.z > -5 and t.origin.z < maxf(14.5, bounds.y + 5.5): continue
			w[0].set_instance_transform(used, t)
			used += 1
		w[0].visible_instance_count = used
	_cam_goal = Vector3(bounds.x / 2 - 0.9, 0, bounds.y / 2 - 0.9)
	_cam_size = 8.6 + 0.455 * (bounds.x + bounds.y)

func _burst(p: Vector3, c: Color, n: int, speed: float) -> void:
	for i in n:
		if _bits.size() >= MAX_BITS: return
		_bits.append({"p": p + Vector3(0, 0.4, 0), "v": Vector3(randf_range(-1, 1), randf_range(0.6, 1.8), randf_range(-1, 1)) * speed * 0.6,
			"c": c.lightened(randf() * 0.25), "s": randf_range(0.06, 0.15), "t": randf_range(0.4, 0.8), "a": randf() * 6, "kind": "bit"})

func _loot(p: Vector3, c: Color) -> void:
	if _bits.size() >= MAX_BITS: return
	_bits.append({"p": p + Vector3(0, 0.5, 0), "v": Vector3(randf_range(-1.5, 1.5), randf_range(4, 6), randf_range(-1.5, 1.5)), "to": SHOP,
		"c": c, "s": 0.24, "t": 1.0, "a": randf() * 6, "kind": "loot"})

func _update_bits(dt: float) -> void:
	var keep := []
	for b in _bits:
		b.t -= dt
		b.a += dt * 9
		if b.kind == "bee" or (b.kind == "loot" and b.t < 0.6):
			var to: Vector3 = b.to - b.p
			if to.length() < 0.4: continue
			b.p += to.normalized() * minf(to.length(), dt * (9.0 + maxf(0, 0.6 - b.t) * 30.0))
		else:
			b.v.y -= 13.0 * dt
			b.p += b.v * dt
			if b.p.y < 0.15:
				b.p.y = 0.15
				b.v = Vector3(b.v.x * 0.5, -b.v.y * 0.4, b.v.z * 0.5)
		if b.kind != "bit" or b.t > 0.0: keep.append(b)
	_bits = keep
	var axis := Vector3(0.6, 0.7, 0.39).normalized()
	var n := mini(_bits.size(), MAX_BITS)
	_mm.visible_instance_count = n
	for i in n:
		var b: Dictionary = _bits[i]
		var sc: float = b.s * (clampf(b.t * 4.0, 0.05, 1.0) if b.kind == "bit" else 1.0)
		_mm.set_instance_transform(i, Transform3D(Basis(axis, b.a).scaled(Vector3.ONE * sc), b.p))
		_mm.set_instance_color(i, b.c)

func _shock(p: Vector3, rad: float, dur := 0.4, c := Color("f4ffe0")) -> void:
	if _rings.size() >= 24 and rad < 10.0: return
	var m := _fx_mat(c)
	var n := _inst(_ring_mesh, p + Vector3.UP * 0.4)
	n.material_override = m
	_rings.append({"node": n, "mat": m, "t": 0.0, "r": rad, "dur": dur, "alpha": c.a})
