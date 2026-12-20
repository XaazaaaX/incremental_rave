extends RefCounted
## Alle Modelle der Farm, gebaut mit dem Mesh-Baukasten.

const Kit := preload("res://scripts/meshkit.gd")
const GREEN := Color("4f9a3a")
const LIGHT := Color("76b844")
const WOOD := Color("9a6a3f")
const WHITE := Color("f7f1e3")
const RED := Color("b93a2c")

## stage: 0 = Keimling, 1 = unreif, 2 = reif
static func plant(crop: String, stage: int) -> ArrayMesh:
	var k := Kit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(crop)
	if stage == 0:
		for i in 4: k.leaf(Vector3.ZERO, i * TAU / 4 + 0.4, 0.2, 0.11, 0.14, LIGHT)
		return k.done()
	var ripe := stage == 2
	match crop:
		"wheat":
			var stalk := Color("dcae3e") if ripe else LIGHT
			for i in 9:
				var a := i * 2.4
				var p := Vector3(cos(a), 0, sin(a)) * 0.07 * sqrt(i) * 1.3
				var h := rng.randf_range(0.5, 0.66)
				var tilt := Vector3(sin(a) * 0.16, 0, -cos(a) * 0.16)
				k.cone(0.018, 0.014, h, p, stalk, 4, tilt)
				var top := p + Basis.from_euler(tilt) * Vector3(0, h - 0.03, 0)
				k.cone(0.052, 0.02, 0.24, top, Color("f2c84b") if ripe else Color("9cc455"), 5, tilt)
			for i in 4: k.leaf(Vector3.ZERO, i * 1.6, 0.28, 0.06, 0.26, stalk)
		"carrot":
			for i in 9: k.leaf(Vector3(0, 0.1, 0), i * 0.7, rng.randf_range(0.26, 0.36), 0.12, rng.randf_range(0.25, 0.5), GREEN if i % 2 else LIGHT)
			if ripe:
				k.cone(0.12, 0.15, 0.13, Vector3(0, -0.02, 0), Color("f58a32"), 8)
				k.cone(0.15, 0.04, 0.05, Vector3(0, 0.11, 0), Color("ff9f45"), 8)
		"straw":
			for i in 9: k.leaf(Vector3(0, 0.05, 0), i * 0.7, rng.randf_range(0.3, 0.42), 0.24, rng.randf_range(0.14, 0.3), GREEN if i % 2 else LIGHT)
			if ripe:
				for i in 5:
					var a := i * TAU / 5 + 0.3
					var p := Vector3(cos(a) * 0.3, 0.24, sin(a) * 0.3)
					k.cone(0.095, 0.0, 0.2, p, Color("e8404a"), 7, Vector3(PI, 0, 0))
					k.cone(0.1, 0.03, 0.05, p, LIGHT, 6)
			else:
				for i in 3: k.blob(Vector3.ONE * 0.05, Vector3(cos(i * 2.1) * 0.22, 0.28, sin(i * 2.1) * 0.22), WHITE)
		"corn":
			k.cone(0.05, 0.03, 1.15, Vector3.ZERO, Color("6aa83e"), 6)
			for i in 7: k.leaf(Vector3(0, 0.15 + i * 0.12, 0), i * 2.5, 0.46, 0.12, 0.24, GREEN if i % 2 else LIGHT)
			k.cone(0.05, 0.0, 0.25, Vector3(0, 1.12, 0), Color("d9b45a"), 5)
			if ripe:
				for i in 2:
					var a := i * PI + 0.6
					var tilt := Vector3(sin(a) * 0.4, 0, -cos(a) * 0.4)
					var p := Vector3(cos(a) * 0.06, 0.45 + i * 0.18, sin(a) * 0.06)
					k.cone(0.09, 0.04, 0.34, p, Color("ffdc4a"), 7, tilt)
					k.cone(0.1, 0.08, 0.14, p, LIGHT, 6, tilt)
		"pumpkin":
			for i in 7: k.leaf(Vector3(0, 0.02, 0), i * 0.9, 0.48, 0.3, rng.randf_range(0.1, 0.22), GREEN if i % 2 else LIGHT)
			if ripe:
				for i in 7:
					var a := i * TAU / 7
					k.blob(Vector3(0.17, 0.25, 0.17), Vector3(cos(a) * 0.17, 0.25, sin(a) * 0.17), Color("ee7a1c") if i % 2 else Color("f78d2e"))
				k.cone(0.05, 0.03, 0.16, Vector3(0, 0.44, 0), Color("6b7a34"), 5, Vector3(0.2, 0, 0.2))
			else: k.blob(Vector3(0.14, 0.12, 0.14), Vector3(0, 0.12, 0), Color("8fb84a"))
	return k.done()

