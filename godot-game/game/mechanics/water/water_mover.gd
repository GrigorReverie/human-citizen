class_name WaterMover
extends RefCounted
## How a body moves in water, the same rules for the captain, the effects walker and every NPC (one copy: before
## the library the swim rules were written twice, in scripts/captain.gd and fx/lab/fx_lab_walker.gd).
## Works for any WaterBody through Fx (depth_at, ground_y, flow_at, liquid_at), and reads the world's rules
## (WorldRules: floats in this liquid? how high? how thick is it? does this current knock you over here?).
##
##   var w := WaterMover.new()            # one per body; w.size = height / 1.8 m for children, big aliens ...
##   each physics frame:
##     w.sense(fx, feet_position)         # depth, swimming (with hysteresis), current, liquid, swept off the feet
##     stance = w.stance_ok(stance)       # no kneeling or crawling past shin-deep
##     top = minf(top, w.top_speed())     # a splashing run in the shallows, wading slower to the waist, a slow swim
##     velocity += w.drift()              # the current carries a swimmer, pushes a wader
##     if w.swimming: y velocity = w.float_vy(fx, p, move_dir, moving)   # (or move y to w.float_y(...))
##     w.strokes(fx, p, facing, speed, delta)   # a ring + splash each stroke, a small ring treading water
##     w.update_sink(fx, p)               # metres of the body under the surface (for the see-through water look)
##   w.ground_move() -> &"swim" / &"wade" / &""    (MoveBook picks swim / tread / wade moves from it)
##
## Numbers (pond rounds 1-2, Grigor 2026-12-13, for a 1.8 m body in fresh water): swim from 1.3 m of water (his
## chest), stand again at 1.15; floating, the foot origin hangs 1.22 m under the surface (water at the shoulders,
## the whole head out) or 1.36 m treading water; 0.6 m/s swimming; a stroke every 0.9 m; no kneel or crawl past
## 0.35 m; feet ride up over a rising bed so a swimmer walks out into the shallows.

const SWIM_IN := 1.3
const SWIM_OUT := 1.15
const FLOAT := 1.22
const FLOAT_TREAD := 1.36
const SWIM_TOP := 0.6
const STROKE := 0.9
const NO_LOW := 0.35            # deeper than this: stand up (no kneel, no crawl)
const WADE := 0.3               # deeper than this the walk becomes a wade

var size := 1.0                 # body height / 1.8 m
var depth := 0.0                # metres of liquid over the bed where the body is (0 = dry)
var sink := 0.0                 # metres of the body under the surface
var swimming := false
var swept := false              # the current has taken the feet away (swims, carried downstream)
var bed_walk := false           # in a liquid too light to float in (walks on the bed, slowly)
var flow := Vector2.ZERO        # current at the body, m/s
var shove := Vector2.ZERO       # engine downwash shoving a swimmer across the surface (m/s), set by BodyState
var liquid := &""
var strokes_made := 0           # (tests)
var look_drop := 0.0            # swimming in water shallower than a swimmer floats (a fast riffle): how far the
                                # picture is drawn down so the body lies in the water, not on it
var rules: WorldRules
var _moving := false
var _stroke := 0.0
var _tread := 0.0


func sense(fx: Fx, p: Vector3) -> void:
	if fx == null:
		depth = 0.0
		swimming = false
		swept = false
		flow = Vector2.ZERO
		return
	rules = fx.rules
	depth = fx.depth_at(p)
	if depth <= 0.0:
		liquid = &""
		swimming = false
		swept = false
		bed_walk = false
		flow = Vector2.ZERO
		return
	liquid = fx.liquid_at(p)
	flow = fx.flow_at(p)
	var floats := rules.floats_in(liquid) if rules else true
	bed_walk = not floats and depth > SWIM_IN * size
	if not floats:
		swimming = false
		swept = false
		return
	swept = depth > 0.25 * size and rules != null and rules.knock_down(depth, flow.length(), size)
	if swimming and depth < SWIM_OUT * size and not swept:
		swimming = false
	elif not swimming and (depth > SWIM_IN * size or swept):
		swimming = true


