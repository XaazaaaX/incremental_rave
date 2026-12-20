extends Node3D
## Die Rave-Technik auf dem Hof. Was davon steht, hängt vom Spieltag ab (S.RAVE).

const Kit := preload("res://scripts/meshkit.gd")
const Dancers := preload("res://scripts/dancers.gd")
const NEON := [Color("19e3ff"), Color("ff2bd6"), Color("8a4dff"), Color("3dff8b"), Color("ffb52b"), Color("2b6bff")]
const MAX_P := 1300
const SPOTS := 44

var bounds := Vector2(5, 5)
var _p: Array = []
var _pm: MultiMesh
var _leds: MultiMesh
var _led_at: Array = []
var _spots: MultiMesh
var _ball: MeshInstance3D
var _pole: MeshInstance3D
var _ufo: MeshInstance3D
var _beam: MeshInstance3D
var _cow: Node3D
var dancers: Node3D
var ufo_do := "gone"     ## gone -> come -> suck -> leave -> gone: je Anflug genau ein Tier
var _ufo_t := 0.0
var _ufo_wait := 2.0
var _ufo_from := Vector3.ZERO
var _ufo_over := Vector3.ZERO
var _victim := {}
var _time := 0.0
var _flame := 0.0
var _wall := 0.0
var _step := 0

func _ready() -> void:
	var box := BoxMesh.new()
	_pm = _multi(box, MAX_P, true)
	var led := BoxMesh.new()
	led.size = Vector3(0.2, 0.2, 0.2)
	_leds = _multi(led, 220, false)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.34
	disc.bottom_radius = 0.34
	disc.height = 0.01
	disc.radial_segments = 10
	_spots = _multi(disc, SPOTS, true)
	var k := Kit.new()
	k.cone(0.07, 0.07, 4.4, Vector3.ZERO, Color("2a2a35"), 6)
	k.box(Vector3(1.3, 0.07, 0.07), Vector3(0.6, 4.4, 0), Color("2a2a35"))
	_pole = _mesh(k.done(), Vector3(-4.7, 0, -0.6))
	k = Kit.new()
	for i in 14:
		for j in 7:
			var b := Basis.from_euler(Vector3(0, i * TAU / 14, 0)) * Basis.from_euler(Vector3(0, 0, (j - 3) * 0.42))
			k.box(Vector3(0.05, 0.2, 0.2), b * Vector3(0.52, 0, 0), Color("dfe8ff") if (i + j) % 2 else Color("8c98c4"), b.get_euler())
	_ball = _mesh(k.done(), Vector3(-3.5, 3.85, -0.6))
	k = Kit.new()
	k.cone(1.5, 0.75, 0.45, Vector3.ZERO, Color("8f98b8"), 16)
	k.cone(0.8, 1.5, 0.3, Vector3(0, -0.3, 0), Color("5b6384"), 16)
	k.blob(Vector3(0.65, 0.5, 0.65), Vector3(0, 0.5, 0), Color("9dffcf"), 0.0, true)
	for i in 8: k.blob(Vector3.ONE * 0.13, Vector3(cos(i * TAU / 8) * 1.4, 0.02, sin(i * TAU / 8) * 1.4), NEON[i % 4])
	_ufo = _mesh(k.done(), Vector3(0, 6, 0))
	var cone := CylinderMesh.new()
	cone.top_radius = 0.5
	cone.bottom_radius = 1.5
	cone.height = 5.6
	cone.cap_top = false
	cone.cap_bottom = false
	_beam = _mesh(cone, Vector3(0, -3.1, 0), _ufo)
	var bm := _glow(true)
	bm.albedo_color = Color(0.35, 1.0, 0.65, 0.16)
	_beam.material_override = bm
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cow = Node3D.new()
	add_child(_cow)
	var m: Array = Dancers._animal("cow")
	_mesh(m[0], Vector3.ZERO, _cow)
	_mesh(m[1], m[2], _cow)
	setup(bounds)

func _mesh(m: Mesh, p: Vector3, parent: Node3D = self) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.position = p
	parent.add_child(n)
	return n

func _glow(add: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if add:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m

func _multi(mesh: PrimitiveMesh, n: int, add: bool) -> MultiMesh:
	mesh.material = _glow(add)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3(-40, -10, -40), Vector3(120, 60, 110))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mm

## Stellt alles passend zu Feldgröße und Spieltag auf.
func setup(b: Vector2) -> void:
	bounds = b
	_ball.visible = S.rave("ball")
	_pole.visible = _ball.visible
	_ufo.visible = false
	ufo_do = "gone"
	_ufo_t = 0.0
	_ufo_wait = 2.0
	_victim = {}
	_cow.visible = S.rave("bigcow")
	_cow.position = Vector3(-3.0, 0, 13.0)
	_led_at.clear()
	if S.rave("led"):
		var w := b.x + 1.5
		var h := b.y + 1.5
		var n := mini(220, int((w + h) * 2 / 0.62))
		for i in n:
			var d := i * (w + h) * 2 / n
			var p := Vector2(d, 0)
			if d > w * 2 + h: p = Vector2(0, (w + h) * 2 - d)
			elif d > w + h: p = Vector2(w * 2 + h - d, h)
			elif d > w: p = Vector2(w, d - w)
			_led_at.append(Vector3(p.x - 0.75, 0.86, p.y - 0.75))
	_leds.visible_instance_count = _led_at.size()
	for i in _led_at.size(): _leds.set_instance_transform(i, Transform3D(Basis.IDENTITY, _led_at[i]))

