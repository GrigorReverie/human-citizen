extends Node3D
## Special effects test range (greybox). Run this scene to try every effect in one place:
## five strips of ground (snow, salt crust, sand, dust, mud), a paved strip, an indoor floor, a
## seep pond (the same one as in Halden: wade, swim, water plants) and a landing field for the Brask. The FX button (top right) switches world,
## weather, time speed, lands the ship and jumps between spots.
## Link / command-line options: world=pell  weather=rain|storm|wind|sandstorm|snow|frost|heat|blizzard|hail
##   at=x,z  zoom=NN  stance=0..2  ff=8  wet=0..1  puddles=0..1  path=x,z;x,z  run=1  ship=land|cycle  wetboots=1  panel=1  sun=0..3

const PAINT := preload("res://shaders/paint.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")
const GROUND := preload("res://fx/shaders/fx_lab_ground.gdshader")
const CameraRig := preload("res://scripts/camera_rig.gd")
const TouchControls := preload("res://scripts/touch_controls.gd")
const Walker := preload("res://fx/lab/fx_lab_walker.gd")
const LabUI := preload("res://fx/lab/fx_lab_ui.gd")

# layout (metres). Halden Flats is the reference: 66 m landing ring, 3 m storeys, 2.2 m doors.
const STRIPS: Array[StringName] = [&"snow", &"salt", &"sand", &"dust", &"mud"]
const X0 := -42.0
const W := 14.0
const ZH := 16.0
const PAVE_X1 := 44.0
const INDOOR := Rect2(44.0, -3.5, 10.0, 7.0)
const POOL_C := Vector2(21.0, 30.0)  # the pond's centre: Halden's seep pond (18 x 12 m, shelf to the waist, deep middle to swim)
const POOL_R := Vector2(12.0, 8.5)   # the area it may use
const POND_FINE := 18.0              # the fine ground patch (25 cm cells) reaches this far round the centre
const FIELD_C := Vector2(0.0, -64.0)
const FIELD_R := 33.0
const SPOTS := {
	"DUST": Vector3(7, 0, 4), "SAND": Vector3(-7, 0, 4), "SALT": Vector3(-21, 0, 4), "SNOW": Vector3(-35, 0, 4),
	"MUD": Vector3(21, 0, 4), "PAVING": Vector3(36, 0, 4), "INDOORS": Vector3(42, 0, 0), "POND": Vector3(21, 0, 19.5),
	"LANDING FIELD": Vector3(-30, 0, -36), "RIVER": Vector3(18, 0, 51),
}
## a short river beyond the pond (mechanics library demo): riffle, pool, run; the middle takes you off your feet
## it rises from a seep at the west end and sinks into a gravel fan at the east end (inside the fine ground)
const RIVER_PTS := [Vector2(-9, 57.4), Vector2(-5, 56.8), Vector2(0, 56), Vector2(10, 57.5), Vector2(20, 58.5), Vector2(30, 57.5), Vector2(40, 56), Vector2(46, 56.2), Vector2(50, 56.6)]
const RIVER_HW := [1.3, 2.2, 2.6, 2.8, 3.6, 3.4, 2.8, 2.2, 1.3]
const RIVER_D := [0.06, 0.4, 0.55, 0.8, 1.45, 1.1, 0.6, 0.35, 0.06]
const RIVER_Y := [-0.2, -0.24, -0.26, -0.3, -0.34, -0.38, -0.42, -0.45, -0.48]
const RIVER_Q := [0.005, 0.9, 2.0, 2.0, 2.0, 2.0, 2.0, 0.9, 0.005]   # m3/s: grows from the seep, sinks into the fan
const WEATHER := {
	"CLEAR": {"rain": 0.0, "snow": 0.0, "wind": 2.0, "temp": 23.0},
	"RAIN": {"rain": 0.7, "snow": 0.0, "wind": 4.0, "temp": 14.0},
	"STORM": {"rain": 1.0, "snow": 0.0, "wind": 14.0, "temp": 11.0},
	"WIND": {"rain": 0.0, "snow": 0.0, "wind": 12.0, "temp": 20.0},
	"SANDSTORM": {"rain": 0.0, "snow": 0.0, "wind": 20.0, "temp": 27.0},
	"SNOW": {"rain": 0.0, "snow": 0.7, "wind": 3.0, "temp": -4.0},
	"FROST": {"rain": 0.0, "snow": 0.0, "wind": 1.0, "temp": -8.0},
	"HEAT": {"rain": 0.0, "snow": 0.0, "wind": 2.0, "temp": 41.0},
	"BLIZZARD": {"rain": 0.0, "snow": 1.0, "wind": 17.0, "temp": -14.0},
	"HAIL": {"rain": 0.35, "snow": 0.0, "wind": 9.0, "temp": 5.0, "hail": 1.0},
}
const WIND_DIR := Vector2(0.94, 0.34)

