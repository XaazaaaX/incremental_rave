extends Node
## Bildschirme und Spielfluss: Titel -> Erntetag -> Hofladen -> Skilltree -> nächster Tag

const Farm := preload("res://scripts/farm.gd")
const TreeView := preload("res://scripts/tree.gd")
const Look := preload("res://scripts/look.gd")
const WEEK := ["Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag", "Sonntag"]

var farm: Node3D
var ui: Control
var tree: Control
var screens := {}
var screen := ""
var paused := false
var bot := false
var report := {}
var _floats: Array = []
var _bot_at := Vector3.ZERO
var _fx: Control
var _hud: Control
var _bill: Control
var _bill_t := 0.0
var _bill_lines := 0
var _sliders: Array = []
var _reset_btn: Button
var _free_btn: Button
var _after_btn: Button
var _sub: Label
var _hint: Label
var _mute_btns: Array = []
var _style_btns: Array = []
var _show_btns: Array = []
var _old_best := 0

func _ready() -> void:
	var mode := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sim") or a in ["--shots", "--input", "--audio", "--trip"]: mode = a
	if mode != "": S.path = "user://test%s.json" % mode.replace("=", "").replace("-", "_")
	else: S.load_game()
	if mode != "": S.muted = true
	if "--lofi" in OS.get_cmdline_user_args(): S.music_style = "lofi"
	if "--after" in OS.get_cmdline_user_args(): S.set_mode("after")
	Music.set_style(S.music_style)
	Music.apply_volume()
	if mode.begins_with("--sim"):
		load("res://scripts/devtest.gd").new().sim(self, int(mode.get_slice("=", 1)))
		return
	farm = Farm.new()
	add_child(farm)
	farm.finished.connect(_on_finished)
	farm.floater.connect(_add_float)
	_build_ui()
	show_screen("title")
	if mode == "--shots": load("res://scripts/devtest.gd").new().shots(self)
	if mode == "--trip": load("res://scripts/devtest.gd").new().trip_shots(self)
	if mode == "--audio": load("res://scripts/devtest.gd").new().audio_test(self)
	if mode == "--input": load("res://scripts/devtest.gd").new().input_test(self)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and screen == "play" and not bot: set_paused(true)

func _process(dt: float) -> void:
	if ui == null: return
	if screen == "play" and not paused:
		if bot:
			if Engine.get_process_frames() % 24 == 0: _bot_at = bot_target(farm)
			farm.cursor = farm.cursor.move_toward(_bot_at, dt * 9)
		else: farm.aim(get_viewport().get_mouse_position())
		Music.knob = clampf(farm.cam.unproject_position(farm.cursor).x / ui.size.x * 1.6 - 0.3, 0.0, 1.0)
		farm.tick(minf(dt, 0.1))
	if not paused:
		for f in _floats: f.a += dt * 1.3
		_floats = _floats.filter(func(f): return f.a < 1.0)
	Music.squeeze = screen == "play" and not paused and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	_bill_t += dt
	_fx.queue_redraw()
	_hud.queue_redraw()
	if screen == "end":
		_bill.queue_redraw()
		if _bill_lines < report.lines.size() and _bill_t > 0.75 + _bill_lines * 0.15:
			_bill_lines += 1
			Sfx.play_styled("coin", -14)

## Zielsuche für die automatischen Tests.
static func bot_target(m) -> Vector3:
	var best: Vector3 = m.cursor
	var bs := -INF
	var ripe: Array = m.plants.filter(func(p): return p.g >= 1.0)
	var power: float = S.stat("power") * S.stat("power_mult")
	for p in ripe:
		var s := 0.0
		for q in m.near(p.pos, S.stat("radius")):
			if q.g >= 1.0: s += S.CROP[q.crop].price / ceilf(q.hp / power)
		s /= 1.0 + p.pos.distance_to(m.cursor) * 0.2
		if s > bs:
			bs = s
			best = p.pos
	return best

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo: return
	match e.keycode:
		KEY_ESCAPE:
			if screen == "play": set_paused(not paused)
			elif screen in ["tree", "end"]: show_screen("title")
		KEY_SPACE, KEY_ENTER:
			if screen == "play" and paused: set_paused(false)
			elif screen == "play": farm.try_drop()
			elif screen == "end": show_screen("tree")
			elif screen in ["tree", "title"]: start()
		KEY_M: toggle_mute()
		KEY_F11:
			var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)

