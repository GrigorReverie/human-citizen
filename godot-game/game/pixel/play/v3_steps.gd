class_name V3Steps
extends GroundSpray
## Every step on foot (01-01, Grigor: "walking through the lava field feels a little off. I figured it would be ashes on the
## floor, so like dust should be coming up a little bit ... I want the footprints, the effect of footprints, the effect of
## walking and things like that to be more distinguishable between biomes and especially between different surfaces").
## Evening of 01-01, after playing it: "The foot print effects ... are a little too large and too many". So a step throws a
## pinch, not a cloud: single art pixels, low over the ground, gone in a second. What tells the grounds apart is the kind of
## stuff and the print, not how much of it flies.
## TrailMap asks step() for each print it lays, his, the squad's, townsfolk's, raiders' and animals' alike; GroundKind says
## what lies there. Three things come out of it:
##   the print   which material it is pressed into (ground.gdshader draws each its own way) and how deep
##   the kick    what the boot throws up there: a little sand, a slow grey cloud off the ash, flakes off the salt crust,
##               powder snow, torn blades, leaves, bits of stone; more when running, none off rock or wet ground
##   the boots   what they bring along: sand, ash, mud or water printed on the next hard floor, less with each step

const CAP := 260
const NEAR := 42.0               # metres from him: further off a step throws nothing
## what boots bring along (the shader's own list: step_dirt in ground.gdshader)
const CLEAN := 0
const C_SAND := 1
const C_RED := 2
const C_SALT := 3
const C_ASH := 4
const C_MUD := 5
const C_WATER := 6
const C_SOIL := 7
const BRINGS := [C_SAND, C_SAND, C_SALT, C_ASH, C_SOIL, CLEAN, C_MUD, C_WATER, CLEAN, C_RED]       # by GroundKind

var main
var on := true                   # link steps=0: prints and dust as before 01-01 (to compare)
var boots := {}                  # walker key -> [what, how much 0..1, when]
var last := {}                   # walker key -> the kind of ground of their last step (sounds, tests)
var _pace := {}                  # 2 m square -> [kind, deep] (asked every frame by whoever walks)


func setup(m) -> void:
	main = m
	start(CAP)
	_mat.set_shader_parameter("grain_k", 0.55)
	on = String(m.get("opts").get("steps", "1")) != "0"


func _process(delta: float) -> void:
	if CaptainSprite.lava != null and not CaptainSprite.lava.landed.is_connected(_landed):
		CaptainSprite.lava.landed.connect(_landed)
	tick(delta)


## feet come down after a leap over a stream: a thump of whatever lies there
func _landed(at: Vector3) -> void:
	var d := Vector2(main.captain.global_position.x - at.x, main.captain.global_position.z - at.z)
	for k in 2:
		_kick(GroundKind.at(main, at.x, at.z), Vector2(at.x, at.z), d if d.length() > 0.01 else Vector2(1, 0), 1.0, 1.0, [CLEAN, 0.0])


## one step: q where, d the way they go, run 0..1, size 1 for a person. Returns [kind, load 0..7, depth 0..1]; kind -1: no print
func step(key: String, q: Vector2, d: Vector2, run: float, size := 1.0) -> Array:
	if key == "him" and main.cs != null and CaptainSprite.lava != null and CaptainSprite.lava.leaping(main.cs):
		return [-1, 0, 0.0]                          # in the air over a stream
	var g := GroundKind.at(main, q.x, q.y)
	var k: int = g.kind
	last[key] = k
	var b: Array = boots.get(key, [CLEAN, 0.0])
	if g.wet > 0.06:
		boots[key] = [C_WATER, 1.0]
		return [-1, 0, 0.0]
	var out := [k, roundi(run * 7.0), 0.62 + 0.25 * run]
	if k == GroundKind.HARD:
		var much: float = b[1]
		out = [k, b[0], much * 0.55] if much > 0.06 and b[0] != CLEAN else [-1, 0, 0.0]
		_kick(g, q, d, run, size, b)
		b[1] = much * (0.80 if b[0] in [C_WATER, C_MUD] else 0.72)
		boots[key] = b
		return out
	_kick(g, q, d, run, size, b)
	var c: int = C_MUD if g.soak > 0.5 and not k in [GroundKind.SNOW, GroundKind.GRASS] else BRINGS[k]
	if k == GroundKind.GRASS and b[0] != CLEAN:
		b[1] = float(b[1]) * 0.7                     # grass wipes them
	elif c == b[0] or float(b[1]) < 0.3:
		b = [c, minf(float(b[1]) + 0.34, 1.0)]
	else:
		b[1] = float(b[1]) - 0.34                    # the new dirt first rubs the old off
	boots[key] = b
	if k == GroundKind.MUD or g.soak > 0.5:
		out[2] = 1.0
	return out


