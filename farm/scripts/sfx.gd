extends Node
## Geräusche. Die Erntetöne laufen auf der C-Dur-Pentatonik und passen so immer zur Musik.

const SCALE := [-12, -10, -8, -5, -3, 0, 2, 4, 7, 9, 12]
var _snd := {}
var _pool: Array[AudioStreamPlayer] = []
var _last := {}
var _next := 0
var _note := 5

func _ready() -> void:
	for id in ["cut", "cut_on", "pluck", "pop", "gold", "wind", "bees", "buy", "no", "coin", "end", "win", "techno_pop", "techno_gold", "techno_buy", "techno_coin", "techno_end", "techno_horn", "techno_shout", "ufo", "herb", "kater"]:
		_snd[id] = load("res://audio/%s.wav" % id)
	for i in 24:
		var p := AudioStreamPlayer.new()
		p.bus = "Sfx"
		add_child(p)
		_pool.append(p)

func play(id: String, vol := -8.0, pitch := 1.0) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_last.get(id, -999)) < 45: return
	_last[id] = now
	_start(id, vol, pitch)

## Wie play, aber im Klang des gewählten Musikstils.
func play_styled(id: String, vol := -8.0, pitch := 1.0) -> void:
	var own: String = Music.STYLES[Music.style].prefix + id
	play(own if _snd.has(own) else id, vol, pitch)

func _start(id: String, vol: float, pitch: float) -> void:
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _snd[id]
	p.volume_db = vol
	p.pitch_scale = pitch
	p.play()

## Melodie aus der Ernte: wandert über die Tonleiter, bei viel Ernte klingt ein Akkord.
func harvest_notes(count: int) -> void:
	if count <= 0 or Music.cuts_in_music(): return  # im Techno würde die Melodie den Beat überlagern
	_note = clampi(_note + [-2, -1, 1, 1, 2].pick_random(), 2, SCALE.size() - 1)
	var voices := 1 if count < 3 else (2 if count < 7 else 3)
	for i in voices:
		_start("pluck", -11.0 - i * 3.0, pow(2.0, SCALE[maxi(0, _note - i * 2)] / 12.0))
