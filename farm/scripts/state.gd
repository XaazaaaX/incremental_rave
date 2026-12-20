extends Node
## Spielstand, Pflanzen, Upgrades und daraus berechnete Werte.

## Reihenfolge = Wert. hp = Widerstand beim Ernten, grow = Sekunden bis reif.
const CROPS := ["wheat", "carrot", "straw", "corn", "pumpkin", "herb"]
const CROP := {
	"wheat": {"n": "Weizen", "hp": 2.0, "grow": 5.0, "price": 1.0, "col": Color("f2c84b")},
	"carrot": {"n": "Karotte", "hp": 7.0, "grow": 7.0, "price": 4.0, "col": Color("f58a32")},
	"straw": {"n": "Erdbeere", "hp": 24.0, "grow": 9.0, "price": 14.0, "col": Color("e8404a")},
	"corn": {"n": "Mais", "hp": 75.0, "grow": 12.0, "price": 50.0, "col": Color("ffdc4a")},
	"pumpkin": {"n": "Kürbis", "hp": 240.0, "grow": 16.0, "price": 180.0, "col": Color("ee7a1c")},
	"herb": {"n": "Spezialkräuter", "hp": 1.0, "grow": 5.0, "price": 0.0, "col": Color("7be05a")}}
## Rauschpflanzen des Afterhour-Modus (in der Abrechnung zusammen als "herb")
const DRUGS := {
	"peyote": {"n": "Peyote", "word": "GEISTERSICHELN!", "d": "3 Sicheln", "sec": 9.0, "col": Color("3fe6c8")},
	"shroom": {"n": "Pilze", "word": "TRIP!", "d": "Riesenpflanzen", "sec": 9.0, "col": Color("ff6bd0")},
	"coca": {"n": "Koka", "word": "VOLLGAS!", "d": "doppelt schnell", "sec": 7.0, "col": Color("e8f6ff")}}
const MIXES := {"peyote+shroom": "GEISTERWALD!", "peyote+coca": "WIRBELSTURM!", "shroom+coca": "KOMPLETT DRÜBER!", "peyote+shroom+coca": "ENDSTUFE!"}
const TIPS := [["PEYOTE", "Zwei Geistersicheln ernten mit dir mit"], ["PILZE", "Jede dritte Pflanze wird riesig"], ["KOKA", "Doppelt so viele Schnitte, danach kurz platt"],
	["MISCHEN", "Zwei Räusche zugleich: doppelte Ernte"], ["KATER", "Ist der Pegel voll, geht erst mal nichts mehr"], ["DROP", "Er lässt die Kräuter stehen, die erntest nur du"], ["ENDSTUFE", "Alle drei zugleich: vierfache Ernte"]]
const ROWS := 5  ## Reihen je Feld, jede mit 5 Pflanzen

const BASE := {
	"power": 1.0, "power_mult": 1.0, "speed": 4.0, "radius": 1.1, "time": 20.0, "grow": 1.0, "water": 2.0,
	"price": 1.0, "fields": 1.0, "carrot": 0.0, "straw": 0.0, "corn": 0.0, "pumpkin": 0.0,
	"double": 0.0, "golden": 0.0, "golden_x": 10.0, "giant": 0.0, "gust": 0.0, "gust_r": 1.5, "gust_d": 1.0,
	"sun": 0.0, "bees": 0.0, "bees_n": 3.0, "tractor": 0.0, "tractor_s": 2.4, "tractor_p": 1.0}