func _corners() -> Array:
	return [Vector3(-1.1, 0, -1.1), Vector3(bounds.x + 1.1, 0, -1.1), Vector3(-1.1, 0, bounds.y + 1.1), Vector3(bounds.x + 1.1, 0, bounds.y + 1.1)]

func on_step(step: int) -> void:
	_step = step
	if not S.flashes or Music.drop_step >= 0: return
	if S.rave("fire") and (step % 16 == 0 or (Music.frenzy and step % 8 == 0)): _flame = 0.22
	if S.rave("firework") and Music.frenzy and step % 8 == 4: firework()

## Einschlag: Feuerwand rund ums Feld und hochgeschleuderte Erde.
func blast(at: Vector3) -> void:
	if S.flashes: _wall = 0.55
	for i in 90:
		var a := randf() * TAU
		_add(at + Vector3(cos(a), 0.2, sin(a)) * randf() * 1.5, Vector3(cos(a) * randf_range(2, 9), randf_range(6, 15), sin(a) * randf_range(2, 9)), Color("ffb347").lerp(Color.WHITE, randf() * 0.5), randf_range(0.12, 0.34), randf_range(0.8, 1.5), "ember")

func confetti() -> void:
	if not S.rave("confetti"): return
	for c in _corners():
		for i in 26: _add(c + Vector3.UP * 0.6, Vector3(randf_range(-3, 3), randf_range(7, 12), randf_range(-3, 3)), NEON[randi() % 6], 0.17, 2.2, "paper")

func firework() -> void:
	var at := Vector3(randf_range(-4, bounds.x + 2), randf_range(4.5, 7.0), randf_range(-5, bounds.y))
	var c: Color = NEON[randi() % 6]
	for i in 40:
		var v := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized()
		_add(at, v * randf_range(5, 7.5), c.lerp(Color.WHITE, randf() * 0.4), 0.16, randf_range(0.7, 1.1), "spark")

func _add(p: Vector3, v: Vector3, c: Color, s: float, t: float, kind: String) -> void:
	if _p.size() < MAX_P: _p.append({"p": p, "v": v, "c": c, "s": s, "t": t, "life": t, "kind": kind, "a": randf() * 6})

func update(dt: float, party: bool) -> void:
	_time += dt
	var on := party and S.flashes
	if _flame > 0.0:
		_flame -= dt
		for c in _corners():
			for i in 4: _add(c + Vector3(randf_range(-0.12, 0.12), 0.2, randf_range(-0.12, 0.12)), Vector3(randf_range(-0.5, 0.5), randf_range(6, 10), randf_range(-0.5, 0.5)), Color("ffd060"), randf_range(0.25, 0.45), randf_range(0.25, 0.45), "fire")
	if _wall > 0.0:
		_wall -= dt
		var w := bounds.x + 2.0
		var h := bounds.y + 2.0
		for i in 30:
			if randf() > dt * 55.0: continue
			var t := i / 30.0
			var c := Vector3(lerpf(-1, w - 1, t * 2), 0, -1 if i % 2 else h - 1) if t < 0.5 else Vector3(-1 if i % 2 else w - 1, 0, lerpf(-1, h - 1, t * 2 - 1))
			_add(c, Vector3(randf_range(-0.4, 0.4), randf_range(6, 13), randf_range(-0.4, 0.4)), Color("ffd060"), randf_range(0.4, 0.75) * (1.0 + bounds.length() / 60.0), randf_range(0.3, 0.55), "fire")
	_move_particles(dt)
	# Lauflicht am Zaun, springt mit jeder Achtel weiter
	for i in _led_at.size():
		var lit := (i + _step / 2) % 4 == 0 or not on
		var c: Color = NEON[(i / 4 + _step / 16) % 6]
		_leds.set_instance_color(i, Color.BLACK if Music.phase() == 2 else (c if lit else c.darkened(0.75)))
	# Discokugel mit wandernden Lichtpunkten
	_ball.rotation.y += dt * 1.2
	var show_spots := _ball.visible and on and Music.phase() == 0
	_spots.visible_instance_count = SPOTS if show_spots else 0
	if show_spots:
		var mid := Vector3(bounds.x / 2, 0.06, bounds.y / 2)
		for i in SPOTS:
			var r := 2.0 + (i * 7 % SPOTS) / float(SPOTS) * (6.0 + bounds.length() * 0.6)
			var a := i * 2.399 + _time * 0.35
			_spots.set_instance_transform(i, Transform3D(Basis.IDENTITY, mid + Vector3(cos(a) * r, 0, sin(a) * r)))
			_spots.set_instance_color(i, Color(NEON[i % 6].lerp(Color.WHITE, 0.3), 0.28 + 0.2 * Music.energy))
	if S.rave("ufo"): _fly_ufo(dt)
	if _cow.visible:
		var hit: float = Music.pulse() if party else 0.2
		_cow.scale = Vector3(3.2 + 0.25 * hit, 3.2 - 0.35 * hit, 3.2 + 0.25 * hit)
		_cow.rotation = Vector3(sin(Music.pos / (Music.STEP * 4.0) * PI) * 0.12, -PI / 4, 0)

