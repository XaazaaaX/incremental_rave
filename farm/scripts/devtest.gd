extends RefCounted
## Nur für die Entwicklung, jeweils mit eigenem Test-Spielstand:
## "-- --sim=1" spielt ohne Grafik durch, "-- --shots" macht Bilder, "-- --input" prüft die Bedienung.

func sim(main: Node, run: int) -> void:
	var M = load("res://scripts/main.gd")
	var ms := Time.get_ticks_msec()
	S.muted = true
	seed(run)
	S.reset()
	var m = load("res://scripts/farm.gd").new()
	m.visuals = false
	main.add_child(m)
	var total := 0.0
	var dry := 0
	var contracts := 0
	while not S.won and S.day < 150 and Time.get_ticks_msec() - ms < 50000:
		m.start_round()
		var n := 0
		var target := Vector3.ZERO
		while m.running:
			if n % 12 == 0: target = M.bot_target(m)
			m.cursor = m.cursor.move_toward(target, 9.0 / 30)
			m.tick(1.0 / 30)
			n += 1
		var rep: Dictionary = S.finish_day(m.gained)
		if rep.done: contracts += 1
		total += n / 30.0 + 12.0
		var buys := 0
		while true:
			var best := ""
			for id in S.UP:
				if S.affordable(id) and (best == "" or S.cost(id) < S.cost(best) or id == "dream"): best = id
				if best == "dream": break
			if best == "": break
			S.buy(best)
			buys += 1
		if buys == 0: dry += 1
		if run == 1 and (S.day % 4 == 0 or S.won):
			print("Tag %d %.0f min ernte=%s geld=+%s zeit=%.0f s felder=%d stufen=%d hof=%d" % [rep.day, total / 60, str(m.gained.values()), S.fmt(rep.total), n / 30.0, S.stat("fields"), S.lv.values().reduce(func(a, b): return a + b), rep.new_level])
	print("Lauf %d: gewonnen=%s Tage=%d Minuten=%.0f ohne Kauf=%d Auftraege=%d Upgrades=%d" % [run, S.won, S.day - 1, total / 60, dry, contracts, S.UP.size()])
	S.save_game()
	var snap := func(): return [S.money, S.lv.duplicate(), S.day, S.xp, S.last.duplicate(), S.contract.duplicate(), S.won]
	var before: Array = snap.call()
	S.reset()
	S.load_game()
	print("Speichertest: %s, Dauer %d ms" % ["OK" if before == snap.call() else "FEHLER", Time.get_ticks_msec() - ms])
	main.get_tree().quit()

func _wait(main: Node, t: float) -> void:
	await main.get_tree().create_timer(t).timeout

func _snap(main: Node, n: String) -> void:
	await RenderingServer.frame_post_draw
	main.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("user://%s.png" % n))

