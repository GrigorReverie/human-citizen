extends MultiMeshInstance3D
## What the rover's tyres throw up, by the ground each side rolls on (12-30). Grigor: "The lift off of dust or whatever
## behind the tires should also be adaptive like that" (as her tracks are); 12-29: "more and finer sand", the heavy
## clods only for "actual mud"; 12-25: "speckles of pixels" that lift and drift with the wind.
##   sand       many fine grains, as he liked them        packed earth  thinner, lower, paler, a few small stones
##   red land   red dust      salt  fine white powder that hangs a little longer, and flakes of crust
##   forest     no cloud: needles, leaf bits and dark crumbs      meadow  torn blades of grass, hardly any dust
##   mud        heavy clods      rain-soaked ground  no dust: small dark flecks and a little water
##   water      spray off all six wheels, and drips for a while after
##   pad, rock  nothing off clean tyres; what they carry (sand, mud, water) flies off and runs out; a hard stop smokes
## One MultiMesh, one draw, hidden when nothing flies. A grain is written once and flown by rover_spray.gdshader.

const CAP := 760
const GRAIN := 0
const CLOD := 1
const BLADE := 2
const DROP := 3
const SMOKE := 4
# (dust in the air is a shade paler than the ground it left, or it reads as grit lying there)
const SAND := Color(1.0, 0.76, 0.50)
const EARTH := Color(0.96, 0.78, 0.58)
const SALT := Color(1.06, 1.12, 1.22)       # over 1: the warm sun takes the blue back out, and it reads white
const RED := Color(0.98, 0.58, 0.40)
const SOIL := Color(0.30, 0.24, 0.17)
const MUD := Color(0.45, 0.315, 0.215)
const STONE := Color(0.52, 0.47, 0.42)
const GRASS := [Color(0.52, 0.70, 0.26), Color(0.70, 0.82, 0.36), Color(0.27, 0.42, 0.16), Color(0.86, 0.84, 0.48)]
const LITTER := [Color(0.50, 0.33, 0.17), Color(0.74, 0.50, 0.24), Color(0.26, 0.19, 0.13), Color(0.84, 0.64, 0.34)]
const WATER := [Color(0.82, 1.00, 1.16), Color(0.62, 0.84, 1.02), Color(0.98, 1.10, 1.22)]

var main
var rv
var flying := 0                 # grains in the air or lying where they fell (tests)
var thrown := {}                # how many of each kind since the start (tests)
var last := [{}, {}]            # the ground under the left and right rear wheels
var _t := 0.0
var _until := 0.0               # when the last of them is gone
var _head := 0
var _seen := Vector2(INF, INF)
var _mat := ShaderMaterial.new()
var _rng := RandomNumberGenerator.new()


func setup(m, rover) -> void:
	main = m
	rv = rover
	top_level = true
	global_transform = Transform3D.IDENTITY
	_rng.seed = 1230
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = q
	multimesh.instance_count = CAP
	multimesh.visible_instance_count = 0
	_mat.shader = load("res://pixel/burro/rover_spray.gdshader")
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-1e5, -1e3, -1e5), Vector3(2e5, 3e3, 2e5))      # the grains are where the shader puts them
	visible = false


## the ground a wheel rolls on, in shares 0..1
func ground_at(p: Vector3, wet: bool, bog: float) -> Dictionary:
	var k: Color = main.ground.kinds_at(p.x, p.z)
	var hard: float = rv.hard_at(p, k)
	var tint: float = main.ground.tint_at(p.x, p.z) if main.ground.has_method("tint_at") else 0.0
	var give := 1.0 - hard
	var lawn := smoothstep(ValleyMap.CLEARING_R + 6.0, ValleyMap.CLEARING_R - 10.0, Vector2(p.x, p.z).distance_to(ValleyMap.CLEARING))
	var town := Rect2(ValleyMap.OUTPOST).grow(6.0)
	var soak := 0.0
	var play = main.get("play")
	if play != null and play.on("surface"):
		soak = smoothstep(0.25, 0.7, float(play.surface._soaked))
	var muddy := smoothstep(0.2, 0.5, bog) * give
	give *= 1.0 - muddy                      # mud hides the grass or needles it lies in
	return {"hard": hard, "pad": 1.0 if hard >= 1.0 and k.b < 0.8 else 0.0, "wet": 1.0 if wet else 0.0,
		"mud": muddy, "lawn": lawn * give, "forest": smoothstep(0.25, 0.75, k.r) * (1.0 - lawn) * give,
		"pack": maxf(k.a * 0.9, 0.7 if town.has_point(Vector2(p.x, p.z)) else 0.0) * give,
		"salt": maxf(tint, 0.0) * give, "red": maxf(-tint, 0.0), "soak": soak * (1.0 - hard)}