## pos = Rasterplatz, req = Vorgänger, cost = Grundpreis, g = Preisfaktor je Stufe
const UP := {
	"power": {"n": "Geschärfte Sichel", "d": "Du erntest kräftiger.", "i": "sickle", "pos": Vector2(0, 0), "req": "", "max": 5, "cost": 17, "g": 1.6, "fx": {"power": 1.0}},
	"speed": {"n": "Flinke Hände", "d": "Ein Schnitt mehr pro Takt der Musik.", "i": "speed", "pos": Vector2(1, 0), "req": "power", "max": 5, "cost": 34, "g": 1.65, "fx": {"speed": 1.0}},
	"radius": {"n": "Weiter Schnitt", "d": "Größerer Erntekreis.", "i": "ring", "pos": Vector2(-1, 0), "req": "power", "max": 5, "cost": 40, "g": 1.7, "fx": {"radius": 0.16}},
	"time": {"n": "Früh aufstehen", "d": "Der Erntetag dauert länger.", "i": "sun", "pos": Vector2(0, -1), "req": "power", "max": 5, "cost": 52, "g": 1.75, "fx": {"time": 2.0}},
	"grow": {"n": "Kompost", "d": "Alles wächst schneller nach.", "i": "leaf", "pos": Vector2(0, 1), "req": "power", "max": 5, "cost": 40, "g": 1.7, "fx": {"grow": 0.15}},
	"price": {"n": "Hübsche Auslage", "d": "Der Hofladen verkauft teurer.", "i": "coin", "pos": Vector2(1, 1), "req": "grow", "max": 5, "cost": 80, "g": 1.8, "fx": {"price": 0.2}},
	"fields": {"n": "Neues Feld", "d": "Der Zaun rückt nach außen: fünf Reihen mehr.", "i": "field", "pos": Vector2(-1, 1), "req": "grow", "max": 5, "cost": 170, "g": 3.6, "fx": {"fields": 1.0}},
	"fields2": {"n": "Großgrundbesitz", "d": "Kauft Nachbarland dazu, bis der Hof 24 Felder hat.", "i": "field", "pos": Vector2(-1, 2), "req": "fields", "max": 18, "cost": 40000, "g": 1.45, "fx": {"fields": 1.0}},
	"water": {"n": "Große Gießkanne", "d": "Im Kreis wächst Unreifes noch schneller.", "i": "drop", "pos": Vector2(-2, 1), "req": "fields", "max": 5, "cost": 160, "g": 1.75, "fx": {"water": 0.8}},
	"carrot": {"n": "Karottensamen", "d": "Mehr Reihen mit Karotten. Wächst der Hof über sechs Felder, wachsen sie mit.", "i": "carrot", "pos": Vector2(0, 2), "req": "grow", "max": 5, "cost": 100, "g": 1.9, "fx": {"carrot": 1.0}},
	"double": {"n": "Pralle Körbe", "d": "Chance auf doppelte Ernte.", "i": "plus", "pos": Vector2(1, 2), "req": "carrot", "max": 5, "cost": 300, "g": 1.8, "fx": {"double": 0.08}},
	"power2": {"n": "Stahlsichel", "d": "Deutlich kräftigerer Schnitt.", "i": "sickle", "pos": Vector2(2, 0), "req": "speed", "max": 5, "cost": 210, "g": 1.8, "fx": {"power": 2.0}},
	"golden": {"n": "Goldene Saat", "d": "Manche Pflanzen wachsen golden und sind ein Vielfaches wert.", "i": "star", "pos": Vector2(2, -1), "req": "power2", "max": 5, "cost": 1100, "g": 1.9, "fx": {"golden": 0.01}},
	"golden_x": {"n": "Reines Gold", "d": "Goldene Pflanzen bringen noch mehr.", "i": "star", "pos": Vector2(3, -1), "req": "golden", "max": 4, "cost": 10000, "g": 2.1, "fx": {"golden_x": 5.0}},
	"gust": {"n": "Windstoß", "d": "Geerntetes kann einen Windstoß auslösen, der ringsum mäht.", "i": "wind", "pos": Vector2(-2, 0), "req": "radius", "max": 5, "cost": 370, "g": 1.85, "fx": {"gust": 0.04}},
	"gust_r": {"n": "Herbststurm", "d": "Windstöße reichen weiter.", "i": "wind", "pos": Vector2(-3, 0), "req": "gust", "max": 4, "cost": 2700, "g": 2.0, "fx": {"gust_r": 0.3}},
	"gust_d": {"n": "Scharfer Wind", "d": "Windstöße mähen kräftiger.", "i": "wind", "pos": Vector2(-3, 1), "req": "gust_r", "max": 5, "cost": 14000, "g": 1.9, "fx": {"gust_d": 0.6}},
	"time2": {"n": "Lange Sommertage", "d": "Noch mehr Zeit bis Sonnenuntergang.", "i": "sun", "pos": Vector2(0, -2), "req": "time", "max": 4, "cost": 1600, "g": 2.0, "fx": {"time": 3.0}},
	"sun": {"n": "Sonnenstrahl", "d": "Chance auf +0,5 s pro Pflanze (höchstens die halbe Tageslänge).", "i": "sun", "pos": Vector2(-1, -2), "req": "time2", "max": 5, "cost": 10000, "g": 1.9, "fx": {"sun": 0.015}},
	"bees": {"n": "Fleißige Bienen", "d": "Schnitte können Bienen rufen, die Pflanzen sofort reifen lassen.", "i": "bee", "pos": Vector2(1, -2), "req": "time2", "max": 5, "cost": 7000, "g": 1.9, "fx": {"bees": 0.06}},
	"bees_n": {"n": "Großer Bienenstock", "d": "Bienen besuchen mehr Pflanzen.", "i": "bee", "pos": Vector2(2, -2), "req": "bees", "max": 4, "cost": 24000, "g": 2.0, "fx": {"bees_n": 2.0}},
	"straw": {"n": "Erdbeersamen", "d": "Mehr Reihen mit Erdbeeren. Wächst der Hof über sechs Felder, wachsen sie mit.", "i": "straw", "pos": Vector2(0, 3), "req": "carrot", "max": 5, "cost": 1600, "g": 1.9, "fx": {"straw": 1.0}},
	"giant": {"n": "Riesengemüse", "d": "Chance auf Riesenpflanzen mit achtfacher Ernte.", "i": "plus", "pos": Vector2(1, 3), "req": "straw", "max": 5, "cost": 9800, "g": 1.9, "fx": {"giant": 0.02}},
	"tractor": {"n": "Love Mobile", "d": "Ein Rave-Truck rollt übers Feld und erntet im Takt.", "i": "tractor", "pos": Vector2(-1, 3), "req": "straw", "max": 2, "cost": 12000, "g": 8.0, "fx": {"tractor": 1.0}},
	"tractor_s": {"n": "Getunter Motor", "d": "Die Love Mobiles fahren schneller.", "i": "tractor", "pos": Vector2(-2, 3), "req": "tractor", "max": 5, "cost": 18000, "g": 1.8, "fx": {"tractor_s": 0.7}},
	"tractor_p": {"n": "Fettere Boxen", "d": "Der Bass der Love Mobiles haut mehr Ernte um.", "i": "tractor", "pos": Vector2(-2, 2), "req": "tractor_s", "max": 5, "cost": 24000, "g": 1.8, "fx": {"tractor_p": 0.6}},
	"power3": {"n": "Meistersense", "d": "Vervielfacht deine Erntekraft.", "i": "sickle", "pos": Vector2(3, 0), "req": "power2", "max": 5, "cost": 8800, "g": 1.9, "fx": {"power_mult": 0.4}},
	"corn": {"n": "Maiskörner", "d": "Mehr Reihen mit Mais. Wächst der Hof über sechs Felder, wachsen sie mit.", "i": "corn", "pos": Vector2(0, 4), "req": "straw", "max": 5, "cost": 32000, "g": 1.9, "fx": {"corn": 1.0}},
	"price2": {"n": "Stammkundschaft", "d": "Viel bessere Preise im Hofladen.", "i": "coin", "pos": Vector2(1, 4), "req": "corn", "max": 5, "cost": 130000, "g": 1.85, "fx": {"price": 0.4}},
	"grow2": {"n": "Sprinkleranlage", "d": "Bewässert den ganzen Hof.", "i": "drop", "pos": Vector2(-1, 4), "req": "corn", "max": 5, "cost": 96000, "g": 1.85, "fx": {"grow": 0.35}},
	"power4": {"n": "Diamantklinge", "d": "Schneidet durch fast alles.", "i": "sickle", "pos": Vector2(4, 0), "req": "power3", "max": 5, "cost": 240000, "g": 1.9, "fx": {"power_mult": 1.0}},
	"speed2": {"n": "Ernterausch", "d": "Noch ein Schnitt mehr pro Takt.", "i": "speed", "pos": Vector2(3, 1), "req": "power3", "max": 4, "cost": 160000, "g": 2.0, "fx": {"speed": 1.0}},
	"radius2": {"n": "Riesensense", "d": "Ein gewaltiger Erntekreis.", "i": "ring", "pos": Vector2(-4, 0), "req": "gust_r", "max": 3, "cost": 200000, "g": 2.4, "fx": {"radius": 0.35}},
	"pumpkin": {"n": "Kürbiskerne", "d": "Mehr Reihen mit Kürbissen. Wächst der Hof über sechs Felder, wachsen sie mit.", "i": "pumpkin", "pos": Vector2(0, 5), "req": "corn", "max": 5, "cost": 1200000, "g": 1.8, "fx": {"pumpkin": 1.0}},
	"price3": {"n": "Großmarkt", "d": "Ganze Lastwagen voll Ernte, zu Bestpreisen.", "i": "coin", "pos": Vector2(1, 5), "req": "pumpkin", "max": 5, "cost": 2200000, "g": 1.8, "fx": {"price": 0.8}},
	"dream": {"n": "Der Traumhof", "d": "Dein großes Ziel: aus einem kleinen Acker ist ein Vermögen geworden.", "i": "house", "pos": Vector2(0, 6), "req": "pumpkin", "max": 1, "cost": 80000000, "g": 1.0, "fx": {"price": 1.0}},
}