## what the ground leaves of a walk, and how deep and with what gait they go (V3Surface asks every frame)
func going(x: float, z: float) -> Dictionary:
	var c := Vector2i(floori(x * 0.5), floori(z * 0.5))
	var g = _pace.get(c)
	if g == null:
		if _pace.size() > 400:
			_pace.clear()
		var a := GroundKind.at(main, c.x * 2.0 + 1.0, c.y * 2.0 + 1.0)
		g = (GroundKind.KINDS[a.kind] as Dictionary).duplicate()
		g["kind"] = a.kind
		if a.kind == GroundKind.SAND and a.deep > 0.5:                 # the dune sea: loose to the ankles
			g["pace"] = 0.90
			g["in"] = 0.03
			g["gait"] = &"sand"
			g["coat"] = &"sand"
		elif a.kind == GroundKind.ASH:
			g["pace"] = lerpf(0.96, 0.86, a.ash)
			g["in"] = 0.055 * a.ash
			g["gait"] = &"sand" if a.ash > 0.5 else &""
		if not on:
			g.merge({"pace": 1.0, "in": 0.0, "gait": &"", "coat": &""}, true)
		_pace[c] = g
	return g


## the game's numbers jumped: the squares are others now
func shift() -> void:
	_pace.clear()


# ------------------------------------------------------------------ what a boot throws up
func _kick(g: Dictionary, q: Vector2, d: Vector2, run: float, size: float, b: Array) -> void:
	if not on or main.captain == null:
		return
	var c: Vector3 = main.captain.global_position
	var off := Vector2(q.x - c.x, q.y - c.z).length()
	if off > NEAR:
		return
	var few := size * (1.0 if off < 22.0 else 0.5)                    # further off half as much
	var w := d.normalized()
	var p := Vector3(q.x, main.ground.height_at(q.x, q.y), q.y)
	var dry: float = 1.0 - g.soak
	match int(g.kind):
		GroundKind.ASH:
			# it hangs: a low grey cloud that spreads and drifts off, and a few black cinders that don't
			var a: float = g.ash * dry
			_cloud(p, w, _n(lerpf(12.0, 19.0, run) * a * few), ASH, 0.48 + 0.34 * run, 0.22, 1.9, lerpf(1.1, 1.5, run), run)
			_bits(CLOD, p, w, _n(lerpf(0.5, 1.6, run) * few), [CINDER, CINDER.lightened(0.08)], 0.75 + 0.45 * run, 1)
		GroundKind.SALT:
			_cloud(p, w, _n(lerpf(1.0, 3.5, run) * dry * few), [SALT], 0.35 + 0.35 * run, 1.2, 1.8, 0.9, run)
			_bits(CLOD, p, w, _n(lerpf(1.4, 3.4, run) * few), [SALT, SALT.darkened(0.12), SALT], 0.75 + 0.5 * run, 2)
		GroundKind.SNOW:
			_cloud(p, w, _n(lerpf(2.2, 7.0, run) * few), [SNOW, SNOW.darkened(0.06)], 0.48 + 0.4 * run, 2.2, 1.6, 0.9, run)
		GroundKind.LITTER:
			_bits(BLADE, p, w, _n(lerpf(1.0, 2.8, run) * few), LITTER, 0.6 + 0.45 * run, 3, 4.5, 2.0)
			_bits(CLOD, p, w, _n(lerpf(0.3, 1.1, run) * few), [SOIL, SOIL.lightened(0.1)], 0.6 + 0.4 * run, 1)
		GroundKind.GRASS:
			_bits(BLADE, p, w, _n(lerpf(0.5, 2.0, run) * few), GRASS, 0.6 + 0.45 * run, 3, 4.5, 2.0)
		GroundKind.MUD:
			pass                                                         # (V3Surface throws the clods, with the sink and the splash)
		GroundKind.HARD:
			if g.pad < 0.5:
				_bits(CLOD, p, w, _n(0.7 * run * few), [STONE, STONE.lightened(0.15)], 0.75, 1)
			if float(b[1]) > 0.2 and int(b[0]) in [C_SAND, C_RED, C_SALT, C_ASH]:       # off the soles
				_cloud(p, w, _n(2.4 * float(b[1]) * few), [[SAND, RED, SALT, ASH[0]][int(b[0]) - 1]], 0.35, 1.6, 2.2, 0.6, run)
			elif float(b[1]) > 0.4 and int(b[0]) == C_WATER:
				_bits(DROP, p, w, _n(1.2 * float(b[1]) * few), WATER, 0.55, 1)
		_:
			var dust: Color = g.dust
			var n: float = {GroundKind.PACK: 0.45, GroundKind.RED: 0.9}.get(g.kind, 1.0) * (1.0 + 0.5 * g.deep)
			_cloud(p, w, _n(lerpf(2.2, 7.0, run) * n * dry * few), [dust, dust.lightened(0.12), dust * Color(0.78, 0.68, 0.60)],
					(0.40 + 0.38 * run) * (0.7 if g.kind == GroundKind.PACK else 1.0), 3.0, 1.8, 0.85, run)
			if g.kind != GroundKind.SAND:
				_bits(CLOD, p, w, _n(lerpf(0.1, 0.8, run) * few), [STONE.lerp(dust, 0.5)], 0.7 + 0.4 * run, 1)
			if g.soak > 0.3:
				_bits(CLOD, p, w, _n(lerpf(0.5, 1.6, run) * g.soak * few), [dust.darkened(0.55)], 0.6 + 0.4 * run, 1)
				_bits(DROP, p, w, _n(lerpf(0.5, 1.6, run) * g.soak * few), WATER, 0.55 + 0.3 * run, 1)