## the stance the water allows (kneeling or crawling only in shallow water)
func stance_ok(stance: int) -> int:
	return 0 if depth > NO_LOW * size and stance != 0 else stance


## top speed (m/s) the water allows; 99 on dry ground
func top_speed() -> float:
	if swimming:
		return rules.swim_top(SWIM_TOP, liquid) * size if rules else SWIM_TOP * size
	var d := depth / size
	if d < 0.08:
		return 99.0
	var k := rules.wade_k(liquid) if rules else 1.0
	if bed_walk:
		return 0.35 * k
	if d < WADE:
		return lerpf(3.0, 1.6, d / WADE) * k
	return lerpf(0.85, 0.4, smoothstep(WADE, 1.05, d)) * k


## what the current does to the body: a swimmer goes with it, a wader is pushed a little (more the deeper)
func drift() -> Vector3:
	var out := Vector3(shove.x, 0.0, shove.y) * (1.0 if swimming else 0.0)
	if flow == Vector2.ZERO:
		return out
	var k := 1.0 if swimming else 0.35 * smoothstep(0.1, 1.0, depth / size)
	return out + Vector3(flow.x, 0.0, flow.y) * k


## how far under the surface the feet hang while floating (deeper and denser liquids hold you higher)
func float_depth(moving: bool) -> float:
	var base := (FLOAT if moving else FLOAT_TREAD) * size
	return rules.float_depth(base, liquid) if rules else base


## where the body's foot origin should be while swimming: FLOAT under the surface, but where the bed comes up
## (here or just ahead) the feet ride up over it, so he swims into the shallows and stands up there
func float_y(fx: Fx, p: Vector3, dir: Vector3, moving: bool) -> float:
	_moving = moving
	var wy: float = fx.ground_y(p) + fx.depth_at(p)
	var ahead := p + (Vector3(dir.x, 0, dir.z).normalized() * 0.45 if Vector2(dir.x, dir.z).length() > 0.01 else Vector3.ZERO)
	return maxf(maxf(fx.ground_y(p), fx.ground_y(ahead) + 0.03), wy - float_depth(moving))


## a vertical speed that eases the body to float_y (for CharacterBody3D bodies)
func float_vy(fx: Fx, p: Vector3, dir: Vector3, moving: bool) -> float:
	return clampf((float_y(fx, p, dir, moving) - p.y) * 5.0, -1.2, 1.5)


## metres of the body under the surface (the sprite hides what is under it and shows it faintly through)
func update_sink(fx: Fx, p: Vector3) -> float:
	look_drop = 0.0
	if fx == null or depth <= 0.0:
		sink = 0.0
	else:
		var wy := fx.ground_y(p) + depth
		if swimming:
			look_drop = maxf(p.y - (wy - float_depth(_moving)), 0.0)
		sink = maxf(wy - (p.y - look_drop), 0.0)
	return sink


## a ring off each stroke, a small ring now and then while treading water
func strokes(fx: Fx, p: Vector3, facing: Vector2, speed: float, delta: float) -> void:
	if not swimming or fx == null:
		return
	var wy: float = fx.ground_y(p) + depth
	var fwd := Vector3(facing.x, 0, facing.y).normalized()
	if speed > 0.1:                     # (own swimming speed, not the current's)
		_stroke += speed * delta
		if _stroke >= STROKE * size:
			_stroke = 0.0
			strokes_made += 1
			fx.ripple(Vector3(p.x, wy, p.z) + fwd * 0.55 * size, 0.9)
			fx.splash(Vector3(p.x, wy, p.z) + fwd * 0.45 * size, 0.18)
	else:
		_tread -= delta
		if _tread <= 0.0:
			_tread = randf_range(1.3, 2.2)
			fx.ripple(Vector3(p.x, wy, p.z) + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2)), 0.35)


## the ground move the water asks for (MoveBook turns it into swim / tread / wade)
func ground_move() -> StringName:
	if swimming:
		return &"swim"
	if depth > WADE * size:
		return &"wade"
	return &""


## how much water the clothes take (CaptainCoat ctx "water")
func coat_water() -> float:
	return sink + (0.35 if swimming else 0.0)
