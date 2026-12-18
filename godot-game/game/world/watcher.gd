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
var hostile := false            # placed from the test menu: shoots when it has noticed someone (world/combat.gd)
var hp := 3                      # hostiles: three hits
var fire_cd := 0.0
var cover_spot: Variant = null   # hostiles in a fight: the spot behind cover they step to (world/combat.gd)
var cover_spot_ok := false
var cover_t := 0.0
var _alert_t := 0.0             # how long they have been in alert
var _point_w := 0.0             # how far the pointing arm is raised (0..1)
var _cool := 0.0                # after giving up the chase they ignore a faint notice for a while
var beat: Array = []            # Vector3 points
var notice := 0.0
var state := "calm"
var seen_now := 0.0
var _body: Node3D
var drv := BodyDriver.new()     # water, ground, weather, blast and body language: the shared mechanics library
var _i := 0
var _wait := 2.0
var _look := 0.0
var _phase := 0.0
var _last := Vector3.ZERO
var feet: FxFeet                # footprints and effects, like the captain's (Fx.follow), awake only near the view


func _ready() -> void:
	_body = Body.make(main, Color("7a3b32") if hostile else Color("5b5a4a"))
	add_child(_body)
	drv.body = _body
	if beat.size() > 0:
		global_position = beat[0]


func _face(dir: Vector3, delta: float, rate := 4.0) -> void:
	if Vector2(dir.x, dir.z).length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, rate * delta))


func _process(delta: float) -> void:
	if hp <= 0:
		return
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
	if hostile and not main.hostile_can_see_captain():
		rate = 0.0                 # raiders never react to a ship, only to the captain on foot
	if _cool > 0.0:
		_cool -= delta
		rate = minf(rate, 0.25)
	seen_now = rate
	if rate > 0.02:
		notice = minf(1.3, notice + rate * delta)
		_last = cap.global_position
	else:
		notice = maxf(0.0, notice - delta * 0.1)
	var moving := false
	var wish := Vector3.ZERO                 # where they want to go (m/s); the shared rules decide how it goes
	var arms: Array = _body.get_meta("arms")
	# the Surveyor and the pad hand give up a chase after about 30 s (Grigor 2026-12-15); hostiles never do
	_alert_t = _alert_t + delta if state == "alert" else 0.0
	if _alert_t > 30.0 and not hostile:
		notice = 0.0
		state = "calm"
		_alert_t = 0.0
		_cool = 20.0
	if notice >= 1.0:
		state = "alert"
	elif state == "alert" and notice < 0.6:
		state = "suspicious"
	elif state != "alert":
		state = "suspicious" if notice > 0.35 else "calm"
	match state:
		"alert":
			_face(_last - global_position, delta, 6.0)
			if hostile and cover_spot != null:
				var cd: Vector3 = cover_spot - global_position
				cd.y = 0.0
				cover_spot_ok = cd.length() < 0.8
				if not cover_spot_ok:
					wish = cd.normalized() * 2.0
					moving = true
			elif Vector2(_last.x - global_position.x, _last.z - global_position.z).length() > 7.0:
				wish = ((_last - global_position) * Vector3(1, 0, 1)).normalized() * 1.5
				moving = true
		"suspicious":
			_face(_last - global_position, delta, 2.5)
		_:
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
					wish = d.normalized() * 1.1
					_face(d, delta)
					moving = true
	_body_step(delta, wish, moving)
	_point_w = move_toward(_point_w, 1.0 if state == "alert" else 0.0, delta * 5.0)
	if hostile:
		Body.gun(_body, state == "alert")
	if _point_w > 0.0:
		# the arm points FORWARD (the body faces -Z, and a positive turn about the shoulder swings the arm forward and up;
		# the old -1.9 pointed it backwards). A hostile holds its weapon out with both arms.
		# (blended over the walk animation, which sets the arms every frame)
		var up := 1.45
		arms[1].rotation.x = lerpf(arms[1].rotation.x, up, _point_w)
		if hostile:
			arms[0].rotation.x = lerpf(arms[0].rotation.x, up, _point_w)


## the shared rules move and pose them: wading slows them, deep water floats them, a current carries them, the
## engine blast makes them duck and then stand braced with their back to it
func _body_step(delta: float, wish: Vector3, moving: bool) -> void:
	var fx: Fx = main.get("fx")
	var sky := {}
	var wx = main.get("weather")
	if wx and wx.get("cur") is Dictionary:
		sky = {"dust": wx.cur.get("dust", 0.0)}
	var facing := Vector2(-sin(rotation.y), -cos(rotation.y))
	drv.sense(delta, fx, global_position, facing, wish.length(), sky)
	var spd := drv.cap(wish.length()) if moving else 0.0
	var v := (wish.normalized() * spd if moving else Vector3.ZERO) + drv.drift()
	global_position += Vector3(v.x, 0.0, v.z) * delta
	if fx:
		var y := drv.feet_y(fx, global_position, wish, moving)
		global_position.y = move_toward(global_position.y, y, 1.5 * delta) if drv.state.water.swimming else y
	elif main.has_method("ground_height"):
		global_position.y = main.ground_height(global_position.x, global_position.z)
	rotation.y = drv.brace_yaw(rotation.y, delta, moving)
	drv.animate(delta, spd)
	if fx:
		if feet == null:
			feet = fx.follow(self)
		var rig = main.get("rig")
		var near: bool = rig != null and rig._focus.distance_to(global_position) < 90.0
		if feet.is_physics_processing() != near:
			feet.set_physics_process(near)


func _exit_tree() -> void:
	if feet != null and is_instance_valid(feet):
		if feet.fx != null:
			feet.fx.walkers.erase(feet)
		feet.queue_free()
	feet = null


func status() -> String:
	match state:
		"alert":
			return "%s: ALERT, coming to look" % title
		"suspicious":
			return "%s: suspicious %d%%" % [title, roundi(clampf(notice, 0.0, 1.0) * 100.0)]
	return "%s: calm%s" % [title, (" (noticing, %d%%)" % roundi(notice * 100.0)) if notice > 0.03 else ""]
