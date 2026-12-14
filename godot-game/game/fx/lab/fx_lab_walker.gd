extends CharacterBody3D
## The effects range's walker: the captain's sprites on a floating body that can stand, kneel / crouch and crawl,
## wades, swims and lopes in low gravity. Water, deep ground, weather, engine blast and clothes come from the
## shared mechanics library (mechanics/body_state.gd + mechanics/water/water_mover.gd), the same rules the game's
## captain (scripts/captain.gd) and the NPCs use. The greybox limbs show only when the sprite is off.

const WALK := 1.6
const RUN := 4.2
const CROUCH := 0.9
const CRAWL := 0.55
const STEP_LAG := 0.12   # share of a stride between heel strike and the print showing
const FOOT_AT := MoveBook.FOOT_AT   # print centre ahead, to the side, per move (walk 0.42 / 0.085 ...)

var lab: Node3D
var rig: Node3D
var touch: Node
var fx: Fx
var feet: FxFeet
var stance := 0                 # 0 stand, 1 kneel / crouch, 2 crawl
var auto_path: Array[Vector3] = []
var auto_run := false
var _phase := 0.0
var _speed := 0.0
var _k1 := 0.0                  # how far into the kneel / crouch pose
var _k2 := 0.0                  # how far into the crawl pose
var _mv := 0.0                  # 0 still .. 1 moving (kneel -> crouch walk)
var _pending: Array = []   # prints waiting for the boot to settle: [seconds left, pos, yaw, left, speed]
var recent_steps: Array[Vector3] = []   # last few print centres (for the stills check)
var state := BodyState.new()    # water, ground, weather, blast, clothes: the shared rules (mechanics library)
var hips: Node3D
var spine: Node3D
var legs: Array[Node3D] = []
var knees: Array[Node3D] = []
var arms: Array[Node3D] = []
var sprite: CaptainSprite        # the remodelled captain (8-direction sprites, all stances since round 8)
var health: StringName = &""    # set from the panel: &"leg", &"arm", &"bleed", &"dizzy", &"headache", &"tired", &"sick"
var slippery := false           # panel: treat firm ground as ice
var _thunder := 9.0
var swimming := false           # (mirrors state.water for the panel and tests)
var water_depth := 0.0
var water_sink := 0.0           # metres of him under the surface


func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	_build()
	sprite = CaptainSprite.new()
	sprite.ghost_on = false
	add_child(sprite)


func _build() -> void:
	var suit: Material = lab.toon(Color("e8e4dc"), 0.0, 0.0)
	var dark: Material = lab.toon(Color("2b2d31"), 0.0, 0.0)
	var visor: Material = lab.toon(Color("3c4a55"), 0.0, 0.0)
	var accent: Material = lab.toon(Color("d9642c"), 0.0, 0.0)
	hips = Node3D.new()
	hips.position.y = 0.92
	add_child(hips)
	spine = Node3D.new()
	hips.add_child(spine)
	_part(spine, _capsule(0.2, 0.62), suit, Vector3(0, 0.3, 0), Vector3(1.0, 1.0, 0.72))
	_part(spine, _box(Vector3(0.36, 0.38, 0.2)), dark, Vector3(0, 0.36, 0.17))
	_part(spine, _box(Vector3(0.3, 0.05, 0.02)), accent, Vector3(0, 0.46, -0.15))
	_part(spine, _sphere(0.13), suit, Vector3(0, 0.74, 0))
	_part(spine, _box(Vector3(0.2, 0.09, 0.04)), visor, Vector3(0, 0.75, -0.115))
	for sd in [-1, 1]:
		var hip := Node3D.new()
		hip.position = Vector3(0.1 * sd, 0, 0)
		hips.add_child(hip)
		_part(hip, _capsule(0.085, 0.5), suit, Vector3(0, -0.23, 0))
		var knee := Node3D.new()
		knee.position = Vector3(0, -0.46, 0)
		hip.add_child(knee)
		_part(knee, _capsule(0.075, 0.44), suit, Vector3(0, -0.2, 0))
		_part(knee, _box(Vector3(0.13, 0.1, 0.27)), dark, Vector3(0, -0.41, -0.04))
		legs.append(hip)
		knees.append(knee)
		var sh := Node3D.new()
		sh.position = Vector3(0.25 * sd, 0.52, 0)
		spine.add_child(sh)
		_part(sh, _capsule(0.065, 0.62), suit, Vector3(0.02 * sd, -0.28, 0), Vector3.ONE, Vector3(0, 0, 0.12 * sd))
		_part(sh, _sphere(0.055), dark, Vector3(0.06 * sd, -0.6, 0))
		arms.append(sh)


func set_stance(s: int) -> void:
	stance = clampi(s, 0, 2)
	if feet:
		feet.stance = stance


