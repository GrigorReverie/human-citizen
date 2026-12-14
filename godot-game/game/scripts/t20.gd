extends Node3D
class_name T20Ship
## The T-20 "Bunkhouse" (Brask Heavy Works, 15 m, 2 crew): the approved round 3 look (2026-12-13), exported from
## the Blender model (blender/t20/export_t20.py) and flown from its single seat. Parked on the Halden pad beside
## the Brask, crew door and big window towards the camera. No walk-in interior yet (greybox step): the captain
## climbs in at the crew door (FLY T-20) and climbs out when she is down (EXIT).
## Flying: the same flight model and sticks as the Brask (FlightCore, the old game's controls), light and quick
## numbers (hover 40 m/s, flight 120 m/s, the old Mule's feel); LAND sets her down where she is.
## glb groups: pod_L / pod_R (turn about local Z: 0 nozzle aft, 90 deg nozzle down), gear (legs, hidden when up).

const GLB := preload("res://ships/t20/t20.glb")
const HOVER_TOP := 14.0
const FLIGHT_TOP := 60.0
const ACC := 7.0                 # m/s2
const TURN := deg_to_rad(70.0)   # rad/s
const CLIMB := 6.0               # m/s on the rocker
const LIFT_TO := 8.0             # take-off climbs to this height
const GEAR_ALT := 5.0            # the legs fold away above this
const DOOR_LOCAL := Vector3(4.85, 0.0, 3.0)   # just outside the crew door (camera side)
const HALF := Vector3(7.6, 2.4, 2.3)          # hull box half sizes (collision, walk grid)

var main: Node3D
var model: Node3D
var pods: Array[Node3D] = []
var gear_node: Node3D
var flying := false              # the captain is in the seat
var phase := "parked"            # parked | air | landing
var pos := Vector2.ZERO          # world x, z
var alt := 0.0                   # m above the ground under her
var h := 0.0                     # heading (rotation.y)
var park_h := 0.0                # the heading she parks at (walk grid + the interior to come): she lines up on it to land
const ALIGN_ALT := 30.0          # below this, coming down, she turns onto park_h by herself
const ALIGN_TURN := deg_to_rad(18.0)
const LINE_UP_HOLD := 6.0        # m: not lined up yet, she holds here (or where she is, if lower)
var vel := Vector2.ZERO
var tilt := 1.0                  # pods: 1 nozzle down (hover), 0 aft (flight)
var gear := 1.0
var power := 0.0
var stick := Vector2.ZERO
var stick_r := Vector2.ZERO
var r_held := false
var up := false
var down := false
var core: FlightCore
const PIVOT := Vector3(0.0, 1.6, 0.0)
var _body: StaticBody3D
var _lifted := false
var _glow: Array[MeshInstance3D] = []


func _ready() -> void:
	core = FlightCore.new(FlightCore.light("T-20"))
	core.ground = func(x: float, z: float) -> float: return main.ground_height(x, z)
	core.s2g = func(v: Vector2) -> Vector2: return main.flight.screen_to_ground(v)
	model = GLB.instantiate()
	add_child(model)
	_dress(model)
	for n in ["pod_L", "pod_R"]:
		var p := model.find_child(n, true, false) as Node3D
		if p:
			pods.append(p)
			var g := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.32
			sm.height = 0.3
			g.mesh = sm
			g.position = Vector3(-1.9, 0, 0)
			g.material_override = main.toon(Color(1.0, 0.5, 0.18), 1.4, 0.0)
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.visible = false
			p.add_child(g)
			_glow.append(g)
	gear_node = model.find_child("gear", true, false) as Node3D
	# solid hull: people walk round it, the camera-side door is the way in
	_body = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = HALF * 2.0
	cs.shape = bs
	cs.position = Vector3(0, HALF.y, 0)
	_body.add_child(cs)
	add_child(_body)
	_apply(0.0)


func _dress(n: Node) -> void:
	var kids := n.get_children()
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var glass := false
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if src == null:
				continue
			if src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or src.albedo_color.a < 0.99:
				glass = true
				continue
			mi.set_surface_override_material(s, main.toon(src.albedo_color, 0.0, 0.03))
		# height buffer copy: the T-20 casts the same live shadows as everything else
		if main.hf and not glass:
			var hc := MeshInstance3D.new()
			hc.mesh = mi.mesh
			hc.layers = 2
			hc.material_override = main.hf.material
			hc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.add_child(hc)
	for c in kids:
		_dress(c)


func park_at(p: Vector2, heading: float) -> void:
	pos = p
	h = heading
	park_h = heading
	alt = 0.0
	phase = "parked"
	_apply(0.0)


func door_world() -> Vector3:
	var w := global_transform * DOOR_LOCAL
	return Vector3(w.x, main.ground_height(w.x, w.z) + 0.05, w.z)


## the captain is close enough to climb in (parked only)
func can_board(p: Vector3) -> bool:
	return phase == "parked" and not flying and Vector2(p.x, p.z).distance_to(Vector2(door_world().x, door_world().z)) < 3.2


func board() -> void:
	flying = true


func can_exit() -> bool:
	return flying and phase == "parked"