const STAT_NAME := {
	"power": "Erntekraft", "power_mult": "Kraftfaktor", "speed": "Schnitte pro Takt", "radius": "Radius", "time": "Tageslänge",
	"grow": "Wachstum", "water": "Gießen", "price": "Verkaufspreis", "fields": "Felder", "carrot": "Karottenreihen je 6 Felder",
	"straw": "Erdbeerreihen je 6 Felder", "corn": "Maisreihen je 6 Felder", "pumpkin": "Kürbisreihen je 6 Felder", "double": "Doppelte Ernte",
	"golden": "Goldchance", "golden_x": "Goldwert", "giant": "Riesenchance", "gust": "Windchance", "gust_r": "Windradius",
	"gust_d": "Windkraft", "sun": "Zeitchance", "bees": "Bienenchance", "bees_n": "Besuchte Pflanzen",
	"tractor": "Love Mobiles", "tractor_s": "Tempo", "tractor_p": "Basskraft"}
const PERCENT := ["double", "golden", "giant", "gust", "sun", "bees"]
const FACTOR := ["power_mult", "grow", "water", "price", "golden_x", "gust_d", "tractor_p"]
const LEVEL_BONUS := 0.04
## Teure Upgrades kosten stärker mehr: gleicht aus, was Tonspuren und Drop an Ernte bringen
const INFLATION := 0.12

