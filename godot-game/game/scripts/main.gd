extends Node3D
## Human Citizen in Godot: the round 14 Brask parked on the Halden Flats pad.
## Builds the scene (light, pad, Brask, props, captain, fixed 3/4 camera, thin lines, test panel),
## runs the global height buffer for shadows, the live air venting and the hover test.
## URL / command-line options for tests: dmg=story2|<mix>|zone:lvl,zone:lvl  livery=factory  tilt=1
## panels=all  env=thin_air|space  sun=0..3  zoom=NN  at=x,z  shadows=live|baked|off  hover=1  tab=DAMAGE

const PAINT := preload("res://shaders/paint.gdshader")
const GROUND := preload("res://shaders/ground.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")
const Captain := preload("res://scripts/captain.gd")
const CameraRig := preload("res://scripts/camera_rig.gd")
const TouchControls := preload("res://scripts/touch_controls.gd")
const UI := preload("res://scripts/ui.gd")

var _mats := {}
var hf: HeightField
var ship: Brask
var captain: CharacterBody3D
var hands: Array[Node3D] = []
var rig: Node3D
var outline: MeshInstance3D
var ui: CanvasLayer
var fx: Fx                      # special effects (footprints, dust, puddles...): see fx/fx.gd
var touch: CanvasLayer
var vent: DamageModel.Vent
var env_key := "ground"
var sun_preset := 2
var sun_sweep := false
var _sun_theta := 0.0
var _sun_el := 0.0
var hover_state := "parked"     # parked, spool, lift, hover, strain, land
var _hover_t := 0.0
var _hover_h := 0.0
var _fx_root: Node3D
var _vents := []                # [room, CPUParticles3D]
var _sparks := []               # spark spots: [MeshInstance3D, local point, seconds to next burst]
var _opts := {}
var _breach_key := ""
var _time := 0.0
# --- the playable slice: flight, interior, people, play HUD
var flight: Flight
var interior: Interior
var people: People
var hud: CanvasLayer
var nav: PadNav
var phone := false
var view_mode := "foot"         # foot | inside | fly
var ui_dpr := 0.0          # tests set it; 0 = ask the browser
## screen edges the phone keeps for itself (notch / Dynamic Island, home bar), in UI units: top, right, bottom, left.
## Read from the browser's CSS safe-area insets; link option safe=59,0,34,0 fakes them (iPhone 14 Pro upright).
var safe := Vector4.ZERO
var _look := Vector3.ZERO           # flight look-ahead offset (eased)
const TIER_K := {"fly": 0.6}
var _zoom_for := {"foot": 26.0, "inside": 24.0, "fly": 120.0, "t20": 60.0}
var _sun_dir := Vector3(-0.4, 0.75, 0.5)
var _env: Environment
var night := 0.0                 # 1 = the NIGHT light preset (moonlight; engine glow and lamps read it)
var engines: EngineFx            # engine plumes, glow on the ground, heat shimmer, blast dust
var ship_shadow: ShipShadow      # a flying ship's own soft shadow (round 17)
var vitals: Vitals               # mobiGlas: water, food, rest, effects (ui/vitals.gd)
var intel: SquadIntel            # mobiGlas Tactical: discovered ground, scanner blips, radio fixes (ui/squad_intel.gd)
var mobiglas: MobiGlas           # the wrist device (ui/mobiglas/mobiglas.gd)
var inventory: Inventory          # items-only inventory: the box on top, you below (ui/inventory.gd)
var tactics: Tactics             # the tactical view: a switch on the normal view (cones, assigned places), ui/tactics.gd
var lights: MovingLights         # the nearest moving lamps light the world and cast shadows in their beam


func _ready() -> void:
	_read_options()
	if _opts.has("turn"):
		Flight.steps = 32 if _opts["turn"] == "steps" else int(_opts["turn"])
	_setup_input()
	_build_environment()
	hf = HeightField.new()
	hf.name = "HeightField"
	add_child(hf)
	ship = Brask.new()
	ship.name = "Brask"
	ship.height_material = hf.material
	ship.solid_below = 2.3 + (Flight.KNEEL if Flight.kneel_enabled else 0.0)     # the parked ship kneels: everything down to captain height is solid
	add_child(ship)
	ship_shadow = ShipShadow.new()
	ship_shadow.name = "ShipShadow"
	ship_shadow.main = self
	ship_shadow.hf = hf
	add_child(ship_shadow)
	ship_shadow.watch(ship)
	lights = MovingLights.new()
	lights.name = "MovingLights"
	lights.main = self
	add_child(lights)
	interior = Interior.new()
	interior.name = "Interior"
	interior.main = self
	interior.ship = ship
	ship.add_child(interior)
	ship.changed.connect(_on_ship_changed)
	_build_ground()
	_build_props()
	_build_captain()
	_build_camera()
	nav = PadNav.new()
	nav.main = self
	# solid props on the apron (people walk round them): office, crate stack, lamp posts
	nav.block_rect(Rect2(39.5, -43.0, 9.0, 6.0))
	nav.block_rect(Rect2(-41.0, -19.0, 5.0, 3.6))
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		nav.block_rect(Rect2(cos(a) * 37.5 - 0.4, sin(a) * 37.5 - 0.4, 0.8, 0.8))
	flight = Flight.new()
	flight.name = "Flight"
	flight.main = self
	flight.ship = ship
	flight.interior = interior
	add_child(flight)
	people = People.new()
	people.name = "People"
	people.main = self
	add_child(people)
	_fx_root = Node3D.new()
	add_child(_fx_root)
	vent = DamageModel.Vent.new(ship.model)
	touch = TouchControls.new()
	touch.main = self
	add_child(touch)
	captain.touch = touch
	ui = UI.new()
	ui.main = self
	add_child(ui)
	hud = HUD.new()
	hud.main = self
	add_child(hud)
	# mobiGlas round 1: the body numbers, what the squad knows (Tactical), and the device itself
	vitals = Vitals.new()
	vitals.name = "Vitals"
	vitals.main = self
	add_child(vitals)
	intel = SquadIntel.new()
	intel.name = "SquadIntel"
	intel.main = self
	add_child(intel)
	mobiglas = MobiGlas.new()
	mobiglas.name = "MobiGlas"
	mobiglas.main = self
	add_child(mobiglas)
	inventory = Inventory.new()
	inventory.name = "Inventory"
	inventory.main = self
	add_child(inventory)
	tactics = Tactics.new()
	tactics.name = "Tactics"
	tactics.main = self
	add_child(tactics)
	engines = EngineFx.new()
	engines.name = "Engines"
	engines.main = self
	add_child(engines)
	phone = OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile")
	set_sun_preset(sun_preset)
	if OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile"):
		hf.set_steps(24)
	get_viewport().size_changed.connect(_fit_resolution)
	_fit_resolution()
	_apply_options()


