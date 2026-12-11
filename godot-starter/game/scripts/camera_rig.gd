extends Node3D
## Fixed 3/4 camera: turned 45 degrees to a corner, looking down at 50 degrees,
## following the captain. No camera rotation, only zoom (wheel, +/-, pinch).

const PITCH_DEG := 50.0
const YAW_DEG := -45.0          # corner view: from behind-left of the ship's ramp
const ZOOM_MIN := 18.0          # metres from the captain
const ZOOM_MAX := 260.0

var target: Node3D
var camera: Camera3D
var yaw := deg_to_rad(YAW_DEG)
var distance := 40.0
var _goal_distance := 40.0
var _focus := Vector3.ZERO


func _ready() -> void:
	camera = Camera3D.new()
	camera.fov = 30.0
	camera.near = 0.5
	camera.far = 4000.0
	add_child(camera)
	camera.current = true
	if target:
		_focus = target.global_position


func zoom_by(factor: float) -> void:
	_goal_distance = clampf(_goal_distance * factor, ZOOM_MIN, ZOOM_MAX)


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
	distance = lerpf(distance, _goal_distance, minf(1.0, delta * 6.0))
	if target:
		var aim := target.global_position + Vector3(0, 1.0, 0)
		_focus = _focus.lerp(aim, minf(1.0, delta * 5.0))
	var pitch := deg_to_rad(PITCH_DEG)
	var back := Vector3(0, sin(pitch), cos(pitch)).rotated(Vector3.UP, yaw)
	camera.global_position = _focus + back * distance
	camera.look_at(_focus, Vector3.UP)
