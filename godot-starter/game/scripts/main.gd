extends Node3D
## Human Citizen - Godot starter.
## Builds the scene: light, Halden Flats pad, the Brask (from brask.glb), props for
## scale, the captain, the fixed 3/4 corner camera and the ink outline pass.

const TOON := preload("res://shaders/ink_toon.gdshader")
const GLASS := preload("res://shaders/ink_glass.gdshader")
const GROUND := preload("res://shaders/ground.gdshader")
const OUTLINE := preload("res://shaders/ink_outline.gdshader")
const BRASK := preload("res://ships/brask.glb")
const Captain := preload("res://scripts/captain.gd")
const CameraRig := preload("res://scripts/camera_rig.gd")
const TouchControls := preload("res://scripts/touch_controls.gd")

## Inside the hull (ship space, metres): main deck from the ramp door to the bridge.
const INSIDE_MIN := Vector3(-29.2, 2.4, -5.0)
const INSIDE_MAX := Vector3(20.5, 6.4, 5.0)

var _mats := {}
var ship: Node3D
var captain: CharacterBody3D
var rig: Node3D
var outline: MeshInstance3D
var _cutaway_nodes: Array[Node3D] = []
var _inside := false
var _fade := 1.0


func _ready() -> void:
	_setup_input()
	_build_environment()
	_build_ground()
	_build_ship()
	_build_props()
	_build_captain()
	_build_camera()
	_build_ui()


# ------------------------------------------------------------------ input
func _setup_input() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"run": [KEY_SHIFT], "zoom_in": [KEY_EQUAL, KEY_KP_ADD], "zoom_out": [KEY_MINUS, KEY_KP_SUBTRACT],
		"toggle_ink": [KEY_I],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)


# ------------------------------------------------------------------ materials
## One toon material per colour, so the whole ship shares a handful of shaders.
func toon(col: Color, emission := 0.0, grain := 0.05) -> ShaderMaterial:
	var key := "%s/%s/%s" % [col.to_html(), emission, grain]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = TOON
	m.set_shader_parameter("albedo", col)
	m.set_shader_parameter("emission", emission)
	m.set_shader_parameter("grain", grain)
	_mats[key] = m
	return m


# ------------------------------------------------------------------ world
func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("c9c2b4")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8d97ab")      # cool sky fill for the shadow side
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.fog_enabled = true
	env.fog_light_color = Color("cbbfa8")
	env.fog_density = 0.0016
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color("fff0d8")
	sun.light_energy = 1.0
	sun.rotation_degrees = Vector3(-52, -30, 0)   # afternoon sun from behind the camera's left
	sun.shadow_enabled = true
	sun.shadow_bias = 0.12
	sun.shadow_normal_bias = 2.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 220.0
	add_child(sun)


func _build_ground() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2400, 2400)
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = GROUND
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	add_child(body)


# ------------------------------------------------------------------ the Brask
func _build_ship() -> void:
	ship = BRASK.instantiate()
	ship.name = "Brask"
	add_child(ship)
	# parked on the pad centre, nose to +X, ramp foot towards the camera side
	ship.position = Vector3(0, 0, 0)
	ship.rotation_degrees.y = 0.0
	for mi in ship.find_children("*", "MeshInstance3D", true, false):
		_dress_ship_part(mi)


func _dress_ship_part(mi: MeshInstance3D) -> void:
	var group := String(mi.name).get_slice("_", 0)
	for s in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(s)
		var col := Color(0.5, 0.5, 0.5)
		var emissive := 0.0
		if src is BaseMaterial3D:
			col = src.albedo_color
			if src.emission_enabled:
				emissive = 1.2
		if group == "glass":
			var g := ShaderMaterial.new()
			g.shader = GLASS
			mi.set_surface_override_material(s, g)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mi.set_surface_override_material(s, toon(col, emissive, 0.035 if group == "hull" or group == "roof" else 0.02))
	if group in ["roof", "up", "glass"]:
		_cutaway_nodes.append(mi)
	if group in ["hull", "int"]:
		# solid: the captain walks on the floor and ramp and cannot pass through walls
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = mi.mesh.create_trimesh_shape()
		body.add_child(cs)
		mi.add_child(body)