# ------------------------------------------------------------------ options (tests + links)
func _read_options() -> void:
	var raw := []
	raw.append_array(OS.get_cmdline_user_args())
	if OS.has_feature("web"):
		var q := str(JavaScriptBridge.eval("location.search", true))
		raw.append_array(q.trim_prefix("?").split("&", false))
	for a in raw:
		var kv := String(a).trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			_opts[kv[0]] = kv[1].uri_decode()


func _apply_options() -> void:
	if _opts.has("dmg"):
		var d: String = _opts["dmg"]
		var presets: Dictionary = ship.model.data["presets"]
		var mixes: Dictionary = ship.model.data["mixes"]
		if d.begins_with("story"):
			set_preset(presets[d.substr(5)])
		elif mixes.has(d):
			set_preset(mixes[d])
		else:
			var lv := {}
			for part in d.split(","):
				var p := part.split(":")
				if p.size() == 2:
					lv[p[0]] = int(p[1])
			set_preset(lv)
	if _opts.has("livery"):
		ship.set_livery(_opts["livery"])
	if _opts.has("art"):
		ship.set_art(_opts["art"] != "0")
	if _opts.has("panels"):
		for p in ship.info["panels"]:
			if _opts["panels"] == "all" or _opts["panels"].split(",").has(p):
				if ship.panel_allowed(p):
					ship.set_panel(p, true)
	if _opts.has("tilt"):
		set_tilt(float(_opts["tilt"]))
		if _opts.has("now"):
			ship.tilt = ship.tilt_goal
	if _opts.has("env"):
		set_env(_opts["env"])
	if _opts.has("sun"):
		set_sun_preset(int(_opts["sun"]))
	if _opts.has("sunat"):         # elevation,theta in degrees (38,-4 = the sun of the Blender stills)
		var st: PackedStringArray = _opts["sunat"].split(",")
		sun_sweep = false
		_set_sun(float(st[0]), float(st[1]))
	if _opts.has("shadows"):
		hf.set_mode(_opts["shadows"])
	if _opts.has("at"):
		var xz: PackedStringArray = _opts["at"].split(",")
		captain.global_position = Vector3(float(xz[0]), 0.05, float(xz[1]))
	if _opts.has("dbg") and _opts["dbg"] == "walk":
		interior.show_debug()
	# slice starts: start=hold | deck | seat | air (alt=NN hdg=NN in degrees, x=, z=)
	var st: String = _opts.get("start", "")
	if st == "hold":
		captain.place_ship(Interior.spot("hold_mid"))
	elif st == "deck":
		captain.place_ship(Interior.spot("chair_side"))
	elif st == "seat" or st == "air":
		captain.sit()
		if st == "air":
			flight.phase = "air"
			flight.kneel = 0.0
			flight.ramp = 0.0
			flight.alt = float(_opts.get("alt", "80"))
			flight.h = deg_to_rad(float(_opts.get("hdg", "140")))
			flight.pos = Vector2(float(_opts.get("x", "-120")), float(_opts.get("z", "90")))
			flight._was_low = flight.alt < Flight.ALIGN_ALT
			ship.tilt_goal = 1.0 if flight._was_low else 0.0
			ship.tilt = ship.tilt_goal
			flight.pods_hover = flight._was_low
			flight.gear_up = not flight._was_low
			ship.gear = 1.0 if flight.gear_up else 0.0
			# link options for the ship controls: gear=up|down pods=hover|flight auto=0
			if _opts.has("gear") or _opts.has("pods") or _opts.has("auto"):
				flight.auto = _opts.get("auto", "0") == "1"
				if _opts.has("gear"):
					flight.gear_up = _opts["gear"] == "up"
					ship.gear = 1.0 if flight.gear_up else 0.0
				if _opts.has("pods"):
					flight.pods_hover = _opts["pods"] == "hover"
					ship.tilt_goal = 1.0 if flight.pods_hover else 0.0
					ship.tilt = ship.tilt_goal
			flight.engine_power = 0.7
			if _opts.has("speed"):        # stills: moving along the nose; the pods take the matching tilt
				var sp := float(_opts["speed"])
				flight.vel = flight.nose(flight.h) * sp
				flight.fwd_speed = sp
				flight.hovering = sp < Flight.V_FLAT if not _opts.has("mode") else _opts["mode"] != "flight"
				ship.tilt_goal = (1.0 - smoothstep(2.0, Flight.V_FLAT, sp)) if flight.hovering else 0.0
				ship.tilt = ship.tilt_goal
			if _opts.has("gearpos"):      # stills: gear part-way (it keeps moving toward the gear= order)
				ship.gear = float(_opts["gearpos"])
			flight.shown_h = flight.h
			flight.frame = flight.step_of(flight.h)
			people.all_aboard()
	if _opts.has("stand"):
		captain.stand()
	if _opts.has("squad"):
		for id in _opts["squad"].split(","):
			if people.by_id.has(id):
				people.join_squad(people.by_id[id])
	if _opts.has("panel"):
		hud.open_ship_panel()
	if _opts.has("card") and people.by_id.has(_opts["card"]):
		# the talk card is gone: card=ID now opens that person's ring where they stand (layout tests)
		var cp: Person = people.by_id[_opts["card"]]
		get_tree().create_timer(0.5).timeout.connect(func():
			hud.open_ring_with(hud.person_items(cp), rig.camera.unproject_position(cp.world_pos() + Vector3(0, 0.9, 0))))
	if not _opts.has("stand"):
		if st != "":
			flight.want_inside = captain.deep_inside()
	# speed (Grigor 2026-12-14): aboard, the outside is not seen, so it is not drawn (ground, plants, effects)
	var aboard: bool = flight.inside >= 0.99
	for n in [get("place"), get("foliage"), get("fx")]:
		if n is Node3D and n.visible == aboard:
			n.visible = not aboard
			if flight.want_inside:
				flight.inside = 1.0
		rig._goal = _zoom_for[view_mode]
		_update_view(true)
	if _opts.has("zoom"):
		rig._goal = float(_opts["zoom"])
	if _opts.has("hover"):
		hover_button()
	if _opts.has("tab"):
		ui.tab = _opts["tab"]
		ui._build_tabs()
		ui.show_panel(true)
	# mobiGlas link options: vit=low (thirsty + tired: the character icon glows), mg=you|comms|map|jobs|ship opens it
	# (old names land on the app that took them in; mg=tac opens Tactics)
	if _opts.get("vit", "") == "low":
		vitals.water = 0.22
		vitals.rest = 0.25
	if _opts.has("mg"):
		mobiglas.open.call_deferred(_opts["mg"])
	# on foot: move=stick brings back the old floating stick (default: tap to move + hold to steer)
	if _opts.get("move", "") in ["stick", "tap"]:
		touch.scheme = _opts["move"]
	rig.snap()