func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and screen == "play" and not paused: farm.try_drop()

func start() -> void:
	set_paused(false)
	_floats.clear()
	_old_best = S.best_combo
	farm.start_round()
	show_screen("play")

func set_paused(p: bool) -> void:
	paused = p
	farm.frozen = p
	screens.pause.visible = p
	_update_mood()

func toggle_mute() -> void:
	S.muted = not S.muted
	S.save_game()
	Music.apply_volume()
	for b in _mute_btns: b.text = _mute_text()

func toggle_style() -> void:
	S.music_style = "lofi" if Music.style == "techno" else "techno"
	Music.set_style(S.music_style)
	S.save_game()
	for b in _style_btns: b.text = _style_text()

func toggle_show() -> void:
	S.flashes = not S.flashes
	S.save_game()
	for b in _show_btns: b.text = _show_text()

func _show_text() -> String:
	return "Lichtshow: an" if S.flashes else "Lichtshow: aus"

func _style_text() -> String:
	return "Musikstil: " + Music.STYLES[Music.style].n

func _mute_text() -> String:
	return "Ton: aus" if S.muted else "Ton: an"

func show_screen(id: String) -> void:
	screen = id
	for k in screens: screens[k].visible = k == id
	_update_mood()
	_reset_btn.text = "Neues Spiel"
	_free_btn.text = "Freier Modus: an" if S.free_mode else "Freier Modus: aus"
	_after_btn.text = "Afterhour: an" if S.after_mode else "Afterhour: aus"
	_sub.text = "Afterhour: Auf dem Feld wächst ganz besonderes Kraut" if S.after_mode else "Vom kleinen Acker zum Traumhof"
	_hint.text = ("Freier Modus  ·  Linksklick: Stufe rauf   ·   Rechtsklick: Stufe runter" if S.free_mode else "Klicken: kaufen") + "   ·   Ziehen: verschieben   ·   Mausrad: zoomen"

func _update_mood() -> void:
	Music.mood = "pause" if paused else {"play": "play", "end": "shop", "tree": "shop"}.get(screen, "menu")

func _toggle_after() -> void:
	S.set_mode("" if S.after_mode else "after")
	farm.prepare()
	show_screen("title")

func _toggle_free() -> void:
	S.set_free_mode(not S.free_mode)
	farm.prepare()
	show_screen("title")

func _add_float(p: Vector3, t: String, c: Color, s: int) -> void:
	if _floats.size() < 90: _floats.append({"p": p, "t": t, "c": c, "s": s, "a": 0.0})

func _on_finished() -> void:
	report = S.finish_day(farm.gained)
	report.combo = farm.best_today
	report.record = farm.best_today > _old_best and _old_best > 0
	_bill_t = 0.0
	_bill_lines = 0
	_bill.custom_minimum_size.y = report.lines.size() * 40 + 250
	Sfx.play_styled("end", -8)
	show_screen("end")

func _bought(id: String) -> void:
	if S.UP[id].fx.keys().any(func(f): return f in ["fields", "carrot", "straw", "corn", "pumpkin"]): farm.prepare()
	if id == "dream" and not S.free_mode:
		Sfx.play("win", -5)
		show_screen("win")

func _abort() -> void:
	set_paused(false)
	farm.stop()
	show_screen("title")

func _reset() -> void:
	if _reset_btn.text == "Neues Spiel":
		_reset_btn.text = "Wirklich alles löschen?"
		return
	S.reset()
	S.save_game()
	farm.prepare()
	_reset_btn.text = "Neues Spiel"

# ---------- Gezeichnete Anzeigen ----------

