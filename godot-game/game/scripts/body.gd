extends RefCounted
class_name Body
## Placeholder people (crew, pad people) until their 8-direction sprites are rendered: a 1.8 m figure
## from primitives. Crew wear the worn grey-brown base with their department colour as a solid shoulder
## yoke and cuffs (no stripes).

const BASE := Color("6f675c")


static func make(main: Node, suit: Color, accent := Color(0, 0, 0, 0), skin := Color("b98a6a"), hair := Color("2b2622")) -> Node3D:
	var root := Node3D.new()
	var m_suit: Material = main.toon(suit, 0.0, 0.0)
	var m_dark: Material = main.toon(Color("2b2d31"), 0.0, 0.0)
	var m_skin: Material = main.toon(skin, 0.0, 0.0)
	var m_hair: Material = main.toon(hair, 0.0, 0.0)
	var m_acc: Material = main.toon(accent if accent.a > 0.0 else suit, 0.0, 0.0)
	var torso := Node3D.new()
	torso.position.y = 0.92
	root.add_child(torso)
	_part(torso, _capsule(0.2, 0.62), m_suit, Vector3(0, 0.3, 0), Vector3(1.0, 1.0, 0.72))
	_part(torso, _capsule(0.21, 0.44), m_acc, Vector3(0, 0.45, 0), Vector3(1.07, 1.0, 0.8))        # shoulder yoke
	_part(torso, _sphere(0.115), m_skin, Vector3(0, 0.75, 0))                                      # head
	_part(torso, _sphere(0.112), m_hair, Vector3(0, 0.80, 0.045), Vector3(1.0, 0.7, 0.95))         # hair: a cap on the crown and the back
	var legs := []
	for sd in [-1, 1]:
		var hip := Node3D.new()
		hip.position = Vector3(0.1 * sd, 0.0, 0)
		torso.add_child(hip)
		_part(hip, _capsule(0.085, 0.56), m_suit, Vector3(0, -0.3, 0))
		_part(hip, _capsule(0.075, 0.44), m_suit, Vector3(0, -0.62, 0))
		_part(hip, _box(Vector3(0.13, 0.1, 0.27)), m_dark, Vector3(0, -0.87, -0.04))
		legs.append(hip)
	var arms := []
	for sd in [-1, 1]:
		var sh := Node3D.new()
		sh.position = Vector3(0.25 * sd, 0.52, 0)
		torso.add_child(sh)
		_part(sh, _capsule(0.065, 0.62), m_suit, Vector3(0.02 * sd, -0.28, 0), Vector3.ONE, Vector3(0, 0, 0.12 * sd))
		_part(sh, _sphere(0.085), m_acc, Vector3(0.0, 0.0, 0))                                         # shoulder cap
		_part(sh, _capsule(0.07, 0.16), m_acc, Vector3(0.045 * sd, -0.5, 0), Vector3.ONE, Vector3(0, 0, 0.12 * sd))   # cuff
		_part(sh, _sphere(0.05), m_skin, Vector3(0.06 * sd, -0.6, 0))
		arms.append(sh)
	root.set_meta("legs", legs)
	root.set_meta("arms", arms)
	root.set_meta("torso", torso)
	return root


## A plain box gun in the right hand (greybox): shown while someone has a weapon out, arm raised toward the target.
static func gun(body: Node3D, on: bool) -> void:
	var arms: Array = body.get_meta("arms")
	var g: Node3D = body.get_meta("gun") if body.has_meta("gun") else null
	if g == null:
		g = Node3D.new()
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.06, 0.28, 0.09)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.12, 0.12, 0.13)
		bm.material = m
		mi.mesh = bm
		mi.position = Vector3(0.06, -0.68, 0)
		g.add_child(mi)
		arms[1].add_child(g)
		body.set_meta("gun", g)
	g.visible = on
	if on:
		arms[1].rotation.x = 1.45


## phase runs with the stride; spd in m/s; wave 0..1 raises the right arm; sit folds the legs.
static func animate(body: Node3D, phase: float, spd: float, wave := 0.0, sit := false) -> void:
	var legs: Array = body.get_meta("legs")
	var arms: Array = body.get_meta("arms")
	var torso: Node3D = body.get_meta("torso")
	var swing := clampf(spd / 4.2, 0.0, 1.0) * 0.75 + (0.25 if spd > 0.05 else 0.0)
	var s := sin(phase)
	if sit:
		legs[0].rotation.x = 1.45
		legs[1].rotation.x = 1.45
		torso.position.y = 0.6
		s = 0.0
	else:
		legs[0].rotation.x = s * swing
		legs[1].rotation.x = -s * swing
		torso.position.y = 0.92
	arms[0].rotation.x = -s * swing * 0.8
	arms[1].rotation.x = lerpf(s * swing * 0.8, 2.7 + sin(phase * 3.0) * 0.25, wave)
	torso.rotation.x = -0.12 * clampf(spd / 4.2, 0.0, 1.0)