func exit() -> Vector3:
	flying = false
	return door_world()


func take_off() -> void:
	if phase == "parked":
		phase = "air"
		core.pos = pos
		core.h = h
		core.y = main.ground_height(pos.x, pos.y)
		core.vel = Vector2.ZERO
		core.vy = 0.0
		core.mode = "hover"
		core.ho = ""
		core.T = Vector2.ZERO
		core.lift = 1.0
		core.hold_pos = null
		core.hold_y = NAN
		core.pitch = 0.0
		core.roll = 0.0


## shadow tier 3: her shape for the mover buffer (pods, gear)
func shadow_sig() -> PackedFloat32Array:
	return PackedFloat32Array([tilt, gear])


func land() -> void:
	if phase == "air":
		phase = "landing"
		if core.mode == "flight" and not core.locked():
			core._handover(-1)


func toggle_mode() -> String:
	if phase != "air":
		return "Take off first."
	return core.toggle_mode(alt)


func speed() -> float:
	return vel.length()


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var g: float = main.ground_height(pos.x, pos.y)
	if phase == "parked":
		vel = Vector2.ZERO
		power = move_toward(power, 0.0, dt * 0.8)
		tilt = move_toward(tilt, 1.0, dt * 0.5)
	else:
		power = move_toward(power, 1.0, dt * 1.5)
		var l := Vector2(stick.x, -stick.y)
		var r := Vector2(stick_r.x, -stick_r.y)
		if up:
			r.y = 1.0
		elif down:
			r.y = -1.0
		core.seated = flying
		core.L = l
		core.R = r
		core.R_held = r_held or up or down
		core.vy_goal = null
		core.stop = phase == "landing"
		if phase == "landing":
			core.vy_goal = -clampf(alt * 0.6, 0.6, 4.0)
		elif alt < LIFT_TO and r.y > -0.05 and r.y < 0.05 and core.vel.length() < 3.0 and not _lifted:
			core.vy_goal = clampf((LIFT_TO - alt) * 0.8, 0.4, 3.0)
		if alt >= LIFT_TO - 0.3:
			_lifted = true
		# coming down low: she lines up on her parking heading, the stick only slides her (like the Brask)
		var lining_up := alt < ALIGN_ALT and (phase == "landing" or r.y < -0.1) and core.mode == "hover"
		core.heading_goal = park_h if lining_up else null
		core.heading_rate = ALIGN_TURN
		core.no_turn = lining_up
		var aligned := absf(angle_difference(h, park_h)) < deg_to_rad(1.0)
		var lo := 0.0 if phase == "landing" or r.y < -0.05 else minf(1.2, alt)
		if not aligned and alt < ALIGN_ALT and core.mode == "hover":
			lo = maxf(lo, minf(LINE_UP_HOLD, alt))
		core.step(dt, lo, 420.0)
		pos = core.pos
		h = core.h
		vel = core.vel
		alt = maxf(core.y - main.ground_height(pos.x, pos.y), 0.0)
		tilt = move_toward(tilt, core.pods(), dt * 0.8)
		if core.said != "":
			if main.hud:
				main.hud.caption("T-20", core.said.trim_prefix("Ines: "), Color(0.94, 0.9, 0.83))
			core.said = ""
		if phase == "landing" and alt <= 0.02 and absf(angle_difference(h, park_h)) < deg_to_rad(1.0):
			alt = 0.0
			h = park_h
			core.h = h
			core.heading_goal = null
			core.no_turn = false
			phase = "parked"
			_lifted = false
			vel = Vector2.ZERO
			core.pitch = 0.0
			core.roll = 0.0
	gear = move_toward(gear, 1.0 if alt < GEAR_ALT else 0.0, dt * 0.5)
	_apply(g)
	# shadows (tier 3): flying, she has her own small height buffer; parked, she is baked with the world
	if main.hf:
		if phase != "parked" or tilt < 0.999 or gear < 0.999:
			main.hf.take_mover(self, 24.0)
		else:
			main.hf.release_mover(self)
	# ground wash under the pods
	if main.fx and alt < 14.0 and power > 0.1:
		for p in pods:
			var pw: Vector3 = p.global_position
			main.fx.wash(Vector3(pw.x, g, pw.z), 6.0 + alt * 0.4, power * (1.0 - alt / 14.0) * tilt, dt)


func _apply(g: float) -> void:
	if main and g == 0.0:
		g = main.ground_height(pos.x, pos.y)
	var b := Basis(Vector3.UP, h)
	if core and phase != "parked":
		b = b * Basis(Vector3.BACK, core.pitch) * Basis(Vector3.RIGHT, core.roll)
	transform = Transform3D(b, Vector3(pos.x, g + alt, pos.y) + Basis(Vector3.UP, h) * PIVOT - b * PIVOT)
	for p in pods:
		p.rotation = Vector3(0, 0, deg_to_rad(90.0) * tilt)
	if gear_node:
		gear_node.visible = gear > 0.5
	for gl in _glow:
		gl.visible = power > 0.05
		gl.scale = Vector3.ONE * (0.5 + 0.6 * power)
