extends CanvasLayer
## Lichtshow zum Techno: Laser, Blitze und Farbpuls im Takt. Liegt über der Farm, aber unter der Anzeige.
## Großflächig hell wird es höchstens einmal je Viertelschlag (2,4-mal pro Sekunde), nie schneller:
## Ab drei Blitzen pro Sekunde steigt das Risiko für Menschen mit Fotosensibilität deutlich.

const NEON := [Color("19e3ff"), Color("ff2bd6"), Color("8a4dff"), Color("3dff8b"), Color("ffb52b"), Color("2b6bff")]

var farm: Node3D
var amt := 0.0    ## 0 = normale Farm, 1 = volle Show
var kick := 0.0   ## springt mit jeder Bassdrum auf 1
var color := NEON[0]
var _flash := 0.0
var _bar := 0
var _bolts: Array = []
var _stars: Array = []   ## Funkensterne der Ernte
var _slashes: Array = [] ## Leuchtspuren der Sichel
var _drop := false
var _time := 0.0
var _view := Control.new()
var _glow := ColorRect.new()
var _lens := ColorRect.new()
var _warm := 10
var slam := 0.0   ## 1 im Moment des Einschlags: verzerrt das ganze Bild
var dark := 0.0   ## 0 hell, 1 Licht aus

