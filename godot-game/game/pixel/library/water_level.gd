class_name WaterLevel
extends RefCounted
## The water of the game for whoever is in it with more than his boots: how high it stands, where its bed is, which way it
## runs. The land's own height IS the water's where there is some (pixel_ground.height_at, Planet.ground), so the bed lies its
## depth below. Lava and boiling mud are no water, a bridge keeps whatever is on it dry.

const SEA := 1.03
const BRINE := 1.2


## (the surface's height, the bed's, current x, z): what FloatBody asks for
static func at(main, x: float, z: float) -> Vector4:
	var h: float = main.rover_ground(x, z)
	var d := depth(main, x, z, h)
	if d <= 0.0:
		return Vector4(h, h, 0.0, 0.0)
	var f: Vector2 = main.play.surface.flow_at(x, z) if main.get("play") != null and main.play != null and main.play.surface != null else Vector2.ZERO
	return Vector4(h, h - d, f.x, f.y)


## metres of water there, all the way down (V3Surface.water_at stops at two)
static func depth(main, x: float, z: float, h := NAN) -> float:
	var g = main.ground
	if is_nan(h):
		h = main.rover_ground(x, z)
	if g.planet != null and g.planet_w(x, z) >= 1.0:
		var q: Vector4 = g.planet.ground(x, z)
		if q.w <= 0.0 or h > q.x + 0.25 or g.planet.sights.lava(x, z).x > -PlanetSights.CRUST - 0.5 or g.planet.sights.barred(x, z):
			return 0.0
		return q.w
	# the home valley keeps its depths in a picture: read between its dots, or she would drop a step at every one
	var d := 0.0
	var c := Vector2(g.rect.z / g._kimg.get_width(), g.rect.w / g._kimg.get_height())
	var p := Vector2(x - g.rect.x, z - g.rect.y) / c - Vector2(0.5, 0.5)
	var b := p.floor()
	var t := p - b
	for i in 4:
		var o := Vector2(i % 2, i / 2)
		var e := (b + o + Vector2(0.5, 0.5)) * c + Vector2(g.rect.x, g.rect.y)
		d += g.kinds_at(e.x, e.y).g * 2.0 * absf(1.0 - o.x - t.x) * absf(1.0 - o.y - t.y)
	var s = main.play.surface if main.get("play") != null and main.play != null else null
	if s != null:
		var w: float = s.water_at(Vector3(x, h, z))             # (the creek after rain; 0 on the footbridge)
		if w <= 0.0 and g.kinds_at(x, z).g > 0.0:
			return 0.0
		if s._storm_n("creek_up") > 0.004:
			d = maxf(d, w)
	return d if d > 0.02 else 0.0


## how well it carries: brine lifts more than a creek
static func dense(main, x: float, z: float) -> float:
	var g = main.ground
	if g.planet == null or g.planet_w(x, z) < 1.0:
		return 1.0
	if g.planet.sights.liquid_at(x, z) == "brine":
		return BRINE
	return SEA if g.planet.ground(x, z).x <= PlanetRecipe.SEA_Y + 0.05 else 1.0


## The same, remembered: asked for every metre once, read smoothly between. Six places under a hull every picture would cost
## over a millisecond out on the planet; like this it is a tenth of that. One for each vehicle that is in water.
class Net:
	const KEEP := 3.0                    # s until it looks again (a creek rises after rain)
	const MOST := 260
	var main
	var _at := {}
	var _t := 0
	var _o := Vector2i.ZERO

	func _init(m) -> void:
		main = m

	func at(x: float, z: float) -> Vector4:
		var i := floori(x)
		var j := floori(z)
		var u := x - i
		var v := z - j
		return _dot(i, j).lerp(_dot(i + 1, j), u).lerp(_dot(i, j + 1).lerp(_dot(i + 1, j + 1), u), v)

	func _dot(i: int, j: int) -> Vector4:
		var k := Vector2i(i, j)
		var w = _at.get(k)
		if w == null:
			w = WaterLevel.at(main, i, j)
			_at[k] = w
		return w

	## once a picture, before it is asked
	func fresh() -> void:
		var now := Time.get_ticks_msec()
		var p = main.ground.planet
		var o: Vector2i = Vector2i(p.origin) if p != null else Vector2i.ZERO
		if now - _t > KEEP * 1000.0 or _at.size() > MOST or o != _o:
			_at.clear()
			_t = now
			_o = o