func _draw_hud() -> void:
	if screen == "title" or screen == "win": return
	# Hofstufe und Geld
	var info := S.level_info()
	var money := "%s" % S.fmt(S.money)
	var date: String = "Tag %d, %s" % [S.day, WEEK[(S.day - 1) % 7]]
	var w := maxf(Look.width(date, 17) + 70, Look.width(money, 28) + 110)
	Look.panel(_hud, Rect2(62, 22, w, 72), Look.CREAM, 20)
	Look.icon(_hud, "coin", Vector2(122, 46), 14)
	Look.text(_hud, Vector2(144, 56), money, 28, Look.BROWN)
	Look.text(_hud, Vector2(110, 83), date, 17, Look.SOFT)
	_hud.draw_circle(Vector2(60, 58), 42, Color("c98518"))
	_hud.draw_circle(Vector2(60, 58), 37, Look.CREAM)
	_hud.draw_arc(Vector2(60, 58), 39.5, -PI / 2, -PI / 2 + TAU * info[1], 40, Color("ffd75a"), 6, true)
	Look.text(_hud, Vector2(60, 69), str(info[0]), 32, Look.BROWN, 0.5)
	if screen != "play": return
	# Tageslauf
	var vw := _hud.size.x
	var frac := clampf(farm.time_left / maxf(farm.time_total, farm.time_left), 0, 1)
	var bar := Rect2(vw / 2 - 220, 30, 440, 34)
	Look.panel(_hud, bar.grow(6), Look.CREAM, 22)
	Look.panel(_hud, bar, Color("e2d2a8"), 16, Color.TRANSPARENT, 0, false)
	var fill := Color("f5b52e") if farm.time_left > 5 else Color("ee6a3a")
	Look.panel(_hud, Rect2(bar.position, Vector2(maxf(34, bar.size.x * frac), 34)), fill, 16, Color.TRANSPARENT, 0, false)
	Look.icon(_hud, "sun", bar.position + Vector2(maxf(34, bar.size.x * frac) - 4, 17), 25)
	Look.text(_hud, bar.get_center() + Vector2(0, 8), ("%.1f s" % farm.time_left).replace(".", ","), 22, Look.BROWN, 0.5)
	_draw_party(vw)
	if S.after_mode: _draw_rush()
	# Ernte von heute
	var y := 116.0
	for c in S.CROPS:
		if farm.gained[c] == 0: continue
		var s := S.fmt(farm.gained[c])
		Look.panel(_hud, Rect2(22, y, Look.width(s, 24) + 68, 42), Look.CREAM, 14)
		Look.icon(_hud, c, Vector2(46, y + 21), 15)
		Look.text(_hud, Vector2(70, y + 30), s, 24, Look.BROWN)
		y += 50
	# Auftrag
	var ct: Dictionary = S.contract
	var have: int = farm.gained[ct.crop]
	var ok: bool = have >= ct.amount
	var r := Rect2(vw - 302, 22, 280, 104)
	Look.panel(_hud, r, Look.CREAM, 18)
	Look.text(_hud, r.position + Vector2(18, 30), "Auftrag", 20, Look.BROWN)
	Look.text(_hud, r.position + Vector2(262, 30), "+" + S.fmt(ct.reward), 20, Color("c07a12"), 1.0)
	Look.icon(_hud, ct.crop, r.position + Vector2(34, 62), 15)
	Look.text(_hud, r.position + Vector2(58, 70), "Erfüllt!" if ok else "%s / %s %s" % [S.fmt(have), S.fmt(ct.amount), S.CROP[ct.crop].n], 20, Color("3f8a24") if ok else Look.BROWN)
	Look.panel(_hud, Rect2(r.position + Vector2(18, 82), Vector2(244, 10)), Color("e2d2a8"), 5, Color.TRANSPARENT, 0, false)
	Look.panel(_hud, Rect2(r.position + Vector2(18, 82), Vector2(maxf(10, 244 * minf(1, float(have) / ct.amount)), 10)), Look.GREEN, 5, Color.TRANSPARENT, 0, false)

## Serie des Tages und was morgen neu auf dem Rave ist.
func _draw_bill_extra(w: float, y: float) -> void:
	var line := "Beste Serie: x%d" % report.combo
	if report.record: line += "   NEUER REKORD!"
	Look.text(_bill, Vector2(w / 2, y + 120), line, 22, Color("d0189f") if report.record else Look.BROWN, 0.5)
	if report.news.is_empty(): return
	Look.panel(_bill, Rect2(-6, y + 138, w + 12, 70), Color("17142a"), 16)
	Look.text(_bill, Vector2(w / 2, y + 168), ("Afterhour-Tipp: " if S.after_mode else "Morgen neu: ") + report.news[0], 23, Color("ff6be4").lerp(Color.WHITE, 0.4 * Music.pulse()), 0.5)
	Look.text(_bill, Vector2(w / 2, y + 194), report.news[1], 17, Color("cfe9ff"), 0.5)