## Rauschpflanzen der Afterhour
static func herb(kind: String) -> ArrayMesh:
	var k := Kit.new()
	match kind:
		"peyote":  # drei runde Kakteen mit Rippen und Blüte
			for m in [[0.0, 0.0, 1.0], [0.34, 0.16, 0.65], [-0.26, 0.28, 0.55]]:
				var z: float = m[2]
				var p := Vector3(m[0], 0, m[1])
				k.blob(Vector3(0.24, 0.2, 0.24) * z, p + Vector3.UP * 0.2 * z, Color("3d9c84"))
				for i in 8:
					var d := Vector3(cos(i * PI / 4), 0, sin(i * PI / 4))
					k.blob(Vector3(0.12, 0.22, 0.12) * z, p + d * 0.2 * z + Vector3.UP * 0.2 * z, Color("4fb89a") if i % 2 else Color("45a88c"))
					k.blob(Vector3.ONE * 0.035 * z, p + d * 0.27 * z + Vector3.UP * 0.36 * z, WHITE)
				for i in 7: k.leaf(p + Vector3.UP * 0.4 * z, i * TAU / 7, 0.2 * z, 0.12 * z, 0.12 * z, Color("ff6fb5"))
				k.blob(Vector3.ONE * 0.06 * z, p + Vector3.UP * 0.46 * z, Color("ffd84a"))
		"shroom":
			for m in [[0.0, 0.0, 1.0], [0.28, 0.12, 0.65], [-0.2, 0.24, 0.5], [0.05, -0.3, 0.45]]:
				var z: float = m[2]
				var p := Vector3(m[0], 0, m[1])
				k.cone(0.1 * z, 0.07 * z, 0.55 * z, p, WHITE, 8)
				k.cone(0.34 * z, 0.2 * z, 0.14 * z, p + Vector3.UP * 0.5 * z, Color("e0392f"), 10)
				k.cone(0.2 * z, 0.03 * z, 0.12 * z, p + Vector3.UP * 0.64 * z, Color("ee4a3c"), 10)
				for i in 5: k.blob(Vector3.ONE * 0.05 * z, p + Vector3(cos(i * 1.26) * 0.26 * z, 0.58 * z, sin(i * 1.26) * 0.26 * z), WHITE)
		"coca":
			for i in 6: k.cone(0.02, 0.012, 0.8, Vector3.ZERO, Color("8a6a45"), 4, Vector3(sin(i * 1.05) * 0.4, 0, cos(i * 1.05) * 0.4))
			for i in 26:
				var a := i * 2.4
				var r := 0.1 + 0.28 * (i % 5) / 5.0
				k.leaf(Vector3(cos(a) * r, 0.25 + i * 0.024, sin(a) * r), a, 0.22, 0.13, 0.06, Color("79c25a") if i % 2 else Color("a2d873"))
			for i in 8: k.blob(Vector3.ONE * 0.055, Vector3(cos(i * 2.1) * 0.34, 0.4 + i * 0.05, sin(i * 2.1) * 0.34), Color("e0303a"))
	return k.done()

static func soil(rows: int) -> ArrayMesh:
	var k := Kit.new()
	k.box(Vector3(5.6, 0.1, 5.6), Vector3(2.5, 0.0, 2.5), Color("7a5232"))
	for i in rows:
		k.box(Vector3(5.2, 0.1, 0.62), Vector3(2.5, 0.07, i + 0.5), Color("8d6140"))
		k.box(Vector3(5.1, 0.04, 0.38), Vector3(2.5, 0.13, i + 0.5), Color("976a47"))
	return k.done()

static func for_sale() -> ArrayMesh:
	var k := Kit.new()
	k.box(Vector3(5.4, 0.04, 5.4), Vector3(2.5, 0.0, 2.5), Color("b3bf5a"))
	k.box(Vector3(0.1, 1.0, 0.1), Vector3(2.5, 0.5, 2.5), WOOD)
	k.box(Vector3(1.1, 0.55, 0.08), Vector3(2.5, 1.0, 2.56), WHITE)
	k.box(Vector3(0.7, 0.1, 0.1), Vector3(2.5, 1.0, 2.6), RED)
	return k.done()