func _physics_process(delta: float) -> void:
	var dir2 := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var running := Input.is_action_pressed("run")
	if lab.ui and lab.ui.blocks_walk():
		dir2 = Vector2.ZERO
	if touch and touch.stick.length() > 0.05:
		dir2 = touch.stick
		running = touch.stick.length() > 0.85
	var move := Vector3.ZERO
	if not auto_path.is_empty():
		var to: Vector3 = auto_path[0] - global_position
		to.y = 0.0
		if to.length() < 0.25:
			auto_path.pop_front()
		else:
			move = to.normalized()
			running = auto_run
	else:
		var yaw: float = rig.yaw if rig else 0.0
		move = Vector3(dir2.x, 0, dir2.y).rotated(Vector3.UP, yaw)
		if move.length() > 1.0:
			move = move.normalized()
	var amount := minf(move.length(), 1.0)
	var top := RUN if running else WALK
	if stance == 1:
		top = CROUCH
	elif stance == 2:
		top = CRAWL
	# the shared rules: water (wade, swim, current), deep ground, weather, blast
	state.slippery = slippery
	state.update(delta, fx, global_position, Vector2(-sin(rotation.y), -cos(rotation.y)), _speed, stance, _sky())
	var w := state.water
	if state.stance_ok(stance) != stance:
		set_stance(0)                                           # no kneeling or crawling in more than shin-deep water
	swimming = w.swimming
	water_depth = w.depth
	top = state.top_speed(top)                                  # wading, swimming, ploughing through snow, dragging through mud
	if sprite:
		top = minf(top, sprite.top_speed(top, stance))          # each move's own pace (snow 0.72, limp 0.95, crawl 0.42 ...)
	_speed = move_toward(_speed, top * amount, (12.0 if state.feel.y > 0.9 else 5.0) * delta)
	var flat := move.normalized() * _speed if amount > 0.01 else Vector3.ZERO
	var drift := w.drift()                                      # a current carries a swimmer, pushes a wader
	velocity = Vector3(flat.x + drift.x, 0.0, flat.z + drift.z)
	move_and_slide()
	if swimming:
		# afloat; where the bed comes up (here or just ahead) his feet ride up over it (WaterMover.float_y)
		var p := global_position
		var fy := w.float_y(fx, p, flat, _speed > 0.15)
		global_position.y = move_toward(p.y, fy, clampf(absf(fy - p.y) * 5.0, 0.05, 1.5) * delta)
		w.strokes(fx, global_position, Vector2(-sin(rotation.y), -cos(rotation.y)), _speed, delta)
	else:
		# deep ground swallows the boots: standing to the shin in snow, kneeling and crawling ride higher
		var gy: float = lab.ground_y(global_position) - state.sink
		global_position.y = gy if global_position.y <= gy + 0.02 else move_toward(global_position.y, gy, 2.0 * delta)
	water_sink = w.update_sink(fx, global_position)
	if amount > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-move.x, -move.z), minf(1.0, 10.0 * delta))
	_animate(delta, Vector2(velocity.x, velocity.z).length())


