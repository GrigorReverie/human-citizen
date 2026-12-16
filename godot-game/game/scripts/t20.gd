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
const GLB_CUT := preload("res://ships/t20/t20_cut.glb")      # roof off, near side knee-cut, interior: shown while he is inside
const HOVER_TOP := 14.0
const FLIGHT_TOP := 60.0
const ACC := 7.0                 # m/s2
const TURN := deg_to_rad(70.0)   # rad/s
const CLIMB := 6.0               # m/s on the rocker
const LIFT_TO := 8.0             # take-off climbs to this height
const GEAR_ALT := 5.0            # the legs fold away above this
const DOOR_LOCAL := Vector3(4.85, 0.0, 3.0)   # just outside the crew door (camera side)
const HALF := Vector3(7.6, 2.4, 2.3)          # hull box half sizes (nav block around her, walk grid)
const FLOOR_H := 1.45                         # cabin floor above the pad
const RAMP_X := -4.05                         # cargo door centre (Blender x); the ramp leaf hinges at the sill, y = -2.08
const RAMP_OUT := 2.59                        # how far the laid-down ramp reaches out from the sill
const RAMP_OPEN := deg_to_rad(119.34)
const DOOR_OPEN := deg_to_rad(95.0)
const SLOTS := [Vector2(-4.2, -0.7), Vector2(-5.5, 0.6), Vector2(-3.2, 0.8), Vector2(-5.7, -0.9), Vector2(-4.7, 1.0), Vector2(-6.2, 0.0)]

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
var ramp_node: Node3D
var door_node: Node3D
var ladder_node: Node3D
var shell_node: Node3D
var int_node: Node3D
var cut_model: Node3D
var ramp := 0.0                  # 0 shut .. 1 laid down
var door := 0.0                  # crew door 0 shut .. 1 open
var inside := false              # the captain is in the cabin: the cutaway shows
var ramp_cmd := 0                # RAMP button: -1 automatic, 0 held up, 1 held down
var door_cmd := 0                # crew door by hand: -1 automatic, 0 shut, 1 open
var cab_cmd := 0                 # cockpit door by hand: 0 shut, 1 open
var cab_door := 0.0
var _cab_leaf: MeshInstance3D
var _cab_block: CollisionShape3D
var passengers: Array = []       # crew loaded into the hold (Person)
var _lights: Array[SpotLight3D] = []
const PIVOT := Vector3(0.0, 1.6, 0.0)
## drawn this many times bigger when the view is so far out it would vanish (set by FlightRing; 1 = real size)
var fake_scale := 1.0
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
	ramp_node = model.find_child("ramp", true, false) as Node3D
	door_node = model.find_child("cdoor", true, false) as Node3D
	ladder_node = model.find_child("ladder", true, false) as Node3D
	shell_node = model.find_child("shell", true, false) as Node3D
	int_node = model.find_child("int", true, false) as Node3D
	# performance (Grigor 12-16: low poly for the T-20): the parts of a unit that move or hide together become one mesh per material
	for u in [model.find_child("pod_L", true, false), model.find_child("pod_R", true, false), gear_node, ramp_node, door_node, ladder_node, shell_node]:
		if u != null:
			merged_draws += _merge_unit(u)
	cut_model = GLB_CUT.instantiate()
	add_child(cut_model)
	_dress(cut_model)
	cut_model.visible = false
	# landing lights under the nose
	for sg in [-1.0, 1.0]:
		var sl := SpotLight3D.new()
		sl.position = Vector3(6.2, 1.0, sg * 0.6)
		sl.rotation = Vector3(-PI / 2.0, 0, 0)
		sl.spot_range = 30.0
		sl.spot_angle = 38.0
		sl.light_energy = 3.0
		sl.light_color = Color(1.0, 0.92, 0.78)
		sl.visible = false
		add_child(sl)
		_lights.append(sl)
	_build_body()
	_apply(0.0)