var _mats := {}
var _opts := {}
var hf: HeightField
var fx: Fx
var captain: CharacterBody3D
var rig: Node3D
var outline: MeshInstance3D
var ui: CanvasLayer
var touch: CanvasLayer
var ship: Brask
var plants: FxLabPlants
var ground_mat: ShaderMaterial
var ground_far: ShaderMaterial     # the wide sheet: same shader, cut out over the pool basin
var water: MeshInstance3D          # the pond's water (HaldenPond.water)
var pond: HaldenPond
var waters := Waters.new()         # the range's water bodies (mechanics library): the pond and the river
var river: WaterRiver
var npcs: Array[BeatWalker] = []   # greybox people on the shared rules: one walks through the pond, one stands by the landing field
var foliage: Foliage               # the pond's reeds, rushes, weed mats and sill rocks (Halden kit)
var env: Environment
var world := &"tessaly"
var weather := "CLEAR"
var ship_state := "away"        # away, descend, landed, ascend
var ship_alt := 80.0
var _rain: CPUParticles3D
var _snow: CPUParticles3D
var _hail: CPUParticles3D
var hail := 0.0
var _labels: Array[Label3D] = []
var _sun_preset := 2


func _ready() -> void:
	_read_options()
	_setup_input()
	_build_environment()
	hf = HeightField.new()
	hf.name = "HeightField"
	hf.origin = Vector2(-88, -112)
	hf.extent = 176.0
	add_child(hf)
	pond = HaldenPond.new()
	pond.name = "Pond"
	pond.setup(POOL_C, 0.0, func(_x: float, _z: float) -> float: return 0.0)
	add_child(pond)
	waters.add(pond)
	river = WaterRiver.new()
	river.name = "River"
	river.setup(PackedVector2Array(RIVER_PTS), PackedFloat32Array(RIVER_Y), PackedFloat32Array(RIVER_HW), PackedFloat32Array(RIVER_D), PackedFloat32Array(RIVER_Q))
	add_child(river)
	waters.add(river)
	pond._bake(self)
	_build_ground()
	_build_props()
	fx = Fx.new()
	fx.name = "Fx"
	add_child(fx)
	fx.surface_fn = surface_at
	fx.ground_fn = ground_y
	fx.snow_depth_fn = snow_depth
	fx.indoor_fn = indoor_at
	fx.register_water(ground_mat)
	fx.register_water(ground_far)
	fx.register_ground(ground_mat)
	fx.register_ground(ground_far)
	waters.hook_fx(fx)                 # fx.water_fn / flow_fn, rings on the pond (a vacuum leaves it dry)
	_build_ship()
	plants = FxLabPlants.new()
	plants.name = "Plants"
	plants.centre = FIELD_C
	plants.reach = FIELD_R
	plants.ground_fn = ground_y
	add_child(plants)
	plants.build()
	fx.veg_fn = plants.grass_at
	captain = Walker.new()
	captain.name = "Captain"
	captain.lab = self
	captain.fx = fx
	add_child(captain)
	captain.global_position = SPOTS["DUST"]
	captain.rotation.y = -PI * 0.25
	captain.feet = fx.follow(captain)
	captain.feet.auto = false
	foliage.add_mover(captain)
	waters.add_mover(captain)
	foliage.focus = captain
	_add_npcs()
	_build_camera()
	fx.camera = rig.camera
	foliage.camera = rig.camera
	captain.rig = rig
	_build_precip()
	touch = TouchControls.new()
	touch.main = self
	add_child(touch)
	captain.touch = touch
	ui = LabUI.new()
	ui.lab = self
	add_child(ui)
	set_sun_preset(_sun_preset)
	if fx.phone:
		hf.set_steps(24)
	get_viewport().size_changed.connect(_fit_resolution)
	_fit_resolution()
	set_world(world)
	set_weather(weather)
	_apply_options()


# ------------------------------------------------------------------ the place (what Fx asks)
## The plots don't meet in straight lines: their borders wander (same wobble as the ground shader).
static func edge_off(x: float, z: float) -> float:
	return 0.35 * sin(z * 1.7 + x * 0.3) + 0.2 * sin(z * 4.3 + 1.1) + 0.12 * sin(x * 5.1 + z * 3.7)


## Snow depth on the snow plot: five bands front to back, ankle deep to the waist (never deeper),
## easing into each other, and thinning out over the last 1.6 m toward the plot's edges.
const SNOW_BANDS := [[12.0, 0.06], [6.0, 0.25], [0.0, 0.5], [-6.0, 0.75], [-12.0, 1.0]]   # 1.0 m: his waist, the most