## Schilder über den Rauschpflanzen, damit man sie auch auf 24 Feldern findet oder ihnen ausweicht.
func _draw_herbs() -> void:
	for p in farm.herbs:
		var ripe: bool = p.g >= 1.0
		var at: Vector2 = farm.cam.unproject_position(p.pos + Vector3.UP * 1.5) - Vector2(0, 22.0 + (6.0 * Music.pulse() if ripe else 0.0))
		var r := 23.0 if ripe else 15.0
		_fx.draw_colored_polygon(PackedVector2Array([at + Vector2(-8, r - 3), at + Vector2(8, r - 3), at + Vector2(0, r + 12)]), Color("17142a"))
		_fx.draw_circle(at, r, Color("17142a"))
		_fx.draw_arc(at, r, 0, TAU, 28, S.DRUGS[p.drug].col if ripe else Color("6b6880"), 3.0, true)
		Look.icon(_fx, p.drug, at, r * 0.6)

## Laufende Räusche und der Pegel: ist er voll, kommt der Kater.
func _draw_rush() -> void:
	var o := Vector2(22, _hud.size.y - 152)
	Look.panel(_hud, Rect2(o, Vector2(300, 130)), Color("17142a"), 18)
	var sick: bool = farm.kater > 0.0
	var i := 0
	for d in S.DRUGS:
		var c := o + Vector2(52 + i * 98, 42)
		var left: float = clampf(farm.high[d] / S.DRUGS[d].sec, 0.0, 1.0)
		_hud.draw_circle(c, 28, Color("2b2744"))
		if left > 0.0: _hud.draw_arc(c, 28, -PI / 2, -PI / 2 + TAU * left, 40, S.DRUGS[d].col, 6.0, true)
		Look.icon(_hud, d, c, 16)
		Look.text(_hud, c + Vector2(0, 46), S.DRUGS[d].d, 12, S.DRUGS[d].col if left > 0.0 else Color("8a86a6"), 0.5)
		i += 1
	var bar := Rect2(o + Vector2(82, 102), Vector2(200, 14))
	Look.text(_hud, o + Vector2(18, 115), "KATER" if sick else "PEGEL", 17, Color("ff5a4a") if sick else Color("e9e6ff"))
	Look.panel(_hud, bar, Color("2b2744"), 7, Color.TRANSPARENT, 0, false)
	var fill: float = farm.kater / 5.0 if sick else farm.dose
	var col := Color("9a97a8") if sick else Color("62c234").lerp(Color("ff3b22"), smoothstep(0.3, 0.75, farm.dose))
	if fill > 0.01: Look.panel(_hud, Rect2(bar.position, Vector2(maxf(14, bar.size.x * minf(1.0, fill)), 14)), col, 7, Color.TRANSPARENT, 0, false)
	_hud.draw_line(bar.position + Vector2(bar.size.x * farm.TOO_MUCH, -3), bar.position + Vector2(bar.size.x * farm.TOO_MUCH, 17), Color.WHITE, 2.0)  # ab hier haut dich die nächste um

## Beat-Energie, Ernteserie und Zurufe.
func _draw_party(vw: float) -> void:
	var neon: Color = farm.lights.color
	_draw_mixer(vw)
	if Music.phase() == 1:  # Countdown, je zwei Schläge
		var left: float = (Music.steps_to_drop() - Music.HOLE) / 8.0
		if left < 3.0: _big(str(1 + int(left)), Vector2(vw / 2, _hud.size.y * 0.47), 300, 1.0 + 0.5 * pow(fposmod(left, 1.0), 4.0), Color.WHITE, 0.25 + 0.75 * fposmod(left, 1.0))
	if Music.phase() > 0: return
	if farm.combo >= 3:
		var size: float = 1.0 + 0.35 * farm.combo_pop
		var fade := clampf(farm._combo_t * 2.0, 0.0, 1.0)
		_big("x%d" % farm.combo, Vector2(vw / 2, _hud.size.y - 84), mini(76, 46 + farm.combo / 6), size, Color.WHITE.lerp(neon, 0.45), fade)
		_big("ERNTESERIE", Vector2(vw / 2, _hud.size.y - 24), 20, 1.0, Color.WHITE, fade)
	if farm.shout_t < 1.1:
		var t: float = farm.shout_t
		_big(farm.shout, Vector2(vw / 2, 225), 92 if farm.shout.length() < 12 else 70, 1.0 + 1.1 * pow(maxf(0.0, 1.0 - t * 7.0), 2.0) + 0.06 * Music.pulse(), neon.lerp(Color.WHITE, 0.35), clampf((1.1 - t) * 4.0, 0.0, 1.0), -0.05)

