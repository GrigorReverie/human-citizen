extends Node
class_name MovingLights
## Shadow tier 3 for lamps. Any Lamp node (scripts/lamp.gd) that moves (flashlight, landing lights, vehicle headlights)
## joins the "moving_lamp" group. Every frame the nearest MAX that are on and could light the view are handed to the
## shaders (lamp_on, lp*/ld*/lc* globals). In the shader each one traces the same height buffer as the sun, but only
## inside its own beam (see lamp_light in light_common.gdshaderinc), so a lamp costs nothing where it does not shine.
## The others stay dark. Engine glow and fire keep their soft painted glow and cast no shadow; still lamps are baked
## with the world (tier 2) and are not Lamp nodes.

const MAX := 4                 # lamps that trace shadows (the shaders' lp0..lp3)
const ALL := 8                 # lamps in all (lp4..lp7 never trace shadows)
var main: Node
var used := 0                  # lamps handed to the shaders this frame (tests)
var _last := -1
var torch: Lamp                # the captain's flashlight (on at night)
var torch_tilt := -0.32        # how far down the flashlight points (V3 holds it lower: -0.17)
var landing: Array[Lamp] = []  # the Brask's two landing lights (on at night, low in the air)


## the game's own lamps: the captain's flashlight, the Brask's landing lights
func _make_lamps() -> void:
	if torch == null and main.get("captain"):
		torch = Lamp.flashlight()
		torch.name = "Flashlight"
		torch.on = false
		main.captain.add_child(torch)
		torch.position = Vector3(0, 1.3, 0)
	if landing.is_empty() and main.get("ship"):
		var la: Vector3 = main.sk.lamp_at if main.get("sk") != null else Vector3(13.0, 2.6, 2.4)
		for side in [-1.0, 1.0]:
			var l := Lamp.landing_light()
			l.name = "LandingLight"
			l.on = false
			main.ship.add_child(l)
			# under the nose, pointing down and a little ahead (the ship's nose is its +x)
			l.transform = Transform3D(Basis.looking_at(Vector3(0.45, -1.0, 0.12 * side).normalized(), Vector3.RIGHT), Vector3(la.x, la.y, la.z * side))
			landing.append(l)


func _auto(_dt: float) -> void:
	_make_lamps()
	var dark: bool = float(main.get("night") if main.get("night") != null else 0.0) > 0.5 or main.get("in_cave_dark") == true
	if torch:
		var cap = main.captain
		# not while he drives the rover: the headlights light the way (the torch stayed on, aimed wherever he last
		# faced, often back over the tail)
		var driving: bool = main.get("rover") != null and main.rover.get("aboard") == true
		torch.on = dark and not (main.get("flight") and main.flight.phase == "air") and not main.get("torch_off") and not driving and not _by_camp_fire()
		var f: Vector2 = cap.facing if cap.get("facing") != null else Vector2(1, 0)
		var aim := Vector3(f.x, torch_tilt, f.y).normalized()
		torch.global_basis = Basis.looking_at(aim, Vector3.UP)
	_crew_torches()
	if landing.size() > 0 and main.get("flight"):
		var fl = main.flight
		var low: bool = fl.phase == "air" and fl.alt < 90.0
		for l in landing:
			l.on = dark and (low or fl.phase == "prep")


## Grigor 12-23 NOTE: "Squad mates should have flashlights too that are on if mine is on and off if mine is off".
## Each crew member out of the rover carries one, aimed where they face (no cast shadows of their own: the nearest
## lamps share the shaders' 4 places, and the captain's keeps his shadows).
var crew_torch := {}             # name -> Lamp


func _crew_torches() -> void:
	var rv = main.get("rover")
	if rv == null or rv.get("crew") == null:
		return
	var mine: bool = torch != null and torch.on
	for n in rv.crew:
		var c: Dictionary = rv.crew[n]
		var nd: Node3D = c.get("node")
		if nd == null:
			continue
		var l: Lamp = crew_torch.get(n)
		if l == null or not is_instance_valid(l):
			l = Lamp.flashlight()
			l.name = "CrewTorch"
			l.reach = 22.0
			l.cone_deg = 30.0
			l.core = 0.2
			l.power = 1.1
			l.color = Color(1.0, 0.92, 0.78)
			l.shadows = false
			l.on = false
			nd.add_child(l)
			l.position = Vector3(0, 1.3, 0)
			crew_torch[n] = l
		l.on = mine and nd.visible and c.get("state", "") != "in"
		if l.on:
			var cs = c.get("cs", nd)
			var f: Vector2 = cs.facing if cs != null and cs.get("facing") != null else Vector2(1, 0)
			l.global_basis = Basis.looking_at(Vector3(f.x, torch_tilt, f.y).normalized(), Vector3.UP)