func snow_depth(p: Vector3) -> float:
	if surface_at(p) != &"snow":
		return 0.0
	var d: float = SNOW_BANDS[0][1]
	for i in range(1, SNOW_BANDS.size()):
		var mid: float = (SNOW_BANDS[i - 1][0] + SNOW_BANDS[i][0]) * 0.5
		d = lerpf(d, SNOW_BANDS[i][1], smoothstep(mid + 0.8, mid - 0.8, p.z))
	var xo := p.x + edge_off(p.x, p.z)
	var zo := absf(p.z) + 0.6 * edge_off(p.z * 1.3, p.x)
	var inside := minf(minf(xo - X0, X0 + W - xo), ZH - zo)
	return d * smoothstep(0.0, 1.6, inside)


func surface_at(p: Vector3) -> StringName:
	if INDOOR.has_point(Vector2(p.x, p.z)):
		return &"hard"
	var moon := world == &"pell"
	var xo := p.x + edge_off(p.x, p.z)
	var zo := absf(p.z) + 0.6 * edge_off(p.z * 1.3, p.x)
	if zo < ZH and xo >= X0 and xo < PAVE_X1:
		var i := int((xo - X0) / W)
		if i >= 5:
			return &"hard"
		return &"regolith" if moon else STRIPS[i]
	if moon:
		return &"regolith"
	var ps := pond.surface(p.x, p.z, 0.0)
	if ps == &"mud" or (ps == &"sand" and pond.depth_at(p.x, p.z) > 0.0):
		return ps                        # the silt strip at the waterline, sand under the water
	var rs := river.surface(p.x, p.z, 0.0)
	if rs != &"":
		return rs                        # the river's gravel bed and bar, the muddy cut bank
	return &"dust"


func ground_y(p: Vector3) -> float:
	return waters.carve(p.x, p.z, 0.0)


## what the pond asks of its place (HaldenPond._bake / _plants)
func height_at(x: float, z: float) -> float:
	return waters.carve(x, z, 0.0)


func _solid_cyl(base: Vector3, radius: float, height: float, _force := false) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height + 4.0
	cs.shape = sh
	body.add_child(cs)
	body.position = Vector3(base.x, height_at(base.x, base.z) + height * 0.5 - 1.0, base.z)
	add_child(body)


func water_y(p: Vector3) -> float:
	if world == &"pell":
		return -INF
	return pond.water_y(p)


func indoor_at(p: Vector3) -> bool:
	return INDOOR.has_point(Vector2(p.x, p.z))


# ------------------------------------------------------------------ options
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
	if _opts.has("world"):
		world = StringName(_opts["world"])
	if _opts.has("weather"):
		weather = String(_opts["weather"]).to_upper()
	if _opts.has("sun"):
		_sun_preset = int(_opts["sun"])


func _apply_options() -> void:
	if _opts.has("zoom"):
		rig._goal = float(_opts["zoom"])
	if _opts.has("at"):
		var xz: PackedStringArray = _opts["at"].split(",")
		go_to(Vector3(float(xz[0]), 0, float(xz[1])))
	if _opts.has("stance"):
		captain.set_stance(int(_opts["stance"]))
	if _opts.has("ff"):
		fx.age_speed = float(_opts["ff"])
	if _opts.has("wet"):
		fx.wet = float(_opts["wet"])
	if _opts.has("puddles"):
		fx.puddles = float(_opts["puddles"])
	if _opts.has("path"):
		for part in String(_opts["path"]).split(";", false):
			var xz := part.split(",")
			captain.auto_path.append(Vector3(float(xz[0]), 0, float(xz[1])))
		captain.auto_run = _opts.has("run")
	if _opts.has("wetboots"):
		captain.feet.boots_wet = 1.0
		captain.feet.body_wet = 1.0
	if _opts.get("ship", "") in ["land", "cycle"]:
		ship_button()
	if _opts.has("panel"):
		ui.show_panel(true)
	# captain states (round 8): health=leg|arm|bleed|dizzy|headache|tired|sick, coat=dirty|soak, care=bandage|splint,
	# slippery, faint, face=<deg> (which way he looks when standing still)
	if _opts.has("health"):
		captain.set_health(StringName(_opts["health"]))
	if _opts.has("slippery"):
		captain.slippery = true
	if captain.sprite:
		var cs: CaptainSprite = captain.sprite
		match String(_opts.get("coat", "")):
			"dirty":
				cs.coat.dirty(true)
			"soak":
				cs.coat.soak(true)
		if _opts.get("care", "") == "bandage" or _opts.get("care", "") == "splint":
			for i in range(1, CaptainCoat.PARTS.size()):
				var v: Vector4 = cs.coat.inj[i]
				if v.z > 0.0 or v.w > 0.0:
					cs.coat.bandage(i, _opts["care"] == "splint" and i > 3)
		if _opts.has("faint"):
			cs.faint()
		if _opts.has("face"):
			var a := deg_to_rad(float(_opts["face"]))
			captain.rotation.y = a
	rig.snap()


func _setup_input() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"run": [KEY_SHIFT], "zoom_in": [KEY_EQUAL, KEY_KP_ADD], "zoom_out": [KEY_MINUS, KEY_KP_SUBTRACT],
		"stance": [KEY_C],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("stance"):
		cycle_stance()