## Das UFO rast heran, saugt genau ein Tier ein, haut ab und kommt nach ein paar Sekunden wieder.
func _fly_ufo(dt: float) -> void:
	_ufo_t += dt
	var big := 1.0 + clampf((bounds.x + bounds.y - 12.0) / 70.0, 0.0, 0.7)  # auf großen Höfen größer, damit man es sieht
	_ufo.scale = Vector3.ONE * big
	_ufo.rotate_y(dt * (9.0 if ufo_do == "suck" else 4.0))
	_beam.visible = ufo_do == "suck"
	match ufo_do:
		"gone":
			if _ufo_t < _ufo_wait: return
			_victim = dancers.pick_victim(6.2 * big)
			if _victim.is_empty(): return
			_ufo_over = _victim.at + Vector3.UP * 6.2 * big
			var a := randf() * TAU
			_ufo_from = _ufo_over + Vector3(cos(a) * 40.0, 16.0, sin(a) * 40.0)
			_ufo.visible = true
			_next_ufo("come")
		"come":
			var k := clampf(_ufo_t / 1.3, 0.0, 1.0)
			_ufo.position = _ufo_from.lerp(_ufo_over, 1.0 - pow(1.0 - k, 3.0))
			if k >= 1.0:
				Sfx.play("ufo", -9)
				_next_ufo("suck")
		"suck":
			var k := clampf(_ufo_t / 2.3, 0.0, 1.0)
			_ufo.position = _ufo_over + Vector3.UP * sin(_time * 5.0) * 0.12
			_beam.scale = Vector3(minf(1.0, k * 8.0), 1, minf(1.0, k * 8.0))
			var up := pow(clampf((k - 0.2) / 0.8, 0.0, 1.0), 1.8)  # erst zappeln, dann abheben
			var n: Node3D = _victim.node
			n.position = _victim.at + Vector3(sin(_time * 40.0) * 0.05 * (1.0 - up), up * (_ufo_over.y - 0.8), 0)
			n.rotation = Vector3(up * 5.0, _victim.yaw + up * 14.0, up * 3.0)
			n.scale = Vector3.ONE * _victim.size * (1.0 + 0.8 * sqrt(up)) * (1.0 - 0.85 * pow(up, 4.0))  # im Strahl groß, vor der Luke winzig
			if k >= 1.0:
				n.visible = false
				for i in 24: _add(_ufo_over, Vector3(randf_range(-4, 4), randf_range(-1, 4), randf_range(-4, 4)), Color("3dff8b").lerp(Color.WHITE, randf() * 0.5), 0.2, 0.7, "spark")
				_next_ufo("leave")
		"leave":
			var k := clampf((_ufo_t - 0.25) / 1.0, 0.0, 1.0)  # kurz zucken, dann ab durch die Wolken
			_ufo.position = _ufo_over.lerp(_ufo_over + Vector3(_ufo_over.x - _ufo_from.x, 22.0, _ufo_over.z - _ufo_from.z), k * k * k)
			if k >= 1.0:
				_ufo.visible = false
				_ufo_wait = randf_range(2.0, 4.5)
				_next_ufo("gone")

func _next_ufo(what: String) -> void:
	ufo_do = what
	_ufo_t = 0.0

func _move_particles(dt: float) -> void:
	var keep := []
	for q in _p:
		q.t -= dt
		if q.t <= 0.0: continue
		q.a += dt * 8
		if q.kind == "paper": q.v = q.v.lerp(Vector3(sin(q.a) * 1.5, -2.2, cos(q.a) * 1.5), minf(1, dt * 2.2))
		elif q.kind == "ember": q.v.y -= 16.0 * dt
		elif q.kind == "spark": q.v = q.v * (1.0 - minf(1.0, dt * 2.6)) - Vector3(0, 3.0 * dt, 0)
		q.p += q.v * dt
		keep.append(q)
	_p = keep
	_pm.visible_instance_count = _p.size()
	var axis := Vector3(0.6, 0.7, 0.39).normalized()
	for i in _p.size():
		var q: Dictionary = _p[i]
		var f: float = q.t / q.life
		var fire: bool = q.kind == "fire"
		var c: Color = Color("ff3a10").lerp(Color("ffd060"), f) if fire else q.c
		var size: float = q.s * (0.5 + f * 0.7 if fire else minf(1.0, f * 2.5))
		_pm.set_instance_transform(i, Transform3D(Basis(axis, q.a).scaled(Vector3.ONE * size), q.p))
		_pm.set_instance_color(i, Color(c, minf(1.0, f * 2.0) * (0.55 if fire else 0.8)))