## the 4 poles nearest the view go to the shaders (pole0..pole3) for exact lamp-ray tests, re-picked 4 times a second
var _pole_t := 0.0
var _pole_last: Array = []


func _poles(dt: float, at: Vector3, reach: float) -> void:
	_pole_t -= dt
	if _pole_t > 0.0 or main == null or main.get("pieces") == null:
		return
	_pole_t = 0.25
	var near: Array = []
	if true:      # (12-23: by day too, the sun's shadow of each pole is drawn from them: light_common pole_sun)
		for v in main.pieces.poles.values():
			var d := Vector2(v.x - at.x, v.y - at.z).length()
			if d < reach + 20.0:
				near.append([d, v])
		near.sort_custom(func(a, b): return a[0] < b[0])
	var pick: Array = []
	for i in 4:
		pick.append(near[i][1] if i < near.size() else Vector4.ZERO)
	if pick != _pole_last:
		_pole_last = pick
		for i in 4:
			RenderingServer.global_shader_parameter_set("pole%d" % i, pick[i])


func _process(dt: float) -> void:
	if main:
		_auto(dt)
	var at := Vector3.ZERO
	var reach := 80.0
	if main and main.get("rig") and main.rig.target:
		at = main.rig.target.global_position
		reach = maxf(main.rig.size, 40.0)        # roughly what the view can see
	var lamps: Array = []
	for l in get_tree().get_nodes_in_group("moving_lamp"):
		var lamp := l as Lamp
		if lamp == null or not lamp.on or lamp.power <= 0.0 or not lamp.is_visible_in_tree():
			continue
		var d := lamp.global_position.distance_to(at)
		if d > reach + lamp.reach:
			continue
		lamps.append([d, lamp])
	lamps.sort_custom(func(a, b): return a[0] < b[0])
	# the nearest lamps that cast shadows take the first places, as many as the budget allows (lamp_max); every other
	# lamp on screen (the squad's flashlights, a shadow lamp past the budget) still lights, without shadows, in the
	# places after them, up to ALL in all (Grigor 12-24 NOTE: "Sometimes not all my crew has their flashlight
	# visible": 4 places were shared by his torch, 5 crew torches and the Brask's landing lights, 2 when the phone
	# was slow)
	var cap := mini(MAX, QualityGovernor.lamp_max)
	var order: Array = []
	var rest: Array = []
	for e in lamps:
		if (e[1] as Lamp).shadows and order.size() < cap:
			order.append([e[1], true])
		else:
			rest.append([e[1], false])
	for e in rest:
		if order.size() >= ALL:
			break
		order.append(e)
	used = order.size()
	for i in used:
		var lamp: Lamp = order[i][0]
		var sh: bool = order[i][1] and i < MAX
		var p := lamp.global_position
		var dir := (-lamp.global_basis.z).normalized()
		var c := lamp.color * lamp.power
		var co := -1.0 if lamp.cone_deg >= 179.0 else cos(deg_to_rad(lamp.cone_deg))
		var ci := 1.0 if lamp.cone_deg >= 179.0 else cos(deg_to_rad(lamp.cone_deg * lamp.core))
		RenderingServer.global_shader_parameter_set("lp%d" % i, Vector4(p.x, p.y, p.z, lamp.reach if sh else -lamp.reach))
		RenderingServer.global_shader_parameter_set("ld%d" % i, Vector4(dir.x, dir.y, dir.z, co))
		RenderingServer.global_shader_parameter_set("lc%d" % i, Vector4(c.r, c.g, c.b, ci))
	_poles(dt, at, reach)
	if used != _last:
		RenderingServer.global_shader_parameter_set("lamp_on", Vector4(used, 0, 0, 0))
		_last = used


## Version 3: by a lit camp fire he lowers his torch (its beam on firelit sand burned out to white), and saves its cell
func _by_camp_fire() -> bool:
	var pl = main.get("play")
	return pl != null and pl.get("camp") != null and pl.camp.torch_rest()