# ------------------------------------------------------------------ controls the panel calls
func cycle_stance() -> void:
	captain.set_stance((captain.stance + 1) % 3)
	ui.refresh()


func set_world(k: StringName) -> void:
	world = k
	fx.clear()
	fx.set_world(k)
	var moon := k == &"pell"
	for gm in [ground_mat, ground_far]:
		gm.set_shader_parameter("moon", 1.0 if moon else 0.0)
	water.visible = not moon
	river.water.visible = not moon
	river.drift.visible = not moon
	foliage.visible = not moon
	pond.drift.visible = not moon
	env.background_color = Color("0c0c0f") if moon else Color("d2c2a8")
	env.fog_enabled = false          # distance fog with the camera far out = a grey veil over everything
	for l in _labels:
		l.visible = not moon or l.has_meta("always")
	if moon:
		weather = "CLEAR"
	set_weather(weather)
	set_sun_preset(_sun_preset)
	hf.mark_dirty()


func set_weather(name: String) -> void:
	if not WEATHER.has(name):
		name = "CLEAR"
	if world == &"pell" and name != "CLEAR":
		ui.toast("No air on Pell: no weather, and prints stay for ever.")
		name = "CLEAR"
	weather = name
	var w: Dictionary = WEATHER[name]
	fx.set_weather({"rain": w["rain"], "snow": w["snow"], "wind": WIND_DIR * float(w["wind"]), "temp": w["temp"]})
	hail = float(w.get("hail", 0.0))
	set_sun_preset(_sun_preset)


func set_temp(t: float) -> void:
	fx.temp = clampf(t, -40.0, 50.0)


func set_speed(k: float) -> void:
	fx.age_speed = k


func go_to(p: Vector3) -> void:
	captain.auto_path.clear()
	captain._pending.clear()          # prints still waiting to show belong to the old spot
	captain.global_position = Vector3(p.x, ground_y(p), p.z)
	rig.snap()


func ship_button() -> void:
	match ship_state:
		"away":
			ship_state = "descend"
			ship_alt = 46.0
			ship.visible = true
			ship.set_tilt_goal(1.0)
			ship.tilt = 1.0
		"landed":
			ship_state = "ascend"
			ship.set_tilt_goal(1.0)
	ui.refresh()


func ship_label() -> String:
	return {"away": "LAND THE BRASK", "descend": "LANDING...", "landed": "TAKE OFF", "ascend": "CLIMBING..."}[ship_state]


func status_line() -> String:
	var p := captain.global_position
	var s := FxSurfaces.get_s(surface_at(p))
	var where: String = "INDOORS" if indoor_at(p) else String(s["label"]).to_upper()
	if fx.depth_at(p) > 0.04:
		var wm: WaterMover = captain.state.water
		where = ("SWIMMING %.1f M" if captain.swimming else "WATER %.1f M") % fx.depth_at(p)
		if wm.flow.length() > 0.05:
			where += "  CURRENT %.1f M/S%s" % [wm.flow.length(), "  SWEPT OFF HIS FEET" if wm.swept else ""]
		if wm.liquid == &"brine":
			where += "  BRINE"
	var ground := "DRY"
	if fx.ice > 0.5 and (fx.wet > 0.2 or fx.puddles > 0.05):
		ground = "FROZEN"
	elif fx.puddles > 0.1:
		ground = "PUDDLES"
	elif fx.wet > 0.25:
		ground = "WET"
	return "%s  ·  %d C  ·  WIND %d M/S  ·  GROUND %s  ·  %d MARKS" % [where, roundi(fx.temp), roundi(fx.wind.length()), ground, fx.marks.alive_count()]


# ------------------------------------------------------------------ materials + world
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


