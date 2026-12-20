extends Node3D
## Die Tiere vom Hof: tragen Sonnenbrille und tanzen zum Beat, je mehr Beat-Energie, desto wilder.

const Kit := preload("res://scripts/meshkit.gd")
const WHITE := Color("f7f3ea")
const BLACK := Color("0b0b0e")
const PINK := Color("f29bb0")
const TO_CAM := -PI / 4  ## Blickrichtung zur Kamera

## Platz und Größe der ersten Gäste in der Reihenfolge von S.GUESTS; alle stehen an Wegen, die auch bei sechs Feldern frei bleiben
const CREW := [
	[Vector3(-3.7, 0, 6.6), 1.0], [Vector3(-0.2, 0, -2.4), 1.0], [Vector3(-2.0, 0, 7.0), 1.0], [Vector3(-2.2, 0, 8.4), 1.0],
	[Vector3(2.8, 0, -2.5), 0.85], [Vector3(8.5, 0, -2.4), 1.0], [Vector3(-3.9, 0, 10.4), 1.0], [Vector3(-1.5, 0, 9.0), 0.8],
	[Vector3(1.5, 0, -1.9), 0.9], [Vector3(-2.6, 0, 9.3), 0.8], [Vector3(10.6, 0, -2.2), 1.0], [Vector3(12.6, 0, -2.7), 1.0],
	[Vector3(15.0, 0, -2.4), 0.95], [Vector3(17.0, 0, -2.2), 1.0]]

var _meshes := {}
var _all: Array = []
var _boxes: Array = []
var _guests := -1
var mosh := ""          ## "gather" = zum Kreis rennen, "pit" = reinspringen
var pit := Vector3.ZERO
var pit_r := 3.0
var grow := 1.0         ## Pilztrip macht die Tiere riesig
var _bounds := Vector2.ZERO

func _ready() -> void:
	for k in ["chicken", "cow", "pig", "sheep", "horse", "duck"]: _meshes[k] = _animal(k)
	for i in 5: _add("chicken", _chicken_spot(), 1.0, i)
	# DJ-Kuh mit Pult und Boxen
	_add("cow", Vector3(-3.3, 0, 0.5), 1.0, 0)
	_all[-1].dj = true
	_mesh(_desk(), Vector3(-2.45, 0, 1.35)).rotation.y = TO_CAM
	var box := _speaker()
	for p in [Vector3(-3.6, 0, 2.5), Vector3(-1.3, 0, 0.2)]:
		var n := _mesh(box, p)
		n.rotation.y = TO_CAM
		_boxes.append(n)

func _mesh(m: Mesh, p: Vector3, parent: Node3D = self) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.position = p
	parent.add_child(n)
	return n

func _add(kind: String, p: Vector3, size: float, move: int) -> void:
	var m: Array = _meshes[kind]
	var body := _mesh(m[0], p)
	var head := _mesh(m[1], m[2], body)
	_all.append({"kind": kind, "node": body, "head": head, "home": p, "goal": p, "wait": randf() * 2, "size": size,
		"move": move % 4, "yaw": TO_CAM + randf_range(-0.35, 0.35), "dj": false, "taken": false, "at": p, "slot": _all.size() * 2.399, "go": 0.0, "guest": false, "truck": null, "jump": 9.0, "high": 0.0, "spin": 0})

func _chicken_spot() -> Vector3:
	return Vector3(randf_range(-4.6, -1.5), 0, randf_range(3.2, 5.6))