# ------------------------------------------------------------------ input
func _setup_input() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"run": [KEY_SHIFT], "zoom_in": [KEY_EQUAL, KEY_KP_ADD], "zoom_out": [KEY_MINUS, KEY_KP_SUBTRACT],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)


func _unhandled_input(event: InputEvent) -> void:
	if not ui.hit_mode:
		return
	var pos := Vector2(-1, -1)
	if event is InputEventScreenTouch and event.pressed:
		pos = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		pos = event.position
	if pos.x < 0.0:
		return
	get_viewport().set_input_as_handled()
	var cam: Camera3D = rig.camera
	var z := ship.hit_zone(cam.project_ray_origin(pos), cam.project_ray_normal(pos))
	if z == "":
		ui.toast("Missed the ship.")
		return
	hit(z)


func hit(z: String) -> void:
	var lvl := int(ship.levels[z])
	var name: String = ship.info["zones"][z]["label"]
	if lvl >= 3:
		ui.toast("%s is already wrecked." % name)
		return
	set_zone(z, lvl + 1)
	var says := ""
	for e in ship.model.events:
		if e["zone"] == z and int(e["level"]) == lvl + 1:
			says = e.get("says", "")
			break
	ui.toast("%s: %s. %s" % [name, ["clean", "light", "heavy", "wrecked"][lvl + 1], says])


# ------------------------------------------------------------------ ship state
func set_zone(z: String, lvl: int) -> void:
	ship.set_level(z, lvl)


func set_preset(d: Dictionary) -> void:
	ship.set_levels(d)


func set_tilt(v: float) -> void:
	ship.set_tilt_goal(v)


func set_env(k: String) -> void:
	env_key = k
	vent.reset()
	_rebuild_fx()


func _on_ship_changed() -> void:
	if ship_shadow:
		ship_shadow.rescan(ship)
	var s := ship.state()
	var key := JSON.stringify(s["breach"])
	if key != _breach_key:
		_breach_key = key
		vent.reset()
	_rebuild_fx()
	hf.mark_dirty()


# ------------------------------------------------------------------ materials
func toon(col: Color, emission := 0.0, grain := 0.03) -> ShaderMaterial:
	var key := "%s/%s/%s" % [col.to_html(), emission, grain]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = PAINT
	m.set_shader_parameter("albedo", col)
	m.set_shader_parameter("emission", emission)
	m.set_shader_parameter("emission_color", col)
	m.set_shader_parameter("grain", grain)
	_mats[key] = m
	return m


# ------------------------------------------------------------------ world
func _build_environment() -> void:
	var env := Environment.new()
	_env = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("d2c2a8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = false       # distance fog greyed everything about 30% (orthographic camera sits 400 m out)
	env.fog_light_color = Color("d8c6a8")
	env.fog_density = 0.0009
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func set_sun_preset(i: int) -> void:
	sun_preset = i
	sun_sweep = false
	var p: Array = [[26.0, -40.0], [72.0, 30.0], [46.0, 35.0], [15.0, 10.0], [38.0, -20.0]][clampi(i, 0, 4)]
	night = 0.0
	_set_sun(p[0], p[1])
	if i == 4:
		# greybox night: cold moonlight from up left, dark sky fill (engine glow, lamps and burners read main.night)
		night = 1.0
		RenderingServer.global_shader_parameter_set("sun_color", Color(0.2, 0.25, 0.4))
		RenderingServer.global_shader_parameter_set("sky_color", Color(0.1, 0.12, 0.22))
		RenderingServer.global_shader_parameter_set("shade_color", Color(0.06, 0.07, 0.14))
		RenderingServer.global_shader_parameter_set("bounce_color", Color(0.07, 0.06, 0.08))
	if _env:
		_env.background_color = Color("d2c2a8").lerp(Color(0.05, 0.06, 0.1), night)


## el = degrees above the horizon (floor 15), theta = 0 sun at screen left, +90 behind the camera
func _set_sun(el: float, theta: float) -> void:
	_sun_el = maxf(el, 15.0)
	_sun_theta = theta
	var yaw: float = rig.yaw if rig else deg_to_rad(-45.0)
	var right := Vector3(1, 0, 0).rotated(Vector3.UP, yaw)
	var back := Vector3(0, 0, 1).rotated(Vector3.UP, yaw)
	var th := deg_to_rad(theta)
	var h := (-right * cos(th) + back * sin(th)).normalized()
	var e := deg_to_rad(_sun_el)
	var d := (h * cos(e) + Vector3.UP * sin(e)).normalized()
	if hf and not d.is_equal_approx(_sun_dir):
		hf.sun_changed()
	_sun_dir = d
	RenderingServer.global_shader_parameter_set("sun_dir", d)
	# lower sun: warmer and a little dimmer, cooler fill
	var low := 1.0 - smoothstep(15.0, 55.0, _sun_el)
	RenderingServer.global_shader_parameter_set("sun_color", Color(1.0, 0.93, 0.8).lerp(Color(1.0, 0.72, 0.5), low * 0.8) * (0.8 - low * 0.1))
	RenderingServer.global_shader_parameter_set("sky_color", Color(0.56, 0.6, 0.72).lerp(Color(0.48, 0.5, 0.68), low))
	RenderingServer.global_shader_parameter_set("shade_color", Color(0.42, 0.38, 0.56))
	RenderingServer.global_shader_parameter_set("bounce_color", Color(0.5, 0.41, 0.33))


func _build_ground() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2400, 2400)
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = GROUND
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 1
	add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	add_child(body)