## n by chance, so that a third of a grain is one every third step
func _n(x: float) -> int:
	return int(x + _rng.randf())


## fine stuff pushed up round the boot and out behind it: v how hard, pull how fast it sinks, drag, life
func _cloud(p: Vector3, w: Vector2, n: int, cs: Array, v: float, pull: float, drag: float, life: float, run: float) -> void:
	for i in n:
		var a := _rng.randf() * TAU
		var r := Vector2(cos(a), sin(a)) * _rng.randf_range(0.2, 1.0) * v - w * v * (0.35 + 0.9 * run) * _rng.randf()
		var at := p + Vector3(cos(a) * 0.12 + w.x * 0.1, 0.03, sin(a) * 0.12 + w.y * 0.1)
		var c: Color = cs[_rng.randi() % cs.size()]
		_throw(GRAIN, at, Vector3(r.x, _rng.randf_range(0.35, 1.25) * v, r.y), life * _rng.randf_range(0.45, 1.0), pull, drag,
				1.0, c, p.y)


## things with some weight: flakes, leaves, blades, chips. big = the most art pixels one is across
func _bits(kind: int, p: Vector3, w: Vector2, n: int, cs: Array, v: float, big: int, pull := 9.8, drag := 0.5) -> void:
	for i in n:
		var a := _rng.randf() * TAU
		var s := _rng.randf_range(0.5, 1.2) * v
		var px := float(1 + _rng.randi() % big) if kind != BLADE else (2.0 if _rng.randf() < 0.6 else float(big))
		_throw(kind, p + Vector3(w.x * 0.14, 0.05, w.y * 0.14), Vector3(cos(a) * s * 0.55 - w.x * s * 0.4, s * 1.35, sin(a) * s * 0.55 - w.y * s * 0.4),
				_rng.randf_range(0.6, 1.0), pull, drag, px, cs[_rng.randi() % cs.size()], p.y)