static func fence(x0: float, z0: float, x1: float, z1: float) -> ArrayMesh:
	var k := Kit.new()
	for side in 4:
		var a := Vector3(x0 if side != 1 else x1, 0, z0 if side != 3 else z1)
		var b := Vector3(x1 if side != 0 else x0, 0, z1 if side != 2 else z0)
		var n := int(round(a.distance_to(b) / 1.3))
		for i in n + 1: k.box(Vector3(0.13, 0.8, 0.13), a.lerp(b, float(i) / n) + Vector3.UP * 0.4, WHITE)
		for y in [0.35, 0.62]:
			var s := (b - a).abs() + Vector3(0.06, 0.09, 0.06)
			k.box(s, (a + b) / 2 + Vector3.UP * y, WHITE.darkened(0.05))
	return k.done()

static func _at(x: float, z: float, turn := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), Vector3(x, 0, z))

## Alles, was sich nicht bewegt: Wiese, Wege, Gebäude, Bäume.
static func scenery() -> ArrayMesh:
	var k := Kit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	k.box(Vector3(160, 0.4, 160), Vector3(0, -0.26, 0), Color("74ad46"))
	for i in 220:
		var r := rng.randf_range(0.5, 2.2)
		k.cone(r, r, 0.02, Vector3(rng.randf_range(-28, 62), -0.068 + i * 0.00006, rng.randf_range(-26, 50)), Color("7db64d") if i % 2 else Color("6ba340"), 9)
	# Wege
	var dirt := Color("c9a36b")
	k.box(Vector3(160, 0.06, 2.6), Vector3(0, -0.05, -2.9), dirt)
	k.box(Vector3(2.0, 0.05, 80), Vector3(-3.0, -0.05, 35.6), dirt)
	for s in [-0.6, 0.6]: k.box(Vector3(160, 0.02, 0.28), Vector3(0, -0.015, -2.9 + s), dirt.darkened(0.1))

	# Scheune
	k.xf = _at(7.0, -8.2)
	k.gable(5.2, 3.0, 5.0, 2.1, RED, Color("5b4a4a"))
	k.box(Vector3(5.3, 0.2, 5.1), Vector3(0, 0.1, 0), Color("8c8279"))
	for s in [-1, 1]:
		k.box(Vector3(0.16, 3.0, 0.16), Vector3(s * 2.58, 1.5, 2.5), WHITE)
		k.box(Vector3(1.15, 2.2, 0.08), Vector3(s * 0.62, 1.1, 2.54), Color("9c2f23"))
		k.box(Vector3(0.1, 2.45, 0.1), Vector3(s * 0.62, 1.1, 2.6), WHITE, Vector3(0, 0, s * 0.47))
		k.box(Vector3(0.1, 2.45, 0.1), Vector3(s * 0.62, 1.1, 2.6), WHITE, Vector3(0, 0, -s * 0.47))
	k.box(Vector3(2.6, 0.12, 0.12), Vector3(0, 2.25, 2.58), WHITE)
	k.box(Vector3(0.9, 0.9, 0.1), Vector3(0, 3.6, 2.53), WHITE)
	k.box(Vector3(0.65, 0.65, 0.12), Vector3(0, 3.6, 2.55), Color("4a3030"))
	# Silo
	k.xf = _at(11.2, -8.6)
	k.cone(1.25, 1.25, 4.6, Vector3.ZERO, Color("c8cdd0"), 14)
	for y in [1.1, 2.3, 3.5]: k.cone(1.3, 1.3, 0.1, Vector3(0, y, 0), Color("a4abb0"), 14)
	k.cone(1.35, 0.15, 1.0, Vector3(0, 4.6, 0), RED.lightened(0.05), 14)

	# Wohnhaus
	k.xf = _at(-7.2, 1.6, PI / 2)
	k.gable(4.4, 2.5, 4.4, 1.9, Color("f4ead2"), Color("4f7484"))
	k.box(Vector3(0.95, 1.7, 0.1), Vector3(0, 0.85, 2.24), Color("3f7a5a"))
	for x in [-1.4, 1.4]:
		k.box(Vector3(0.95, 0.95, 0.08), Vector3(x, 1.5, 2.22), WHITE)
		k.box(Vector3(0.72, 0.72, 0.1), Vector3(x, 1.5, 2.24), Color("8fd0e8"))
		k.box(Vector3(1.0, 0.22, 0.25), Vector3(x, 0.92, 2.32), WOOD)
		for i in 4: k.blob(Vector3.ONE * 0.11, Vector3(x - 0.36 + i * 0.24, 1.07, 2.34), Color("ff7fa8") if i % 2 else Color("ffd84a"))
	k.box(Vector3(0.8, 0.8, 0.1), Vector3(0, 3.1, 2.2), Color("8fd0e8"))
	k.box(Vector3(0.6, 1.6, 0.6), Vector3(1.1, 4.1, -0.8), Color("a5573f"))
	k.box(Vector3(1.6, 0.2, 0.9), Vector3(0, 0.05, 2.6), Color("b9aea0"))

	# Hofladen mit gestreiftem Dach
	k.xf = _at(1.3, -5.6)
	k.box(Vector3(3.2, 0.9, 1.1), Vector3(0, 0.45, 0.5), WOOD)
	k.box(Vector3(3.4, 0.1, 1.3), Vector3(0, 0.95, 0.5), Color("c48f5a"))
	k.box(Vector3(3.2, 2.2, 0.14), Vector3(0, 1.1, -0.9), Color("b98552"))
	for x in [-1.55, 1.55]: k.box(Vector3(0.13, 2.3, 0.13), Vector3(x, 1.15, 1.0), WOOD)
	for i in 8: k.box(Vector3(0.44, 0.1, 2.4), Vector3(-1.54 + i * 0.44, 2.4, 0.2), WHITE if i % 2 else Color("e2574c"), Vector3(0.22, 0, 0))
	var goods := ["f58a32", "e8404a", "ffdc4a", "8fbf4a"]
	for i in 4:
		k.box(Vector3(0.64, 0.18, 0.7), Vector3(-1.15 + i * 0.77, 1.08, 0.5), Color("a8743f"))
		for j in 6: k.blob(Vector3.ONE * 0.13, Vector3(-1.32 + i * 0.77 + (j % 3) * 0.17, 1.2, 0.36 + (j / 3) * 0.27), Color(goods[i]))

	# Pick-up auf dem Weg
	k.xf = _at(5.4, -3.0)
	var car := Color("c8473a")
	k.box(Vector3(3.2, 0.5, 1.4), Vector3(0, 0.65, 0), car)
	k.box(Vector3(1.1, 0.75, 1.3), Vector3(0.35, 1.25, 0), car)
	k.box(Vector3(1.14, 0.45, 1.1), Vector3(0.35, 1.32, 0), Color("a9dcea"))
	k.box(Vector3(0.9, 0.45, 1.34), Vector3(0.35, 1.32, 0), Color("a9dcea"))
	k.box(Vector3(1.2, 0.12, 1.36), Vector3(0.35, 1.66, 0), car.lightened(0.08))
	k.box(Vector3(1.3, 0.06, 1.2), Vector3(-0.9, 0.92, 0), Color("5a3a34"))
	for i in 3: k.blob(Vector3(0.24, 0.2, 0.24), Vector3(-1.3 + i * 0.42, 1.05, 0.1 * (i - 1)), Color("ee7a1c"))
	for x in [-1.05, 1.05]:
		for z in [-0.7, 0.7]: _wheel(k, Vector3(x, 0.34, z), 0.34)

	# Gewächshaus
	k.xf = _at(-7.4, 8.6, PI / 2)
	k.gable(3.4, 1.5, 4.6, 1.0, Color("bfe3dc"), Color("d8f1ec"))
	for z in [-2.32, 0, 2.32]: k.box(Vector3(3.5, 0.1, 0.1), Vector3(0, 1.5, z), WHITE)
	k.box(Vector3(0.9, 1.4, 0.1), Vector3(0, 0.7, 2.34), WHITE)
	# Heuballen
	for p in [Vector3(3.6, 0, -6.8), Vector3(3.5, 0, -8.2), Vector3(10.6, 0, -5.4), Vector3(-5.0, 0, -5.6), Vector3(-6.2, 0, -5.2)]:
		k.xf = _at(p.x, p.z, rng.randf() * 3)
		k.cone(0.6, 0.6, 1.1, Vector3(-0.55, 0.6, 0), Color("e3bd55"), 12, Vector3(0, 0, -PI / 2))
	# Turm des Windrads
	k.xf = _at(-6.4, -8.4)
	for sx in [-1, 1]:
		for sz in [-1, 1]: k.box(Vector3(0.12, 5.1, 0.12), Vector3(sx * 0.45, 2.5, sz * 0.45), Color("a8a39b"), Vector3(-sz * 0.14, 0, sx * 0.14))
	for y in [1.2, 2.6, 3.9]: k.box(Vector3(1.4 - y * 0.25, 0.08, 1.4 - y * 0.25), Vector3(0, y, 0), Color("bcb7ae"))
	k.box(Vector3(0.1, 0.7, 1.0), Vector3(0, 5.1, -0.9), RED)

	# feste Bäume am Haus; alle anderen stehen einzeln in farm.gd
	for p in [Vector3(-9.8, 0, -1.6), Vector3(-9.6, 0, 5.0), Vector3(-2.6, 0, -7.8), Vector3(-4.6, 0, -9.6), Vector3(13.2, 0, -6.2)]:
		k.xf = _at(p.x, p.z)
		_tree(k, rng, 0)
	return k.done()