## Was der Rave an welchem Spieltag dazubekommt; an allen anderen Tagen kommt ein neuer Gast.
const RAVE := {
	"synth": [2, "SYNTH-SPUR", "Neue Tonspur: lässt alles schneller wachsen"],
	"drop": [3, "DER DROP", "Volle Energie? Klick, und das ganze Feld fliegt!"],
	"laser": [4, "LASERANLAGE", "Laserfächer über dem Feld"],
	"acid": [5, "ACID-SPUR", "Neue Tonspur: größerer Kreis, die Maus dreht am Sound"],
	"fire": [6, "FLAMMENWERFER", "Feuer auf der Eins"],
	"bolt": [7, "BLITZGEWITTER", "Blitze schlagen im Takt ein"],
	"led": [8, "LED-ZAUN", "Lauflicht rund ums Feld"],
	"confetti": [9, "KONFETTIKANONEN", "Für deine besten Serien"],
	"ball": [11, "DISCOKUGEL", "Lichtpunkte auf dem ganzen Hof"],
	"firework": [13, "FEUERWERK", "Raketen nach jedem Drop"],
	"bigcow": [16, "RIESENKUH", "Aufblasbar und ziemlich cool"],
	"laser2": [19, "LASER-OVERKILL", "Noch viel mehr Laser"],
	"ufo": [22, "UFO", "Kommt, klaut ein Tier und haut wieder ab"]}
## Reihenfolge, in der die Gäste eintreffen (die ersten vier sind von Anfang an da)
const GUESTS := ["cow", "sheep", "pig", "duck", "sheep", "cow", "horse", "duck", "pig", "duck", "sheep", "horse", "cow", "pig"]
const GUEST_NAMES := {"cow": "Eine Kuh", "pig": "Ein Schwein", "sheep": "Ein Schaf", "duck": "Eine Ente", "horse": "Ein Pferd"}
const MAX_GUESTS := 38