## Pegel am rechten Rand, gebaut wie ein Gerät im Rack: LED-Kette, Klebeband als Beschriftung,
## oben der Knopf für den Drop, unten das Poti für den Acid-Filter.
const TRACKS := [["KICK", "läuft immer"], ["BASS", "+15 % Kraft"], ["SYNTH", "+25 % Wachstum"], ["ACID", "+12 % Radius"]]
const LEDS := 40

func _draw_mixer(vw: float) -> void:
	var box := Rect2(vw - 106, 146, 84, 700)
	_hud.draw_rect(Rect2(box.position + Vector2(3, 5), box.size), Color(0, 0, 0, 0.35))
	_hud.draw_rect(box, Color("262624"))
	_hud.draw_rect(box, Color("0e0e0d"), false, 2.0)
	_hud.draw_line(box.position + Vector2(2, 2), box.position + Vector2(82, 2), Color("4a4a46"), 1.0)
	for c in [Vector2(9, 9), Vector2(75, 9), Vector2(9, 691), Vector2(75, 691)]:
		_hud.draw_circle(box.position + c, 4.0, Color("8d8a80"))
		_hud.draw_line(box.position + c + Vector2(-2.5, -1.5), box.position + c + Vector2(2.5, 1.5), Color("33322f"), 1.5)
	var ph: int = Music.phase()
	# Knopf
	var ready: bool = farm.drop_ready()
	var armed: bool = Music.drop_step >= 0
	var at := box.position + Vector2(42, 58)
	var glow := 0.0
	if ready: glow = 0.45 + 0.55 * Music.pulse()
	_hud.draw_circle(at, 33, Color("0e0e0d"))
	_hud.draw_circle(at, 30, Color("9a978d"))
	_hud.draw_circle(at, 25, Color("3a0f0b"))
	_hud.draw_circle(at + Vector2(0, 2.0 if armed else -2.0), 23, Color("7a1d14").lerp(Color("ff3b22"), glow))
	_hud.draw_arc(at + Vector2(0, 2.0 if armed else -2.0), 17, PI * 1.15, PI * 1.6, 10, Color(1, 1, 1, 0.25 + 0.4 * glow), 3.0, true)
	# LED-Kette: Energie, dazu zuckt der Pegel mit der Musik
	var level: float = Music.energy
	if ph > 0: level = Music.steps_to_drop() / Music.BUILD if ph == 1 else 0.0
	elif Music.frenzy: level = farm.frenzy_steps / 64.0
	var beat: float = Music.pulse()
	var off: float = pow(1.0 - fposmod(Music.pos / (Music.STEP * 4.0) + 0.5, 1.0), 3.0)
	var top := box.position.y + 112
	for side in 2:
		var lit := level * LEDS
		if ph == 0: lit += (beat if side == 0 else off) * (2.5 + 2.0 * level) - 1.0
		for i in LEDS:
			var f := i / float(LEDS)
			var on := Color("62c234") if f < 0.4 else (Color("f3b21b") if f < 0.7 else Color("ea3b24"))
			_hud.draw_rect(Rect2(box.position.x + 14 + side * 30, top + (LEDS - 1 - i) * 12.0, 26, 9), on if i < lit else on.darkened(0.78))
	# Beschriftung auf Klebeband, jeweils auf der Höhe, ab der die Spur läuft
	for i in 4:
		var y: float = top + LEDS * 12.0 * (1.0 - Music.LEVELS[i]) - (14.0 if i == 0 else 0.0)
		var open: bool = S.rave_day() >= Music.LAYER_DAY[i]
		_hud.draw_line(Vector2(box.position.x + 4, y), Vector2(box.position.x + 80, y), Color("d9d4c3"), 1.5)
		_tape(Vector2(box.position.x - 55, y), TRACKS[i][0], TRACKS[i][1] if open else "ab Tag %d" % Music.LAYER_DAY[i], [-0.03, 0.025, -0.015, 0.035][i], Music.layer(i) and ph == 0)
	var word := "voll machen"
	if not S.rave("drop"): word = "ab Tag 3"
	elif ready: word = "KLICKEN!"
	elif armed: word = "festhalten"
	elif Music.frenzy: word = "+50 % Kraft"
	_tape(Vector2(box.position.x - 51, at.y), "DROP", word, 0.02, ready or armed or Music.frenzy)
	# Poti: folgt der Maus
	var k := box.position + Vector2(42, 644)
	var dir := Vector2.from_angle(PI * 0.75 + Music.knob * PI * 1.5)
	for i in 11: _hud.draw_line(k + Vector2.from_angle(PI * 0.75 + i * PI * 0.15) * 25, k + Vector2.from_angle(PI * 0.75 + i * PI * 0.15) * 29, Color("b9b4a4"), 1.5, true)
	_hud.draw_circle(k, 21, Color("0e0e0d"))
	_hud.draw_circle(k, 18, Color("3d3c39"))
	_hud.draw_line(k + dir * 5, k + dir * 17, Color("f1ece0") if Music.layer(3) else Color("85827a"), 3.5, true)

