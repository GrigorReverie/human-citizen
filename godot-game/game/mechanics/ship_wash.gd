class_name ShipWash
extends RefCounted
## What a ship's engines do to whatever is under them, for any place and any ship with tilting engine pods
## (Brask: pivots tilt_pod_1..4, exhaust along the pivot's -X). Each jet that points at the ground finds where it
## lands (on the water surface when there is water there):
##   low (power > 0)  -> fx.wash: the hard blast (dust, grit, spray, white mist off water, people duck and brace)
##   high (to ~60 m)  -> fx.downwash: wind only (water ruffles and rings, grass sways, bits drift off, a breeze)
## Water's own look comes from water.gdshader reading the same fx_wash globals, so every WaterBody reacts.
##   ShipWash.blow(fx, ship, power, delta)      # every frame while the engines run; power 0..1 = the hard blast
const PODS := ["tilt_pod_1", "tilt_pod_2", "tilt_pod_3", "tilt_pod_4"]
const SOFT_TOP := 60.0         # m of jet length where the downwash no longer reaches the ground
const SOFT_MAX := 0.32         # downwash strength right under the hard-blast height


## returns how many jets reached the ground
static func blow(fx: Fx, ship: Node3D, power: float, delta: float) -> int:
	if fx == null or not ("pivots" in ship):
		return 0
	var n := 0
	for key in PODS:
		var pv: Node3D = ship.pivots.get(key)
		if pv == null:
			continue
		var pod: Vector3 = pv.global_position
		var jd: Vector3 = (pv.global_basis * Vector3(-1, 0, 0)).normalized()
		if jd.y >= -0.2:
			continue
		var gy := fx.ground_y(pod)
		if fx.water_fn.is_valid():
			var wy: float = fx.water_fn.call(pod)
			if wy > gy:
				gy = wy
		var dist := (pod.y - gy) / -jd.y
		if dist > SOFT_TOP:
			continue
		var hit := pod + jd * dist
		var at := Vector3(hit.x, gy, hit.z)
		if power > 0.01:
			fx.wash(at, 7.0 + dist * 0.4, power * 0.5, delta, jd)
		else:
			var soft := SOFT_MAX * (1.0 - smoothstep(18.0, SOFT_TOP, dist))
			fx.downwash(at, 9.0 + dist * 0.45, soft, jd)
		n += 1
	return n