## solid hull while she is parked (Blender x forward, y left; here z = -y): the lower hull is the cabin floor,
## walls round the cabin with the cargo door gap, the ramp leaf is a wall when shut and a slope when down
func _build_body() -> void:
	_body = StaticBody3D.new()
	add_child(_body)
	_box(_body, Vector3(0, FLOOR_H * 0.5, 0), Vector3(14.9, FLOOR_H, 4.0))
	var wh := 3.4
	var wy := FLOOR_H + wh * 0.5
	_box(_body, Vector3(-0.8, wy, -1.9), Vector3(12.5, wh, 0.3))                        # far wall (Blender +y)
	_box(_body, Vector3(-6.45, wy, 1.9), Vector3(1.3, wh, 0.3))                         # camera side, aft of the cargo door
	_box(_body, Vector3(1.575, wy, 1.9), Vector3(7.85, wh, 0.3))                        # camera side, ahead of it
	_box(_body, Vector3(-7.05, wy, 0), Vector3(0.3, wh, 4.0))                           # stern
	# cockpit bulkhead with a door gap (Blender y -1.25..-0.25 = z 0.25..1.25), the step up to the deck, deck and nose
	_box(_body, Vector3(5.55, wy, -0.875), Vector3(0.3, wh, 2.25))
	_box(_body, Vector3(5.55, wy, 1.625), Vector3(0.3, wh, 0.75))
	_cab_block = _box(_body, Vector3(5.55, wy, 0.75), Vector3(0.3, wh, 1.0))
	var ang := atan2(0.55, 0.8)
	var sl := _box(_body, Vector3(5.8, 1.725, 0.4) - Vector3(-sin(ang), cos(ang), 0) * 0.05, Vector3(0.971, 0.1, 2.1))
	sl.rotation = Vector3(0, 0, ang)
	_box(_body, Vector3(6.85, 1.725, 0), Vector3(1.2, 0.55, 3.0))
	_box(_body, Vector3(6.3, 1.725, 0), Vector3(0.2, 0.55, 3.0))      # flat top meets the slope's end
	_box(_body, Vector3(7.45, 3.5, 0), Vector3(0.3, 3.0, 3.0))
	for sg in [-1.0, 1.0]:
		_box(_body, Vector3(6.4, 3.4, sg * 1.5), Vector3(1.8, 2.8, 0.3))
	_cab_leaf = MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.07, 2.2, 0.95)
	_cab_leaf.mesh = lm
	_cab_leaf.material_override = main.toon(Color(0.62, 0.6, 0.55), 0.0, 0.03)
	_cab_leaf.position = Vector3(5.5, FLOOR_H + 1.1, 0.75)
	_cab_leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cab_leaf)
	if ramp_node:
		var rb := StaticBody3D.new()
		ramp_node.add_child(rb)
		_box(rb, Vector3(0, 1.48, 0.06), Vector3(3.4, 2.96, 0.12))