## one frame of driving. load = what each side's tyres carry (x sand, y mud, z water), skid 0..1
func step(delta: float, spd: float, wet: bool, bog: float, load: Array, skid: float, drip: float) -> void:
	if flying > 0:
		_t += delta
		_mat.set_shader_parameter("now", _t)
		if _t > _until:
			flying = 0
			_t = 0.0
			_until = 0.0
			_head = 0
			multimesh.visible_instance_count = 0
			visible = false
	if delta <= 0.0:
		return
	var a := absf(spd)
	var bt := Basis(Vector3.UP, rv.heading)
	if drip > 0.0 and not wet:
		for i in _count(16.0 * drip, delta):
			var u: Vector3 = rv.position + bt * Vector3(_rng.randf_range(rv.AXLE_R, rv.AXLE_F), 0.45, _rng.randf_range(-0.9, 0.9) * rv.TRACK)
			_throw(DROP, u, Vector3.ZERO, 0.5, 9.0, 0.3, 1.0, WATER[1], rv.position.y)
	if a < 0.8:
		return
	var here := Vector2(rv.position.x, rv.position.z)
	var look := _seen.distance_to(here) > 0.4
	if look:
		_seen = here
	var back := -signf(spd)                 # it flies away from where she goes
	var go := smoothstep(1.0, 7.0, a)
	for si in 2:
		var sz: float = [-rv.TRACK, rv.TRACK][si]
		if look or (last[si] as Dictionary).is_empty():
			last[si] = ground_at(rv.position + bt * Vector3(rv.AXLE_R if back < 0.0 else rv.AXLE_F, 0, sz), wet, bog)
		_side(delta, a, back, go, bt, sz, last[si], load[si], skid)


