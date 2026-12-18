class_name FxFeet
extends Node
## Watches one walker and makes its effects: footprints, crawl drags, knee marks, wading ripples,
## splashes, drips after leaving water, breath fog. Made by Fx.follow(body).
## A walker with its own step timing calls step() at each heel strike and sets auto = false;
## otherwise steps are placed by distance walked.

var fx: Fx
var body: Node3D
var auto := true
var stance := 0                 # 0 standing, 1 kneeling / crouched, 2 crawling
var boots_wet := 0.0            # 0..1, wet soles leave dark prints on hard ground until they dry off
var body_wet := 0.0             # 0..1, drips after wading
var carry := 0                  # steps of dirt left on the soles
var carry_max := 1
var carry_col := Color.BLACK
var carry_key := &""             # which ground the boots carry
var in_water := false
var depth := 0.0
var speed := 0.0
var yaw := 0.0
var head_height := 1.62
var feel := Vector3(0, 1, 0)    # how the ground takes the feet here (Fx.ground_feel), eased: x sink m, y speed kept, z suck
var last_centre := Vector3.INF  # body position at the last step
var _plough := Vector3.INF      # where the path through deep snow was last carved to
var _last := Vector3.INF
var _dist := 0.0
var _left := false
var _drag_d := 0.0
var _vel := Vector2.ZERO
var _idle_t := 0.0
var _drip_t := 0.0
var bleed := 0.0                # 0..1: a bleeding wound (left flank) drips blood behind him; 0 = none
var bleed_side := -1.0          # which side of the body the wound is on (-1 left, +1 right)
var _blood_d := 0.0
var _blood_t := 0.0
var _breath_t := 1.0
var _knelt := false
var _still_t := 0.0


func _physics_process(delta: float) -> void:
	if body == null or not is_instance_valid(body):
		return
	var p := body.global_position
	if _last == Vector3.INF:
		_last = p
	var move := p - _last
	move.y = 0.0
	_last = p
	var d := move.length()
	if d > 2.0:
		d = 0.0                 # teleported
	speed = lerpf(speed, d / maxf(delta, 0.001), 0.25)
	if d > 0.0005:
		yaw = atan2(-move.x, -move.z)
	depth = fx.depth_at(p)
	feel = feel.lerp(fx.ground_feel(p), minf(1.0, delta * 5.0))
	# deep snow: the legs plough a path right where the body goes, from the moment it is in the snow
	var sdep := fx.snow_depth(p)
	var deep_snow := sdep > 0.08
	if deep_snow:
		if _plough == Vector3.INF:
			_plough = p
		if (p - _plough).length() >= (0.1 if sdep > 0.45 else 0.05):
			fx.plough(_plough, p, sdep, stance)
			_plough = p
	else:
		_plough = Vector3.INF
	var was := in_water
	in_water = depth > 0.04
	var surf := Vector3(p.x, fx.ground_y(p) + depth, p.z)
	if in_water:
		if not was and speed > 0.5:
			fx.splash(surf, clampf(speed / 3.0, 0.35, 1.2))
			fx.ripple(p, 1.3)
		boots_wet = 1.0
		carry = 0
		if depth > 0.3:
			body_wet = maxf(body_wet, clampf(depth / 0.9, 0.0, 1.0))
		# moving: the wake is drawn from the path (Fx.wade); standing: now and then a small broken ring
		_vel = _vel.lerp(Vector2(move.x, move.z) / maxf(delta, 0.001), minf(1.0, delta * 6.0))
		fx.wade(p, _vel, depth)
		_idle_t += delta
		if speed < 0.12 and _idle_t > randf_range(2.4, 4.0):
			_idle_t = 0.0
			fx.ripple(p + Vector3(randf_range(-0.15, 0.15), 0, randf_range(-0.15, 0.15)), 0.18)
		elif speed >= 0.12:
			_idle_t = 0.0
	elif was:
		fx.wade(p, Vector2.ZERO, 0.0)        # out: the wake left behind fades on its own
	if not in_water and body_wet > 0.02:
		body_wet -= delta / 10.0
		_drip_t -= delta
		if _drip_t <= 0.0:
			_drip_t = lerpf(0.5, 0.1, body_wet)
			fx.drip(p + Vector3(randf_range(-0.18, 0.18), 0, randf_range(-0.18, 0.18)), 0.9 if stance == 0 else 0.4)
	# bleeding: a drop now and then, more often walking, a few landing in the same spot when he stands
	if bleed > 0.01 and not in_water:
		_blood_d += d
		_blood_t -= delta
		var due := _blood_d >= lerpf(1.6, 0.55, bleed) * randf_range(0.6, 1.4) if speed > 0.3 else _blood_t <= 0.0
		if due:
			_blood_d = 0.0
			_blood_t = lerpf(4.0, 1.2, bleed) * randf_range(0.6, 1.5)
			var right := Vector3(cos(yaw), 0, -sin(yaw))
			var at := p + right * bleed_side * (0.16 if stance == 0 else 0.1) + Vector3(randf_range(-0.05, 0.05), 0, randf_range(-0.05, 0.05))
			fx.blood(at, yaw, speed, stance)
	# marks by stance
	if stance == 2:
		_drag_d += d
		if _drag_d >= 0.22:
			_drag_d = 0.0
			fx.drag(p, yaw)
	elif auto:
		_dist += d
		var low := clampf((5.0 - fx.g) / 3.4, 0.0, 1.0)
		if _dist >= (0.45 + 0.16 * speed) * (1.0 + 0.5 * low):
			_dist = 0.0
			var right := Vector3(cos(yaw), 0, -sin(yaw))
			step(p + right * (-0.1 if _left else 0.1), yaw, _left, speed)
			_left = not _left
	# taking a knee: stamp once when the walker settles into the kneel
	if stance == 1 and speed < 0.15:
		_still_t += delta
		if _still_t > 0.35 and not _knelt:
			_knelt = true
			if not in_water:
				fx.knee(p, body.rotation.y)
	else:
		_still_t = 0.0
		if stance != 1 or speed > 0.5:
			_knelt = false
	# breath fog
	if fx.air > 0.0 and fx.temp < 6.0 and not fx.sealed_helmet and not fx.is_indoor(p):
		_breath_t -= delta
		if _breath_t <= 0.0:
			_breath_t = 3.2 - minf(speed, 4.0) * 0.45
			var h := head_height if stance == 0 else (1.05 if stance == 1 else 0.5)
			fx.breath(p + Vector3(0, h, 0), body.rotation.y)


## One foot comes down at p (world), heading yaw.
func step(p: Vector3, step_yaw: float, _is_left: bool, spd: float) -> void:
	var dp := fx.depth_at(p)
	if dp > 0.04:
		if fx.step_cb.is_valid():
			fx.step_cb.call(p, &"water", false, spd, dp)
		var s := Vector3(p.x, fx.ground_y(p) + dp, p.z)
		# slow steps lift a little ring off the leg; a striding or running leg throws water instead
		# (the wake itself is drawn from the path, see Fx.wade)
		if spd < 0.5:
			fx.ripple(p, 0.22)
		elif dp < 0.6:
			fx.splash(s, clampf((spd - 0.4) * 0.4, 0.1, 1.0))
		return
	fx.footfall(self, p, step_yaw, spd)