## energy 0..1 steuert, wie wild getanzt wird.
## crouch 0..1: vor dem Drop gehen alle in die Hocke.
func dance(dt: float, energy: float, party: bool, crouch := 0.0) -> void:
	var beat: float = Music.pos / (Music.STEP * 4.0)
	var f := fposmod(beat, 1.0)
	var hit := pow(1.0 - f, 3.0)                  # 1 genau auf dem Schlag
	var side := sin(beat * PI)                    # wechselt jeden Schlag die Seite
	var bar := fposmod(beat, 4.0)
	var goal := (1.6 if Music.frenzy else 0.55 + 0.75 * energy) if party else 0.35
	hit *= 1.0 - crouch
	for a in _all:
		if a.taken: continue  # gehört gerade dem UFO
		var n: MeshInstance3D = a.node
		if a.kind == "chicken" and a.truck == null and mosh == "": _wander(a, dt, party)
		var to: Vector3 = a.home
		var pace := 13.0
		var inside: bool = mosh != "" and a.truck == null and not a.dj
		if inside:
			var dir: float = a.slot + beat * (0.35 if mosh == "pit" else 0.0)
			var r: float = pit_r * (0.7 + 0.3 * fposmod(a.slot * 1.7, 1.0))
			if mosh == "pit":  # auf jedem zweiten Schlag rein in die Mitte und wieder raus
				r = pit_r * (0.12 + 0.88 * absf(sin(PI * (beat * 0.5 + fposmod(a.slot, 1.0) * 0.25))))
				pace = 18.0
			else: pace = maxf(7.0, a.at.distance_to(pit) / maxf(0.2, (Music.steps_to_drop() - Music.HOLE) * Music.STEP))
			to = pit + Vector3(cos(dir), 0, sin(dir)) * r
		var way: Vector3 = to - a.at
		var runs: bool = way.length() > 0.25 and a.kind != "chicken" or way.length() > 0.5
		a.at = a.at.move_toward(to, pace * dt) if a.truck == null else a.home
		a.go = move_toward(a.go, goal, dt * 1.5)
		var go: float = a.go
		var hop := sin(f * PI)                    # in der Luft zwischen den Schlägen, Landung auf der Bassdrum
		var yaw: float = a.yaw
		var roll := 0.0
		var pitch := 0.0
		match a.move if not a.dj else 0:
			0:  # Headbanger
				hop *= 0.12
				pitch = -0.10 * hit
			1:  # Hüpfer, dreht sich auf der Vier einmal um sich selbst
				hop *= 0.38
				if go > 0.6 and bar > 3.0: yaw += TAU * smoothstep(0.0, 1.0, bar - 3.0)
			2:  # schunkelt von Seite zu Seite
				hop = absf(side) * 0.16
				roll = 0.30 * side
			3:  # Männchen machen und Hüften schwingen
				hop *= 0.2
				pitch = 0.35 + 0.15 * side
				yaw += 0.5 * side
		hop *= 1.0 - crouch
		if a.truck: yaw -= a.truck.rotation.y
		elif runs and mosh != "pit":  # galoppiert in Laufrichtung
			yaw = atan2(-way.z, way.x)
			hop = absf(sin(beat * PI * 2.0 + a.slot)) * 0.45
			pitch = 0.25 * sin(beat * PI * 4.0 + a.slot)
			roll = 0.0
		elif inside:
			yaw = atan2(-(pit.z - a.at.z), pit.x - a.at.x)  # alle schauen in die Mitte
			if mosh == "pit": hop = absf(sin(beat * PI + a.slot)) * 0.7
		var air := 0.0
		if a.jump < 1.15:
			a.jump += dt
			var u := clampf(a.jump / 1.15, 0.0, 1.0)
			air = 4.0 * u * (1.0 - u) * a.high
			pitch += a.spin * TAU * u / maxf(go, 0.01)
		n.position = a.at + Vector3.UP * (air + hop * go * (0.6 if a.kind in ["chicken", "duck"] else 1.0))
		n.rotation = Vector3(roll * go, yaw, pitch * go)
		var q := 0.20 * hit * go
		n.scale = Vector3(1 + q * 0.6, 1 - q - 0.4 * crouch, 1 + q * 0.6) * a.size * (grow if a.truck == null else 1.0) * (1.25 if mosh == "pit" and inside else 1.0)
		a.head.rotation.z = (0.2 - 0.62 * hit) * go if a.move != 2 or a.dj else -0.3 * hit * go
		a.head.rotation.x = 0.35 * side * go if a.move == 2 else 0.0
	for b in _boxes: b.scale = Vector3.ONE * (1.0 + hit * (0.14 if party else 0.04))

