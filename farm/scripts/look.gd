extends RefCounted
## Gemeinsame Farben, Schrift und gezeichnete Symbole.

const CREAM := Color("fff7e2")
const CREAM2 := Color("f3e4c0")
const BROWN := Color("5b3d25")
const SOFT := Color("947555")
const GREEN := Color("63ad3a")
const GOLD := Color("f5b52e")
static var _font: FontVariation
static var _box := StyleBoxFlat.new()

static func font() -> Font:
	if _font == null:
		_font = FontVariation.new()
		_font.base_font = ThemeDB.fallback_font
		_font.variation_embolden = 0.6
	return _font

static func width(s: String, fs: int) -> float:
	return font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

## align: 0 = links, 0.5 = mittig, 1 = rechts von p
static func text(ci: CanvasItem, p: Vector2, s: String, fs: int, col: Color, align := 0.0) -> void:
	ci.draw_string(font(), p - Vector2(width(s, fs) * align, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

static func panel(ci: CanvasItem, r: Rect2, col: Color, radius := 16, border := Color.TRANSPARENT, bw := 0, shadow := true) -> void:
	_box.bg_color = col
	_box.set_corner_radius_all(radius)
	_box.set_border_width_all(bw)
	_box.border_color = border
	_box.shadow_size = 5 if shadow else 0
	_box.shadow_color = Color(0.15, 0.1, 0.05, 0.28)
	_box.shadow_offset = Vector2(0, 3)
	ci.draw_style_box(_box, r)

static func _poly(ci: CanvasItem, c: Vector2, r: float, pts: Array, col: Color) -> void:
	var out := PackedVector2Array()
	for p in pts: out.append(c + p * r)
	ci.draw_colored_polygon(out, col)

static func _leafs(ci: CanvasItem, c: Vector2, r: float) -> void:
	for a in [-0.7, 0.0, 0.7]:
		var d := Vector2(sin(a), -cos(a))
		var s := d.orthogonal() * 0.16
		_poly(ci, c, r, [Vector2.ZERO, d * 0.35 + s, d * 0.75, d * 0.35 - s], Color("4f9a3a"))

## Symbol mit Radius r um c
static func icon(ci: CanvasItem, kind: String, c: Vector2, r: float) -> void:
	var w := r * 0.2
	var steel := Color("8fa3b5")
	match kind:
		"coin":
			ci.draw_circle(c, r * 0.95, Color("d98e1a"))
			ci.draw_circle(c - Vector2(0, r * 0.06), r * 0.85, Color("ffc93c"))
			ci.draw_circle(c - Vector2(0, r * 0.06), r * 0.6, Color("f5ae25"))
			_poly(ci, c - Vector2(0, r * 0.06), r, [Vector2(0, -0.4), Vector2(0.3, 0), Vector2(0, 0.4), Vector2(-0.3, 0)], Color("ffe28a"))
		"sickle":
			ci.draw_line(c + Vector2(-0.75, 0.85) * r, c + Vector2(-0.3, 0.3) * r, Color("9a6a3f"), w * 1.7, true)
			ci.draw_arc(c + Vector2(0.12, -0.12) * r, r * 0.62, PI * 0.75, PI * 2.2, 20, steel, w * 1.3, true)
		"speed":
			for k in 3:
				var x := (-0.85 + k * 0.6) * r
				ci.draw_polyline([c + Vector2(x, -0.6 * r), c + Vector2(x + 0.5 * r, 0), c + Vector2(x, 0.6 * r)], Color("ef8a2c"), w, true)
		"ring":
			ci.draw_arc(c, r * 0.8, 0, TAU, 32, Color("4b9ad6"), w, true)
			ci.draw_circle(c, r * 0.28, Color("4b9ad6"))
		"sun":
			for k in 8: ci.draw_line(c + Vector2.from_angle(k * PI / 4) * r * 0.65, c + Vector2.from_angle(k * PI / 4) * r * 0.98, Color("f5a623"), w)
			ci.draw_circle(c, r * 0.52, Color("ffc21f"))
		"leaf":
			_poly(ci, c, r, [Vector2(-0.7, 0.75), Vector2(-0.6, -0.15), Vector2(0.0, -0.7), Vector2(0.85, -0.85), Vector2(0.75, 0.05), Vector2(0.2, 0.6)], Color("5fae3c"))
			ci.draw_line(c + Vector2(-0.85, 0.9) * r, c + Vector2(0.45, -0.45) * r, Color("3d7d2a"), w * 0.7, true)
		"field":
			_poly(ci, c, r, [Vector2(0, -0.75), Vector2(0.98, -0.1), Vector2(0, 0.55), Vector2(-0.98, -0.1)], Color("8d6140"))
			for k in 3:
				var o := Vector2(-0.4 + k * 0.4, -0.36 + k * 0.26)
				ci.draw_line(c + (o + Vector2(0.34, -0.22)) * r, c + (o + Vector2(-0.34, 0.22)) * r, Color("6fb544"), w, true)
		"drop":
			_poly(ci, c, r, [Vector2(0, -0.95), Vector2(0.5, -0.1), Vector2(-0.5, -0.1)], Color("3fa4e8"))
			ci.draw_circle(c + Vector2(0, 0.25) * r, r * 0.6, Color("3fa4e8"))
			ci.draw_circle(c + Vector2(-0.2, 0.3) * r, r * 0.15, Color("c9ecff"))
		"plus":
			_poly(ci, c, r, [Vector2(-0.85, -0.05), Vector2(0.85, -0.05), Vector2(0.6, 0.8), Vector2(-0.6, 0.8)], Color("b87c45"))
			ci.draw_arc(c + Vector2(0, -0.05) * r, r * 0.62, PI, TAU, 16, Color("8f5c30"), w * 0.8, true)
			ci.draw_line(c + Vector2(-0.28, 0.37) * r, c + Vector2(0.28, 0.37) * r, Color.WHITE, w)
			ci.draw_line(c + Vector2(0, 0.09) * r, c + Vector2(0, 0.65) * r, Color.WHITE, w)
		"star":
			var pts := []
			for k in 10: pts.append(Vector2.from_angle(-PI / 2 + k * PI / 5) * (1.0 if k % 2 == 0 else 0.45))
			_poly(ci, c, r, pts, Color("f7b91c"))
		"wind":
			for k in 3: ci.draw_line(c + Vector2(-0.9 + k * 0.15, -0.35 + k * 0.4) * r, c + Vector2(0.4 - k * 0.1, -0.35 + k * 0.4) * r, Color("56b7c4"), w, true)
			ci.draw_arc(c + Vector2(0.4, -0.62) * r, r * 0.27, -PI, PI / 2, 14, Color("56b7c4"), w, true)
			ci.draw_arc(c + Vector2(0.3, 0.3) * r, r * 0.25, -PI / 2, PI * 0.8, 14, Color("56b7c4"), w, true)
		"bee":
			ci.draw_circle(c + Vector2(-0.22, -0.45) * r, r * 0.34, Color("cfe8f2"))
			ci.draw_circle(c + Vector2(0.28, -0.45) * r, r * 0.34, Color("cfe8f2"))
			ci.draw_circle(c + Vector2(-0.3, 0.2) * r, r * 0.46, Color("ffc21f"))
			ci.draw_circle(c + Vector2(0.3, 0.2) * r, r * 0.46, Color("ffc21f"))
			for x in [-0.32, 0.08]: ci.draw_line(c + Vector2(x, -0.22) * r, c + Vector2(x, 0.62) * r, Color("4a321c"), w)
		"tractor":
			ci.draw_rect(Rect2(c + Vector2(-0.95, -0.05) * r, Vector2(1.35, 0.5) * r), Color("2a2438"))
			ci.draw_rect(Rect2(c + Vector2(0.42, -0.3) * r, Vector2(0.52, 0.75) * r), Color("ff2bd6"))
			ci.draw_rect(Rect2(c + Vector2(0.55, -0.2) * r, Vector2(0.34, 0.28) * r), Color("c9ecff"))
			ci.draw_rect(Rect2(c + Vector2(-0.95, -0.95) * r, Vector2(0.55, 0.92) * r), Color("2a2438"))
			for q in [[-0.67, -0.65, 0.16], [-0.67, -0.27, 0.2]]: ci.draw_circle(c + Vector2(q[0], q[1]) * r, r * q[2], Color("19e3ff"))
			ci.draw_rect(Rect2(c + Vector2(-0.95, 0.12) * r, Vector2(1.35, 0.12) * r), Color("3dff8b"))
			for x in [-0.55, 0.6]: ci.draw_circle(c + Vector2(x, 0.55) * r, r * 0.28, Color("3a3533"))
		"house":
			ci.draw_rect(Rect2(c + Vector2(-0.65, -0.15) * r, Vector2(1.3, 1.0) * r), Color("c5402f"))
			_poly(ci, c, r, [Vector2(-0.95, -0.1), Vector2(0, -0.95), Vector2(0.95, -0.1)], Color("6b4a40"))
			ci.draw_rect(Rect2(c + Vector2(-0.25, 0.25) * r, Vector2(0.5, 0.6) * r), Color("fff1d0"))
		"wheat":
			ci.draw_line(c + Vector2(0, 0.95) * r, c + Vector2(0, -0.5) * r, Color("c9932e"), w * 0.7)
			for k in 4:
				for s in [-1, 1]:
					var y := -0.65 + k * 0.32
					_poly(ci, c, r, [Vector2(0, y + 0.22), Vector2(s * 0.4, y - 0.02), Vector2(s * 0.34, y - 0.3), Vector2(0, y)], Color("efb93a"))
		"carrot":
			_leafs(ci, c - Vector2(0, r * 0.2), r)
			_poly(ci, c, r, [Vector2(-0.42, -0.3), Vector2(0.42, -0.3), Vector2(0.3, 0.2), Vector2(0, 1.0), Vector2(-0.3, 0.2)], Color("f58a32"))
		"straw":
			_poly(ci, c, r, [Vector2(-0.65, -0.35), Vector2(0.65, -0.35), Vector2(0.55, 0.2), Vector2(0, 0.95), Vector2(-0.55, 0.2)], Color("e8404a"))
			for p in [Vector2(-0.25, 0), Vector2(0.25, 0), Vector2(0, 0.35)]: ci.draw_circle(c + p * r, r * 0.07, Color("ffe28a"))
			_poly(ci, c, r, [Vector2(-0.6, -0.4), Vector2(-0.2, -0.75), Vector2(0.2, -0.75), Vector2(0.6, -0.4), Vector2(0, -0.15)], Color("4f9a3a"))
		"corn":
			_poly(ci, c, r, [Vector2(-0.36, 0.5), Vector2(-0.36, -0.5), Vector2(0, -0.98), Vector2(0.36, -0.5), Vector2(0.36, 0.5)], Color("ffd33c"))
			for k in 3: ci.draw_line(c + Vector2(-0.34, -0.45 + k * 0.3) * r, c + Vector2(0.34, -0.45 + k * 0.3) * r, Color("e0a922"), w * 0.4)
			_poly(ci, c, r, [Vector2(0, 0.98), Vector2(-0.65, 0.35), Vector2(-0.55, -0.35), Vector2(0, 0.45)], Color("5fae3c"))
			_poly(ci, c, r, [Vector2(0, 0.98), Vector2(0.65, 0.35), Vector2(0.55, -0.35), Vector2(0, 0.45)], Color("4f9a3a"))
		"peyote", "herb":
			for q in [[-0.5, 0.42], [0.5, 0.42], [0.0, 0.55]]: ci.draw_circle(c + Vector2(q[0], 0.32) * r, r * q[1], Color("3d9c84") if q[0] else Color("55c4a4"))
			for x in [-0.28, 0.0, 0.28]: ci.draw_line(c + Vector2(x, 0.0) * r, c + Vector2(x * 1.2, 0.72) * r, Color("2f7d69"), w * 0.5, true)
			for k in 5: ci.draw_circle(c + (Vector2(0, -0.42) + Vector2.from_angle(-PI / 2 + k * TAU / 5) * 0.3) * r, r * 0.24, Color("ff6fb5"))
			ci.draw_circle(c + Vector2(0, -0.42) * r, r * 0.18, Color("ffd84a"))
		"shroom":
			ci.draw_rect(Rect2(c + Vector2(-0.22, 0.0) * r, Vector2(0.44, 0.9) * r), Color("f7f1e3"))
			var cap := []
			for k in 13: cap.append(Vector2.from_angle(PI + k * PI / 12) * Vector2(0.95, 0.9) + Vector2(0, 0.12))
			_poly(ci, c, r, cap, Color("e0392f"))
			for p in [Vector2(-0.45, -0.2), Vector2(0.05, -0.5), Vector2(0.5, -0.12)]: ci.draw_circle(c + p * r, r * 0.14, Color.WHITE)
		"coca":
			for k in 3:
				var d := Vector2.from_angle(-PI / 2 + (k - 1) * 1.0)
				var side := d.orthogonal() * 0.3
				_poly(ci, c + Vector2(0, 0.5) * r, r * 1.35, [Vector2.ZERO, d * 0.4 + side, d * 0.8 + side * 0.7, d, d * 0.8 - side * 0.7, d * 0.4 - side], [Color("79c25a"), Color("a2d873"), Color("79c25a")][k])
			for p in [Vector2(-0.3, 0.65), Vector2(0.3, 0.65)]: ci.draw_circle(c + p * r, r * 0.2, Color("e0303a"))
		"pumpkin":
			ci.draw_line(c + Vector2(0, -0.5) * r, c + Vector2(0.15, -0.95) * r, Color("5f7a30"), w * 1.3)
			for x in [-0.45, 0.45]: ci.draw_circle(c + Vector2(x, 0.15) * r, r * 0.52, Color("e06c14"))
			ci.draw_circle(c + Vector2(0, 0.15) * r, r * 0.62, Color("f5862a"))