## Sorten 0 bis 4 sind Bäume und Büsche in je zwei Größen, ab 10 kommen Blumen.
static func tree(kind: int) -> ArrayMesh:
	var k := Kit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20 + kind
	if kind < 10: _tree(k, rng, kind % 5)
	else:
		for j in 4: k.blob(Vector3(0.09, 0.07, 0.09), Vector3(rng.randf_range(-0.5, 0.5), 0.1, rng.randf_range(-0.5, 0.5)), [WHITE, Color("ffd84a"), Color("ff8fb0")][kind % 3])
	return k.done()

static func _tree(k, rng: RandomNumberGenerator, kind: int) -> void:
	var s := rng.randf_range(0.8, 1.25)
	if kind == 4:
		k.blob(Vector3(0.7, 0.5, 0.7) * s, Vector3(0, 0.35, 0), Color("5f9c3c"), 0.12, true, rng)
	elif kind == 3:
		k.cone(0.16, 0.12, 0.8, Vector3.ZERO, Color("7a5436"), 6)
		for i in 3: k.cone((1.1 - i * 0.25) * s, 0.0, 1.3 * s, Vector3(0, 0.6 + i * 0.75 * s, 0), Color("3f7f45").lightened(i * 0.06), 8)
	else:
		k.cone(0.2, 0.13, 1.5 * s, Vector3.ZERO, Color("7a5436"), 6)
		var c := [Color("5aa03f"), Color("6cae45"), Color("4f9440")][kind] as Color
		k.blob(Vector3(1.05, 0.95, 1.05) * s, Vector3(0, 2.1 * s, 0), c, 0.1, true, rng)
		k.blob(Vector3(0.7, 0.6, 0.7) * s, Vector3(0.5 * s, 2.65 * s, 0.2), c.lightened(0.08), 0.1, true, rng)