func _wander(a: Dictionary, dt: float, party: bool) -> void:
	a.wait -= dt
	if a.wait > 0: return
	var to: Vector3 = a.goal - a.home
	if to.length() < 0.1:
		a.wait = randf_range(1.0, 4.0)
		a.goal = _chicken_spot()
		if party: a.yaw = TO_CAM + randf_range(-0.5, 0.5)
	else:
		a.home += to.normalized() * dt * 0.8
		a.yaw = lerp_angle(a.yaw, atan2(-to.z, to.x), minf(1, dt * 8))

# ---------- Modelle: alle blicken nach +x, der Kopf ist eigenes Mesh mit Drehpunkt am Hals ----------

## Breite schwarze Sonnenbrille; p = Mitte zwischen den Augen, w = halbe Breite
static func _shades(k, p: Vector3, w: float, h: float) -> void:
	for s in [-1, 1]:
		k.box(Vector3(0.05, h, w * 0.84), p + Vector3(0, 0, s * w * 0.52), BLACK)
		k.box(Vector3(0.055, h * 0.22, w * 0.3), p + Vector3(0.004, h * 0.2, s * w * 0.52 + w * 0.12), Color("8fa6c8"), Vector3(0.5, 0, 0))
		k.box(Vector3(w * 1.1, h * 0.25, 0.03), p + Vector3(-w * 0.5, h * 0.25, s * w * 0.98), BLACK)
	k.box(Vector3(0.05, h * 0.3, w * 2.0), p + Vector3(0, h * 0.35, 0), BLACK)

static func _legs(k, x: float, z: float, h: float, w: float, col: Color, hoof: Color) -> void:
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			k.box(Vector3(w, h, w), Vector3(sx * x, h / 2, sz * z), col)
			k.box(Vector3(w * 1.1, h * 0.22, w * 1.1), Vector3(sx * x, h * 0.11, sz * z), hoof)

## Lässt so viele Gäste tanzen, wie der Rave schon hat; ab dem 15. stehen sie vorn am Zaun.
func invite(n: int, bounds: Vector2) -> void:
	if n == _guests and bounds == _bounds: return
	for a in _all.filter(func(a): return a.guest):
		a.node.queue_free()
		_all.erase(a)
	_guests = n
	_bounds = bounds
	for i in n:
		var kind: String = S.GUESTS[i % S.GUESTS.size()]
		if i < CREW.size(): _add(kind, CREW[i][0], CREW[i][1], i)
		else:
			var k := i - CREW.size()
			var along := 0.6 + (k / 2 % 6) * (bounds.y if k % 2 else bounds.x) / 5.5
			var row := 1.9 + k / 12 * 1.5
			_add(kind, Vector3(bounds.x + row, 0, along) if k % 2 else Vector3(along, 0, bounds.y + row), 0.9, i)
		_all[-1].guest = true

## Setzt ein Tier auf ein fahrendes Love Mobile.
func ride(kind: String, truck: Node3D, p: Vector3, size: float, move: int) -> void:
	var m: Array = _meshes[kind]
	var body := _mesh(m[0], p, truck)
	var head := _mesh(m[1], m[2], body)
	_all.append({"kind": kind, "node": body, "head": head, "home": p, "goal": p, "wait": 0.0, "size": size, "move": move, "yaw": TO_CAM, "dj": false, "taken": false, "at": p, "slot": 0.0, "go": 1.0, "guest": false, "truck": truck, "jump": 9.0, "high": 0.0, "spin": 0})