var path := "user://spielstand.json"
var money := 0.0
var lv := {}
var day := 1
var xp := 0
var last := {}      ## Ernte des letzten Tages, Grundlage für den Auftrag
var contract := {}  ## {crop, amount, reward}
var muted := false
var vol_music := 0.7
var vol_sfx := 0.7
var music_style := "techno"
var flashes := true
var best_combo := 0
var won := false
var free_mode := false  ## Alles freigeschaltet, eigener Spielstand
var after_mode := false ## Afterhour: Rauschpflanzen, eigener Spielstand
var _normal_path := ""
var _stats := {}

func _ready() -> void:
	reset()

func reset() -> void:
	money = 0.0
	lv = {}
	for k in UP: lv[k] = UP[k].max if free_mode else 0
	day = 1
	best_combo = 0
	xp = 0
	last = {}
	for c in CROPS: last[c] = 0
	won = false
	recalc()
	new_contract()

func set_free_mode(on: bool) -> void:
	set_mode("frei" if on else "")

## "" = normal, "frei" = alles freigeschaltet, "after" = Afterhour. Jeder Modus hat seinen eigenen Spielstand.
func set_mode(id: String) -> void:
	if id == ("frei" if free_mode else ("after" if after_mode else "")): return
	save_game()
	var keep := [muted, vol_music, vol_sfx, music_style, flashes]
	if not free_mode and not after_mode: _normal_path = path
	path = _normal_path if id == "" else _normal_path.replace(".json", "_%s.json" % id)
	free_mode = id == "frei"
	after_mode = id == "after"
	reset()
	load_game()
	muted = keep[0]
	vol_music = keep[1]
	vol_sfx = keep[2]
	music_style = keep[3]
	flashes = keep[4]

func recalc() -> void:
	_stats = BASE.duplicate()
	for k in UP:
		for f in UP[k].fx:
			_stats[f] += UP[k].fx[f] * lv[k]

func stat(k: String) -> float:
	return _stats[k]

# ---------- Hofstufe, Preise, Aufträge ----------

func xp_for(level: int) -> int:
	return int(60 * pow(1.4, level - 1))

## Tag, nach dem sich der Ausbau des Raves richtet
func rave_day() -> int:
	return 999 if free_mode or after_mode else day

func rave(id: String) -> bool:
	return rave_day() >= RAVE[id][0]

func guests() -> int:
	return mini(3 + rave_day(), MAX_GUESTS)

## [Titel, Text] zur Neuheit dieses Tages
func rave_news() -> Array:
	if after_mode: return TIPS[day % TIPS.size()]
	if free_mode or day < 2: return []
	for id in RAVE:
		if RAVE[id][0] == day: return [RAVE[id][1], RAVE[id][2]]
	if 3 + day > MAX_GUESTS: return []
	return ["NEUER GAST", GUEST_NAMES[GUESTS[(2 + day) % GUESTS.size()]] + " tanzt jetzt mit"]

## [Stufe, Fortschritt 0..1]
func level_info() -> Array:
	var l := 1
	var rest := xp
	while rest >= xp_for(l):
		rest -= xp_for(l)
		l += 1
	return [l, float(rest) / xp_for(l)]

func price(crop: String) -> float:
	if crop == "herb": return 10.0 * price(row_plan()[0])
	return CROP[crop].price * stat("price") * (1.0 + LEVEL_BONUS * (level_info()[0] - 1))

## Pflanzenart für jede Reihe, die wertvollsten zuerst verteilt.
func row_plan() -> Array:
	var n := int(stat("fields")) * ROWS
	var plan := []
	for c in ["pumpkin", "corn", "straw", "carrot"]:
		for i in roundi(stat(c) * maxf(1.0, stat("fields") / 6.0)):
			if plan.size() < n: plan.append(c)
	while plan.size() < n: plan.append("wheat")
	return plan

func new_contract() -> void:
	var options := []
	for c in row_plan():
		if not c in options: options.append(c)
	var crop: String = options.pick_random()
	var amount := maxi(5, int(last[crop] * randf_range(0.65, 0.95)))
	contract = {"crop": crop, "amount": amount, "reward": ceil(amount * price(crop) * 0.6)}

