extends Control
## Der Skilltree: ziehen zum Verschieben, Mausrad zum Zoomen, Klick zum Kaufen.

signal bought(id: String)

const Look := preload("res://scripts/look.gd")
const STEP := Vector2(142, 118)
const R := 42.0
var zoom := 0.82
var pan := Vector2.ZERO
var hover := ""
var _press := Vector2.ZERO
var _down := false
var _dragged := false
var _pulse := {}
var _t := 0.0

func _ready() -> void:
	clip_contents = true
	mouse_exited.connect(func(): hover = "")

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	_t += dt
	for k in _pulse.keys():
		_pulse[k] -= dt * 3
		if _pulse[k] <= 0: _pulse.erase(k)
	queue_redraw()

func node_pos(id: String) -> Vector2:
	return size / 2 + ((S.UP[id].pos - Vector2(0, 2)) * STEP + pan) * zoom

## 0 = verborgen, 1 = Silhouette, 2 = sichtbar
func vis(id: String) -> int:
	if S.unlocked(id): return 2
	return 1 if S.unlocked(S.UP[id].req) else 0

func _at(p: Vector2) -> String:
	for id in S.UP:
		if vis(id) > 0 and node_pos(id).distance_to(p) < R * zoom * 1.1: return id
	return ""

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		if _down:
			if e.position.distance_to(_press) > 8: _dragged = true
			if _dragged: pan = (pan + e.relative / zoom).clamp(Vector2(-700, -650), Vector2(700, 650))
		hover = "" if _dragged else _at(e.position)
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed: zoom = minf(1.5, zoom * 1.1)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed: zoom = maxf(0.55, zoom / 1.1)
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			var id := _at(e.position)
			if id != "" and S.lower(id): Sfx.play_styled("buy", -12, 0.75)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_down = true
				_dragged = false
				_press = e.position
			else:
				if _down and not _dragged: click(_at(e.position))
				_down = false
				_dragged = false

func click(id: String) -> void:
	if id == "" or S.maxed(id): return
	if S.buy(id):
		_pulse[id] = 1.0
		Sfx.play_styled("buy", -9, 1.0 + 0.08 * mini(S.lv[id], 5) if Music.cuts_in_music() else pow(2.0, [0, 2, 4, 7, 9, 12][mini(S.lv[id], 5)] / 12.0))
		bought.emit(id)
	else:
		Sfx.play("no", -9)

func _draw() -> void:
	for id in S.UP:
		var req: String = S.UP[id].req
		if req == "" or vis(id) == 0: continue
		var on: bool = S.lv[id] > 0
		draw_line(node_pos(req), node_pos(id), Color("f2c14b") if on else Color("8fa27e"), (7.0 if on else 4.0) * zoom, true)
	for id in S.UP:
		if vis(id) > 0: _draw_node(id)
	if hover != "" and not _dragged: _draw_tip(hover)

func _draw_node(id: String) -> void:
	var u: Dictionary = S.UP[id]
	var c := node_pos(id)
	var can := S.affordable(id)
	var full := S.maxed(id)
	var r := R * zoom * (1.0 + float(_pulse.get(id, 0.0)) * 0.22 + (0.06 if hover == id else 0.0))
	var rect := Rect2(c - Vector2(r, r), Vector2(r, r) * 2)
	if vis(id) == 1:
		Look.panel(self, rect, Color("5d7054"), int(14 * zoom), Color("738a68"), 3)
		Look.text(self, c + Vector2(0, 11 * zoom), "?", int(32 * zoom), Color("9db38f"), 0.5)
		return
	if can: draw_circle(c, r * (1.36 + sin(_t * 4) * 0.06), Color(1, 0.95, 0.6, 0.22))
	var bg := Color("ffe08a") if full else (Look.CREAM if can or S.lv[id] > 0 else Color("d9cfb4"))
	var border := Look.GOLD if full else (Look.GREEN if can else Color("b89a6c"))
	Look.panel(self, rect, bg, int(14 * zoom), border, maxi(2, int(5 * zoom)))
	Look.icon(self, u.i, c - Vector2(0, 9 * zoom), r * 0.5)
	Look.text(self, c + Vector2(0, r * 0.82), "MAX" if full else "%d/%d" % [S.lv[id], u.max], maxi(8, int(16 * zoom)), Look.BROWN, 0.5)

func _draw_tip(id: String) -> void:
	var u: Dictionary = S.UP[id]
	var lines := []
	if vis(id) == 2:
		lines.append([u.n, 25, Look.BROWN])
		lines.append([u.d, 18, Look.SOFT])
		for f in u.fx:
			var now := S.stat(f)
			var s: String = S.STAT_NAME[f] + ": " + S.fmt_stat(f, now)
			if not S.maxed(id): s += "  →  " + S.fmt_stat(f, now + u.fx[f])
			lines.append([s, 19, Color("3f8a24")])
		if S.free_mode: lines.append(["Links: Stufe rauf  ·  Rechts: Stufe runter", 18, Color("c07a12")])
		elif S.maxed(id): lines.append(["Voll ausgebaut", 18, Color("c07a12")])
		else: lines.append(["%s Münzen" % S.fmt(S.cost(id)), 22, Color("c07a12") if S.affordable(id) else Color("d0402f")])
	else:
		lines.append(["Noch unbekannt", 25, Look.BROWN])
		lines.append(["Erst „%s“ kaufen." % S.UP[u.req].n, 18, Look.SOFT])
	var w := 0.0
	var h := 22.0
	for l in lines:
		w = maxf(w, Look.width(l[0], l[1]))
		h += l[1] + 10
	var rect := Rect2(node_pos(id) + Vector2(R * zoom + 16, -h / 2), Vector2(w + 40, h))
	if rect.end.x > size.x - 10: rect.position.x = node_pos(id).x - R * zoom - 16 - rect.size.x
	rect.position.y = clampf(rect.position.y, 10, maxf(10, size.y - h - 20))
	Look.panel(self, rect, Look.CREAM, 16, Look.CREAM2, 3)
	var y := rect.position.y + 10
	for l in lines:
		y += l[1] + 4
		Look.text(self, Vector2(rect.position.x + 20, y), l[0], l[1], l[2])
		y += 6