## Sucht dem UFO ein Tier aus. Love-Mobile-Fahrer und die DJ-Kuh sind tabu.
## Bevorzugt werden Tiere, über denen das UFO in Höhe "up" gut im Bild ist.
func pick_victim(up: float) -> Dictionary:
	if mosh != "": return {}
	var free := _all.filter(func(a): return not a.taken and not a.dj and a.truck == null and a.jump > 1.15)
	if free.size() < 4: return {}
	var cam := get_viewport().get_camera_3d()
	var view := get_viewport().get_visible_rect().size
	var seen := free.filter(func(a):
		var top := cam.unproject_position(a.home + Vector3.UP * up) / view
		var foot := cam.unproject_position(a.home) / view
		return top.y > 0.17 and foot.y < 0.95 and top.x > 0.14 and top.x < 0.83)
	var a: Dictionary = (free if seen.is_empty() else seen).pick_random()
	a.taken = true
	return a

## Wie viele Tiere sind gerade entführt und nicht mehr zu sehen?
func missing() -> int:
	return _all.filter(func(a): return a.taken and not a.node.visible).size()

## Zum neuen Tag sind alle wieder da.
func come_home() -> void:
	mosh = ""
	for a in _all:
		a.at = a.home
		if not a.taken: continue
		a.taken = false
		a.jump = 9.0
		a.node.visible = true

## Der Drop schleudert alle in die Luft, je weiter weg, desto später.
func launch(from: Vector3) -> void:
	for a in _all:
		a.jump = -a.node.global_position.distance_to(from) / 26.0
		a.high = randf_range(2.2, 4.2)
		a.spin = [-2, -1, 1, 2].pick_random()

func leave(truck: Node3D) -> void:
	_all = _all.filter(func(a): return a.truck != truck)

