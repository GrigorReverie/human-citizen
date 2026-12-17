extends Node3D
class_name Person
## One crew member or pad person: a placeholder body (until their 8-direction sprites exist) that walks
## routes through the pad ("world") and the ship's decks ("ship"). The brain is in people.gd.

const WALK := 1.5
const RUN := 3.4
const FEET_NEAR_M := 90.0       # beyond this the feet sleep (nobody sees the prints; keeps the frame rate)

var main: Node3D
var id := ""
var pname := ""
var first := ""
var role := ""
var group := ""
var kind := "crew"              # crew | pad
var color := Color.GRAY
var mode := "world"
var lp := Vector2.ZERO          # position in the current space (world x, z or ship-local x, z)
var yaw := 0.0                  # facing, world
var path := []                  # [{m, p}]
var run := false
var speed := 0.0
var body: Node3D
# brain state (people.gd)
var order := "":                # "" routine | follow | hold | goto
	set(v):
		order = v
		if has_meta("rel"):
			remove_meta("rel")      # a new order drops the place kept round the captain (people.gd _station)
var act := ""                   # what they are doing, in words
var spots := []                 # routine: [{m, p, act, w}]
var station := {}               # crew: where they sit out a flight {m, p}
var dwell := 0.0
var at_spot := -1
var crumb_i := 0
var repath := 0.0
var tie := 0.0                  # what they think of the captain (-100..100)
var met := false
var memory := []                # short lines: what they remember of the captain
var known := {}                 # deed ids they know about
var log := []                   # what they said to the captain
var topic_i := 0
var greet_cd := 0.0
var look_t := 0.0
var wave_t := 0.0
var chat_with: Person
var chat_t := 0.0
var selected := false
var crouch := false             # keeping low behind cover (people.gd)
var status := "relaxed"          # relaxed | sneak | combat: copies the captain's
var roe := "return"              # fire rule: hold | return | will
var hp := 1.0                    # fights: 0 = down
var shot_t := -99.0              # when someone last shot at them (seconds, game time)
var ring: MeshInstance3D
var drv := BodyDriver.new()     # outside: the shared rules (blast, weather, water) and body language
var _phase := 0.0
var feet: FxFeet                # prints, wading rings, drips and breath: the same Fx the captain's feet use
var keep_station := false       # people.gd re-aiming a held place: go_to must not drop it


func setup(skin: Color, hair: Color, suit: Color, accent: Color) -> void:
	body = Body.make(main, suit, accent, skin, hair)
	drv.body = body
	add_child(body)
	ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.5
	tm.rings = 24
	tm.ring_segments = 4
	ring.mesh = tm
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/flat.gdshader")
	m.set_shader_parameter("color", Color("e0a43a"))
	m.set_shader_parameter("fade", 0.6)
	ring.material_override = m
	ring.scale = Vector3(1, 0.05, 1)
	ring.position.y = 0.03
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	add_child(ring)


func place(m: String, p: Vector2) -> void:
	mode = m
	lp = p
	path.clear()
	_sync()


func world_pos() -> Vector3:
	if mode == "ship":
		return main.interior.to_world(lp)
	if mode == "t20":                       # riding in the T-20's hold (lp = the T-20's x, y)
		return main.t20.spot_world(lp)
	return Vector3(lp.x, main.ground_height(lp.x, lp.y), lp.y)


func room() -> String:
	return main.interior.room_at(lp) if mode == "ship" else "out"


func go_to(m: String, p: Vector2, fast := false) -> bool:
	if not keep_station and has_meta("rel"):
		remove_meta("rel")
	var r: Array = main.nav.route(mode, lp, m, p)
	if r.is_empty() and not (m == mode and lp.distance_to(p) < 0.6):
		return false
	path = r
	run = fast
	return true


func arrived() -> bool:
	return path.is_empty()


func face(world_point: Vector3) -> void:
	var d := world_point - world_pos()
	if Vector2(d.x, d.z).length() > 0.05:
		yaw = atan2(-d.x, -d.z)


func step(delta: float) -> void:
	var target := 0.0
	if not path.is_empty():
		var nx: Dictionary = path[0]
		if nx["m"] != mode:
			# the ramp foot: same place, other space
			mode = nx["m"]
			lp = nx["p"]
			path.pop_front()
		else:
			var d: Vector2 = nx["p"] - lp
			var dist := d.length()
			target = (RUN if run else WALK) * (0.6 if get_meta("careful", false) else 1.0)
			var stepd := speed * delta
			if dist <= maxf(stepd, 0.08):
				lp = nx["p"]
				path.pop_front()
			else:
				lp += d / dist * stepd
				# ship space and world space share axes while the ship sits at the landing heading
				var want := atan2(-d.x, -d.y)
				yaw = lerp_angle(yaw, want, minf(1.0, 9.0 * delta))
	var fx: Fx = main.get("fx") if mode == "world" else null
	if fx:
		drv.sense(delta, fx, world_pos(), Vector2(-sin(yaw), -cos(yaw)), speed)
		if target > 0.0:
			target = drv.cap(target)            # a duck when the blast arrives, wading, snow ...
	speed = move_toward(speed, target, 8.0 * delta)
	if path.is_empty() and target == 0.0:
		speed = move_toward(speed, 0.0, 20.0 * delta)
	wave_t = maxf(0.0, wave_t - delta)
	if speed > 0.05:
		_phase += delta * (2.0 + speed * 1.9)
	else:
		_phase = lerpf(_phase, roundf(_phase / PI) * PI, minf(1.0, delta * 8.0))
	if fx:
		yaw = drv.brace_yaw(yaw, delta, speed > 0.05)   # standing in the engine blast: back to it, braced
		drv.wave = clampf(wave_t * 3.0, 0.0, 1.0)
		drv.animate(delta, speed)
		if crouch and speed < 0.05:
			Body.animate(body, 0.0, 0.0, 0.0, true)
	else:
		Body.animate(body, _phase if wave_t <= 0.0 else main._time * 3.0, speed, clampf(wave_t * 3.0, 0.0, 1.0))
	if hp > 0.0:
		Body.gun(body, status == "combat" and mode == "world")     # greybox gun in hand while the squad is in a fight
	_sync()


## footprints and effects (Grigor 2026-12-17: NPCs leave them too): the walker's Fx feet, only awake near the view
func _feet_tick() -> void:
	var fx: Fx = main.get("fx")
	if fx == null:
		return
	var live := mode == "world" and visible
	if feet == null:
		if not live:
			return
		feet = fx.follow(self)
	var rig = main.get("rig")
	var near: bool = live and rig != null and rig._focus.distance_to(global_position) < FEET_NEAR_M
	if feet.is_physics_processing() != near:
		feet.set_physics_process(near)
	feet.stance = 1 if crouch else 0


func _exit_tree() -> void:
	if feet != null and is_instance_valid(feet):
		if feet.fx != null:
			feet.fx.walkers.erase(feet)
		feet.queue_free()
	feet = null


func _sync() -> void:
	global_position = world_pos()
	rotation = Vector3(0, yaw, 0)
	var fl: Flight = main.flight
	var vis := true
	if mode == "ship" and fl:
		vis = fl.inside >= 0.999 or (lp.x < -22.0 and fl.ramp > 0.5)
		# the upper deck is peeled away while the captain is below: nobody stands on it in the picture
		if vis and main.interior.deck_shown == "main" and main.interior.deck_of(lp) == "up":
			vis = false
	visible = vis
	ring.visible = selected and main.get("tactics") != null and main.tactics.is_open      # squad markers show in the tactical view only (Grigor 2026-12-17)
	_feet_tick()