func _side(d: float, a: float, back: float, go: float, bt: Basis, sz: float, g: Dictionary, l: Vector3, skid: float) -> void:
	var at: Vector3 = rv.position + bt * Vector3(rv.AXLE_R - 0.37 * rv.WR if back < 0.0 else rv.AXLE_F + 0.48 * rv.WR, 0, sz)
	at.y = main.ground.height_at(at.x, at.z)
	var side := signf(sz)
	if g.wet > 0.5:
		# through water: a fan off every wheel, thrown out to the side and back
		for i in _count(270.0 * smoothstep(0.6, 4.0, a), d):
			var w: Vector3 = rv.position + bt * Vector3([rv.AXLE_F, rv.AXLE_F, rv.AXLE_M, rv.AXLE_R][_rng.randi() % 4] + back * 0.4, 0, sz * 1.0 + 0.17 * signf(sz))
			w.y = rv.position.y + 0.25
			var up := _rng.randf_range(1.2, 3.8) * (0.6 + a * 0.09)
			_throw(DROP, w, bt * Vector3(back * _rng.randf_range(0.0, 2.2), up, side * _rng.randf_range(0.4, 2.4)), 0.9, 9.0, 0.5,
				float(1 + _rng.randi() % 4), _of(WATER), w.y)
		return
	var dry: float = 1.0 - maxf(g.mud, g.soak)
	var open: float = (1.0 - g.hard) * (1.0 - g.forest) * (1.0 - g.lawn)
	# dust: how much, what colour, how high and how long it hangs
	var ground := SAND.lerp(EARTH, g.pack).lerp(RED, g.red).lerp(SALT, g.salt).lerp(SOIL, g.forest).lerp(SOIL.lightened(0.12), g.lawn)
	var much: float = 220.0 * dry * (open * (1.0 - 0.45 * g.pack) + 0.08 * g.forest + 0.04 * g.lawn) * (1.0 + 0.7 * skid * open)
	var low: float = maxf(0.45 * g.pack, 0.4 * maxf(g.forest, g.lawn))
	for i in _count(much * go, d):
		_dust(at, bt, back, sz, a, ground, low, g.salt)
	# hard ground: what the tyres still carry
	if g.hard > 0.05:
		for i in _count(80.0 * g.hard * smoothstep(0.05, 0.9, l.x) * go, d):
			_dust(at, bt, back, sz, a, SAND.lerp(RED, g.red).lerp(SALT, g.salt), 0.5, 0.0)
		for i in _count(34.0 * g.hard * smoothstep(0.05, 0.9, l.y) * go, d):
			_bit(CLOD, at, bt, back, sz, a, 0.8, float(1 + _rng.randi() % 3), MUD, 0.9)
		if g.pad < 0.5:
			for i in _count(5.0 * g.hard * go, d):         # bare rock: a chip now and then
				_bit(CLOD, at, bt, back, sz, a, 0.9, float(1 + _rng.randi() % 2), STONE, 0.9)
		for i in _count(110.0 * g.hard * skid, d):         # rubber
			_throw(SMOKE, at + bt * Vector3(_rng.randf_range(0.0, 1.8) * -back, 0.1, _rng.randf_range(-0.3, 0.3)),
				bt * Vector3(back * _rng.randf_range(-1.6, 0.8), _rng.randf_range(0.2, 0.9), _rng.randf_range(-0.5, 0.5)), 0.95, -0.5, 1.6,
				1.0 if _rng.randf() < 0.6 else 2.0, Color(1.02, 1.08, 1.16).darkened(_rng.randf() * 0.25), -1e6)
	# wet tyres hiss a fine low spray, on whatever doesn't drink it
	for i in _count(75.0 * maxf(g.hard, 0.35 * g.pack) * smoothstep(0.1, 0.9, l.z) * go, d):
		_bit(DROP, at, bt, back, sz, a, 0.75, 1.0 if _rng.randf() < 0.7 else 2.0, _of(WATER), 0.6)
	# mud: the heavy clods
	for i in _count(105.0 * g.mud * smoothstep(0.8, 4.0, a), d):
		var m := float(3 + _rng.randi() % 3 + (_rng.randi() % 4 if _rng.randf() < 0.45 else 0))
		_bit(CLOD, at, bt, back, sz, a, 1.0, m, MUD.lightened(_rng.randf() * 0.06) if _rng.randf() < 0.6 else MUD.darkened(0.22), 1.0)
	# rain-soaked: flecks of wet earth and a little of the water with it
	if g.soak > 0.05 and g.mud < 0.95:
		var turf: float = maxf(g.forest, g.lawn)
		for i in _count(64.0 * g.soak * (1.0 - g.mud) * go, d):
			_bit(CLOD, at, bt, back, sz, a, 0.75, float(1 + _rng.randi() % 2 + int(_rng.randf() < 0.12)), ground.lerp(SOIL, 0.35).darkened(0.22), 0.8)
		for i in _count(34.0 * g.soak * (1.0 - 0.4 * turf) * go, d):
			_bit(DROP, at, bt, back, sz, a, 0.8, 1.0, _of(WATER).lerp(ground, 0.35), 0.6)
	# what lies on it: torn grass, needles and crumbs, small stones, flakes of salt
	for i in _count(66.0 * g.lawn * (1.0 + skid) * go, d):
		_bit(BLADE, at, bt, back, sz, a, 0.95, 3.0 if _rng.randf() < 0.6 else 5.0, _of(GRASS), 1.0, 5.0, 1.8)
	for i in _count(16.0 * g.lawn * (1.0 + 2.0 * skid) * go, d):          # and the turf's own crumbs
		_bit(CLOD, at, bt, back, sz, a, 0.8, float(1 + _rng.randi() % 3), SOIL.lightened(_rng.randf() * 0.1), 0.9)
	for i in _count(70.0 * g.forest * (1.0 + skid) * go, d):
		if _rng.randf() < 0.65:
			_bit(BLADE, at, bt, back, sz, a, 1.0, 3.0 if _rng.randf() < 0.6 else 5.0, _of(LITTER), 1.0, 6.0, 1.6)
		else:
			_bit(CLOD, at, bt, back, sz, a, 0.75, float(1 + _rng.randi() % 3), SOIL.lightened(_rng.randf() * 0.12), 0.9)
	for i in _count((3.0 + 6.0 * g.pack) * open * (1.0 - g.salt) * dry * go, d):
		_bit(CLOD, at, bt, back, sz, a, 0.9, float(1 + _rng.randi() % 2), STONE.lerp(ground, 0.4 + 0.4 * g.red), 1.1)
	for i in _count(16.0 * g.salt * dry * go, d):
		_bit(CLOD, at, bt, back, sz, a, 0.75, float(1 + _rng.randi() % 3), SALT, 1.1)


