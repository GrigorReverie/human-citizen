class_name AlleyAir
extends Node3D
## Steam, mist and fire of a city's back alleys (AlleyKit.air), as soft puffs. However many alleys there are, only the few
## round him are alive: MOST nodes, moved to the nearest spots.
const MOST := 5
const NEAR := 26.0
const LOOK := {      # amount, life s, speed, puff m, colours at the start / a fifth in / the end
	"steam": [14, 2.6, 0.75, 1.0, Color(0.80, 0.78, 0.76, 0.0), Color(0.80, 0.78, 0.76, 0.34), Color(0.80, 0.78, 0.76, 0.0)],
	"mist": [7, 3.2, 0.25, 0.8, Color(0.82, 0.82, 0.82, 0.0), Color(0.82, 0.82, 0.82, 0.16), Color(0.82, 0.82, 0.82, 0.0)]}

var main
var see: SeePast = null            # steam from a wall that has given way goes with it
var spots: Array = []                  # [kind, where]
var _live := {}                        # number in spots -> its nodes
var _t := 0.0


func setup(m, list: Array) -> void:
	main = m
	spots = list


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.4
	var at: Vector3 = main.rig.target.global_position
	var near: Array = []
	for i in spots.size():
		var d: float = at.distance_to(spots[i][1])
		if d < NEAR and not (see != null and spots[i][0] == "steam" and see.leant(spots[i][1], at)):
			near.append([d, i])
	near.sort()
	var want: Array = near.slice(0, MOST).map(func(e): return e[1])
	for i in _live.keys():
		if not i in want:
			for n in _live[i]:
				n.queue_free()
			_live.erase(i)
	for i in want:
		if not _live.has(i):
			_live[i] = V3Camp.fire_puffs(main) if spots[i][0] == "fire" else [_puff(spots[i][0])]
			for n in _live[i]:
				n.position = spots[i][1]
				n.preprocess = n.lifetime
				add_child(n)


func _puff(kind: String) -> CPUParticles3D:
	var l: Array = LOOK[kind]
	var pf := CPUParticles3D.new()
	pf.amount = l[0]
	pf.lifetime = l[1]
	pf.direction = Vector3.UP
	pf.spread = 16.0
	pf.gravity = Vector3(0.25, 0.25, -0.1)
	pf.initial_velocity_min = l[2] * 0.7
	pf.initial_velocity_max = l[2] * 1.2
	pf.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	pf.emission_sphere_radius = 0.14 if kind == "steam" else 0.4
	var q := QuadMesh.new()
	q.size = Vector2(l[3], l[3])
	q.material = main._fire.mesh.material
	pf.mesh = q
	var g := Gradient.new()
	g.set_color(0, l[4])
	g.add_point(0.2, l[5])
	g.set_color(g.get_point_count() - 1, l[6])
	pf.color_ramp = g
	return pf