func _animate(delta: float, spd: float) -> void:
	_k1 = move_toward(_k1, 1.0 if stance == 1 else 0.0, delta * 4.0)
	_k2 = move_toward(_k2, 1.0 if stance == 2 else 0.0, delta * 3.0)
	_mv = move_toward(_mv, 1.0 if spd > 0.1 else 0.0, delta * 4.0)
	var low: float = fx.rules.lope() if fx else 0.0
	var feel: Vector3 = state.feel
	var deep := clampf(maxf(feel.x / 0.4, feel.z * 0.8), 0.0, 1.0) * (1.0 if stance == 0 else 0.4)   # 1 = to the shin in snow
	var suck := feel.z * (1.0 if stance == 0 else 0.3)
	var before := _phase
	if spd > 0.05:
		var step_len := (0.45 + 0.16 * spd) * (1.0 + 0.8 * low) * lerpf(1.0, 0.8, deep)
		if stance == 1:
			step_len = 0.4
		elif stance == 2:
			step_len = 0.3
		# mud holds the boot: the lift-off drags, then the foot comes free and swings through quickly
		var tug := 1.0 + 0.6 * suck * sin(2.0 * _phase - 0.9)
		_phase += delta * PI * spd / step_len * tug
	else:
		_phase = lerpf(_phase, roundf(_phase / PI) * PI, minf(1.0, delta * 8.0))
	var runf := clampf(spd / RUN, 0.0, 1.0)
	var swing := runf * 0.75 + (0.25 if spd > 0.05 else 0.0)
	var s := sin(_phase)
	# heel strikes at the top of each forward swing (the greybox body only: the sprite places its own, below)
	if spd > 0.05 and stance < 2 and feet and not (sprite and sprite.shown):
		var n0 := floori((before - PI * 0.5) / PI)
		var n1 := floori((_phase - PI * 0.5) / PI)
		if n1 > n0:
			var left := posmod(n1, 2) == 0
			var reach := sin(swing) * 0.5
			var foot := global_transform * Vector3(-0.1 if left else 0.1, 0.0, -reach)
			feet.step(foot, rotation.y, left, spd)
	# standing pose
	var hip_y := 0.92 + absf(s) * 0.14 * low * _mv * (1.0 - _k1) * (1.0 - _k2)
	var lean := -0.12 * runf
	var hip_r := [s * swing, -s * swing]
	var knee_r := [-maxf(0.0, -cos(_phase)) * swing * 0.9, -maxf(0.0, cos(_phase)) * swing * 0.9]
	var arm_r := [-s * swing * 0.8, s * swing * 0.8]
	# kneel (still) / crouch walk (moving)
	if _k1 > 0.0:
		var kneel_hip := [1.45, -0.15]
		var kneel_knee := [-1.45, -1.5]
		var cw := s * 0.35
		var crouch_hip := [0.9 + cw, 0.9 - cw]
		var crouch_knee := [-1.5, -1.5]
		for i in 2:
			var h := lerpf(kneel_hip[i], crouch_hip[i], _mv)
			var k := lerpf(kneel_knee[i], crouch_knee[i], _mv)
			hip_r[i] = lerpf(hip_r[i], h, _k1)
			knee_r[i] = lerpf(knee_r[i], k, _k1)
			arm_r[i] = lerpf(arm_r[i], 0.2, _k1)
		hip_y = lerpf(hip_y, lerpf(0.5, 0.62, _mv), _k1)
		lean = lerpf(lean, lerpf(-0.1, -0.5, _mv), _k1)
	# crawl: hands and knees
	if _k2 > 0.0:
		var c := s * 0.25 * _mv
		for i in 2:
			var sg := 1.0 if i == 0 else -1.0
			hip_r[i] = lerpf(hip_r[i], 0.1 + c * sg, _k2)
			knee_r[i] = lerpf(knee_r[i], -1.5, _k2)
			arm_r[i] = lerpf(arm_r[i], 1.4 - c * sg, _k2)
		hip_y = lerpf(hip_y, 0.47, _k2)
		lean = lerpf(lean, -1.4, _k2)
	# deep snow / mud: high knees to pull each leg up and out, chest forward, arms out for balance,
	# the body heaving side to side with every step
	var heave := 0.0
	var sway := 0.0
	var arm_out := 0.0
	if deep > 0.01 and _k2 < 0.5:
		var w := deep * _mv * (1.0 - _k1)
		for i in 2:
			var ph := _phase + PI * float(i)
			var lift := pow(maxf(0.0, cos(ph)), 0.7)              # this leg is swinging forward
			hip_r[i] += lift * 1.0 * w - maxf(0.0, -cos(ph)) * 0.12 * w
			knee_r[i] -= lift * 1.55 * w
			arm_r[i] *= 1.0 + 0.9 * w
			arm_r[i] -= 0.25 * w
		lean -= (0.26 + 0.1 * absf(s)) * w
		heave = absf(cos(_phase)) * 0.05 * w
		sway = sin(_phase) * 0.09 * w
		arm_out = 0.32 * w * (0.8 + 0.2 * absf(s))
		# mud: the trailing boot stays stuck a moment longer, the body tugs forward against it
		if suck > 0.01:
			lean -= 0.08 * suck * _mv * maxf(0.0, sin(2.0 * _phase - 0.9))
	# the captain's sprites: stand, walk, run, kneel, crouch-walk; legs hidden as deep as he has sunk
	if sprite == null:
		sprite = CaptainSprite.new()
		sprite.ghost_on = false
		add_child(sprite)
	sprite.camera = rig.camera if rig else null
	sprite.facing = Vector2(-sin(rotation.y), -cos(rotation.y))
	sprite.shown = true
	sprite.sink = water_sink if water_depth > 0.0 else state.sink   # the water hides what is under the surface
	sprite.position.y = -state.water.look_drop                      # swept along a shallow riffle: lying in it, not on it
	sprite.water_sink = water_sink
	sprite.push = 0.7
	if fx and fx.snow_depth(global_position) > 0.02:
		sprite.sink = BodyState.snow_hide(fx, global_position, rig.camera.global_basis.z if rig and rig.camera else Vector3(0, 0.57, 0.82))
		# he stands below the snow's flat surface: draw him far enough forward that it doesn't cut him off
		# like a waterline; the snow that really is in front of him hides him through sink instead
		sprite.push = 0.7 + maxf(lab.ground_y(global_position) - global_position.y, 0.0) * 1.8
	_conditions(delta, spd)
	sprite.drive(delta, spd, stance)
	# each print goes exactly where the sprite's heel comes down: the strike frame's ankle sits this far
	# ahead of the hips and this far to the side (from the captain's gait: walk reach 0.40 m, run 0.24 m)
	if sprite.shown and sprite.foot_side != 0 and feet and stance < 2 and not swimming:
		var at: Vector2 = FOOT_AT.get(sprite.move, FOOT_AT["walk"])
		if sprite.move == "crawl":
			at = Vector2.ZERO
		var fwd := Vector3(sprite.facing.x, 0.0, sprite.facing.y).normalized()
		var right := Vector3(-fwd.z, 0.0, fwd.x)
		var left := sprite.foot_side == 1
		var foot := global_position + fwd * at.x + right * (at.y if not left else -at.y)
		# the heel touches on the strike frame; the print shows once the boot has settled flat,
		# about an eighth of a stride later (heel strike -> foot flat), so it never shows before the foot
		var stride: float = CaptainSprite.STRIDE.get(sprite.move, 1.552)
		_pending.append([STEP_LAG * stride / maxf(spd, 0.2), foot, rotation.y, left, spd])
	var q := 0
	while q < _pending.size():
		_pending[q][0] -= delta
		if _pending[q][0] <= 0.0:
			var st: Array = _pending.pop_at(q)
			if feet:
				feet.step(st[1], st[2], st[3], st[4])
			recent_steps.push_front(st[1])
			recent_steps.resize(mini(recent_steps.size(), 4))
		else:
			q += 1
	hips.visible = not sprite.shown
	hips.position.y = hip_y + heave
	hips.rotation.z = sway
	spine.rotation.x = lean
	spine.rotation.z = -sway * 0.6
	for i in 2:
		legs[i].rotation.x = hip_r[i]
		knees[i].rotation.x = knee_r[i]
		arms[i].rotation.x = arm_r[i]
		arms[i].rotation.z = arm_out * (1.0 if i == 1 else -1.0)