func _box(par: Node, c: Vector3, size: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = c
	par.add_child(cs)
	return cs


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
			var em := 1.2 if src.emission_enabled and (src.emission.r + src.emission.g + src.emission.b) > 0.6 else 0.0
			mi.set_surface_override_material(s, main.toon(src.albedo_color if em == 0.0 else src.emission, em, 0.03))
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


var merged_draws := 0            # how many meshes the unit merge removed (test + SPEED readout)


## One unit (a pod, the gear, the ramp, the shell...) moves, folds or hides as a whole, so its dressed meshes that share a
## material can be one mesh: fewer draw calls, the same picture. Glass and undressed surfaces stay as they are.
## Returns how many mesh instances it saved.
func _merge_unit(unit: Node3D) -> int:
	var inv := unit.global_transform.affine_inverse()
	var by_mat := {}                       # material -> {st: SurfaceTool, mis: [MeshInstance3D]}
	var all: Array = []
	for mi in unit.find_children("*", "MeshInstance3D", true, false):
		if mi.layers == 2 or mi.mesh == null or not (mi.mesh is ArrayMesh):
			continue
		var ok := true
		for si in mi.mesh.get_surface_count():
			if mi.get_surface_override_material(si) == null:
				ok = false
		if not ok:
			continue
		all.append(mi)
	var before := all.size()
	for mi in all:
		var rel: Transform3D = inv * mi.global_transform
		for si in mi.mesh.get_surface_count():
			var m: Material = mi.get_surface_override_material(si)
			if not by_mat.has(m):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				by_mat[m] = {"st": st, "mis": []}
			by_mat[m]["st"].append_from(mi.mesh, si, rel)
		for e in by_mat.values():
			pass
	for mi in all:
		mi.get_parent().remove_child(mi)
		mi.queue_free()
	for m in by_mat:
		var out := MeshInstance3D.new()
		out.mesh = by_mat[m]["st"].commit()
		out.set_surface_override_material(0, m)
		out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		unit.add_child(out)
		if main.hf:
			var hc := MeshInstance3D.new()
			hc.mesh = out.mesh
			hc.layers = 2
			hc.material_override = main.hf.material
			hc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			out.add_child(hc)
	return before - by_mat.size()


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
	if phase != "parked" or flying:
		return false
	if Vector2(p.x, p.z).distance_to(Vector2(door_world().x, door_world().z)) < 3.2:
		return true
	var l := to_local(p)
	return inside and l.x > 5.9 and l.x < 6.9 and absf(l.z) < 0.9     # on the flight deck, by the pilot's chair


## RAMP button: held down or held up by hand until he walks away
func toggle_ramp() -> void:
	ramp_cmd = 0 if ramp > 0.5 else 1


## DOOR button: the cockpit door when he is inside, the crew door when he is outside
func toggle_door() -> void:
	if inside:
		cab_cmd = 0 if cab_door > 0.5 else 1
	else:
		door_cmd = 0 if door > 0.5 else 1


func door_is_open() -> bool:
	return cab_door > 0.5 if inside else door > 0.5


## ground position (world x, z) at the foot of the laid-down ramp
func ramp_foot() -> Vector2:
	var w := global_transform * Vector3(RAMP_X, 0, RAMP_OUT + 2.08)
	return Vector2(w.x, w.z)


## world point of a spot in the hold or on the ramp (Blender x, y): the cabin floor, or the ramp slope outside
func spot_world(lp: Vector2) -> Vector3:
	var hgt := FLOOR_H
	if lp.y < -2.08:
		hgt = FLOOR_H * clampf(1.0 - (-2.08 - lp.y) / RAMP_OUT, 0.0, 1.0)
	return global_transform * Vector3(lp.x, hgt, -lp.y)


func near_ship(p: Vector3, r: float) -> bool:
	return to_local(p).length() < r


## crew walk to the ramp foot, up the ramp and take a spot in the hold
func board_crew(list: Array) -> int:
	var n := 0
	if not list.is_empty():
		ramp_cmd = 1                  # crew need the ramp down to walk up it
	for p in list:
		if passengers.has(p) or p.mode != "world":
			continue
		var r: Array = main.nav.route("world", p.lp, "world", ramp_foot())
		if r.is_empty():
			r = [{"m": "world", "p": ramp_foot()}]
		var idx := passengers.size()
		r.append({"m": "t20", "p": Vector2(RAMP_X, -2.08 - RAMP_OUT)})
		r.append({"m": "t20", "p": Vector2(RAMP_X, -1.2)})
		r.append({"m": "t20", "p": SLOTS[idx % SLOTS.size()]})
		p.path = r
		p.run = false
		p.order = "hold"
		p.act = "getting into the hold"
		passengers.append(p)
		n += 1
	return n


func aboard_count() -> int:
	var n := 0
	for p in passengers:
		if p.mode == "t20" and p.arrived():
			n += 1
	return n


func boarding_count() -> int:
	return passengers.size() - aboard_count()


## everybody out of the hold, down the ramp, on to follow the captain
func unload_crew() -> int:
	var n := passengers.size()
	if n > 0:
		ramp_cmd = 1
	var f := ramp_foot()
	for i in passengers.size():
		var p: Person = passengers[i]
		var out := f + Vector2(1.2 + 0.9 * (i % 3), -0.8 + 0.9 * (i / 3))
		p.path = [{"m": "t20", "p": Vector2(RAMP_X, -1.2)}, {"m": "t20", "p": Vector2(RAMP_X, -2.08 - RAMP_OUT)}, {"m": "world", "p": out}]
		p.order = "follow" if main.people.squad.has(p) else "hold"
		p.act = "getting out of the hold"
	passengers.clear()
	return n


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
		tilt = move_toward(tilt, 0.0, dt * 0.5)         # parked: engines level aft like the drawing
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
			core.vy_goal = clampf((LIFT_TO - alt) * 0.55, 0.0, 3.0)     # eases to a stop at LIFT_TO (no overshoot, no sag)
		if alt >= LIFT_TO - 0.5:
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
		core.step(dt, lo, main.alt_ceiling())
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
	_parts(dt)
	_apply(g)
	# ground wash under the pods
	if main.fx and alt < 14.0 and power > 0.1:
		for p in pods:
			var pw: Vector3 = p.global_position
			main.fx.wash(Vector3(pw.x, g, pw.z), 6.0 + alt * 0.4, power * (1.0 - alt / 14.0) * tilt, dt)


## ramp, crew door, cabin cutaway and collision follow what is going on around her
func _parts(dt: float) -> void:
	var cap: Node3D = main.captain
	var parked := phase == "parked" and not flying
	var near_door := false
	var near_ramp := false
	inside = false
	if parked and cap.visible and cap.mode == "world":
		var l := to_local(cap.global_position)
		near_door = Vector2(l.x - 4.85, l.z - 3.0).length() < 3.4
		near_ramp = Vector2(l.x - RAMP_X, l.z - 4.4).length() < 4.5 and l.y < 2.0
		inside = l.x > -7.2 and l.x < 7.2 and absf(l.z) < 1.95 and l.y > 1.2
	if parked and boarding_count() + aboard_count() > 0:
		for p in passengers:
			var pl: Vector2 = Vector2(p.lp.x, p.lp.y) if p.mode == "t20" else Vector2(1000, 1000)
			if p.mode == "t20" and pl.y < 0.0 or p.mode == "world" and Vector2(p.lp - ramp_foot()).length() < 5.0:
				near_ramp = true
	if not parked:
		near_door = false
		near_ramp = false
		ramp_cmd = 0
		door_cmd = 0
		cab_cmd = 0
	# Grigor 12-15: ramp and crew door start shut and only move when the icon is tapped (crew boarding opens the ramp for them)
	var rt := float(ramp_cmd)
	var dtg := float(door_cmd)
	ramp = move_toward(ramp, rt, dt * 0.5)
	door = move_toward(door, dtg, dt * 1.2)
	cab_door = move_toward(cab_door, float(cab_cmd), dt * 1.6)
	_cab_leaf.position.z = 0.75 + 1.0 * cab_door
	_cab_leaf.visible = cab_door < 0.97
	_cab_block.disabled = cab_door > 0.5
	if shell_node:
		shell_node.visible = not inside
	if int_node:
		int_node.visible = not inside
	cut_model.visible = inside
	_body.collision_layer = 1 if phase == "parked" else 0
	var lamps := phase != "parked" and alt < 40.0
	for sl in _lights:
		sl.visible = lamps


func _apply(g: float) -> void:
	if main and g == 0.0:
		g = main.ground_height(pos.x, pos.y)
	var b := Basis(Vector3.UP, h)
	if core and phase != "parked":
		b = b * Basis(Vector3.BACK, core.pitch) * Basis(Vector3.RIGHT, core.roll)
	b = b.scaled(Vector3.ONE * fake_scale)
	transform = Transform3D(b, Vector3(pos.x, g + alt, pos.y) + Basis(Vector3.UP, h) * PIVOT - b * PIVOT)
	for p in pods:
		p.rotation = Vector3(0, 0, deg_to_rad(90.0) * tilt)
	if gear_node:
		gear_node.visible = gear > 0.5
	if ladder_node:
		ladder_node.visible = phase == "parked"
	if ramp_node:
		ramp_node.rotation = Vector3(RAMP_OPEN * ramp, 0, 0)
	if door_node:
		door_node.rotation = Vector3(0, -DOOR_OPEN * door, 0)
	for gl in _glow:
		gl.visible = power > 0.05
		gl.scale = Vector3.ONE * (0.5 + 0.6 * power)
