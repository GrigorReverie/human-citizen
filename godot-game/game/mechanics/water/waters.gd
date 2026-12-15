class_name Waters
extends RefCounted
## All the water bodies of one place. The place adds its ponds, lakes, rivers and flooded caves here and hooks it
## to Fx once; then every water mechanic (wading, swimming, treading, currents, prints, rings, wake, cover in
## water, floating bits) works for all of them at once.
##
##   var waters := Waters.new()
##   waters.add(pond); waters.add(river)
##   waters.hook_fx(fx)                 # fx.water_fn / fx.flow_fn / fx.waters, rings on every body's paint
##   waters.add_mover(captain)          # floating bits part round him in any body
##   cover.water_fn = waters.depth_over # how deep a point is under water (hiding)
## Where two bodies overlap (a river running into a lake) the higher surface wins.

var bodies: Array[WaterBody] = []
var rules: WorldRules                  # the world's rules (read live from Fx once hooked): liquids that can't lie here are dry
var fx: Fx
var _movers: Array = []


func add(b: WaterBody) -> WaterBody:
	if not bodies.has(b):
		bodies.append(b)
		for m in _movers:
			b.add_mover(m)
	return b


func remove(b: WaterBody) -> void:
	bodies.erase(b)


func add_mover(n: Node3D) -> void:
	if not _movers.has(n):
		_movers.append(n)
	for b in bodies:
		b.add_mover(n)


func hook_fx(fx: Fx) -> void:
	fx.waters = self
	fx.water_fn = water_y
	fx.flow_fn = flow_at
	self.fx = fx
	for b in bodies:
		b.hook_fx(fx)


## the body whose water is at p (the highest surface where several overlap), or null
func body_at(p: Vector3) -> WaterBody:
	var best: WaterBody = null
	var top := -INF
	for b in bodies:
		if not b.contains(p.x, p.z) or not _open(b):
			continue
		if b.depth_at(p.x, p.z) > 0.0:
			var y := b.surface_y(p.x, p.z)
			if y > top:
				top = y
				best = b
	return best


## water surface height at p, or -INF where it is dry (Fx.water_fn)
func water_y(p: Vector3) -> float:
	var b := body_at(p)
	return b.surface_y(p.x, p.z) if b else -INF


func depth_at(p: Vector3) -> float:
	var b := body_at(p)
	return b.depth_at(p.x, p.z) if b else 0.0


## metres of water over a point (for cover: how much of a body standing there is under the surface)
func depth_over(p: Vector3) -> float:
	var wy := water_y(p)
	return maxf(wy - p.y, 0.0) if wy > -1e8 else 0.0


func flow_at(p: Vector3) -> Vector2:
	var b := body_at(p)
	return b.flow_at(p.x, p.z) if b else Vector2.ZERO


func liquid_at(p: Vector3) -> StringName:
	var b := body_at(p)
	return b.liquid_key() if b else &""


## the ground type a body of water gives the place at p (silt strip, wet sand, gravel bar), or &""
func surface(x: float, z: float, ground_h: float) -> StringName:
	for b in bodies:
		if b.contains(x, z):
			var s := b.surface(x, z, ground_h)
			if s != &"":
				return s
	return &""


func keep_out(x: float, z: float, margin := 1.0) -> bool:
	for b in bodies:
		if b.keep_out(x, z, margin):
			return true
	return false


## the ground with every body's bed cut in
func carve(x: float, z: float, h: float) -> float:
	for b in bodies:
		h = b.carve(x, z, h)
	return h


## a liquid that can't lie open here (vacuum, frozen, boiling) leaves the bed dry for the mechanics
func _open(b: WaterBody) -> bool:
	var r: WorldRules = fx.rules if fx else rules
	if r == null:
		return true
	return r.liquid_ok(b.liquid_key())
