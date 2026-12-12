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