func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("d2c2a8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = false
	env.fog_light_color = Color("d8c6a8")
	env.fog_density = 0.0009
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func set_sun_preset(i: int) -> void:
	_sun_preset = i
	var p: Array = [[26.0, -40.0], [72.0, 30.0], [46.0, 35.0], [15.0, 10.0]][clampi(i, 0, 3)]
	var el := maxf(p[0], 15.0)
	var yaw: float = rig.yaw if rig else deg_to_rad(-45.0)
	var right := Vector3(1, 0, 0).rotated(Vector3.UP, yaw)
	var back := Vector3(0, 0, 1).rotated(Vector3.UP, yaw)
	var th := deg_to_rad(p[1])
	var h := (-right * cos(th) + back * sin(th)).normalized()
	var e := deg_to_rad(el)
	RenderingServer.global_shader_parameter_set("sun_dir", (h * cos(e) + Vector3.UP * sin(e)).normalized())
	var low := 1.0 - smoothstep(15.0, 55.0, el)
	# overcast dims and cools the sun; Pell has a hard white sun and almost no fill
	var w: Dictionary = WEATHER.get(weather, WEATHER["CLEAR"])
	var cloud: float = clampf(maxf(w["rain"], w["snow"]) * 0.8 + (0.35 if weather == "SANDSTORM" else 0.0), 0.0, 1.0)
	var sun := Color(1.0, 0.93, 0.8).lerp(Color(1.0, 0.72, 0.5), low * 0.8) * (0.8 - low * 0.1)
	var sky := Color(0.56, 0.6, 0.72).lerp(Color(0.48, 0.5, 0.68), low)
	if world == &"pell":
		sun = Color(1.0, 0.98, 0.95) * 0.95
		sky = Color(0.1, 0.1, 0.13)
		RenderingServer.global_shader_parameter_set("shade_color", Color(0.08, 0.08, 0.12))
		RenderingServer.global_shader_parameter_set("bounce_color", Color(0.3, 0.3, 0.3))
	else:
		sun = sun.lerp(Color(0.66, 0.7, 0.78) * 0.62, cloud)
		sky = sky.lerp(Color(0.6, 0.63, 0.7), cloud)
		RenderingServer.global_shader_parameter_set("shade_color", Color(0.42, 0.38, 0.56))
		RenderingServer.global_shader_parameter_set("bounce_color", Color(0.5, 0.41, 0.33))
		if env:
			env.background_color = Color("d2c2a8").lerp(Color("8f949c"), cloud)
			env.fog_light_color = Color("d8c6a8").lerp(Color("9aa0a8"), cloud)
			env.fog_enabled = weather == "SANDSTORM"      # only a sandstorm hazes the whole view
			env.fog_density = 0.0031
	RenderingServer.global_shader_parameter_set("sun_color", sun)
	RenderingServer.global_shader_parameter_set("sky_color", sky)


func _build_ground() -> void:
	ground_mat = ShaderMaterial.new()
	ground_mat.shader = GROUND
	var cols := []
	for k in [&"snow", &"salt", &"sand", &"dust", &"mud", &"hard", &"regolith"]:
		cols.append(FxSurfaces.TABLE[k]["col"])
	cols.append(Color("8f9aa0"))
	ground_mat.set_shader_parameter("cols", cols)
	ground_mat.set_shader_parameter("strip_x0", X0)
	ground_mat.set_shader_parameter("strip_w", W)
	ground_mat.set_shader_parameter("strip_zh", ZH)
	ground_mat.set_shader_parameter("pave_x1", PAVE_X1)
	ground_mat.set_shader_parameter("indoor_rect", Vector4(INDOOR.position.x, INDOOR.position.y, INDOOR.end.x, INDOOR.end.y))
	ground_mat.set_shader_parameter("pool_c", POOL_C)
	# the shader's mud zone (r < 1.3) = the pond plus its silt strip; the basin comes from the mesh, not the shader
	ground_mat.set_shader_parameter("pool_r", Vector2(HaldenPond.A + 0.4, HaldenPond.B + 0.4) / 1.3)
	ground_mat.set_shader_parameter("pool_depth", 0.0)
	ground_mat.set_shader_parameter("field_c", FIELD_C)
	ground_mat.set_shader_parameter("field_r", FIELD_R)
	ground_far = ground_mat.duplicate()
	ground_far.set_shader_parameter("cut_pool", 1.0)
	var far := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2400.0, 2400.0)
	far.mesh = pm
	far.material_override = ground_far
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.extra_cull_margin = 2.0
	add_child(far)
	var fine := MeshInstance3D.new()
	fine.mesh = _pond_ground_mesh()
	fine.material_override = ground_mat
	fine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fine.extra_cull_margin = 2.0
	add_child(fine)
	pond._water(self)
	water = pond.water
	river.build_water()
	foliage = Foliage.new()
	foliage.name = "Foliage"
	add_child(foliage)
	pond._plants(self, foliage)
	foliage.commit(hf)


## the 72 m square the wide sheet leaves out round the pond: 25 cm cells over the pond and its banks, 2 m cells
## out to the edge, heights from the carved pond basin
func _pond_ground_mesh() -> ArrayMesh:
	var xs := _cells(-36.0, -POND_FINE, POND_FINE, 36.0)
	var zs := _cells(-36.0, -POND_FINE, 32.0, 36.0)       # the river's channel lies 22-32 m beyond the pond's centre
	var n := xs.size()
	var nz := zs.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nz:
		for i in n:
			var x := POOL_C.x + xs[i]
			var z := POOL_C.y + zs[j]
			var e := 0.12
			var nrm := Vector3(height_at(x - e, z) - height_at(x + e, z), 2.0 * e, height_at(x, z - e) - height_at(x, z + e)).normalized()
			st.set_normal(nrm)
			st.add_vertex(Vector3(x, height_at(x, z), z))
	for j in nz - 1:
		for i in n - 1:
			var a := j * n + i
			st.add_index(a)
			st.add_index(a + 1)
			st.add_index(a + n)
			st.add_index(a + 1)
			st.add_index(a + n + 1)
			st.add_index(a + n)
	return st.commit()