## a grain of dust off a tyre: low = kept near the ground 0..1, hang = floats longer 0..1
func _dust(at: Vector3, bt: Basis, back: float, sz: float, a: float, c: Color, low: float, hang: float) -> void:
	var s := _rng.randf_range(1.3, 1.9 + a * 0.32)
	var an := _rng.randf_range(0.35, 1.35) * (1.0 - 0.55 * low)
	var yaw := _rng.randf_range(-0.7, 0.7)
	var v := Vector3(back * cos(an) * cos(yaw), sin(an), cos(an) * sin(yaw)) * s
	var tone := _rng.randf()
	# most of it the ground's own colour, some of it catching the light, some darker: a cloud, not a pattern
	if tone < 0.4:
		c = c.lerp(Color(1.0, 0.95, 0.84), 0.5 * (1.0 - hang))
	elif tone > 0.75:
		c = c * Color(0.74, 0.62, 0.55).lerp(Color(0.80, 0.80, 0.84), hang)
	_throw(GRAIN, at + bt * Vector3(_rng.randf_range(-0.2, 0.2), 0.08, _rng.randf_range(-0.2, 0.2)), bt * v,
		(1.25 + 0.7 * hang) * _rng.randf_range(0.5, 1.0), 2.4 - 1.5 * hang, 1.0 + 0.9 * hang, 1.0 if _rng.randf() < 0.8 else 2.0, c, at.y)


## something with weight: flung in an arc, lies a moment where it drops
func _bit(kind: int, at: Vector3, bt: Basis, back: float, sz: float, a: float, high: float, px: float, c: Color, life: float, pull := 9.8, drag := 0.35) -> void:
	var s := _rng.randf_range(2.2, 3.2 + a * 0.3) * high
	var an := _rng.randf_range(0.5, 1.3)
	var yaw := _rng.randf_range(-0.5, 0.5)
	_throw(kind, at + bt * Vector3(0, 0.12, _rng.randf_range(-0.2, 0.2)), bt * Vector3(back * cos(an) * cos(yaw), sin(an), cos(an) * sin(yaw)) * s,
		life * _rng.randf_range(0.75, 1.0), pull, drag, px, c, at.y)


## n this frame for a rate a second (the fraction by chance, so slow rates still come)
func _count(rate: float, d: float) -> int:
	return int(rate * minf(d, 0.1) + _rng.randf()) if rate > 0.01 else 0


func _of(a: Array) -> Color:
	return a[_rng.randi() % a.size()]


func _throw(kind: int, p: Vector3, v: Vector3, life: float, pull: float, drag: float, px: float, c: Color, floor_y: float) -> void:
	# seconds until it lands (Newton, from the arc without air)
	var h := maxf(p.y - floor_y, 0.0)
	var land := life
	if pull > 0.0:
		var t := (v.y + sqrt(v.y * v.y + 2.0 * pull * h)) / pull
		for i in 4:
			var e := exp(-drag * t)
			var y := h + (v.y + pull / drag) * (1.0 - e) / drag - pull * t / drag
			var vy := (v.y + pull / drag) * e - pull / drag
			if vy > -0.05:
				break
			t = maxf(t - y / vy, 0.0)
		land = minf(t, life)
	if kind == DROP or kind == GRAIN:
		life = land                      # water is gone when it lands, and dust is ground again
	multimesh.set_instance_transform(_head, Transform3D(Basis(v, Vector3(_t, life, land), Vector3(pull, drag, px)), p))
	multimesh.set_instance_color(_head, c)
	multimesh.set_instance_custom_data(_head, Color(kind, _rng.randf(), 0, 0))
	_head = (_head + 1) % CAP
	flying = mini(flying + 1, CAP)
	multimesh.visible_instance_count = flying
	_until = maxf(_until, _t + life)
	thrown[kind] = int(thrown.get(kind, 0)) + 1
	visible = true