func _ready() -> void:
	layer = 0
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
render_mode blend_add;
uniform vec3 tint; uniform float edge; uniform float flash;
void fragment() {
	float d = length((UV - 0.5) * vec2(1.25, 1.1));
	COLOR = vec4(tint * smoothstep(0.35, 0.85, d) * edge + mix(tint, vec3(1.0), 0.6) * flash, 1.0);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_glow.material = mat
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_view.material = add
	var ls := Shader.new()
	ls.code = """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float blur; uniform float split; uniform float burn;
void fragment() {
	vec2 d = SCREEN_UV - 0.5;
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 12; i++) {
		float k = 1.0 - blur * float(i) / 11.0;
		sum.r += texture(screen, 0.5 + d * k * (1.0 - split)).r;
		sum.g += texture(screen, 0.5 + d * k).g;
		sum.b += texture(screen, 0.5 + d * k * (1.0 + split)).b;
	}
	sum /= 12.0;
	COLOR = vec4(mix(sum, smoothstep(0.12, 0.75, sum), burn), 1.0);
}"""
	_lens.material = ShaderMaterial.new()
	_lens.material.shader = ls
	for c in [_lens, _view, _glow]:
		add_child(c)
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.draw.connect(_draw_show)

func active() -> bool:
	return S.flashes and Music.style == "techno" and farm.running and not farm.frozen

## Wird zu jeder Sechzehntel aufgerufen.
func on_step(step: int) -> void:
	if not active() or step % 4 or Music.phase() > 0: return  # vor dem Drop bleibt das Licht weg
	kick = 1.0
	if step % 16 == 0:
		_bar = step / 16
		color = NEON[_bar % NEON.size()]
		_flash = 0.4 if _bar % 8 == 0 else 0.24
		for i in 3 if _bar % 8 == 0 else 1: strike(farm.plants.pick_random().pos)
	elif step % 16 == 8: strike(farm.plants.pick_random().pos)
	if _drop:  # wartet auf die Bassdrum, damit kein zusätzlicher Lichtwechsel entsteht
		_drop = false
		_flash = 0.5
		slam = 1.0
		for i in 4: strike(farm.plants.pick_random().pos)

func drop() -> void:
	_drop = active()

## Ernte: Funkenstern in der Farbe der Pflanze. Der helle Kern leuchtet nur auf dem Schlag.
func burst(at: Vector3, c: Color, power: float, on_beat: bool) -> void:
	if not active(): return
	# Höchstens fünf neue Sterne gleichzeitig und zwei helle Kerne, sonst wird das Feld zum flackernden weißen Fleck
	var fresh := _stars.filter(func(s): return s.a < 0.1)
	if fresh.size() >= 5 or _stars.size() >= 14: return
	on_beat = on_beat and fresh.filter(func(s): return s.core).size() < 2
	var rays := []
	for i in 9: rays.append([randf() * TAU, randf_range(0.5, 1.0)])
	_stars.append({"p": farm.cam.unproject_position(at + Vector3.UP * 0.4), "c": c.lerp(color, 0.35), "r": 46.0 + 34.0 * power, "a": 0.0, "rays": rays, "core": on_beat})

## Leuchtspur der Sichel: ein Bogen am Rand des Erntekreises, der mit jedem Schnitt weiterspringt.
func slash(center: Vector3, rad: float, step: int, strong: bool) -> void:
	if not active(): return
	var pts := PackedVector2Array()
	var from := step * TAU * 5.0 / 16.0
	for i in 17:
		var a := from + i / 16.0 * 2.2
		pts.append(farm.cam.unproject_position(center + Vector3(cos(a) * rad, 0.5, sin(a) * rad)))
	_slashes.append({"pts": pts, "a": 1.0, "w": 11.0 if strong else 4.0, "c": color})

## Blitz vom Himmel auf eine Stelle im Feld.
func strike(at: Vector3) -> void:
	if not active() or not S.rave("bolt") or _count(true) > 3: return
	var to: Vector2 = farm.cam.unproject_position(at)
	var from := Vector2(to.x + randf_range(-260, 260), -20)
	var main := _jag(from, to, 16, 34.0)
	var lines := [main]
	for i in 3:
		var p: Vector2 = main[randi_range(4, 12)]
		lines.append(_jag(p, p + Vector2(randf_range(-150, 150), randf_range(60, 170)), 6, 16.0))
	_bolts.append({"lines": lines, "a": 1.0, "c": color, "w": 5.0, "end": to})

## Kleiner Funkenbogen von der Sichel zu einer getroffenen Pflanze.
func arc(a: Vector3, b: Vector3) -> void:
	if not active() or _count(false) > 5: return
	var p: Vector2 = farm.cam.unproject_position(a)
	var q: Vector2 = farm.cam.unproject_position(b)
	_bolts.append({"lines": [_jag(p, q, 6, 11.0)], "a": 0.8, "c": color, "w": 2.5, "end": q})

func _count(big: bool) -> int:
	return _bolts.filter(func(b): return (b.w > 4.0) == big).size()

func _jag(a: Vector2, b: Vector2, n: int, amp: float) -> PackedVector2Array:
	var out := PackedVector2Array([a])
	for i in range(1, n): out.append(a.lerp(b, float(i) / n) + Vector2(randf_range(-amp, amp), randf_range(-amp, amp) * 0.5))
	out.append(b)
	return out

func _process(dt: float) -> void:
	_time += dt
	amt = move_toward(amt, 1.0 if active() else 0.0, dt * 3.0)
	visible = amt > 0.0
	kick = maxf(0.0, kick - dt * 3.6)
	slam = maxf(0.0, slam - dt * 1.5)
	var ph := Music.phase()
	if ph == 2: dark = move_toward(dark, 1.0, dt * 14.0)
	elif ph == 1: dark = move_toward(dark, 0.55 * (1.0 - Music.steps_to_drop() / Music.BUILD), dt * 4.0)
	else: dark = move_toward(dark, 0.0, dt * 30.0)
	dark = minf(dark, amt)  # ohne Lichtshow bleibt es hell
	# Linse: Schlag nach außen beim Einschlag, danach kleine Stöße mit der Bassdrum
	var punch := slam * slam + (0.16 * kick * kick if Music.frenzy else 0.0)
	_lens.visible = punch > 0.004 or _warm > 0  # anfangs kurz mitzeichnen, sonst hakt das Bild beim ersten Drop
	if visible: _warm -= 1
	_lens.material.set_shader_parameter("blur", 0.42 * punch)
	_lens.material.set_shader_parameter("split", 0.05 * punch)
	_lens.material.set_shader_parameter("burn", minf(0.5, punch * 0.6))
	_flash = maxf(0.0, _flash - dt * 2.2)
	if not visible:
		_bolts.clear()
		_stars.clear()
		_slashes.clear()
		return
	for b in _bolts: b.a -= dt * 4.0
	for s in _stars: s.a += dt * 3.4
	_stars = _stars.filter(func(s): return s.a < 1.0)
	for s in _slashes: s.a -= dt * 4.5
	_slashes = _slashes.filter(func(s): return s.a > 0.0)
	_bolts = _bolts.filter(func(b): return b.a > 0.0)
	_glow.material.set_shader_parameter("tint", Vector3(color.r, color.g, color.b))
	var edge := 0.22 + 0.7 * kick if Music.frenzy else 0.15 + 0.5 * kick
	if Music.phase() > 0: edge = 0.0
	_glow.material.set_shader_parameter("edge", amt * edge)
	_glow.material.set_shader_parameter("flash", amt * _flash)
	_view.queue_redraw()

func _draw_show() -> void:
	var size := _view.size
	# Laserfächer aus den oberen Ecken, mehr Beat-Energie, mehr Strahlen
	var n := 0
	if S.rave("laser"): n = 3 + int(Music.energy * 4.0) + (4 if S.rave("laser2") else 0) + (3 if Music.frenzy else 0)
	if Music.phase() > 0: n = 0
	for side in 2:
		var from := Vector2(size.x * side, -10)
		var c: Color = NEON[(_bar + side * 2) % NEON.size()]
		var mid := 0.95 + 0.28 * sin(_time * 1.9 + side * 1.3)
		for i in n:
			var a := mid + (i - (n - 1) / 2.0) * 0.13 * (1.0 + 0.5 * sin(_time * 1.1))
			var dir := Vector2(cos(a) * (1 - 2 * side), sin(a))
			var to := from + dir * size.length() * 1.2
			var v := amt * (0.22 + 0.5 * kick)
			_view.draw_line(from, to, Color(c, v * 0.16), 16.0, true)
			_view.draw_line(from, to, Color(c, v * 0.75), 2.5, true)
	for s in _slashes:
		for i in 16:  # läuft zur Spitze hin breiter und heller aus
			var k := i / 15.0
			_view.draw_line(s.pts[i], s.pts[i + 1], Color(s.c.lerp(Color.WHITE, k * 0.6), s.a * amt * k), s.w * k + 1.0, true)
	var calm := 1.0 / (1.0 + _stars.size() * 0.09)
	for s in _stars:
		var out: float = ease(s.a, 0.35)
		var left: float = (1.0 - s.a) * amt * calm
		for r in s.rays:
			var d: Vector2 = Vector2.from_angle(r[0]) * s.r * r[1]
			_view.draw_line(s.p + d * out * 0.45, s.p + d * out * 1.25, Color(s.c.lerp(Color.WHITE, 0.4), left), 3.5, true)
		_view.draw_arc(s.p, s.r * out, 0, TAU, 28, Color(s.c, left * 0.7), 4.0 * left + 0.5, true)
		if s.core: _view.draw_circle(s.p, s.r * 0.42 * left, Color(s.c.lerp(Color.WHITE, 0.5), left * 0.55))
	for b in _bolts:
		var a: float = b.a * amt
		for i in b.lines.size():
			var w: float = b.w * (1.0 if i == 0 else 0.5)
			_view.draw_polyline(b.lines[i], Color(b.c, a * 0.25), w * 5.0, true)
			_view.draw_polyline(b.lines[i], Color(b.c.lerp(Color.WHITE, 0.75), a), w, true)
		_view.draw_circle(b.end, b.w * 9.0 * b.a, Color(b.c, a * 0.35))
