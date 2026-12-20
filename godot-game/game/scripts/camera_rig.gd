extends Node3D
## Fixed 3/4 camera, turned 45 degrees to a corner, looking down 35 degrees: the same orthographic
## view the Blender art is rendered with (P14 / heads14 sprites: cam_dir 0.579, 0.579, -0.574), so
## painted places and the live ship line up later. No camera rotation, only zoom (wheel, +/-, pinch).

const PITCH_DEG := 35.0
const YAW_DEG := -45.0          # corner view: from behind the stern, right side of the ship
const ZOOM_MIN := 9.0          # metres of screen height
const ZOOM_MAX := 170.0

var target: Node3D
var camera: Camera3D
var yaw := deg_to_rad(YAW_DEG)
var size := 72.0
var _goal := 72.0
var _focus := Vector3.ZERO
var focus_offset := Vector3(0, 1.0, 0)
var boost := 1.0                # flying: the view eases out with speed and height (main sets it), on top of the zoom
var _boost := 1.0
## the part of the boost that comes from HEIGHT only (main sets it): the pixel size and the far-detail tier follow this, not the
## speed widening, so low fast flight keeps the ground detail it has on foot (Grigor 12-17: "detail only switched when I landed")
var tier_boost := 1.0
var tier_k := 1.0                # main sets it per view (the chair view's normal zoom is wider)
var _tier_boost := 1.0
var view_mix := 0.0              # a place can take the view over (0..1): the cave zooms in as he walks in
var view_size := 15.0           # metres of screen height while it does (pinch still works)
var zoom_min := ZOOM_MIN         # a scene can narrow the zoom range (V3: today's view is the furthest out)
var zoom_max := ZOOM_MAX


func _ready() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = size
	camera.near = 1.0
	camera.far = 900.0
	camera.cull_mask = 1
	add_child(camera)
	camera.current = true
	if target:
		_focus = target.global_position + focus_offset


func zoom_by(factor: float) -> void:
	_goal = clampf(_goal * factor, zoom_min, zoom_max)
	if view_mix > 0.5:
		view_size = clampf(view_size * factor, zoom_min, 48.0)


## metres of screen height that decide the pixel size: the zoom and the height, without the widening for speed
func tier_size() -> float:
	return lerpf(size * tier_k * minf(_tier_boost, _boost), view_size, view_mix)


func snap() -> void:
	size = _goal
	if target:
		_focus = target.global_position + focus_offset


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(0.88)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1.0 / 0.88)
	elif event is InputEventMagnifyGesture:
		zoom_by(1.0 / event.factor)


func _process(delta: float) -> void:
	if Input.is_action_pressed("zoom_in"):
		zoom_by(1.0 - delta * 1.2)
	if Input.is_action_pressed("zoom_out"):
		zoom_by(1.0 + delta * 1.2)
	size = lerpf(size, _goal, minf(1.0, delta * 6.0))
	_boost = lerpf(_boost, boost, minf(1.0, delta * 0.8))
	_tier_boost = lerpf(_tier_boost, tier_boost, minf(1.0, delta * 0.8))
	camera.size = lerpf(size * _boost, view_size, view_mix)
	if target:
		_focus = _focus.lerp(target.global_position + focus_offset, minf(1.0, delta * 5.0))
	var pitch := deg_to_rad(PITCH_DEG)
	var back := Vector3(0, sin(pitch), cos(pitch)).rotated(Vector3.UP, yaw)
	# a wide view reaches ground that is nearer the camera than the focus: at 35 deg the bottom of the screen is 0.72 x size closer
	# along the view line, so the camera has to sit further back or the near plane cuts the ground there (a beige band, "super
	# low quality and missing" around the ship, Grigor 12-16)
	var back_m := 400.0 + maxf(0.0, camera.size * 0.72 - 300.0)
	camera.global_position = _focus + back * back_m
	camera.far = back_m + 500.0 + maxf(_focus.y, 0.0) * 1.9 + _boost * size * 2.4      # high up the land is far below the focus, and a wide view looks far along the ground
	camera.look_at(_focus, Vector3.UP)
	# a dizzy captain makes the view drift a little (CaptainSprite.cam_sway); nothing otherwise
	var sp: Variant = target.get("sprite") if target else null
	if sp is Object and sp.has_method("cam_sway"):
		var sw: Vector4 = sp.cam_sway(delta)
		if sw != Vector4.ZERO:
			camera.global_position += Vector3(sw.x, 0.0, sw.z)
			camera.rotate_object_local(Vector3.FORWARD, sw.w)