## Gibt [Körper, Kopf, Halspunkt] zurück.
static func _animal(kind: String) -> Array:
	var k := Kit.new()
	var h := Kit.new()
	var neck := Vector3.ZERO
	match kind:
		"chicken":
			neck = Vector3(0.12, 0.34, 0)
			k.blob(Vector3(0.2, 0.17, 0.15), Vector3(0, 0.24, 0), WHITE)
			k.box(Vector3(0.14, 0.14, 0.05), Vector3(-0.2, 0.34, 0), WHITE, Vector3(0, 0, 0.6))
			for z in [-0.06, 0.06]: k.box(Vector3(0.02, 0.12, 0.02), Vector3(0, 0.05, z), Color("f5a623"))
			h.blob(Vector3(0.1, 0.13, 0.09), Vector3(0.05, 0.1, 0), WHITE)
			h.cone(0.035, 0.0, 0.1, Vector3(0.13, 0.07, 0), Color("f5a623"), 4, Vector3(0, 0, -PI / 2))
			h.box(Vector3(0.1, 0.08, 0.03), Vector3(0.04, 0.24, 0), Color("e0392f"))
			_shades(h, Vector3(0.13, 0.14, 0), 0.1, 0.07)
		"duck":
			neck = Vector3(0.14, 0.32, 0)
			k.blob(Vector3(0.27, 0.17, 0.18), Vector3(0, 0.22, 0), Color("ffd84a"))
			k.box(Vector3(0.14, 0.05, 0.14), Vector3(-0.27, 0.3, 0), Color("ffd84a"), Vector3(0, 0, -0.5))
			for z in [-0.08, 0.08]: k.box(Vector3(0.12, 0.03, 0.09), Vector3(0.03, 0.03, z), Color("f58a1c"))
			h.blob(Vector3(0.14, 0.15, 0.13), Vector3(0.04, 0.14, 0), Color("ffd84a"))
			h.box(Vector3(0.16, 0.04, 0.13), Vector3(0.22, 0.1, 0), Color("f58a1c"))
			_shades(h, Vector3(0.16, 0.19, 0), 0.13, 0.08)
		"pig":
			neck = Vector3(0.42, 0.52, 0)
			k.blob(Vector3(0.56, 0.36, 0.36), Vector3(0, 0.5, 0), PINK)
			_legs(k, 0.28, 0.18, 0.3, 0.13, PINK.darkened(0.06), Color("8a5a5f"))
			k.box(Vector3(0.12, 0.05, 0.05), Vector3(-0.56, 0.62, 0), PINK.darkened(0.1), Vector3(0, 0.5, 0.8))
			h.blob(Vector3(0.27, 0.27, 0.27), Vector3(0.14, 0.1, 0), PINK)
			h.cone(0.12, 0.11, 0.14, Vector3(0.34, 0.04, 0), PINK.darkened(0.12), 8, Vector3(0, 0, -PI / 2))
			for s in [-1, 1]:
				h.box(Vector3(0.02, 0.05, 0.035), Vector3(0.485, 0.04, s * 0.04), Color("a0506a"))
				h.cone(0.09, 0.0, 0.18, Vector3(0.06, 0.3, s * 0.16), PINK.darkened(0.1), 4, Vector3(s * 0.4, 0, -0.5))
			_shades(h, Vector3(0.37, 0.2, 0), 0.24, 0.14)
		"sheep":
			neck = Vector3(0.4, 0.68, 0)
			var rng := RandomNumberGenerator.new()
			rng.seed = 3
			for p in [Vector3(0, 0.6, 0), Vector3(-0.28, 0.62, 0.1), Vector3(-0.26, 0.58, -0.12), Vector3(0.24, 0.64, 0.1), Vector3(0.22, 0.62, -0.12), Vector3(0, 0.78, 0)]:
				k.blob(Vector3(0.33, 0.28, 0.3), p, WHITE, 0.12, false, rng)
			_legs(k, 0.24, 0.16, 0.36, 0.1, Color("3a3436"), Color("221e20"))
			h.blob(Vector3(0.24, 0.19, 0.16), Vector3(0.14, 0.08, 0), Color("3a3436"))
			h.blob(Vector3(0.18, 0.14, 0.19), Vector3(0.0, 0.24, 0), WHITE, 0.1, false, rng)
			for s in [-1, 1]: h.box(Vector3(0.08, 0.05, 0.2), Vector3(0.02, 0.1, s * 0.22), Color("3a3436"), Vector3(s * 0.4, 0, 0))
			_shades(h, Vector3(0.31, 0.14, 0), 0.19, 0.12)
		"cow":
			neck = Vector3(0.62, 1.0, 0)
			k.box(Vector3(1.35, 0.68, 0.66), Vector3(0, 0.86, 0), WHITE)
			for b in [[0.38, 0.2, 0.4, 0.5], [-0.35, -0.06, 0.5, 0.42], [0.02, 0.22, 0.26, 0.26]]:
				k.box(Vector3(b[2], b[3], 0.68), Vector3(b[0], 0.88 + b[1] * 0.4, 0), BLACK.lightened(0.1))
			k.box(Vector3(0.45, 0.02, 0.4), Vector3(-0.3, 1.21, 0.05), BLACK.lightened(0.1))
			k.blob(Vector3(0.2, 0.12, 0.18), Vector3(-0.3, 0.5, 0), PINK)
			_legs(k, 0.5, 0.22, 0.54, 0.17, WHITE, Color("4a3f3a"))
			k.box(Vector3(0.05, 0.6, 0.05), Vector3(-0.72, 0.9, 0), WHITE, Vector3(0, 0, -0.15))
			k.blob(Vector3(0.07, 0.11, 0.07), Vector3(-0.77, 0.58, 0), BLACK)
			h.box(Vector3(0.48, 0.42, 0.4), Vector3(0.2, 0.16, 0), WHITE)
			h.box(Vector3(0.2, 0.3, 0.42), Vector3(0.04, 0.24, 0), BLACK.lightened(0.1))
			h.box(Vector3(0.2, 0.24, 0.44), Vector3(0.48, 0.04, 0), PINK)
			for s in [-1, 1]:
				h.box(Vector3(0.02, 0.07, 0.07), Vector3(0.585, 0.07, s * 0.11), Color("a0506a"))
				h.box(Vector3(0.1, 0.12, 0.24), Vector3(0.02, 0.26, s * 0.32), BLACK.lightened(0.1), Vector3(s * 0.3, 0, 0))
				h.cone(0.055, 0.015, 0.2, Vector3(0.06, 0.38, s * 0.14), Color("e8dcc0"), 6, Vector3(s * 0.35, 0, 0))
			_shades(h, Vector3(0.45, 0.27, 0), 0.26, 0.16)
		"horse":
			neck = Vector3(0.52, 1.2, 0)
			var br := Color("9a5f36")
			var mane := Color("3d2618")
			k.box(Vector3(1.2, 0.56, 0.5), Vector3(0, 1.0, 0), br)
			_legs(k, 0.46, 0.16, 0.74, 0.14, br.darkened(0.08), Color("2c1c14"))
			k.box(Vector3(0.12, 0.7, 0.14), Vector3(-0.68, 0.9, 0), mane, Vector3(0, 0, -0.25))
			h.box(Vector3(0.3, 0.72, 0.28), Vector3(0.1, 0.22, 0), br, Vector3(0, 0, -0.45))
			h.box(Vector3(0.1, 0.8, 0.1), Vector3(-0.04, 0.34, 0), mane, Vector3(0, 0, -0.45))
			h.box(Vector3(0.58, 0.28, 0.27), Vector3(0.46, 0.5, 0), br, Vector3(0, 0, -0.3))
			h.box(Vector3(0.16, 0.22, 0.24), Vector3(0.7, 0.42, 0), br.darkened(0.25), Vector3(0, 0, -0.3))
			for s in [-1, 1]: h.cone(0.05, 0.0, 0.16, Vector3(0.24, 0.66, s * 0.09), br.darkened(0.1), 4)
			_shades(h, Vector3(0.5, 0.63, 0), 0.19, 0.14)
	return [k.done(), h.done(), neck]