func shots(main: Node) -> void:
	main.set_meta("devtest", self)
	main.bot = true
	S.muted = true
	seed(4)
	await _wait(main, 1.2)
	await _snap(main, "1_titel")
	main.start()
	await _wait(main, 4.0)
	await _snap(main, "2_anfang")
	while main.farm._step % 4 != 2: await main.get_tree().process_frame
	await _snap(main, "2b_tanz")
	main.farm._yell("KRASS!")
	await _wait(main, 0.15)
	await _snap(main, "2c_zuruf")
	S.money = 1500
	for id in ["speed", "radius", "time", "price", "carrot", "power2"]: S.lv[id] = 3
	S.lv.merge({"power": 5, "grow": 4, "fields": 2, "straw": 2, "gust": 2}, true)
	S.recalc()
	S.day = 9
	main.start()
	await _wait(main, 6.0)
	await _snap(main, "3_mitte")
	main.farm.time_left = 0.01
	await _wait(main, 2.2)
	await _snap(main, "4_hofladen")
	main.show_screen("tree")
	await _wait(main, 0.3)
	main.tree.hover = "carrot"
	await _wait(main, 0.1)
	await _snap(main, "5_skilltree")
	for id in S.UP: S.lv[id] = S.UP[id].max
	S.lv.power4 = 1
	S.day = 40
	main.farm.auto_drop = true
	S.recalc()
	main.start()
	await _wait(main, 4.0)
	var worst := 0.0
	var frames := 0
	var t0 := Time.get_ticks_usec()
	var last := t0
	while Time.get_ticks_usec() - t0 < 4000000:
		await main.get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
		frames += 1
	print("FPS spaet: %.0f, laengster Frame %.1f ms, Pflanzen %d" % [frames / 4.0, worst, main.farm.plants.size()])
	await _snap(main, "6_spaet")
	main.farm.auto_drop = false
	for what in ["suck", "leave"]:
		var end := Time.get_ticks_msec() + 20000
		while not (main.farm.rave.ufo_do == what and main.farm.rave._ufo_t > (1.5 if what == "suck" else 0.1) and Music.drop_step < 0 and not Music.frenzy) and Time.get_ticks_msec() < end: await main.get_tree().process_frame
		await _snap(main, "10_ufo_" + what)
	main.farm.auto_drop = true
	main.farm.time_left = maxf(main.farm.time_left, 25.0)
	var until := Time.get_ticks_msec() + 14000
	while Music.drop_step < 0 and Time.get_ticks_msec() < until: await main.get_tree().process_frame
	while Music.drop_step >= 0 and Music.steps_to_drop() > 10.0: await main.get_tree().process_frame
	await _snap(main, "9_aufbau")
	while Music.drop_step >= 0 and Music.steps_to_drop() > 1.5: await main.get_tree().process_frame
	await _snap(main, "9_stille")
	worst = 0.0
	last = Time.get_ticks_usec()
	while not Music.frenzy and Time.get_ticks_msec() < until:
		await main.get_tree().process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - last) / 1000.0)
		last = Time.get_ticks_usec()
	for i in 15:
		await main.get_tree().process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - last) / 1000.0)
		last = Time.get_ticks_usec()
	print("Laengster Frame beim Einschlag: %.1f ms" % worst)
	await _snap(main, "9_drop")
	await _wait(main, 0.2)
	await _snap(main, "9_drop2")
	await _wait(main, 0.25)
	await _snap(main, "9_drop3")
	await _wait(main, 1.6)
	await _snap(main, "9_moshpit")
	for i in 3:  # direkt nach der Eins, also mitten im Blitz
		while main.farm._step % 16 != 0: await main.get_tree().process_frame
		await _wait(main, 0.04 + 0.06 * i)
		await _snap(main, "8_blitz%d" % i)
		await _wait(main, 0.3)
	main.farm.time_left = 2.0
	await _wait(main, 1.3)
	await _snap(main, "7_abend")
	main.get_tree().quit()

## Bilder vom Afterhour-Modus.
func trip_shots(main: Node) -> void:
	main.set_meta("devtest", self)
	main.bot = true
	S.muted = true
	S.set_mode("after")
	S.reset()
	main.show_screen("title")
	await _wait(main, 0.6)
	await _snap(main, "12_titel")
	for id in S.UP: S.lv[id] = mini(S.UP[id].max, 2)
	S.recalc()
	main.start()
	var farm = main.farm
	farm.time_left = 90.0
	farm.time_total = 90.0
	for i in 3:
		farm._herb_t = 0.0
		await _wait(main, 0.1)
	for i in 3: if i < farm.herbs.size(): farm.herbs[i].drug = S.DRUGS.keys()[i]
	for p in farm.herbs:
		p.stage = -1
		p.g = 1.0
		p.max_hp = 1e9
		p.hp = 1e9
	await _wait(main, 1.0)
	await _snap(main, "12_kraeuter")
	for set in [["peyote"], ["shroom"], ["coca"], ["shroom", "coca"], ["kater"]]:
		farm._sober()
		for d in set:
			if d == "kater": farm.kater = 5.0
			else: farm.high[d] = 8.0
		farm.dose = 0.34 * set.size()
		await _wait(main, 1.6)
		await _snap(main, "12_" + "_".join(set))
	main.get_tree().quit()