## grid lines: 2 m cells from lo to a, 25 cm cells from a to b, 2 m cells from b to hi
func _cells(lo: float, a: float, b: float, hi: float) -> Array[float]:
	var xs: Array[float] = []
	var t := lo
	while t < a - 0.01:
		xs.append(t)
		t += 2.0
	t = a
	while t < b + 0.01:
		xs.append(t)
		t += 0.25
	t = b + 2.0
	while t < hi + 0.01:
		xs.append(t)
		t += 2.0
	return xs


## two greybox people on the shared rules: a pond keeper walks a beat through the shallows, across the deep middle
## (swimming), out to the river's edge and back; a pad hand waits by the landing field (the blast: a duck, then
## braced with the back to it)
func _add_npcs() -> void:
	var a := BeatWalker.new()
	a.name = "PondKeeper"
	a.main = self
	a.fx = fx
	a.beat = [Vector3(33, 0, 19), Vector3(21, 0, 30), Vector3(13, 0, 33), Vector3(10, 0, 46), Vector3(14, 0, 55.2), Vector3(10, 0, 46), Vector3(13, 0, 33), Vector3(21, 0, 30)]
	a.sky_fn = _sky
	add_child(a)
	waters.add_mover(a)
	foliage.add_mover(a)
	npcs.append(a)
	var b := BeatWalker.new()
	b.name = "PadHand"
	b.main = self
	b.fx = fx
	b.suit = Color("5b5a4a")
	b.beat = [Vector3(-22, 0, -48), Vector3(-26, 0, -44)]
	b.wait_range = Vector2(6.0, 12.0)
	b.sky_fn = _sky
	add_child(b)
	npcs.append(b)


## people on / off (the effects tests count every print and puff, so they run without them)
func set_npcs(on: bool) -> void:
	for n in npcs:
		n.visible = on
		n.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
		if n.feet:
			n.feet.process_mode = n.process_mode


func _sky() -> Dictionary:
	return {"hail": weather == "HAIL", "dust": 1.0 if weather == "SANDSTORM" else 0.0}


## the pond's liquid: fresh water or brine (a salt seep: you float higher, wade slower)
func set_pond_liquid(l: StringName) -> void:
	pond.liquid = l
	pond.set_palette(1 if l == &"brine" else 0)
	ui.refresh()