static func _wheel(k, p: Vector3, r: float, w := 0.24) -> void:
	k.cone(r, r, w, p - Vector3(0, 0, w / 2), Color("3a3533"), 12, Vector3(PI / 2, 0, 0))
	k.cone(r * 0.5, r * 0.5, w + 0.04, p - Vector3(0, 0, w / 2 + 0.02), Color("e8dcc0"), 8, Vector3(PI / 2, 0, 0))

static func windmill_rotor() -> ArrayMesh:
	var k := Kit.new()
	for i in 10:
		k.xf = Transform3D(Basis(Vector3.BACK, i * TAU / 10), Vector3.ZERO)
		k.box(Vector3(0.34, 1.0, 0.04), Vector3(0, 0.85, 0), WHITE if i % 2 else Color("d8d2c4"), Vector3(0, 0.4, 0))
	k.xf = Transform3D.IDENTITY
	k.cone(0.16, 0.1, 0.2, Vector3.ZERO, RED, 8, Vector3(PI / 2, 0, 0))
	return k.done()

const _LETTERS := {"L": "100100100100111", "O": "111101101101111", "V": "101101101101010", "E": "111100110100111"}

## Love Mobile, fährt in Richtung +x. Liefert [Aufbau, leuchtende Teile].
static func love_mobile() -> Array:
	var k := Kit.new()
	var g := Kit.new()
	var dark := Color("1b1826")
	# Fahrerhaus
	k.box(Vector3(0.6, 0.85, 1.15), Vector3(0.95, 0.85, 0), Color("ff2bd6"))
	k.box(Vector3(0.06, 0.38, 0.95), Vector3(1.26, 1.02, 0), Color("9fe8ff"))
	k.box(Vector3(0.4, 0.34, 1.17), Vector3(0.98, 1.04, 0), Color("9fe8ff"))
	for z in [-0.38, 0.38]: g.box(Vector3(0.06, 0.14, 0.2), Vector3(1.27, 0.62, z), Color("fff6c0"))
	# Ladefläche mit Geländer, Leuchtstreifen und Schriftzug LOVE (auf beiden Seiten lesbar)
	k.box(Vector3(2.3, 0.5, 1.3), Vector3(-0.55, 0.62, 0), dark)
	for z in [-0.62, 0.62]:
		k.box(Vector3(2.2, 0.05, 0.05), Vector3(-0.55, 1.22, z), Color("d8dcec"))
		for x in [-1.6, -0.9, -0.2, 0.5]: k.box(Vector3(0.05, 0.4, 0.05), Vector3(x, 1.05, z), Color("d8dcec"))
		k.box(Vector3(2.0, 0.42, 0.04), Vector3(-0.55, 0.99, z), dark)
		for y in [0.4, 0.7]: g.box(Vector3(2.32, 0.06, 0.05), Vector3(-0.55, y, z * 1.07), Color("19e3ff") if y < 0.6 else Color("3dff8b"))
		var side := signf(z)
		for l in 4:
			var bits: String = _LETTERS["LOVE"[l]]
			for i in 15:
				if bits[i] == "1": g.box(Vector3(0.085, 0.07, 0.04), Vector3(-0.55 + side * (-0.78 + l * 0.46 + (i % 3) * 0.09), 1.135 - (i / 3) * 0.072, z * 1.08), Color("ff5ce0"))
	# Boxenturm hinten und Lichtbogen
	k.box(Vector3(0.5, 1.5, 1.25), Vector3(-1.42, 1.6, 0), dark.lightened(0.05))
	for z in [-0.32, 0.32]:
		for y in [1.2, 1.75, 2.15]:
			var r := 0.22 if y < 2.0 else 0.11
			k.cone(r, r, 0.04, Vector3(-1.17, y, z), Color("565668"), 12, Vector3(0, 0, -PI / 2))
			g.blob(Vector3.ONE * r * 0.4, Vector3(-1.12, y, z), Color("ff2bd6"))
			k.cone(r, r, 0.04, Vector3(-1.67, y, z), Color("565668"), 12, Vector3(0, 0, PI / 2))
	for z in [-0.6, 0.6]:
		k.box(Vector3(0.07, 1.6, 0.07), Vector3(0.5, 1.6, z), Color("d8dcec"))
		k.box(Vector3(1.9, 0.07, 0.07), Vector3(-0.4, 2.4, z), Color("d8dcec"))
		for i in 5: g.blob(Vector3.ONE * 0.1, Vector3(-1.1 + i * 0.4, 2.48, z), [Color("ffd84a"), Color("19e3ff"), Color("ff2bd6")][i % 3])
		for x in [-1.25, -0.3, 0.95]: _wheel(k, Vector3(x, 0.3, z), 0.3, 0.22)
	# Mähbalken vorn
	k.box(Vector3(0.14, 0.14, 2.3), Vector3(1.42, 0.35, 0), Color("ffd84a"))
	for i in 8: k.box(Vector3(0.36, 0.05, 0.06), Vector3(1.62, 0.24, -1.05 + i * 0.3), Color("e6ebff"))
	return [k.done(), g.done(true)]

static func sickle() -> ArrayMesh:
	var k := Kit.new()
	k.cone(0.07, 0.06, 0.55, Vector3.ZERO, WOOD, 8)
	var prev := Vector3(0, 0.55, 0)
	for i in range(1, 9):
		var a := PI + i * PI * 1.15 / 8
		var p := Vector3(0.48 + cos(a) * 0.48, 0.55 - sin(a) * 0.62, 0)
		var w := 0.24 * (1.0 - i / 10.0)
		var d := (p - prev)
		k.box(Vector3(d.length() + 0.05, w, 0.07), (p + prev) / 2, Color("b9c6d4"), Vector3(0, 0, atan2(d.y, d.x)))
		prev = p
	return k.done()
