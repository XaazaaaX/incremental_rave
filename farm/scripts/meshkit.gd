extends RefCounted
## Kleiner Baukasten für Low-Poly-Modelle: alles landet als Vertexfarbe in einem einzigen Mesh.

static var _mat: StandardMaterial3D
static var _neon: StandardMaterial3D
var xf := Transform3D.IDENTITY
var _st := SurfaceTool.new()

static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.9
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _mat

func _init() -> void:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)

static func glow() -> StandardMaterial3D:
	if _neon == null:
		_neon = material().duplicate()
		_neon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _neon

func done(neon := false) -> ArrayMesh:
	_st.set_material(glow() if neon else material())
	return _st.commit()

## Dreieck mit flacher Normale, die von "center" weg zeigt.
func tri(a: Vector3, b: Vector3, c: Vector3, center: Vector3, col: Color) -> void:
	a = xf * a
	b = xf * b
	c = xf * c
	var n := (b - a).cross(c - a).normalized()
	if n.dot((a + b + c) / 3.0 - xf * center) < 0:
		n = -n
	else:
		var t := b
		b = c
		c = t
	for v in [a, b, c]:
		_st.set_color(col)
		_st.set_normal(n)
		_st.add_vertex(v)

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, center: Vector3, col: Color) -> void:
	tri(a, b, c, center, col)
	tri(a, c, d, center, col)

## Quader, pos = Mitte
func box(size: Vector3, pos: Vector3, col: Color, rot := Vector3.ZERO) -> void:
	var b := Basis.from_euler(rot)
	var h := size / 2
	var p := []
	for i in 8: p.append(pos + b * Vector3(h.x * (1 if i & 1 else -1), h.y * (1 if i & 2 else -1), h.z * (1 if i & 4 else -1)))
	for f in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		quad(p[f[0]], p[f[1]], p[f[2]], p[f[3]], pos, col)

## Kegelstumpf, pos = Mitte der Unterseite
func cone(bottom: float, top: float, h: float, pos: Vector3, col: Color, sides := 8, rot := Vector3.ZERO) -> void:
	var b := Basis.from_euler(rot)
	var mid := pos + b * Vector3(0, h / 2, 0)
	var ct := pos + b * Vector3(0, h, 0)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var u0 := pos + b * (d0 * bottom)
		var u1 := pos + b * (d1 * bottom)
		var o0 := ct + b * (d0 * top)
		var o1 := ct + b * (d1 * top)
		if top > 0.001:
			quad(u0, u1, o1, o0, mid, col)
			tri(o0, o1, ct, mid, col)
		else: tri(u0, u1, ct, mid, col)
		if bottom > 0.001: tri(u0, u1, pos, mid, col)

const _G := 1.618
const _V := [Vector3(-1, _G, 0), Vector3(1, _G, 0), Vector3(-1, -_G, 0), Vector3(1, -_G, 0), Vector3(0, -1, _G), Vector3(0, 1, _G),
	Vector3(0, -1, -_G), Vector3(0, 1, -_G), Vector3(_G, 0, -1), Vector3(_G, 0, 1), Vector3(-_G, 0, -1), Vector3(-_G, 0, 1)]
const _F := [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
	3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]

## Rundlicher Klumpen; fine = einmal feiner unterteilt, rough = Unregelmäßigkeit
func blob(r: Vector3, pos: Vector3, col: Color, rough := 0.0, fine := false, rng: RandomNumberGenerator = null) -> void:
	var moved := {}
	var at := func(p: Vector3) -> Vector3:
		p = p.normalized()
		var key := p.snapped(Vector3.ONE * 0.01)
		if not moved.has(key): moved[key] = pos + p * r * (1.0 + (rng.randf_range(-rough, rough) if rng else 0.0))
		return moved[key]
	for i in range(0, 60, 3):
		var a: Vector3 = _V[_F[i]]
		var b: Vector3 = _V[_F[i + 1]]
		var c: Vector3 = _V[_F[i + 2]]
		var parts := [[a, b, c]]
		if fine:
			var ab := (a + b) / 2
			var bc := (b + c) / 2
			var ca := (c + a) / 2
			parts = [[a, ab, ca], [ab, b, bc], [ca, bc, c], [ab, bc, ca]]
		for t in parts: tri(at.call(t[0]), at.call(t[1]), at.call(t[2]), pos, col)

## Gebogenes Blatt: steigt von base in Richtung angle auf und neigt sich nach außen.
func leaf(base: Vector3, angle: float, length: float, width: float, rise: float, col: Color) -> void:
	var out := Vector3(cos(angle), 0, sin(angle))
	var side := Vector3(-out.z, 0, out.x) * width / 2
	var mid := base + out * length * 0.5 + Vector3.UP * rise
	var tip := base + out * length + Vector3.UP * rise * 0.75
	var below := base - Vector3.UP * 5.0
	tri(base, mid + side, mid - Vector3.UP * width * 0.15, below, col)
	tri(base, mid - Vector3.UP * width * 0.15, mid - side, below, col.darkened(0.12))
	tri(mid + side, tip, mid - Vector3.UP * width * 0.15, below, col.lightened(0.06))
	tri(mid - Vector3.UP * width * 0.15, tip, mid - side, below, col.darkened(0.08))

## Haus mit Satteldach. Giebel zeigt nach +z, pos = Mitte am Boden.
func gable(w: float, h: float, d: float, roof_h: float, wall: Color, roof: Color) -> void:
	box(Vector3(w, h, d), Vector3(0, h / 2, 0), wall)
	for s in [-1, 1]:
		var z: float = s * d / 2
		tri(Vector3(-w / 2, h, z), Vector3(w / 2, h, z), Vector3(0, h + roof_h, z), Vector3(0, h, 0), wall)
		var ang := atan2(roof_h, w / 2)
		var l := Vector2(w / 2, roof_h).length() + 0.35
		var dir := Vector3(s * cos(ang), -sin(ang), 0)
		box(Vector3(l, 0.16, d + 0.6), Vector3(0, h + roof_h + 0.06, 0) + dir * l / 2, roof, Vector3(0, 0, -s * ang))
