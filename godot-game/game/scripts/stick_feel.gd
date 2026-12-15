extends RefCounted
class_name StickFeel
## Stick feel (the old game's Menu > Settings > Controls card, Grigor 2026-11-18): a response curve per stick and axis,
## stick size, which thumb holds which stick, nose-pitch direction per ship, and the flight ring. Saved on the device.
## A curve goes through (dead zone, 0), two middle points and (1, top), smooth and never falling (Fritsch-Carlson).
## Defaults are the old game's: a half push gives about a fifth, so small corrections are easy on a phone.

const PATH := "user://sticks.cfg"
const DEF_UD := {"dz": 0.1, "y1": 0.12, "y2": 0.42, "top": 1.0}
const DEF_SIDE := {"dz": 0.3, "y1": 0.12, "y2": 0.42, "top": 0.8}
const PRESETS := {
	"SOFTER": {"y1": 0.06, "y2": 0.28},
	"DEFAULT": {"y1": 0.12, "y2": 0.42},
	"SHARPER": {"y1": 0.3, "y2": 0.68},
}

## curves: "L" / "R" up-down, "Lx" / "Rx" side to side
static var curves := {"L": DEF_UD.duplicate(), "R": DEF_UD.duplicate(), "Lx": DEF_SIDE.duplicate(), "Rx": DEF_SIDE.duplicate()}
static var radius := 55.0                 # stick size (px from the centre to the rim)
static var mirrored := false              # false: left thumb moves her, right thumb height / throttle
static var invert := {}                   # ship name -> push up = nose down (missing: the ship's own default)
static var ring := true                   # the flight ring round the ship
static var foot := "tap"                  # on foot: "tap" (tap to move + hold menu) | "stick" (the floating stick)
static var _loaded := false


static func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	for k in curves:
		var d: Variant = cf.get_value("curves", k, null)
		if d is Dictionary:
			for f in ["dz", "y1", "y2", "top"]:
				if d.has(f):
					curves[k][f] = float(d[f])
	radius = float(cf.get_value("sticks", "radius", radius))
	mirrored = bool(cf.get_value("sticks", "mirrored", mirrored))
	ring = bool(cf.get_value("sticks", "ring", ring))
	foot = str(cf.get_value("sticks", "foot", foot))
	var inv: Variant = cf.get_value("sticks", "invert", {})
	if inv is Dictionary:
		invert = inv


static func save() -> void:
	var cf := ConfigFile.new()
	for k in curves:
		cf.set_value("curves", k, curves[k])
	cf.set_value("sticks", "radius", radius)
	cf.set_value("sticks", "mirrored", mirrored)
	cf.set_value("sticks", "ring", ring)
	cf.set_value("sticks", "invert", invert)
	cf.set_value("sticks", "foot", foot)
	cf.save(PATH)


static func reset(k: String) -> void:
	curves[k] = (DEF_SIDE if k.ends_with("x") else DEF_UD).duplicate()


static func preset(k: String, name: String) -> void:
	for f in PRESETS[name]:
		curves[k][f] = PRESETS[name][f]


## the curve's four points
static func points(k: String) -> Array:
	var c: Dictionary = curves[k]
	var dz: float = c["dz"]
	var t: float = c["top"]
	return [Vector2(dz, 0.0), Vector2(dz + (1.0 - dz) / 3.0, minf(c["y1"], t)), Vector2(dz + (1.0 - dz) * 2.0 / 3.0, clampf(c["y2"], minf(c["y1"], t), t)), Vector2(1.0, t)]


## 0..1 push -> 0..top, smooth and monotone
static func f(k: String, v: float) -> float:
	var p := points(k)
	if v <= p[0].x:
		return 0.0
	if v >= 1.0:
		return p[3].y
	var n := p.size()
	var d := []
	var m := []
	for i in n - 1:
		d.append((p[i + 1].y - p[i].y) / maxf(p[i + 1].x - p[i].x, 1e-5))
	m.append(d[0])
	for i in range(1, n - 1):
		m.append(0.0 if d[i - 1] * d[i] <= 0.0 else (d[i - 1] + d[i]) * 0.5)
	m.append(d[n - 2])
	for i in n - 1:
		if absf(d[i]) < 1e-6:
			m[i] = 0.0
			m[i + 1] = 0.0
			continue
		var a: float = m[i] / d[i]
		var b: float = m[i + 1] / d[i]
		var s := a * a + b * b
		if s > 9.0:
			var tt := 3.0 / sqrt(s)
			m[i] = tt * a * d[i]
			m[i + 1] = tt * b * d[i]
	var j := 0
	while j < n - 2 and v > p[j + 1].x:
		j += 1
	var hh: float = p[j + 1].x - p[j].x
	var t: float = (v - p[j].x) / hh
	var t2: float = t * t
	var t3: float = t2 * t
	return clampf((2.0 * t3 - 3.0 * t2 + 1.0) * p[j].y + (t3 - 2.0 * t2 + t) * hh * m[j] + (-2.0 * t3 + 3.0 * t2) * p[j + 1].y + (t3 - t2) * hh * m[j + 1], 0.0, 1.0)


static func axis(k: String, v: float) -> float:
	return signf(v) * f(k, minf(1.0, absf(v)))


## a stick as one direction (directional hover move): the curve on the push length, direction kept
static func radial(k: String, v: Vector2) -> Vector2:
	var m := v.length()
	if m < 1e-4:
		return Vector2.ZERO
	return v / m * f(k, minf(1.0, m))


## both axes on their own curves
static func split(k: String, v: Vector2) -> Vector2:
	return Vector2(axis(k + "x", v.x), axis(k, v.y))


static func invert_for(ship: String, def: bool) -> bool:
	return bool(invert.get(ship, def))
