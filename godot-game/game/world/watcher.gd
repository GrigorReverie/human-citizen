extends Node3D
class_name Watcher
## Someone who can notice the captain: walks a short beat, stops to look around, sees inside a 120 degree
## cone and hears nearby footsteps. Notice builds up (calm, suspicious, alert) and fades when the captain is
## lost. No markers or cones are drawn in the world: you read them by what they do (stop, turn, point, walk over).

const Captain := preload("res://scripts/captain.gd")
const SIGHT := 75.0

var main: Node3D
var cover: Cover
var title := "Watcher"
var beat: Array = []            # Vector3 points
var notice := 0.0
var state := "calm"
var seen_now := 0.0
var _body: Node3D
var _i := 0
var _wait := 2.0
var _look := 0.0
var _phase := 0.0
var _last := Vector3.ZERO


func _ready() -> void:
	_body = Captain.make_body(main, Color("5b5a4a"))
	add_child(_body)
	if beat.size() > 0:
		global_position = beat[0]


func _face(dir: Vector3, delta: float, rate := 4.0) -> void:
	if Vector2(dir.x, dir.z).length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, rate * delta))


func _process(delta: float) -> void:
	var cap: Node3D = main.captain
	var to := cap.global_position - global_position
	var dist := Vector2(to.x, to.z).length()
	var fwd := -global_transform.basis.z
	var c: Dictionary = cover.evaluate(cap.global_position, cap.stance, Vector2(cap.velocity.x, cap.velocity.z).length(), global_position)
	var range_now: float = SIGHT * c["sight"]
	var in_cone := Vector2(fwd.x, fwd.z).normalized().dot(Vector2(to.x, to.z).normalized()) > 0.5
	var rate := 0.0
	if in_cone and dist < range_now:
		# a faint shape far off is not noticed at all; only a clear enough sight builds notice
		var sig: float = c["seen"] * (1.0 - dist / range_now)
		if sig > 0.06:
			rate += sig * 1.8
	if dist < c["noise"] * 16.0:
		rate += 0.6
	seen_now = rate
	if rate > 0.02:
		notice = minf(1.3, notice + rate * delta)
		_last = cap.global_position
	else:
		notice = maxf(0.0, notice - delta * 0.1)
	var moving := false
	var arms: Array = _body.get_meta("arms")
	if notice >= 1.0:
		state = "alert"
	elif state == "alert" and notice < 0.6:
		state = "suspicious"
	elif state != "alert":
		state = "suspicious" if notice > 0.35 else "calm"
	match state:
		"alert":
			_face(_last - global_position, delta, 6.0)
			arms[1].rotation.x = lerpf(arms[1].rotation.x, -1.9, minf(1.0, delta * 8.0))       # points at the spot
			if Vector2(_last.x - global_position.x, _last.z - global_position.z).length() > 7.0:
				global_position += (_last - global_position).normalized() * Vector3(1, 0, 1) * 1.5 * delta
				moving = true
		"suspicious":
			_face(_last - global_position, delta, 2.5)
			arms[1].rotation.x = lerpf(arms[1].rotation.x, 0.0, minf(1.0, delta * 4.0))
		_:
			arms[1].rotation.x = lerpf(arms[1].rotation.x, 0.0, minf(1.0, delta * 4.0))
			if _wait > 0.0:
				_wait -= delta
				_look += delta
				rotation.y += sin(_look * 0.9) * 0.6 * delta      # looks around while standing
			elif beat.size() > 1:
				var goal: Vector3 = beat[_i]
				var d := goal - global_position
				d.y = 0.0
				if d.length() < 0.4:
					_i = (_i + 1) % beat.size()
					_wait = randf_range(4.0, 8.0)
				else:
					global_position += d.normalized() * 1.1 * delta
					_face(d, delta)
					moving = true
	if main.has_method("ground_height"):
		global_position.y = main.ground_height(global_position.x, global_position.z)
	var legs: Array = _body.get_meta("legs")
	if moving:
		_phase += delta * 4.2
	var s := sin(_phase) * (0.45 if moving else 0.0)
	legs[0].rotation.x = lerpf(legs[0].rotation.x, s, 0.3)
	legs[1].rotation.x = lerpf(legs[1].rotation.x, -s, 0.3)
	arms[0].rotation.x = lerpf(arms[0].rotation.x, -s * 0.7, 0.3)


func status() -> String:
	match state:
		"alert":
			return "%s: ALERT, coming to look" % title
		"suspicious":
			return "%s: suspicious %d%%" % [title, roundi(clampf(notice, 0.0, 1.0) * 100.0)]
	return "%s: calm%s" % [title, (" (noticing, %d%%)" % roundi(notice * 100.0)) if notice > 0.03 else ""]