## The moves the greybox people draw (the shared move catalogue, mechanics/anim/move_book.gd, falls back to
## the nearest of these for any other move). Body language from the same states as the captain: wading with
## high steps and arms out, swimming low, treading water, high knees in snow and mud, short careful steps on ice,
## leaning into the wind with a forearm up, a hand over the face in dust, hunched in rain, arms crossed in the
## cold, arms over the head in hail, a duck when the engine blast arrives.
const POSES := ["idle", "walk", "run", "wade", "swim", "tread", "snow", "mud", "ice", "sand", "wind_walk", "wind_idle",
		"dust_walk", "rain_walk", "cold_walk", "cold_idle", "hail_walk", "heat_idle", "flinch", "wave"]


static func has_pose(mv: String) -> bool:
	return POSES.has(mv)


## Pose a greybox body for a move from the shared book. phase runs with the stride, spd m/s, once_t 0..1 through
## a one-shot (flinch), delta for easing between poses.
static func pose(body: Node3D, mv: String, phase: float, spd: float, delta: float, once_t := 0.0) -> void:
	var legs: Array = body.get_meta("legs")
	var arms: Array = body.get_meta("arms")
	var torso: Node3D = body.get_meta("torso")
	var s := sin(phase)
	var c := cos(phase)
	var moving := spd > 0.05
	var swing := (clampf(spd / 4.2, 0.0, 1.0) * 0.75 + 0.25) if moving else 0.0
	var leg := [s * swing, -s * swing]
	var arm_x := [-s * swing * 0.8, s * swing * 0.8]
	var arm_z := [0.0, 0.0]
	var lean := -0.12 * clampf(spd / 4.2, 0.0, 1.0)
	var hip_y := 0.92
	match mv:
		"wade", "snow", "mud":
			# high steps to lift each leg up and out, chest forward, arms out for balance
			var hi := 0.55 if mv == "wade" else 0.75
			leg = [maxf(s, -0.3) * hi * (1.0 if moving else 0.0), maxf(-s, -0.3) * hi * (1.0 if moving else 0.0)]
			arm_z = [-0.32, 0.32]
			arm_x = [0.25 - s * 0.3 * float(moving), 0.25 + s * 0.3 * float(moving)]
			lean = -0.22 if moving else -0.08
		"swim":
			# lying forward in the water, a breaststroke: arms sweep out and back, the legs kick
			lean = -1.15
			hip_y = 1.1
			arm_x = [2.2 + 0.6 * c, 2.2 + 0.6 * c]
			arm_z = [-0.5 - 0.4 * s, 0.5 + 0.4 * s]
			leg = [-0.2 + 0.25 * c, -0.2 + 0.25 * c]
		"tread":
			# upright, arms sculling out to the sides, slow cycling legs
			arm_z = [-1.0 - 0.18 * s, 1.0 + 0.18 * s]
			arm_x = [0.3, 0.3]
			leg = [0.35 * s, -0.35 * s]
			lean = -0.05
		"ice":
			leg = [s * swing * 0.45, -s * swing * 0.45]
			arm_z = [-0.45, 0.45]
			lean = -0.06
		"wind_walk", "wind_idle":
			# into the wind: lean in, a forearm up in front of the face
			lean = -0.28 if moving else -0.18
			arm_x[1] = 2.0
			arm_z[1] = -0.35
		"dust_walk":
			lean = -0.25
			arm_x[1] = 2.35
			arm_z[1] = -0.55
		"rain_walk":
			lean = -0.16
			arm_x = [arm_x[0] * 0.4 + 0.15, arm_x[1] * 0.4 + 0.15]
			arm_z = [0.12, -0.12]
		"cold_walk", "cold_idle":
			lean = -0.1
			arm_x = [0.9, 0.9]
			arm_z = [0.55, -0.55]
		"hail_walk":
			lean = -0.2
			arm_x = [2.8, 2.8]
			arm_z = [0.3, -0.3]
		"heat_idle":
			lean = 0.06
			arm_x = [0.0, 0.0]
		"flinch":
			# a duck: knees give, shoulders down, both arms come up over the head, then ease out
			var k := sin(clampf(once_t, 0.0, 1.0) * PI)
			hip_y = 0.92 - 0.22 * k
			lean = -0.5 * k
			arm_x = [2.4 * k, 2.4 * k]
			arm_z = [0.25 * k, -0.25 * k]
			leg = [0.6 * k, 0.6 * k]
		"wave":
			arm_x[1] = 2.7 + sin(phase * 3.0) * 0.25
	var e := minf(1.0, delta * 10.0) if delta > 0.0 else 1.0
	for i in 2:
		legs[i].rotation.x = lerpf(legs[i].rotation.x, leg[i], e)
		arms[i].rotation.x = lerpf(arms[i].rotation.x, arm_x[i], e)
		arms[i].rotation.z = lerpf(arms[i].rotation.z, arm_z[i], e)
	torso.rotation.x = lerpf(torso.rotation.x, lean, e)
	torso.position.y = lerpf(torso.position.y, hip_y, e)


static func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, scl := Vector3.ONE, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	mi.rotation = rot
	parent.add_child(mi)


static func _capsule(r: float, h: float) -> Mesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 10
	c.rings = 3
	return c


static func _box(s: Vector3) -> Mesh:
	var b := BoxMesh.new()
	b.size = s
	return b


static func _sphere(r: float) -> Mesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 10
	s.rings = 6
	return s
