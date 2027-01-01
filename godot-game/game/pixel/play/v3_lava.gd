class_name V3Lava
extends Node3D
## What lava does to whoever comes near it (01-01, Grigor: "It should feel dangerous ... There should be consequences for
## the lava field"). Where it lies and how wide it is: PlanetSights.lava, the same for the ground, the map and everybody.
##   a wide one (yellow on the map): nobody walks or drives in (valley_main._solid_still, V3Walk, Fauna); its edge burns
##   a red stream (at most 3 m): whoever runs at it leaps over, whoever walks through scorches the soles, and nobody can
##   stand on it. The rover rolls over it; when she stops there her tyres soften and she limps until they have cooled
##   a dark bridge of crust across a wide one carries everybody
## The leap is everyone's (CaptainSprite.drive asks feel() for each person it draws, as it does V3Surface).
const NEAR := 70.0               # metres from lava within which anything here is worked out
const EDGE := 0.7                # PlanetSights.heat from which the edge of a wide one burns
const SOLES := 0.55              # seconds boots take before the burn comes through
const FROM := 2.4                # m/s: slower than this nobody leaps
const LIFT := 0.62               # metres up in the middle of a leap
const SOFT_S := 2.0              # seconds the rover may stand on a red stream
const LIMP_S := 45.0             # and how long her tyres need to harden again

var main: Node3D
var play: Node
var near := false                # lava lies within NEAR of him
var soles := 0.0                 # how hot his boots are, 0..1
var on_red := false              # he stands in a red stream right now
var tyres := 0.0                 # the rover's, 0..1
var air: LavaAir                 # the heat over it, embers, its light (01-01)
var _t := 0.0
var _who := {}                   # person (instance id) -> {next, hot, leap 0..1 (-1 none), long, dir}
var _warn_t := {}


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	CaptainSprite.lava = self
	air = LavaAir.new()
	add_child(air)
	air.setup(m, self)


func _exit_tree() -> void:
	if CaptainSprite.lava == self:
		CaptainSprite.lava = null


func sights() -> PlanetSights:
	return main.ground.planet.sights if main.ground.planet != null else null


func _process(delta: float) -> void:
	if main == null or main.captain == null or sights() == null:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.5
		near = _look()
		if not near:
			_who.clear()
	if not main.time_run:
		return
	_body(delta)
	_rover(delta)


func _look() -> bool:
	var f: Vector3 = main.captain.global_position if main.captain.visible else main.rig.target.global_position if main.rig.target != null else Vector3.ZERO
	if main.ground.planet_w(f.x, f.z) < 1.0:
		return false
	var si := sights()
	for r in [0.0, 8.0, 20.0, 40.0, NEAR]:
		for k in (1 if r == 0.0 else 10):
			var q := Vector2(f.x, f.z) + Vector2(r, 0.0).rotated(TAU * k / 10.0 + r)
			if si.lava(q.x, q.y).y > 0.0:
				return true
	return false


# ------------------------------------------------------------------ him
func _body(delta: float) -> void:
	var c: Vector3 = main.captain.global_position
	on_red = false
	if not near or not main.captain.visible or main.in_ship(c) != "":
		soles = maxf(0.0, soles - delta * 0.4)
		return
	var si := sights()
	var v := si.lava(c.x, c.z)
	var b = play.body
	var live: bool = b != null and not b.dead and play.on("body")
	var k := 0.35 if V3Surface.sealed(main.cs) else 1.0        # a closed suit keeps most of it out
	on_red = v.x > 0.0 and v.y <= PlanetSights.THIN and not leaping(main.cs)
	if on_red:
		soles = minf(1.0, soles + delta / SOLES * lerpf(1.0, 0.6, 1.0 - k))
		if soles >= 1.0:
			_say("soles", "Your boots are burning! Get off the lava!")
			if live:
				b.damage(delta * 0.22 * k, "the lava")
		return
	soles = maxf(0.0, soles - delta * 0.4)
	if v.x > 0.0 and v.y > PlanetSights.THIN:
		if live:
			b.damage(delta * 0.8 * k, "the lava")               # (nobody walks in; whoever was put there gets out or dies)
		return
	var hot := si.heat(c.x, c.z)
	if hot > EDGE and v.y > PlanetSights.THIN:
		_say("edge", "The heat coming off the lava burns. Step back.")
		if live:
			b.damage(delta * (hot - EDGE) * 0.45 * k, "the lava")


