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
var boost_s := 0.8               # how fast it eases (ShipAloft: quicker while he sits down or gets up in flight)
## the part of the boost that comes from HEIGHT only (main sets it): the pixel size and the far-detail tier follow this, not the
## speed widening, so low fast flight keeps the ground detail it has on foot (Grigor 12-17: "detail only switched when I landed")
var tier_boost := 1.0
var tier_k := 1.0                # main sets it per view (the chair view's normal zoom is wider)
var _tier_boost := 1.0
var view_mix := 0.0              # a place can take the view over (0..1): the cave zooms in as he walks in
var view_size := 15.0           # metres of screen height while it does (pinch still works)
var zoom_min := ZOOM_MIN         # a scene can narrow the zoom range (V3: today's view is the furthest out)
var zoom_max := ZOOM_MAX

# ------------------------------------------------------------------ where the view sits round him (one place, one order)
## Grigor 12-24 05:45Z: look ahead "instead of always it being right in the middle of the screen", and 05:46Z "I like the
## little screen lean ahead based on where I'm going". The view's offset from him is picked here, first that applies:
##   1. look   - his two-finger drag (HUD sets it); glides back once he moves again, two-finger tap snaps it home
##   2. fight_lean - the combat thread's fight view (set it from v3_combat; ZERO = none)
##   3. travel lean - a little ahead of where he's going, from his own smoothed velocity (foot, rover, flight)
## All three are world offsets on the ground plane (y ignored). The view eases between them: no jumps, no jitter.
const LEAN_FRAC := 0.14          # travel lean at full speed: this share of the screen height
const LEAN_V := 3.5              # m/s for a full lean on foot (faster things lean the same share, not further)
const LOOK_FRAC := 0.5           # a finger look reaches half a screen (the land streams round him: keep it near)
var look := Vector3.ZERO
var look_held := false           # fingers still down: don't glide back yet
var fight_lean := Vector3.ZERO
var fight_wide := 1.0            # the fight view may widen a little (enemies on both sides); the pixel size stays as it is
var _wide := 1.0
var lean_on := false            # V3 (valley) turns it on; the older scenes keep the view on him
var _vel := Vector3.ZERO         # his smoothed ground velocity
var _last := Vector3.INF
var _off := Vector3.ZERO         # the offset in use (eased)
var vel_cap := 400.0             # m/s: faster than this from one frame to the next is a teleport, not a speed


## the world's numbers were moved (Planet's jumps): the view goes with them, nothing eases
func shift(d: Vector3) -> void:
	_focus += d
	if _last != Vector3.INF:
		_last += d
	camera.global_position += d


func view_offset() -> Vector3:
	if look != Vector3.ZERO:
		return look
	if fight_lean != Vector3.ZERO:
		return fight_lean
	if not lean_on:
		return Vector3.ZERO
	var sp := _vel.length()
	if sp < 0.3:
		return Vector3.ZERO
	return _vel / sp * (size * _boost * LEAN_FRAC * clampf(sp / LEAN_V, 0.0, 1.0))


## two fingers dragged the land by this much (world metres)
func look_by(d: Vector3) -> void:
	d.y = 0.0
	look = (look + d).limit_length(size * _boost * LOOK_FRAC)
	_off = look                  # the fingers move it directly


func look_home() -> void:
	look = Vector3.ZERO


func _lean_tick(delta: float) -> void:
	if target == null:
		return
	var p := target.global_position
	if _last != Vector3.INF and delta > 0.0:
		var v := (p - _last) / delta
		v.y = 0.0
		if v.length() > vel_cap:   # a teleport (boarding, a load): not a velocity
			v = _vel
		_vel = _vel.lerp(v, minf(1.0, delta * 1.6))   # ~0.6 s: turning swings the lean round, it doesn't jerk
	_last = p
	if look != Vector3.ZERO and not look_held and _vel.length() > 0.6:
		look = look.lerp(Vector3.ZERO, minf(1.0, delta * 1.4))
		if look.length() < 0.2:
			look = Vector3.ZERO
	_off = _off.lerp(view_offset(), minf(1.0, delta * (6.0 if look != Vector3.ZERO and look_held else 1.8)))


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


var high_m := 0.0                 # land this much higher than the focus stands near (a mountain): the camera keeps clear of it


func snap() -> void:
	size = _goal
	_wide = 1.0
	_off = Vector3.ZERO
	look = Vector3.ZERO
	_vel = Vector3.ZERO
	_last = Vector3.INF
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
	_boost = lerpf(_boost, boost, minf(1.0, delta * boost_s))
	_tier_boost = lerpf(_tier_boost, tier_boost, minf(1.0, delta * boost_s))
	_wide = lerpf(_wide, fight_wide, minf(1.0, delta * 1.6))
	camera.size = lerpf(size * _boost * _wide, view_size, view_mix)
	_lean_tick(delta)
	if target:
		_focus = _focus.lerp(target.global_position + focus_offset + _off, minf(1.0, delta * 5.0))
	var pitch := deg_to_rad(PITCH_DEG)
	var back := Vector3(0, sin(pitch), cos(pitch)).rotated(Vector3.UP, yaw)
	# a wide view reaches ground that is nearer the camera than the focus: at 35 deg the bottom of the screen is 0.72 x size closer
	# along the view line, so the camera has to sit further back or the near plane cuts the ground there (a beige band, "super
	# low quality and missing" around the ship, Grigor 12-16)
	var back_m := 400.0 + maxf(0.0, camera.size * 0.72 - 300.0) + high_m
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