static func _desk() -> ArrayMesh:
	var k := Kit.new()
	k.box(Vector3(0.6, 0.75, 1.9), Vector3(0, 0.38, 0), Color("1d1a2b"))
	k.box(Vector3(0.7, 0.06, 2.0), Vector3(0, 0.78, 0), Color("35304f"))
	for i in 6: k.box(Vector3(0.02, 0.4, 0.2), Vector3(0.31, 0.38, -0.75 + i * 0.3), [Color("19e3ff"), Color("ff2bd6"), Color("3dff8b")][i % 3])
	for z in [-0.6, 0.6]:
		k.cone(0.26, 0.26, 0.04, Vector3(0, 0.81, z), Color("101014"), 14)
		k.cone(0.09, 0.09, 0.05, Vector3(0, 0.82, z), Color("ff2bd6"), 10)
	for i in 6: k.box(Vector3(0.07, 0.05, 0.07), Vector3(-0.1 + (i / 3) * 0.2, 0.83, -0.12 + (i % 3) * 0.12), Color("ffd84a") if i % 2 else Color("19e3ff"))
	return k.done()

static func _speaker() -> ArrayMesh:
	var k := Kit.new()
	k.box(Vector3(0.7, 1.7, 0.8), Vector3(0, 0.85, 0), Color("17171c"))
	for c in [[0.5, 0.31], [1.15, 0.24], [1.55, 0.09]]:
		k.cone(c[1], c[1], 0.04, Vector3(0.35, c[0], 0), Color("4a4a58"), 14, Vector3(0, 0, -PI / 2))
		k.cone(c[1] * 0.75, c[1] * 0.3, 0.03, Vector3(0.39, c[0], 0), Color("0c0c10"), 14, Vector3(0, 0, -PI / 2))
		k.blob(Vector3.ONE * c[1] * 0.28, Vector3(0.42, c[0], 0), Color("ff2bd6"))
	return k.done()