# ------------------------------------------------------------------ props for scale
func _build_props() -> void:
	var steel := toon(Color("8e9296"))
	var dark := toon(Color("3b3f44"))
	var amber := toon(Color("e0a43a"), 0.0)
	var lamp_glow := toon(Color("fff1c8"), 1.5)
	# lamp posts around the landing ring (9 m poles, like the game)
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var p := Vector3(cos(a), 0, sin(a)) * 37.5
		_cyl(p, 0.14, 9.0, steel)
		_box(p + Vector3(0, 9.0, 0), Vector3(0.9, 0.25, 0.45), dark)
		_box(p + Vector3(0, 8.86, 0), Vector3(0.7, 0.05, 0.3), lamp_glow)
		_box(p, Vector3(0.6, 0.3, 0.6), dark, true)
	# amber bollards along the apron edge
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
	_box(office + Vector3(-1.5, 0, 2.51), Vector3(1.1, 2.2, 0.05), dark)        # the 2.2 m door
	_box(office + Vector3(1.6, 1.1, 2.51), Vector3(2.4, 1.0, 0.05), toon(Color("7d9fae")))
	_box(office + Vector3(-1.5, 2.25, 2.55), Vector3(1.3, 0.1, 0.1), toon(Color("d9642c")))
	# standard cargo crates (1.25 m) stacked by the apron edge
	var crate := toon(Color("8d8c7b"))
	var crate2 := toon(Color("6d7161"))
	var spots := [Vector3(30, 0, 44), Vector3(31.4, 0, 44), Vector3(32.8, 0, 44), Vector3(30, 0, 45.4), Vector3(31.4, 0, 45.4)]
	for i in spots.size():
		_box(spots[i], Vector3(1.25, 1.25, 1.25), crate if i % 2 == 0 else crate2, true)
	_box(Vector3(30, 1.25, 44), Vector3(1.25, 1.25, 1.25), crate2, true)
	# two dock hands (1.8 m) standing near the ramp
	_person(Vector3(-41, 0, 5.5), Color("3d4146"), 0.6)
	_person(Vector3(-24, 0, 13.5), Color("5b5a4a"), -2.2)
	# scattered rocks on the plain
	var rock := toon(Color("7d7363"))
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
		mi.rotation = Vector3(rng.randf(), rng.randf() * TAU, rng.randf())
		mi.scale = Vector3(1.0, 0.6, rng.randf_range(0.7, 1.3))
		add_child(mi)


func _box(base: Vector3, size: Vector3, mat: Material, solid := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = base + Vector3(0, size.y * 0.5, 0)    # sits on its base point
	add_child(mi)
	if solid:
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


func _person(pos: Vector3, col: Color, yaw: float) -> void:
	var p := Captain.make_body(self, col)
	p.position = pos
	p.rotation.y = yaw
	add_child(p)


# ------------------------------------------------------------------ captain + camera
func _build_captain() -> void:
	captain = Captain.new()
	captain.name = "Captain"
	captain.main = self
	add_child(captain)
	captain.global_position = Vector3(-40.0, 0.05, 0.0)
	captain.rotation.y = -PI * 0.5
	# web link shortcut: ...index.html?start=hold puts the captain inside the cargo hold
	if OS.has_feature("web"):
		var q := str(JavaScriptBridge.eval("location.search", true))
		if q.contains("start=hold"):
			captain.global_position = ship.to_global(Vector3(-12.5, 3.05, 0.6))


func _build_camera() -> void:
	rig = CameraRig.new()
	rig.name = "CameraRig"
	rig.target = captain
	add_child(rig)
	captain.camera_rig = rig
	# ink outline: a full-screen quad that rides on the camera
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


func _build_ui() -> void:
	var ui := TouchControls.new()
	ui.name = "Touch"
	ui.main = self
	add_child(ui)
	captain.touch = ui


func toggle_ink() -> void:
	outline.visible = not outline.visible


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_ink"):
		toggle_ink()


# ------------------------------------------------------------------ cutaway
## Walk up the ramp and the roof, upper deck and canopy fade away (like the live game).
func _process(delta: float) -> void:
	var local := ship.to_local(captain.global_position)
	var inside := local.x > INSIDE_MIN.x and local.x < INSIDE_MAX.x \
		and local.y > INSIDE_MIN.y and local.y < INSIDE_MAX.y \
		and absf(local.z) < INSIDE_MAX.z
	if inside != _inside:
		_inside = inside
		for n in _cutaway_nodes:
			n.visible = not inside