func _tape(c: Vector2, big: String, small: String, tilt: float, on: bool) -> void:
	_hud.draw_set_transform(c, tilt)
	var w := 124.0
	var col := Color("efe6c8") if on else Color("a39d8b")
	var pts := PackedVector2Array([Vector2(-w / 2, -19)])
	for i in 5: pts.append(Vector2(w / 2 + (3 if i % 2 else 0), -19 + i * 9.5))  # gezackt abgerissen
	for i in 5: pts.append(Vector2(-w / 2 - (3 if i % 2 else 0), 19 - i * 9.5))
	_hud.draw_colored_polygon(pts, col)
	Look.text(_hud, Vector2(0, 0), big, 19, Color("1d1b18"), 0.5)
	Look.text(_hud, Vector2(0, 14), small, 13, Color("1d1b18") if on else Color("3b3933"), 0.5)
	_hud.draw_set_transform(Vector2.ZERO)

func _big(s: String, at: Vector2, fs: int, zoom: float, c: Color, alpha: float, tilt := 0.0) -> void:
	_hud.draw_set_transform(at, tilt, Vector2.ONE * zoom)
	var p := Vector2(-Look.width(s, fs) / 2, fs * 0.35)
	_hud.draw_string_outline(Look.font(), p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(8, fs / 5), Color(0.08, 0.04, 0.16, alpha))
	_hud.draw_string(Look.font(), p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(c, alpha))
	_hud.draw_set_transform(Vector2.ZERO)

## Abrechnung im Hofladen, die Zeilen erscheinen nacheinander.
func _draw_bill() -> void:
	if report.is_empty(): return
	var w := _bill.size.x
	var y := 0.0
	var i := 0
	for l in report.lines:
		if _bill_t < i * 0.15: return
		Look.icon(_bill, l.crop, Vector2(20, y + 18), 15)
		Look.text(_bill, Vector2(46, y + 26), "%s × %s" % [S.fmt(l.count), S.CROP[l.crop].n], 22, Look.BROWN)
		Look.text(_bill, Vector2(w - 34, y + 26), S.fmt(l.sum), 22, Look.BROWN, 1.0)
		Look.icon(_bill, "coin", Vector2(w - 14, y + 18), 11)
		y += 40
		i += 1
	if _bill_t < i * 0.15: return
	Look.text(_bill, Vector2(4, y + 26), "Auftrag erfüllt!" if report.done else "Auftrag verpasst (%s %s)" % [S.fmt(report.contract.amount), S.CROP[report.contract.crop].n], 20, Color("3f8a24") if report.done else Look.SOFT)
	if report.done: Look.text(_bill, Vector2(w - 34, y + 26), "+" + S.fmt(report.contract.reward), 22, Color("3f8a24"), 1.0)
	y += 40
	_bill.draw_line(Vector2(0, y + 4), Vector2(w, y + 4), Look.CREAM2, 3)
	var count := clampf((_bill_t - i * 0.15) / 0.6, 0, 1)
	Look.text(_bill, Vector2(4, y + 48), "Einnahmen", 28, Look.BROWN)
	Look.text(_bill, Vector2(w - 44, y + 48), S.fmt(report.total * count), 34, Color("c07a12"), 1.0)
	Look.icon(_bill, "coin", Vector2(w - 18, y + 36), 16)
	_draw_bill_extra(w, y)
	if report.new_level > report.level:
		Look.text(_bill, Vector2(w / 2, y + 88), "Hofstufe %d erreicht!  Verkaufspreise +%d %%" % [report.new_level, int(S.LEVEL_BONUS * 100) * (report.new_level - report.level)], 20, Color("3f8a24"), 0.5)