func _say(id: String, t: String) -> void:
	var now := Time.get_ticks_msec() * 0.001
	if now < float(_warn_t.get(id, 0.0)):
		return
	_warn_t[id] = now + 8.0
	play.note(t)


# ------------------------------------------------------------------ everybody: the leap
func leaping(cs: Object) -> bool:
	return float(_who.get(cs.get_instance_id(), {}).get("leap", -1.0)) >= 0.0


## the way he is flying, for valley_main._walk: in the air the thumb can't turn or stop him
func leap_dir() -> Vector3:
	var w: Dictionary = _who.get(main.cs.get_instance_id(), {})
	return w["dir"] if float(w.get("leap", -1.0)) >= 0.0 else Vector3.ZERO


func feel(cs: CaptainSprite, delta: float, speed: float, stance: int) -> void:
	if not near:
		return
	var id := cs.get_instance_id()
	var w: Dictionary = _who.get(id, {})
	if w.is_empty():
		w = {"next": 0.0, "leap": -1.0, "long": 1.0, "dir": Vector3.ZERO}
		_who[id] = w
	if float(w["leap"]) >= 0.0:
		var k := float(w["leap"]) + maxf(speed, 3.0) * delta / float(w["long"])
		w["leap"] = k if k < 1.0 else -1.0
		cs.position.y = LIFT * 4.0 * k * (1.0 - k) if k < 1.0 else 0.0
		if k >= 1.0:
			landed.emit(cs.global_position)
		return
	w["next"] = float(w["next"]) - delta
	if float(w["next"]) > 0.0:
		return
	w["next"] = 0.05
	if speed < FROM and sights().scorch(cs.global_position.x, cs.global_position.z):
		air.burn(id, cs.global_position)
	if speed < FROM or stance != 0 or cs.cave_move != "" or cs.is_down():
		return
	var p := cs.global_position
	var si := sights()
	var d := Vector3(cs.facing.x, 0.0, cs.facing.y).normalized()
	var a := si.lava(p.x + d.x * 0.45, p.z + d.z * 0.45)
	if a.x <= 0.0 or a.y > PlanetSights.THIN:
		return
	# how far across, the way he runs
	for i in range(2, 13):
		var s := 0.45 * i
		var q := si.lava(p.x + d.x * s, p.z + d.z * s)
		if q.x > 0.0 and q.y > PlanetSights.THIN:
			return
		if q.x < -0.1:
			w["leap"] = 0.0
			w["long"] = s + 0.35
			w["dir"] = d
			return
	# (longer than anyone leaps: he runs along it, and burns)


func lamps() -> Array:
	return air.lamps()


signal landed(at: Vector3)


# ------------------------------------------------------------------ the rover
func _rover(delta: float) -> void:
	var r = main.rover
	tyres = maxf(0.0, tyres - delta / LIMP_S)
	if r == null or not near:
		return
	var si := sights()
	var hot := false
	for o in [Vector2(1.6, 0.9), Vector2(1.6, -0.9), Vector2(-1.6, 0.9), Vector2(-1.6, -0.9)]:
		var q: Vector3 = r.position + Vector3(cos(r.heading), 0, -sin(r.heading)) * o.x + Vector3(sin(r.heading), 0, cos(r.heading)) * o.y
		if si.scorch(q.x, q.z):
			hot = true
			air.burn(int(o.x * 10.0 + o.y * 100.0), Vector3(q.x, main.ground.height_at(q.x, q.z), q.z))
	if not hot:
		return
	tyres = minf(1.0, tyres + delta * (1.0 / SOFT_S if absf(r.speed) < 2.0 else 0.12))
	if r.driving and tyres > 0.5:
		_say("tyres", "The tyres are going soft. Keep her moving, off the lava!")


## what is left of her speed on soft tyres (BurroRover asks)
func tyre_pace() -> float:
	return lerpf(1.0, 0.45, smoothstep(0.45, 1.0, tyres))