func _mouse(main: Node, p: Vector2, pressed: bool, btn := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.position = p
	e.global_position = p
	e.button_index = btn
	e.pressed = pressed
	main.get_viewport().push_input(e, true)

func _move(main: Node, p: Vector2, rel := Vector2.ZERO) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	e.relative = rel
	main.get_viewport().push_input(e, true)

func _click(main: Node, p: Vector2) -> void:
	_move(main, p)
	_mouse(main, p, true)
	_mouse(main, p, false)
	await _wait(main, 0.1)

func _key(main: Node, k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	main.get_viewport().push_input(e, true)
	await _wait(main, 0.1)

func _button_at(root: Node, text: String) -> Vector2:
	for b in root.find_children("*", "Button", true, false):
		if b.text.begins_with(text): return b.get_global_rect().get_center()
	return Vector2(-1, -1)

func _check(n: String, ok: bool) -> void:
	print("OK      " if ok else "FEHLER  ", n)

## Bedient das Spiel mit künstlichen Maus- und Tastenereignissen.
func input_test(main: Node) -> void:
	main.set_meta("devtest", self)
	main.bot = true
	S.muted = true
	await _wait(main, 0.5)
	await _click(main, _button_at(main.screens.title, "Skilltree"))
	_check("Titel -> Skilltree", main.screen == "tree")
	await _click(main, main.tree.node_pos("power"))
	_check("Kein Kauf ohne Geld", S.lv.power == 0)
	S.money = S.cost("power")
	await _click(main, main.tree.node_pos("power"))
	_check("Kauf per Klick", S.lv.power == 1 and S.money == 0)
	var c: Vector2 = main.tree.node_pos("speed")
	_mouse(main, c, true)
	_move(main, c + Vector2(60, 0), Vector2(60, 0))
	_mouse(main, c + Vector2(60, 0), false)
	_check("Ziehen verschiebt", main.tree.pan.x > 50)
	S.lv.grow = 1
	S.money = S.cost("fields")
	await _click(main, main.tree.node_pos("fields"))
	_check("Neues Feld: 50 Pflanzen", S.lv.fields == 1 and main.farm.plants.size() == 50)
	await _click(main, _button_at(main.screens.tree, "Nächster"))
	_check("Erntetag startet", main.screen == "play" and main.farm.running)
	await _wait(main, 1.5)
	var worst := 0.0
	for p in [Vector3(1, 0, 1), Vector3(10, 0, 4), Vector3(5, 0, 0)]:
		main.farm.aim(main.farm.cam.unproject_position(p))
		worst = maxf(worst, main.farm.cursor.distance_to(p))
	_check("Zielen trifft den Boden (Abweichung %.3f)" % worst, worst < 0.05)
	await _wait(main, 2.0)
	_check("Es wird geerntet (%d)" % main.farm.harvested, main.farm.harvested > 0)
	_check("Ernte hebt die Beat-Energie (%.2f)" % Music.energy, Music.energy > 0.3)
	_check("Ernteserie zaehlt (%d)" % main.farm.combo, main.farm.combo > 0)
	S.day = 4
	Music.energy = 1.0
	_mouse(main, Vector2(800, 500), true)
	_check("Klick zuendet den Drop", Music.drop_step >= 0)
	_check("Der ganze Aufbau passt hinein (%.1f Schritte)" % Music.steps_to_drop(), Music.steps_to_drop() > Music.BUILD + 1.0)
	while Music.drop_step >= 0 and Music.phase() < 2: await _wait(main, 0.02)
	var far := 0.0
	for a in main.farm._dancers._all:
		if a.truck == null and not a.dj: far = maxf(far, a.at.distance_to(main.farm.pit) - main.farm.pit_radius())
	_check("Alle Tiere stehen im Kreis (%.2f)" % far, far < 0.3)
	for i in 70:
		if not Music.frenzy: await _wait(main, 0.1)
	await _wait(main, 1.0)
	_check("Drop schlaegt ein (Serie %d)" % main.farm.best_today, Music.frenzy and Music.drop_step < 0)
	main.farm._calm()
	S.day = 1
	main.farm._feed(0, 0, 0)
	main.farm._combo_t = 0.0
	await _wait(main, 0.02)
	await _key(main, KEY_ESCAPE)
	var t: float = main.farm.time_left
	await _wait(main, 0.3)
	_check("Esc pausiert", main.paused and main.farm.time_left == t)
	await _click(main, _button_at(main.screens.pause, "Musikstil: Techno"))
	_check("Stil wechselt zu Lo-Fi", Music.style == "lofi" and Music.STEPS == 512 and S.music_style == "lofi")
	await _click(main, _button_at(main.screens.pause, "Musikstil: Lo-Fi"))
	_check("Stil wechselt zu Techno", Music.style == "techno" and Music.STEPS == 256)
	await _click(main, _button_at(main.screens.pause, "Lichtshow: an"))
	_check("Lichtshow aus", not S.flashes and not main.farm.lights.active())
	await _click(main, _button_at(main.screens.pause, "Lichtshow: aus"))
	await _click(main, _button_at(main.screens.pause, "Weiter"))
	await _wait(main, 0.2)
	_check("Lichtshow laeuft", main.farm.lights.active() and main.farm.lights.visible)
	_check("Weiter laeuft", not main.paused and main.farm.time_left < t)
	S.contract = {"crop": "wheat", "amount": 1, "reward": 100.0}
	var day: int = S.day
	main.farm.time_left = 0.01
	await _wait(main, 0.3)
	_check("Tagesende verkauft und zahlt Auftrag", main.screen == "end" and S.money > 100 and S.money == main.report.total and S.day == day + 1)
	await _key(main, KEY_SPACE)
	_check("Leertaste -> Skilltree", main.screen == "tree")
	for id in S.UP: S.lv[id] = maxi(S.lv[id], 1) if id != "dream" else 0
	S.money = S.cost("dream")
	main.tree.pan = Vector2.ZERO
	await _click(main, main.tree.node_pos("dream"))
	_check("Traumhof kaufen -> Siegbild", main.screen == "win" and S.won)
	await _click(main, _button_at(main.screens.win, "Weiterspielen"))
	await _key(main, KEY_ESCAPE)
	await _click(main, _button_at(main.screens.title, "Neues Spiel"))
	_check("Neues Spiel fragt nach", S.won)
	await _click(main, _button_at(main.screens.title, "Wirklich"))
	_check("Neues Spiel loescht", S.lv.power == 0 and not S.won)
	S.money = 123
	S.lv.power = 2
	S.recalc()
	var old := {}  # Spielstand von früher, der die neuesten Upgrades noch nicht kennt
	for id in S.UP:
		if id != "fields2": old[id] = S.UP[id].max
	FileAccess.open(S.path.replace(".json", "_frei.json"), FileAccess.WRITE).store_string(JSON.stringify({"v": 1, "lv": old}))
	await _click(main, _button_at(main.screens.title, "Freier"))
	_check("Freier Modus: alles voll", S.free_mode and S.UP.keys().all(func(k): return S.maxed(k)))
	await _click(main, _button_at(main.screens.title, "Skilltree"))
	_mouse(main, main.tree.node_pos("bees"), true, MOUSE_BUTTON_RIGHT)
	_check("Rechtsklick senkt Stufe", S.lv.bees == S.UP.bees.max - 1)
	await _click(main, main.tree.node_pos("bees"))
	_check("Linksklick hebt Stufe", S.maxed("bees"))
	main.start()
	_check("Freier Modus: 24 Felder, 600 Pflanzen", main.farm.plants.size() == 600)
	var rave = main.farm.rave
	var seen := 0
	for i in 130:
		if seen < 2 and rave.ufo_do == "leave" and main.farm._dancers.missing() == seen + 1: seen += 1
		if seen < 2: await _wait(main, 0.15)
	_check("UFO holt je Anflug genau ein Tier (%d Anfluege)" % seen, seen == 2)
	main.farm.prepare()
	_check("Entfuehrte Tiere sind wieder da", main.farm._dancers.missing() == 0)
	await _key(main, KEY_ESCAPE)
	await _click(main, _button_at(main.screens.pause, "Tag abbrechen"))
	_check("Abbrechen -> Titel", main.screen == "title" and not main.farm.running)
	await _click(main, _button_at(main.screens.title, "Freier"))
	await _click(main, _button_at(main.screens.title, "Afterhour"))
	_check("Afterhour mit eigenem Stand", S.after_mode and not S.free_mode and S.path.ends_with("_after.json"))
	S.reset()
	main.start()
	var farm = main.farm
	farm.time_left = 60.0
	farm._herb_t = 0.0
	await _wait(main, 0.1)
	_check("Rauschpflanze waechst", farm.herbs.size() == 1)
	var eat := func(d: String):
		var p = farm.plants.filter(func(q): return q.drug == "")[0]
		p.drug = d
		farm._take(p)
	var t0: float = farm.time_left
	eat.call("peyote")
	await _wait(main, 1.0)
	_check("Peyote bremst nicht (%.2f s, Tempo %.2f)" % [t0 - farm.time_left, Music.rate], absf(t0 - farm.time_left - 1.0) < 0.15 and Music.rate == 1.0)
	_check("Zwei Geistersicheln sichtbar", farm._ghosts[0].visible and farm._ghosts[1].visible)
	farm.cursor = Vector3(0.5, 0, 0.5)
	farm._orbit = 0.3
	var g: Vector3 = farm.ghosts()[0]
	var ripe = farm.near(g, farm.radius()).filter(func(q): return q.pos.distance_to(farm.cursor) > farm.radius() + 0.3)[0]
	ripe.drug = ""
	ripe.g = 1.0
	ripe.hp = 1e6
	farm._cut(0)
	_check("Geistersichel schneidet mit", ripe.hp < 1e6)
	eat.call("coca")
	_check("Mischung mit doppelter Ernte und mehr Schnitten", farm.buzz() == 2 and farm.speed() == 8)
	eat.call("shroom")
	_check("Dritte zu schnell: Kater", farm.kater > 4.0 and farm.buzz() == 0 and farm.speed() == 2)
	farm.herbs.clear()
	var h = farm.plants[0]
	h.drug = "peyote"
	h.g = 1.0
	farm.herbs.append(h)
	farm._wave = 0.0
	farm._wave_at = Vector3.ZERO
	for i in 12: farm._run_wave()
	_check("Die Druckwelle laesst Kraeuter stehen", h.drug == "peyote" and farm.herbs.size() == 1)
	await _key(main, KEY_ESCAPE)
	await _click(main, _button_at(main.screens.pause, "Tag abbrechen"))
	_check("Nach dem Abbrechen nuechtern", farm.kater == 0.0 and Music.tempo == 1.0)
	await _click(main, _button_at(main.screens.title, "Afterhour"))
	_check("Normaler Stand unveraendert", not S.free_mode and S.money == 123 and S.lv.power == 2 and S.lv.bees == 0 and S.day == 1)
	main.get_tree().quit()

## Nimmt Musik (links) und Geräusche (rechts) auf; auswerten mit "node farm/audio/check_beat.mjs".
func audio_test(main: Node) -> void:
	main.set_meta("devtest", self)
	main.bot = true
	for v in [["Music", -1.0], ["Sfx", 1.0]]:
		var pan := AudioEffectPanner.new()
		pan.pan = v[1]
		AudioServer.add_bus_effect(AudioServer.get_bus_index(v[0]), pan)
	var rec := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, rec)
	if AudioServer.get_driver_name() != "Dummy": AudioServer.set_bus_volume_db(0, -50.0)  # praktisch unhörbar
	AudioServer.set_bus_mute(0, false)
	S.lv.speed = 2
	S.lv.time = 2
	S.recalc()
	var dropping := "--drop" in OS.get_cmdline_user_args()
	if dropping: S.day = 9
	main.start()
	await _wait(main, 1.5)
	if dropping:  # nimmt einen ganzen Drop auf, ausgewertet von check_drop.mjs
		rec.set_recording_active(true)
		await _wait(main, 3.0)
		Music.energy = 1.0
		main.farm.try_drop()
		await _wait(main, 13.0)
		rec.set_recording_active(false)
		rec.get_recording().save_to_wav(ProjectSettings.globalize_path("user://rec_drop.wav"))
		main.get_tree().quit()
		return
	print("Schnitte der ersten 1,5 s, Versatz in ms: ", main.farm.cut_log.map(func(x): return roundi(x)))
	rec.set_recording_active(true)
	main.farm.cut_log.clear()
	await _wait(main, 15.0)
	var log: Array = main.farm.cut_log.duplicate()
	log.sort()
	print(Music.style, ", Treiber %s: Sichel zum Takt in ms: Median %.0f, frueheste %.0f, spaeteste %.0f" % [AudioServer.get_driver_name(), log[log.size() / 2], log[0], log[-1]])
	print("Schnitte in 15 s: %d, erwartet rund %d" % [main.farm.cut_log.size(), int(15.0 / (Music.STEP * 16) * S.stat("speed"))])
	rec.set_recording_active(false)
	rec.get_recording().save_to_wav(ProjectSettings.globalize_path("user://rec_%s.wav" % Music.style))
	main.get_tree().quit()