## the place's sky events the shared rules can't read from Fx (hail, sandstorm)
func _sky() -> Dictionary:
	return {"hail": lab.weather == "HAIL", "dust": 1.0 if lab.weather == "SANDSTORM" else 0.0}


## what he is walking in, the weather on him and how he is, for the sprite's move and his clothes
## (ground, weather, blast and clothes come from the shared BodyState; thunder and wounds are the range's own)
func _conditions(delta: float, _spd: float) -> void:
	if fx == null:
		return
	sprite.ground = state.ground
	if state.flinched:
		sprite.flinch()                      # the blast hits: a flinch, then he braces into it
	sprite.weather = state.weather
	if not state.indoor:
		# thunder in a storm, stones in hail: a duck now and then
		if lab.weather in ["STORM", "HAIL"]:
			_thunder -= delta
			if _thunder <= 0.0:
				_thunder = randf_range(6.0, 16.0) if lab.weather == "STORM" else randf_range(3.0, 8.0)
				sprite.flinch()
	sprite.health = health
	fx.headache = 1.0 if health == &"headache" else 0.0
	# an open wound drips: a small trail of drops that fade (none once it is bandaged)
	if feet and sprite.coat:
		var b := 0.0
		var side := -1.0
		var c = sprite.coat
		for pi in c.bleeding.size():
			if c.bleeding[pi] > 0.0:
				var k: float = c.inj[pi].w
				if k > b:
					b = k
					var pn: String = c.PARTS[pi]
					side = 1.0 if pn.ends_with(".R") else (-1.0 if pn.ends_with(".L") or pn == "torso" else 0.0)
		feet.bleed = clampf(b * 1.4, 0.0, 1.0)
		feet.bleed_side = side
	sprite.wear(delta, state.wear_ctx(fx, _speed, stance))


## the panel's health buttons: the move changes, and the clothes show the hurt
func set_health(h: StringName) -> void:
	health = h
	if sprite == null:
		return
	var c := sprite.coat
	match h:
		&"leg":
			c.injure(11, 0.8, 0.35)          # right thigh: torn trousers, some blood (he limps on the right)
		&"arm":
			c.injure(7, 0.6, 0.3)            # right forearm (held across the belly)
		&"bleed":
			c.centre[2] = Vector3(0.80, 1.06, 0.10)   # left flank, under the hand that holds it
			c.injure(2, 0.7, 0.45)


func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, scl := Vector3.ONE, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	mi.rotation = rot
	parent.add_child(mi)


func _capsule(r: float, h: float) -> Mesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 10
	c.rings = 3
	return c


func _box(s: Vector3) -> Mesh:
	var b := BoxMesh.new()
	b.size = s
	return b


func _sphere(r: float) -> Mesh:
	var sp := SphereMesh.new()
	sp.radius = r
	sp.height = r * 2.0
	sp.radial_segments = 10
	sp.rings = 6
	return sp