func _build_props() -> void:
	var wall := toon(Color("b8b5ad"))
	var dark := toon(Color("3b3f44"))
	var r := INDOOR
	var t := 0.15
	var hgt := 0.4      # walls cut at knee height so nothing hides the captain (cutaway rule)
	_box(Vector3(r.get_center().x, 0, r.position.y), Vector3(r.size.x, hgt, t), wall, true)
	_box(Vector3(r.get_center().x, 0, r.end.y), Vector3(r.size.x, hgt, t), wall, true)
	_box(Vector3(r.end.x, 0, r.get_center().y), Vector3(t, hgt, r.size.y), wall, true)
	var half := (r.size.y - 1.1) * 0.5
	_box(Vector3(r.position.x, 0, r.position.y + half * 0.5), Vector3(t, hgt, half), wall, true)
	_box(Vector3(r.position.x, 0, r.end.y - half * 0.5), Vector3(t, hgt, half), wall, true)
	# door frame, 2.2 m clear, for scale
	_box(Vector3(r.position.x, 0, -0.6), Vector3(0.1, 2.2, 0.1), dark)
	_box(Vector3(r.position.x, 0, 0.6), Vector3(0.1, 2.2, 0.1), dark)
	_box(Vector3(r.position.x, 2.2, 0), Vector3(0.1, 0.1, 1.3), dark)
	# a few rocks for scale and shadows
	var rock := toon(Color("8a7660"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for p in [Vector3(-48, 0, 12), Vector3(-10, 0, 22), Vector3(4, 0, -22), Vector3(40, 0, 24), Vector3(52, 0, -14), Vector3(-30, 0, -24), Vector3(34, 0, 40)]:
		var s := rng.randf_range(0.5, 1.4)
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radial_segments = 7
		sm.rings = 4
		sm.radius = s
		sm.height = s * rng.randf_range(0.9, 1.4)
		mi.mesh = sm
		mi.material_override = rock
		mi.position = p + Vector3(0, s * 0.18, 0)
		mi.rotation = Vector3(rng.randf() * 0.3, rng.randf() * TAU, rng.randf() * 0.3)
		mi.scale = Vector3(1.0, 0.6, rng.randf_range(0.7, 1.3))
		add_child(mi)
		hf.add_caster(mi)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = s * 0.9
		cs.shape = sh
		body.add_child(cs)
		mi.add_child(body)
	# names painted flat on the ground at the back of each plot (nothing stands in the view)
	for i in STRIPS.size():
		# just past the back of each plot, so no track runs under the letters
		_ground_label(String(FxSurfaces.TABLE[STRIPS[i]]["label"]).to_upper(), Vector3(X0 + W * (i + 0.5), 0, -ZH - 1.4))
	_ground_label("PAVING", Vector3(36, 0, -ZH + 1.6), true)
	for b in SNOW_BANDS:
		var depth: float = b[1]
		var txt := ("%d CM" % roundi(depth * 100.0)) if depth < 1.0 else ("%.2f M" % depth)
		_ground_label(txt, Vector3(X0 - 1.6, 0, b[0]), false, 0.006)
	_ground_label("INDOORS", Vector3(INDOOR.get_center().x, 0, INDOOR.position.y + 1.0), true)
	_ground_label("POND", Vector3(POOL_C.x - 5.0, 0, POOL_C.y - POOL_R.y - 2.6))
	_ground_label("LANDING FIELD", Vector3(FIELD_C.x, 0, FIELD_C.y + FIELD_R + 2.0), true)


func _ground_label(text: String, p: Vector3, always := false, px := 0.012) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 96
	l.pixel_size = px
	l.outline_size = 0
	l.modulate = Color(0.13, 0.12, 0.11, 0.6)
	l.shaded = false
	l.double_sided = true
	l.rotation = Vector3(-PI * 0.5, 0, 0)
	l.position = p + Vector3(0, 0.02, 0)
	if always:
		l.set_meta("always", true)
	add_child(l)
	_labels.append(l)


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
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		body.add_child(cs)
		mi.add_child(body)
	return mi


func _build_ship() -> void:
	ship = Brask.new()
	ship.name = "Brask"
	ship.height_material = hf.material
	add_child(ship)
	ship.position = Vector3(FIELD_C.x, ship_alt, FIELD_C.y)
	ship.visible = false


func _build_camera() -> void:
	rig = CameraRig.new()
	rig.name = "CameraRig"
	rig.target = captain
	rig._goal = 15.0
	rig.size = 15.0
	add_child(rig)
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
	rig.camera.add_child(outline)
	outline.position = Vector3(0, 0, -2)


func _fit_resolution() -> void:
	var px := Vector2(DisplayServer.window_get_size())
	var scale := clampf(sqrt(1.3e6 / maxf(px.x * px.y, 1.0)), 0.4, 1.0)
	get_viewport().scaling_3d_scale = scale
	outline.material_override.set_shader_parameter("width", maxf(1.0, roundf(px.y * scale / 720.0)))


## Falling rain and snow, as a stand-in so the puddles and rings make sense. The weather work
## (Halden Flats thread) owns the real thing.
func _build_precip() -> void:
	_rain = _fall(Color(0.82, 0.87, 0.95, 0.4), 420, 0.8, 19.0, Vector2(0.012, 0.55), 16.0)
	_snow = _fall(Color(1, 1, 1, 0.85), 320, 6.0, 1.6, Vector2(0.05, 0.05), 9.0)
	_hail = _fall(Color(0.95, 0.97, 1.0, 0.95), 260, 1.1, 14.0, Vector2(0.035, 0.035), 15.0)


func _fall(col: Color, amount: int, life: float, speed: float, size: Vector2, height: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = col
	q.material = m
	p.mesh = q
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(16, 0.5, 16)
	p.direction = Vector3.DOWN
	p.spread = 3.0
	p.initial_velocity_min = speed * 0.85
	p.initial_velocity_max = speed
	p.gravity = Vector3.ZERO
	p.emitting = false
	p.position.y = height
	p.set_meta("height", height)
	p.set_meta("alpha", col.a)
	add_child(p)
	return p


# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	var cp := captain.global_position
	# the shadow capsule stands on the ground surface, not on his sunk boots (else a lit ring shows round him in snow / mud)
	RenderingServer.global_shader_parameter_set("cap0", Vector4(cp.x, ground_y(cp), cp.z, (6.30 if captain.sprite and captain.sprite.is_down() else [0.22, 11.24, 6.30][captain.stance])))
	for gm in [ground_mat, ground_far]:
		gm.set_shader_parameter("wet", fx.wet)
		gm.set_shader_parameter("puddles", fx.puddles)
	for pair in [[_rain, fx.rain], [_snow, fx.snow], [_hail, hail]]:
		var p: CPUParticles3D = pair[0]
		var amt: float = pair[1]
		p.emitting = amt > 0.03
		p.mesh.material.albedo_color.a = p.get_meta("alpha") * clampf(0.35 + amt * 0.75, 0.0, 1.0)
		var slant := Vector3(fx.wind.x, 0, fx.wind.y) * (0.5 if p == _snow else 0.05)
		p.direction = (Vector3.DOWN + slant / maxf(p.initial_velocity_max, 0.1)).normalized()
		p.global_position = rig._focus + Vector3(0, p.get_meta("height"), 0) - slant * 0.5
	_ship_step(delta)


func _ship_step(delta: float) -> void:
	if ship_state == "away":
		return
	var c := Vector3(FIELD_C.x, 0, FIELD_C.y)
	var power := 0.0
	match ship_state:
		"descend":
			ship_alt -= lerpf(1.1, 7.0, clampf(ship_alt / 30.0, 0.0, 1.0)) * delta
			# she comes in with the pods still angled aft and swings them straight down as she slows
			ship.set_tilt_goal(lerpf(1.0, 0.6, clampf((ship_alt - 10.0) / 22.0, 0.0, 1.0)))
			power = clampf(1.0 - ship_alt / 26.0, 0.0, 1.0)
			if ship_alt <= 0.0:
				ship_alt = 0.0
				ship_state = "landed"
				ship.set_tilt_goal(0.0)
				_touchdown()
				ui.refresh()
				if _opts.get("ship", "") == "cycle":
					get_tree().create_timer(2.0).timeout.connect(ship_button)
		"ascend":
			if ship_alt > 10.0:
				ship.set_tilt_goal(lerpf(1.0, 0.45, clampf((ship_alt - 10.0) / 25.0, 0.0, 1.0)))
			if ship.tilt > 0.98 or ship_alt > 1.0:
				ship_alt += lerpf(0.8, 8.0, clampf(ship_alt / 25.0, 0.0, 1.0)) * delta
			power = clampf(1.0 - ship_alt / 26.0, 0.0, 1.0) * ship.tilt
			if ship_alt > 75.0:
				ship_state = "away"
				ship.visible = false
				ui.refresh()
	ship.position = c + Vector3(0, ship_alt, 0)
	var glow := {}
	for i in range(1, 5):
		glow[str(i)] = 7.0 * (0.35 + 0.65 * power) if ship_state != "landed" else 0.0
		if power > 0.0:
			# the jet leaves along the pod's exhaust axis (pivot -X): it only blows where it points at the ground
			var pv: Node3D = ship.pivots["tilt_pod_%d" % i]
			var pod: Vector3 = pv.global_position
			var jd: Vector3 = (pv.global_basis * Vector3(-1, 0, 0)).normalized()
			if jd.y < -0.2:
				var gy := ground_y(pod)
				var dist := (pod.y - gy) / -jd.y
				var hit := pod + jd * dist
				fx.wash(Vector3(hit.x, gy, hit.z), 7.0 + dist * 0.4, power * 0.5, delta, jd)
	if power > 0.0:
		fx.scour(c, 30.0, power * delta * 0.5)       # the whole belly blast sweeps the ground clean
	ship.set_glow(glow, 0.0)
	if ship_state != "landed" or ship.moving:
		hf.mark_dirty()


## Where the ship stands on the ground: the parts of the hull meshes that reach the ground, grouped
## into pads (found once from the geometry, so it follows whatever gear the model has).
var _gear_local: Array = []


func gear_feet() -> Array:
	if _gear_local.is_empty():
		var inv := ship.global_transform.affine_inverse()
		for mi in ship.mesh_instances:
			if not mi.is_visible_in_tree():
				continue
			var a: AABB = mi.global_transform * mi.get_aabb()
			if a.position.y - ship.global_position.y > 0.2:
				continue
			var xf: Transform3D = inv * mi.global_transform
			for v in mi.mesh.get_faces():
				var q := xf * v
				if q.y > 0.07:
					continue
				var r := Rect2(q.x, q.z, 0.0, 0.0)
				var merged := false
				for i in _gear_local.size():
					if _gear_local[i].grow(0.5).has_point(r.position):
						_gear_local[i] = _gear_local[i].expand(r.position)
						merged = true
						break
				if not merged:
					_gear_local.append(r)
		# pads that grew into each other
		var again := true
		while again:
			again = false
			for i in _gear_local.size():
				for j in range(i + 1, _gear_local.size()):
					if _gear_local[i].grow(0.25).intersects(_gear_local[j]):
						_gear_local[i] = _gear_local[i].merge(_gear_local[j])
						_gear_local.remove_at(j)
						again = true
						break
				if again:
					break
	var feet := []
	for r in _gear_local:
		if r.size.x > 0.05 and r.size.y > 0.05:
			feet.append(Rect2(r.position + Vector2(ship.global_position.x, ship.global_position.z), r.size))
	return feet


func _touchdown() -> void:
	for r in gear_feet():
		var c: Vector2 = r.get_center()
		fx.stamp_gear(Vector3(c.x, 0, c.y), 0.0, r.size + Vector2(0.3, 0.3))     # tyres sink in a little
		fx.puff(Vector3(c.x, 0, c.y), Vector3.ZERO, 4.0, surface_at(Vector3(c.x, 0, c.y)), false, 2.0)
	ui.toast("Touchdown. The gear presses into the ground; the blast wiped the prints under it.")