func _draw_floats() -> void:
	if screen == "play": _draw_herbs()
	for f in _floats:
		var p: Vector2 = farm.cam.unproject_position(f.p) - Vector2(14, f.a * 60)
		var c: Color = f.c
		c.a = 1.0 - f.a * f.a
		_fx.draw_set_transform(p, 0.0, Vector2.ONE * (1.0 + 0.9 * pow(maxf(0.0, 1.0 - f.a * 6.0), 2.0)))
		_fx.draw_string_outline(Look.font(), Vector2.ZERO, f.t, HORIZONTAL_ALIGNMENT_LEFT, -1, f.s, 8, Color(0.3, 0.18, 0.08, c.a))
		_fx.draw_string(Look.font(), Vector2.ZERO, f.t, HORIZONTAL_ALIGNMENT_LEFT, -1, f.s, c)
	_fx.draw_set_transform(Vector2.ZERO)

# ---------- Oberfläche ----------

func _style(c: Color, edge := Color.TRANSPARENT, pad := Vector2(30, 11)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(16)
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	if edge.a > 0:
		s.border_color = edge
		s.border_width_bottom = 5
	return s

func _theme() -> Theme:
	var t := Theme.new()
	t.default_font = Look.font()
	t.default_font_size = 23
	for v in [["Button", Look.GREEN, Color.WHITE], ["Soft", Look.CREAM2, Look.BROWN]]:
		var n: String = v[0]
		if n != "Button": t.set_type_variation(n, "Button")
		t.set_stylebox("normal", n, _style(v[1], v[1].darkened(0.2)))
		t.set_stylebox("hover", n, _style(v[1].lightened(0.12), v[1].darkened(0.15)))
		t.set_stylebox("pressed", n, _style(v[1].darkened(0.1), v[1].darkened(0.25)))
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: t.set_color(c, n, v[2])
	for v in [["slider", Color("e2d2a8")], ["grabber_area", Look.GREEN], ["grabber_area_highlight", Look.GREEN]]:
		var sl := _style(v[1], Color.TRANSPARENT, Vector2(6, 6))
		sl.set_corner_radius_all(6)
		t.set_stylebox(v[0], "HSlider", sl)
	var knob := GradientTexture2D.new()
	knob.width = 26
	knob.height = 26
	knob.fill = GradientTexture2D.FILL_RADIAL
	knob.fill_from = Vector2(0.5, 0.5)
	knob.fill_to = Vector2(0.5, 0.0)
	knob.gradient = Gradient.new()
	knob.gradient.offsets = PackedFloat32Array([0.0, 0.9, 1.0])
	knob.gradient.colors = PackedColorArray([Color("3f8a24"), Color("3f8a24"), Color("3f8a2400")])
	for n in ["grabber", "grabber_highlight"]: t.set_icon(n, "HSlider", knob)
	var p := _style(Look.CREAM, Color.TRANSPARENT, Vector2(32, 28))
	p.set_corner_radius_all(26)
	p.shadow_size = 14
	p.shadow_color = Color(0.15, 0.1, 0.05, 0.3)
	t.set_stylebox("panel", "PanelContainer", p)
	return t

func _full(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _layer(parent: Control, painter := Callable()) -> Control:
	var c := Control.new()
	parent.add_child(c)
	_full(c)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if painter.is_valid(): c.draw.connect(painter)
	return c

func _screen(id: String) -> Control:
	screens[id] = _layer(ui)
	return screens[id]

func _panel(parent: Control, dim := 0.35) -> VBoxContainer:
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.2, 0.08, dim)
	parent.add_child(bg)
	_full(bg)
	var cc := CenterContainer.new()
	parent.add_child(cc)
	_full(cc)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(500, 0)
	cc.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 13)
	p.add_child(v)
	return v

func _label(parent: Node, text: String, fs: int, col := Look.BROWN) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l

func _button(parent: Node, text: String, f: Callable, soft := false) -> Button:
	var b := Button.new()
	b.text = text
	if soft: b.theme_type_variation = "Soft"
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(f)
	parent.add_child(b)
	return b