func _build_props() -> void:
	var steel := toon(Color("8e9296"))
	var dark := toon(Color("3b3f44"))
	var amber := toon(Color("e0a43a"))
	var lamp_glow := toon(Color("fff1c8"), 1.0)
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var p := Vector3(cos(a), 0, sin(a)) * 37.5
		_cyl(p, 0.14, 9.0, steel)
		_box(p + Vector3(0, 9.0, 0), Vector3(0.9, 0.25, 0.45), dark)
		_box(p + Vector3(0, 8.86, 0), Vector3(0.7, 0.05, 0.3), lamp_glow)
		StillLights.mark_at(self, p + Vector3(0, 8.7, 0), "pad_lamp")    # lights the pad at night (speed round 1)
		_box(p, Vector3(0.6, 0.3, 0.6), dark, true)
	for i in 28:
		var t := float(i) / 28.0 * 4.0
		var side := int(t)
		var f := fmod(t, 1.0) * 105.0 - 52.5
		var q: Vector3 = [Vector3(f, 0, -51.5), Vector3(51.5, 0, f), Vector3(-f, 0, 51.5), Vector3(-51.5, 0, -f)][side]
		_box(q, Vector3(0.3, 0.9, 0.3), amber, true)
	# pad office: one storey (3 m) with a 2.2 m door, for scale
	var office := Vector3(44, 0, -40)
	var wall := toon(Color("b8b5ad"))
	_box(office, Vector3(8, 3.0, 5), wall, true)
	_box(office + Vector3(0, 3.0, 0), Vector3(8.4, 0.25, 5.4), dark)
	_box(office + Vector3(-1.5, 0, 2.51), Vector3(1.1, 2.2, 0.05), dark)
	_box(office + Vector3(1.6, 1.1, 2.51), Vector3(2.4, 1.0, 0.05), toon(Color("7d9fae")))
	_box(office + Vector3(-1.5, 2.25, 2.55), Vector3(1.3, 0.1, 0.1), toon(Color("d9642c")))
	# standard cargo crates (1.25 m) by the ramp end of the pad
	var crate := toon(Color("8d8c7b"))
	var crate2 := toon(Color("6d7161"))
	var spots := [Vector3(-40, 0, -18), Vector3(-38.6, 0, -18), Vector3(-37.2, 0, -18), Vector3(-40, 0, -16.6), Vector3(-38.6, 0, -16.6)]
	for i in spots.size():
		_box(spots[i], Vector3(1.25, 1.25, 1.25), crate if i % 2 == 0 else crate2, true)
	_box(Vector3(-40, 1.25, -18), Vector3(1.25, 1.25, 1.25), crate2, true)
	# the dock hands are real people now (people.gd)
	# scattered rocks on the plain
	var rock := toon(Color("8a7660"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 58
	for i in 70:
		var r := rng.randf_range(65.0, 260.0)
		var a := rng.randf() * TAU
		var s := rng.randf_range(0.5, 3.2)
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radial_segments = 7
		sm.rings = 4
		sm.radius = s
		sm.height = s * rng.randf_range(0.9, 1.4)
		mi.mesh = sm
		mi.material_override = rock
		mi.position = Vector3(cos(a) * r, s * 0.18, sin(a) * r)
		mi.rotation = Vector3(rng.randf() * 0.3, rng.randf() * TAU, rng.randf() * 0.3)
		mi.scale = Vector3(1.0, 0.6, rng.randf_range(0.7, 1.3))
		add_child(mi)
		hf.add_caster(mi)


func _box(base: Vector3, size: Vector3, mat: Material, solid := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = base + Vector3(0, size.y * 0.5, 0)
	add_child(mi)
	hf.add_caster(mi)
	if solid:
		CoverProps.add(mi, base, size)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		body.add_child(cs)
		mi.add_child(body)
	return mi


func _cyl(base: Vector3, radius: float, height: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 10
	mi.mesh = cm
	mi.material_override = mat
	mi.position = base + Vector3(0, height * 0.5, 0)
	add_child(mi)
	hf.add_caster(mi)


func _person(pos: Vector3, col: Color, yaw: float) -> void:
	var p := Body.make(self, col)
	p.position = pos
	p.rotation.y = yaw
	add_child(p)
	hands.append(p)


# ------------------------------------------------------------------ captain + camera
func _build_captain() -> void:
	captain = Captain.new()
	captain.name = "Captain"
	captain.main = self
	add_child(captain)
	captain.global_position = Vector3(-37.0, 0.05, 6.0)


func _build_camera() -> void:
	rig = CameraRig.new()
	rig.name = "CameraRig"
	rig.target = captain
	add_child(rig)
	captain.camera_rig = rig
	outline = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	outline.mesh = q
	var m := ShaderMaterial.new()
	m.shader = OUTLINE
	m.render_priority = 100
	outline.material_override = m
	outline.extra_cull_margin = 16384.0
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outline.layers = 1
	rig.camera.add_child(outline)
	outline.position = Vector3(0, 0, -2)
	# special effects: prints and dust follow the captain (paved apron = hard, dusty plain beyond)
	fx = Fx.new()
	fx.name = "Fx"
	add_child(fx)
	fx.camera = rig.camera
	fx.surface_fn = Fx.halden_pad_surface
	fx.follow(captain)


func _fit_resolution() -> void:
	# phones: draw the 3D at about 1.3 million pixels, the UI stays sharp
	var px := Vector2(get_window().size)
	var scale := clampf(sqrt(0.9e6 / maxf(px.x * px.y, 1.0)), 0.4, 1.0)
	get_viewport().scaling_3d_scale = scale
	var w: float = maxf(1.0, roundf(px.y * scale / 720.0))
	outline.material_override.set_shader_parameter("width", w)
	# interface units: on a phone (short side under 600 points, upright or sideways) one UI unit = one screen point,
	# so the HUD is laid out in real thumb sizes (hud.gd); on bigger screens the 800 x 450 design stretches as before
	var dpr := ui_dpr
	if dpr <= 0.0:
		dpr = 1.0
		if OS.has_feature("web"):
			dpr = maxf(1.0, float(JavaScriptBridge.eval("window.devicePixelRatio || 1")))
		if _opts.has("dpr"):
			dpr = float(_opts["dpr"])
	var s0 := minf(px.x / 800.0, px.y / 450.0)
	var want := s0
	if minf(px.x, px.y) / dpr < 600.0:
		want = dpr
	var k := want / maxf(s0, 0.001)
	if absf(get_window().content_scale_factor - k) > 0.001:
		get_window().content_scale_factor = k
	_read_safe_area(want)


func _read_safe_area(units_per_css: float) -> void:
	var v := Vector4.ZERO
	if _opts.has("safe"):
		var a: PackedStringArray = String(_opts["safe"]).split(",")
		for i in mini(a.size(), 4):
			v[i] = float(a[i])
	elif OS.has_feature("web"):
		var js := "(function(){var d=document.createElement('div');d.style.cssText='position:fixed;left:0;top:0;visibility:hidden;" + \
			"padding:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left)';" + \
			"document.body.appendChild(d);var c=getComputedStyle(d);var r=[c.paddingTop,c.paddingRight,c.paddingBottom,c.paddingLeft]" + \
			".map(function(x){return parseFloat(x)||0}).join(',');d.remove();return r})()"
		var r: Variant = JavaScriptBridge.eval(js)
		if r is String:
			var a2: PackedStringArray = String(r).split(",")
			var dpr := maxf(1.0, float(JavaScriptBridge.eval("window.devicePixelRatio || 1")))
			for i in mini(a2.size(), 4):
				v[i] = float(a2[i]) * dpr / maxf(units_per_css, 0.001)
	safe = v


# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	_time += delta
	if blocks_walk() or ui.open:
		_blocked_ms = Time.get_ticks_msec()
	if sun_sweep:
		if night > 0.0:
			night = 0.0
			_env.background_color = Color("d2c2a8")
		_set_sun(34.0, _sun_theta + delta * 9.0)
	flight.want_inside = captain.deep_inside()
	_update_view(false)
	# flying from a seat: the view eases out with speed and height (round 18), so there is room to see ahead
	var fc: FlightCore = null
	var t2v: Variant = get("t20")
	if t2v != null and t2v.flying and t2v.phase != "parked":
		fc = t2v.core
	elif captain.mode == "seat" and flight.phase == "air" and flight._core_on:
		fc = flight.core
	if fc:
		var fa: float = fc.y - ground_height(fc.pos.x, fc.pos.y)
		# Grigor 12-15: zoom out as she climbs, and look ahead along the flight so he sees where he is going
		# Grigor 12-15 16:38Z: zoom out with SPEED as well as height (far more room ahead), and only a little look-ahead
		# so the ship always stays on screen (cap = 18% of the view height, under the phone's half width)
		rig.tier_boost = 1.0 + 4.5 * clampf(fa / 300.0, 0.0, 1.0) + maxf(fa - 300.0, 0.0) * 2.4 / 72.0   # climb lab: the view keeps widening with height
		rig.boost = rig.tier_boost + 2.5 * clampf(fc.ground_speed() / 120.0, 0.0, 1.0)
		var base_y: float = 3.0 if view_mode == "t20" else 7.0
		var ahead: Vector3 = Vector3(fc.vel.x, 0.0, fc.vel.y) * 0.15 * rig.boost
		var cap: float = 0.18 * rig.size * rig.boost
		if ahead.length() > cap:
			ahead = ahead.normalized() * cap
		_look = _look.lerp(ahead, minf(1.0, delta * 1.5))
		rig.focus_offset = Vector3(0, base_y, 0) + _look
	else:
		rig.boost = 1.0
		rig.tier_boost = 1.0
		_look = _look.lerp(Vector3.ZERO, minf(1.0, delta * 3.0))
	# people are capsules in the shadow light, not part of the height buffer: the captain + the 7 nearest
	var caps: Array = people.shadow_capsules(rig._focus)
	var c0 := Vector4(captain.global_position.x, captain.global_position.y, captain.global_position.z, (6.30 if captain.sprite and captain.sprite.is_down() else [0.22, 11.24, 6.30][captain.stance]))   # lower when kneeling / crawling
	if captain.aboard() and (captain.lp.x > -22.0 or flight.inside > 0.0):
		c0.w = 0.0
	RenderingServer.global_shader_parameter_set("cap0", c0)
	for i in 7:
		RenderingServer.global_shader_parameter_set("cap%d" % (i + 1), caps[i] if i < caps.size() and i < QualityGovernor.shadow_caps else Vector4.ZERO)
	if (ship.moving or hover_state != "parked") and (ship_shadow == null or ship_shadow.in_buffer(ship)):
		hf.mark_dirty()
	_spark_step(delta)
	for sm in _smokes:
		if is_instance_valid(sm):
			sm.gravity = sm.get_meta("rise") + Vector3(air_wind.x, 0.0, air_wind.z) * 0.35
	_fx_step(delta)


# ------------------------------------------------------------------ the slice: helpers
## how high a flying ship may go above the ground under her: 3 km by hand (the puff deck), orbit on a voyage
func alt_ceiling() -> float:
	var sy: Variant = get("systems")
	if sy != null and sy.voyage and sy.voyage.phase not in ["ground", "air"]:
		return 2.0e5
	return 3000.0


func ground_height(_x: float, _z: float) -> float:
	return 0.0


func sun_vector() -> Vector3:
	return _sun_dir


var settle: SettleCover = null      # the start cover while the ground round him streams in (halden_main adds it)


func blocks_walk() -> bool:
	if settle != null and is_instance_valid(settle) and settle.active:
		return true
	return ui.blocks_walk() or (hud != null and hud.blocks_walk())


## a menu, card or the device was open a moment ago: the finger that closed it (a tap outside) is spent and
## must not also walk him, steer or open the hold menu (Grigor 07:43Z). On a phone the browser's copy of the
## touch reaches the veil first, so the touch itself arrives after the menu is already gone.
var _blocked_ms := -100000
func just_closed() -> bool:
	return Time.get_ticks_msec() - _blocked_ms < 300


func close_panels() -> void:
	for p in ship.open_panels.keys():
		ship.set_panel(p, false)


## which thing the camera follows and how far out: on foot, inside the ship, flying from the chair
func _update_view(now: bool) -> void:
	var m := "foot"
	var t2: Variant = get("t20")
	if t2 != null and t2.flying:
		m = "t20"
	elif captain.mode == "seat":
		m = "fly"
	elif captain.aboard() and (captain.lp.x > -22.0):
		m = "inside"
	if m == view_mode and not now:
		return
	_zoom_for[view_mode] = rig._goal
	view_mode = m
	rig._goal = _zoom_for[m]
	# the pixel size reads the zoom against each view's own normal (the chair view starts at 120 m, on foot 26): the flying
	# view's normal is "3 px", not "zoomed out" (Grigor 12-17: the ground detail only came back once he stood up after landing)
	rig.tier_k = TIER_K.get(m, 1.0)
	if m == "fly":
		rig.target = ship
		rig.focus_offset = Vector3(0, 7.0, 0)
	elif m == "t20":
		rig.target = t2
		rig.focus_offset = Vector3(0, 3.0, 0)
	else:
		rig.target = captain
		rig.focus_offset = Vector3(0, 1.0, 0)
	if now:
		rig.snap()


## a tap in the world (not on a button): a person, or a spot for the selected crew
func world_tap(screen: Vector2) -> void:
	if ui.hit_mode or ui.open:
		return
	hud.world_tap(screen)


# ------------------------------------------------------------------ hover test
func hover_button() -> void:
	if flight:
		# the slice flies from the captain's chair; the old hover test would fight the flight model
		ui.toast("Fly her from the captain's chair: board by the stern ramp, sit, TAKE OFF.")
		return
	if hover_state == "parked":
		var f := ship.model.flight(ship.state(), env_key)
		if f["tw"] < 0.0:
			ui.toast("No gravity out here: the Brask floats, no hover needed.")
			return
		if not ship.open_panels.is_empty():
			# the crew bolts the armour back on before lift-off
			for p in ship.open_panels.keys():
				ship.set_panel(p, false)
			ui.toast("Service panels bolted back on for lift-off.")
		hover_state = "spool"
		_hover_t = 0.0
		set_tilt(1.0)
	else:
		hover_state = "land"
		_hover_t = 0.0


func engine_status() -> String:
	var s := ship.state()
	var f := ship.model.flight(s, env_key)
	var pods := "pods %d%% to hover" % roundi(ship.tilt * 100.0)
	match hover_state:
		"parked":
			return "Parked, %s." % pods
		"spool":
			return "Pods swinging down, burners lighting (%s)." % pods
		"lift", "hover":
			return "Hovering at %.1f m. Thrust / weight %.2f." % [_hover_h, f["tw"]]
		"strain":
			return "Engines at full power, the ship won't lift: thrust / weight %.2f, needs 1.05." % f["tw"]
		"land":
			return "Landing."
	return ""


func _hover_step(delta: float) -> void:
	var s := ship.state()
	var thrust: Dictionary = s["thrust"]
	var f := ship.model.flight(s, env_key)
	_hover_t += delta
	var power := 0.0
	var roll := 0.0
	var pitch := 0.0
	var yaw := 0.0
	match hover_state:
		"parked":
			_hover_h = move_toward(_hover_h, 0.0, delta * 2.0)
		"spool":
			power = 0.25 * ship.tilt
			if ship.tilt >= 0.999:
				hover_state = "lift" if f["can_hover"] else "strain"
				_hover_t = 0.0
				if not f["can_hover"]:
					var ls: float = f["landing_speed"]
					ui.toast("Can't hover: thrust / weight %.2f, needs 1.05.%s" % [f["tw"], (" Land on the wings at %d m/s." % int(ls)) if ls > 0.0 else ""])
		"lift", "hover":
			power = 1.0
			_hover_h = move_toward(_hover_h, 7.0, delta * 1.4)
			if _hover_h >= 6.99:
				hover_state = "hover"
			_hover_h += sin(_time * 1.3) * 0.004
			yaw = sin(_time * 0.33) * (1.0 - float(s["yaw"])) * 0.5
		"strain":
			power = 1.0
			# the strong side lifts a little, the ship lists towards the dead engines, then sits back down
			var lift := clampf(sin(minf(_hover_t, 4.0) / 4.0 * PI), 0.0, 1.0)
			_hover_h = lift * 0.45
			var left: float = thrust["1"] + thrust["3"]
			var right: float = thrust["2"] + thrust["4"]
			var front: float = thrust["1"] + thrust["2"]
			var rear: float = thrust["3"] + thrust["4"]
			roll = (left - right) * 0.035 * lift
			pitch = (front - rear) * 0.03 * lift
			if _hover_t > 4.5:
				hover_state = "land"
				_hover_t = 0.0
		"land":
			power = 0.8 if _hover_h > 0.05 else 0.0
			_hover_h = move_toward(_hover_h, 0.0, delta * 1.6)
			if _hover_h <= 0.001:
				# pods swing level after touchdown
				set_tilt(0.0)
				hover_state = "parked"
	ship.position.y = _hover_h
	ship.settled = hover_state == "parked" and _hover_h < 0.01 and ship.tilt < 0.001
	ship.rotation = ship.rotation.lerp(Vector3(roll, yaw, pitch), minf(1.0, delta * 2.0))
	var glow := {}
	for k in thrust:
		glow[k] = 7.0 * power * float(thrust[k])
	ship.set_glow(glow, 0.0)


# ------------------------------------------------------------------ effects: venting, fire, smoke, leaks
func _soft_tex() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


var _tex: Texture2D
const PAINT_PUFF := preload("res://shaders/paint_puff.gdshader")
var _smokes := []               # smoke emitters: they lean with air_wind
var air_wind := Vector3.ZERO    # m/s, set by a place with weather (Halden); smoke drifts with it


func _particles(parent: Node3D, pos: Vector3, dir: Vector3, col: Color, amount: int, life: float,
		vmin: float, vmax: float, spread: float, grav: Vector3, smin: float, smax: float, glow := 0.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	# painted puffs, flame tongues and drips (shaders/paint_puff.gdshader), never soft blobs (Grigor 2026-12-13)
	var m := ShaderMaterial.new()
	m.shader = PAINT_PUFF
	var kind := 0
	if glow > 0.0:
		kind = 1
	elif dir.y < -0.5:
		kind = 3
	elif col.r > 0.8 and col.b > 0.8:
		kind = 2
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("base_col", Color(col.r, col.g, col.b, 1.0))
	m.set_shader_parameter("base_a", col.a)
	m.render_priority = 105         # after the thin lines (100) and plants (104), before the weather air (110)
	if kind == 0 or kind == 2:
		q.size = Vector2(1.7, 1.7)
	if kind == 0:
		_smokes.append(p)
		p.set_meta("rise", grav)
	q.material = m
	p.mesh = q
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.gravity = grav
	p.scale_amount_min = smin
	p.scale_amount_max = smax
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.4))
	sc.add_point(Vector2(1, 1.6))
	p.scale_amount_curve = sc
	var gr := Gradient.new()
	gr.set_color(0, col)
	gr.set_color(1, Color(col.r, col.g, col.b, 0.0))
	p.color_ramp = gr
	p.damping_min = 1.0
	p.damping_max = 3.0
	p.position = pos
	p.layers = 1
	parent.add_child(p)
	return p


func _rebuild_fx() -> void:
	for c in _fx_root.get_children():
		c.queue_free()
	for c in ship.get_children():
		if c.has_meta("fx"):
			c.queue_free()
	for k in ship.pivots:
		for c in ship.pivots[k].get_children():
			if c.has_meta("fx"):
				c.queue_free()
	_vents.clear()
	_sparks.clear()
	_smokes.clear()
	var s := ship.state()
	var env: Dictionary = ship.model.envs[env_key]
	var air: bool = env["p"] >= 10.0
	var g: float = env["g"]
	# air venting from each breached room (only when the outside is thinner than the cabin)
	if env_key != "ground":
		for v in ship.vent_points(s["breach"]):
			var p := _particles(ship, v[1], v[2], Color(0.93, 0.95, 1.0, 0.7), 90, 1.4, 6.0, 16.0, 14.0, Vector3.ZERO, 0.6, 1.6)
			p.set_meta("fx", true)
			_vents.append([v[0], p])
	# engineering fire through the roof (goes out in vacuum)
	if int(ship.levels["roof"]) >= 2 and air:
		var big := int(ship.levels["roof"]) >= 3
		var fire := _particles(ship, Vector3(3.6, 13.4, 1.4), Vector3.UP, Color(1.0, 0.55, 0.18, 0.9), 50, 0.7, 1.5, 3.0, 20.0, Vector3(0, 1.5, 0), 0.5, 1.1 if big else 0.7, 0.6)
		fire.set_meta("fx", true)
		var smoke := _particles(ship, Vector3(3.6, 14.0, 1.4), Vector3.UP, Color(0.16, 0.15, 0.14, 0.55), 42, 6.0, 1.5, 3.0, 12.0, Vector3(0.6, 0.8, 0), 1.4, 3.4 if big else 2.4)
		smoke.set_meta("fx", true)
	for i in range(1, 5):
		var pl := int(ship.levels["pod_%d" % i])
		var piv: Node3D = ship.pivots["tilt_pod_%d" % i]
		if pl >= 2 and air:
			var big3 := pl >= 3
			var sm := _particles(piv, Vector3(1.5, 0.3, 0), Vector3.UP, Color(0.2, 0.19, 0.18, 0.5), 40 if big3 else 18, 5.0 if big3 else 3.5, 1.0, 2.2, 15.0,
				Vector3(0.4, 0.6, 0), 1.0 if big3 else 0.6, 2.6 if big3 else 1.4)
			sm.set_meta("fx", true)
		if pl >= 3 and g > 0.0:
			var leak := _particles(piv, Vector3(0, -1.6, 0), Vector3.DOWN, Color(0.42, 0.32, 0.18, 0.8), 24, 1.2, 0.2, 0.6, 6.0, Vector3(0, -g, 0), 0.12, 0.2)
			leak.set_meta("fx", true)
	for w in ["FL", "FR", "RL", "RR"]:
		if int(ship.levels["wing_" + w]) >= 3 and g > 0.0:
			var piv: Node3D = ship.pivots["break_wing_" + w]
			var x := 9.0 if w.begins_with("F") else -20.0
			var leak := _particles(piv, Vector3(x, -0.6, 0), Vector3.DOWN, Color(0.42, 0.32, 0.18, 0.85), 40, 1.3, 0.3, 1.0, 8.0, Vector3(0, -g, 0), 0.14, 0.24)
			leak.set_meta("fx", true)
	_add_sparks()
	hf.mark_dirty()


## Sparks (round 15b, Grigor: "very minimal, tiny lines that spark out a little once in a while", from exactly where
## the damage is). Spots sit on the torn cables (or the bare-metal rims of the holes) inside each heavy or wrecked
## zone and ride on that part, so they follow drooping wings and tilting pods. A burst is 2-5 hair-thin streaks
## (1 px lines) that fly a few tens of centimetres and fade in under half a second; most of the time nothing.
const SPARK_SPOTS_PER_ZONE := 2
const SPARK_SPOTS_MAX := 6
var _spark_mesh: MeshInstance3D
var _spark_im: ImmediateMesh
var _spark_live := []           # [pos, vel, age, life]


func _add_sparks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for z in ship.ZONE_ORDER:
		var lvl := int(ship.levels[z])
		if lvl < 2 or _sparks.size() >= SPARK_SPOTS_MAX:
			continue
		var pts := []           # [MeshInstance3D, local vertex]
		for want in ["cable", "baremetal"]:
			for g in ship.info["zones"][z]["groups"][str(lvl)]:
				if not ship.groups.has(g):
					continue
				for mi in ship.groups[g].get_children():
					if mi is MeshInstance3D and String(mi.name).ends_with("|" + want):
						var f: PackedVector3Array = mi.mesh.get_faces()
						for k in range(0, f.size(), 7):
							pts.append([mi, f[k]])
			if pts.size() > 0:
				break
		for k in SPARK_SPOTS_PER_ZONE:
			if pts.is_empty() or _sparks.size() >= SPARK_SPOTS_MAX:
				break
			var pick: Array = pts[rng.randi() % pts.size()]
			_sparks.append([pick[0], pick[1], rng.randf_range(0.5, 3.0)])
	if _spark_mesh == null:
		_spark_im = ImmediateMesh.new()
		_spark_mesh = MeshInstance3D.new()
		_spark_mesh.mesh = _spark_im
		_spark_mesh.top_level = true
		_spark_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.render_priority = 106
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD     # light and heat glow (Grigor's look rule 2026-12-13)
		_spark_mesh.material_override = m
		add_child(_spark_mesh)


func _spark_step(delta: float) -> void:
	for sp in _sparks:
		sp[2] -= delta
		if sp[2] <= 0.0:
			var mi: MeshInstance3D = sp[0]
			if mi.is_visible_in_tree():
				var at: Vector3 = mi.global_transform * sp[1]
				# 2026-12-13 Grigor could not see them: start a little toward the camera (out of the hole), more
				# streaks, faster and longer, bursts more often. Still thin lines, never puffs.
				var cam := get_viewport().get_camera_3d()
				if cam:
					at += cam.global_transform.basis.z * 0.4
				for i in randi_range(4, 8):
					var v := Vector3(randf_range(-1, 1), randf_range(-0.1, 1.0), randf_range(-1, 1)).normalized() * randf_range(2.5, 6.5)
					_spark_live.append([at, v, 0.0, randf_range(0.25, 0.6)])
			# now and then: a quick double crackle, else a short quiet
			sp[2] = randf_range(0.08, 0.25) if randf() < 0.35 else randf_range(0.7, 2.6)
	if _spark_im == null:
		return
	_spark_im.clear_surfaces()
	var alive := []
	for s in _spark_live:
		s[2] += delta
		if s[2] < s[3]:
			s[1] += Vector3(0, -9.8, 0) * delta
			s[0] += s[1] * delta
			alive.append(s)
	_spark_live = alive
	if alive.is_empty():
		return
	# thin camera-facing ribbons (about 2 px at walking zoom) so they read on a phone
	var cam2 := get_viewport().get_camera_3d()
	var fwd := cam2.global_transform.basis.z if cam2 else Vector3.BACK
	_spark_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in alive:
		var k: float = s[2] / s[3]
		var head: Vector3 = s[0]
		var tail: Vector3 = s[0] - s[1] * 0.07           # streak about 20-45 cm long
		var side: Vector3 = (head - tail).cross(fwd).normalized() * 0.03
		var ch := Color(1.0, 0.95, 0.75, 1.0 - k * 0.4)
		var ct := Color(1.0, 0.5, 0.12, 0.0)
		for v in [[head + side, ch], [head - side, ch], [tail, ct]]:
			_spark_im.surface_set_color(v[1])
			_spark_im.surface_add_vertex(v[0])
	_spark_im.surface_end()


func _fx_step(delta: float) -> void:
	if env_key == "ground":
		return
	var s := ship.state()
	if s["breach"].is_empty():
		return
	vent.step(delta, s["breach"], float(ship.model.envs[env_key]["p"]))
	for v in _vents:
		var md: float = vent.outflow.get(v[0], 0.0)
		var k := clampf(sqrt(md / 300.0), 0.0, 1.0)
		var p: CPUParticles3D = v[1]
		p.emitting = k > 0.03
		p.initial_velocity_min = 4.0 + 10.0 * k
		p.initial_velocity_max = 8.0 + 22.0 * k
		p.scale_amount_max = 0.8 + 1.8 * k