## Verkauft die Tagesernte und liefert die Abrechnung.
func finish_day(gained: Dictionary) -> Dictionary:
	var lines := []
	var total := 0.0
	var count := 0
	for c in CROPS:
		if gained[c] == 0: continue
		var sum: float = round(gained[c] * price(c))
		lines.append({"crop": c, "count": gained[c], "sum": sum})
		total += sum
		count += gained[c]
	var done: bool = gained[contract.crop] >= contract.amount
	var report := {"day": day, "lines": lines, "contract": contract.duplicate(), "done": done, "level": level_info()[0]}
	if done: total += contract.reward
	money += total
	xp += count
	day += 1
	last = gained.duplicate()
	report.total = total
	report.new_level = level_info()[0]
	report.news = rave_news()
	new_contract()
	save_game()
	return report

# ---------- Upgrades ----------

func cost(id: String) -> float:
	var base: float = UP[id].cost * pow(UP[id].g, lv[id])
	return round(base * (1.0 + INFLATION * log(base / 17.0) / log(10.0)))

func unlocked(id: String) -> bool:
	return free_mode or UP[id].req == "" or lv[UP[id].req] > 0

func maxed(id: String) -> bool:
	return lv[id] >= UP[id].max

func affordable(id: String) -> bool:
	return not maxed(id) and unlocked(id) and (free_mode or money >= cost(id))

func buy(id: String) -> bool:
	if not affordable(id): return false
	if not free_mode: money -= cost(id)
	lv[id] += 1
	if id == "dream" and not free_mode: won = true
	recalc()
	save_game()
	return true

## Freier Modus: eine Stufe zurücknehmen.
func lower(id: String) -> bool:
	if not free_mode or lv[id] <= 0: return false
	lv[id] -= 1
	recalc()
	save_game()
	return true

# ---------- Anzeige ----------

func fmt(n: float) -> String:
	if n >= 1e9: return ("%.2f" % (n / 1e9)).replace(".", ",") + " Mrd."
	if n >= 1e7: return ("%.2f" % (n / 1e6)).replace(".", ",") + " Mio."
	var s := str(int(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.right(3) + out
		s = s.left(-3)
	return s + out

func fmt_stat(k: String, v: float) -> String:
	if k in PERCENT: return str(snappedf(v * 100.0, 0.1)).trim_suffix(".0").replace(".", ",") + " %"
	var s := str(snappedf(v, 0.01)).trim_suffix(".0").replace(".", ",")
	if k in FACTOR: return "×" + s
	return s + " s" if k == "time" else s

# ---------- Speichern ----------

func save_game() -> void:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Speichern fehlgeschlagen")
		return
	f.store_string(JSON.stringify({"v": 1, "money": money, "lv": lv, "day": day, "xp": xp, "last": last, "contract": contract, "muted": muted, "vol_music": vol_music, "vol_sfx": vol_sfx, "music_style": music_style, "flashes": flashes, "best_combo": best_combo, "won": won}))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))

func load_game() -> void:
	if not FileAccess.file_exists(path): return
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary:
		# Unlesbaren Spielstand aufheben statt ihn zu überschreiben
		DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".defekt"))
		return
	var l: Dictionary = d.get("lv", {})
	var la: Dictionary = d.get("last", {})
	for k in UP: lv[k] = clampi(int(l.get(k, UP[k].max if free_mode else 0)), 0, UP[k].max)  # neue Upgrades sind im freien Modus gleich voll
	for c in CROPS: last[c] = int(la.get(c, 0))
	money = float(d.get("money", 0))
	day = int(d.get("day", 1))
	xp = int(d.get("xp", 0))
	muted = bool(d.get("muted", false))
	vol_music = clampf(float(d.get("vol_music", 0.7)), 0, 1)
	best_combo = int(d.get("best_combo", 0))
	flashes = bool(d.get("flashes", true))
	music_style = str(d.get("music_style", "techno"))
	vol_sfx = clampf(float(d.get("vol_sfx", 0.7)), 0, 1)
	won = bool(d.get("won", false))
	recalc()
	var c: Dictionary = d.get("contract", {})
	if c.get("crop", "") in CROPS: contract = {"crop": c.crop, "amount": int(c.get("amount", 5)), "reward": float(c.get("reward", 0))}
	else: new_contract()