## Zwei Regler und ein Knopf; sie stehen im Titel und in der Pause und bleiben im Gleichstand.
func _sound_controls(parent: Node) -> void:
	for v in [["Musik", "vol_music"], ["Geräusche", "vol_sfx"]]:
		var row := HBoxContainer.new()
		parent.add_child(row)
		var l := _label(row, v[0], 21)
		l.custom_minimum_size.x = 130
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var s := HSlider.new()
		s.max_value = 1.0
		s.step = 0.05
		s.value = S.get(v[1])
		s.focus_mode = Control.FOCUS_NONE
		s.scrollable = false
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.set_meta("key", v[1])
		s.value_changed.connect(_volume_changed.bind(v[1]))
		s.drag_ended.connect(func(_c):
			if v[1] == "vol_sfx": Sfx.play_styled("gold", -9)
			S.save_game())
		row.add_child(s)
		_sliders.append(s)
	_style_btns.append(_button(parent, _style_text(), toggle_style, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	_mute_btns.append(_button(row, _mute_text(), toggle_mute, true))
	_show_btns.append(_button(row, _show_text(), toggle_show, true))
	for b in row.get_children():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x = 0
	_label(parent, "Die Lichtshow enthält Lichtblitze (nur bei Techno).", 16, Look.SOFT)

func _volume_changed(value: float, key: String) -> void:
	S.set(key, value)
	Music.apply_volume()
	for s in _sliders:
		if s.get_meta("key") == key: s.set_value_no_signal(value)

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.theme = _theme()
	layer.add_child(ui)
	_full(ui)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx = _layer(ui, _draw_floats)
	_screen("play")

	var t := _panel(_screen("title"), 0.12)
	_label(t, "Ernteglück", 70, Color("4d9a2a"))
	_sub = _label(t, "Vom kleinen Acker zum Traumhof", 22, Look.SOFT)
	_button(t, "Erntetag beginnen", start)
	_button(t, "Skilltree", func(): show_screen("tree"))
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 12)
	t.add_child(modes)
	_free_btn = _button(modes, "", _toggle_free, true)
	_after_btn = _button(modes, "", _toggle_after, true)
	for b in modes.get_children(): b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sound_controls(t)
	_reset_btn = _button(t, "Neues Spiel", _reset, true)
	_button(t, "Beenden", func(): get_tree().quit(), true)

	var e := _panel(_screen("end"))
	_label(e, "Feierabend im Hofladen", 36, Color("4d9a2a"))
	_bill = Control.new()
	_bill.draw.connect(_draw_bill)
	e.add_child(_bill)
	_button(e, "Hof verbessern", func(): show_screen("tree"))
	_button(e, "Gleich weiter ernten", start, true)

	var tr := _screen("tree")
	var bg := ColorRect.new()
	bg.color = Color("3f5637e8")
	tr.add_child(bg)
	_full(bg)
	tree = TreeView.new()
	tr.add_child(tree)
	_full(tree)
	tree.bought.connect(_bought)
	_hint = _label(tr, "", 18, Color("d5e2c4"))
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.offset_left = 24
	_hint.offset_top = -50
	_hint.offset_bottom = -24
	var go := _button(tr, "Nächster Erntetag  ›", start)
	go.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	go.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	go.grow_vertical = Control.GROW_DIRECTION_BEGIN
	go.offset_left = -28
	go.offset_right = -28
	go.offset_top = -28
	go.offset_bottom = -28

	var w := _panel(_screen("win"), 0.4)
	_label(w, "Dein Traumhof!", 50, Color("4d9a2a"))
	_label(w, "Aus einem kleinen Acker ist ein Vermögen geworden.\nDu kannst mit noch besseren Preisen weiterspielen.", 22, Look.SOFT)
	_button(w, "Weiterspielen", func(): show_screen("tree"))

	_hud = _layer(ui, _draw_hud)
	var p := _panel(_screen("pause"), 0.5)
	_label(p, "Pause", 46, Color("4d9a2a"))
	_button(p, "Weiter", func(): set_paused(false))
	_sound_controls(p)
	_label(p, "Abbrechen verwirft die Ernte von heute.", 18, Look.SOFT)
	_button(p, "Tag abbrechen", _abort, true)
