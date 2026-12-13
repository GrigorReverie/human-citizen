extends CharacterBody3D
## Greybox walker for the effects range: a 1.8 m figure with knees that can stand, kneel / crouch
## and crawl, wades slowly through water and lopes in low gravity. Self-contained on purpose (the
## game's captain is being rebuilt in other threads); effects only need Fx.follow(body) + stance.

const WALK := 1.6
const RUN := 4.2
const CROUCH := 0.9
const CRAWL := 0.55
const STEP_LAG := 0.12   # share of a stride between heel strike and the print showing
const FOOT_AT := CaptainSprite.FOOT_AT   # print centre ahead, to the side, per move (walk 0.42 / 0.085 ...)
# water (the same rules as the game's captain, scripts/captain.gd, pond round 1): he swims where the bed is deeper
# than his chest and stands again a little shallower; floating, his foot origin hangs FLOAT under the surface
const SWIM_IN := 1.3
const SWIM_OUT := 1.15
const FLOAT := 1.12
const FLOAT_TREAD := 1.28
const SWIM_TOP := 0.6
const STROKE := 0.9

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
var _blast_was := 0.0
var _sink := 0.0                # how far the body is down in snow / mud now (m)
var hips: Node3D
var spine: Node3D
var legs: Array[Node3D] = []
var knees: Array[Node3D] = []
var arms: Array[Node3D] = []
var sprite: CaptainSprite        # the remodelled captain (8-direction sprites, all stances since round 8)
var health: StringName = &""    # set from the panel: &"leg", &"arm", &"bleed", &"dizzy", &"headache", &"tired", &"sick"
var slippery := false           # panel: treat firm ground as ice
var _thunder := 9.0
var swimming := false
var water_depth := 0.0
var water_sink := 0.0           # metres of him under the surface
var _stroke := 0.0
var _tread := 0.0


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
	_water_state()
	var depth := water_depth
	top *= lerpf(1.0, 0.32, clampf(depth / 0.9, 0.0, 1.0))      # wading is slow work
	if swimming:
		top = SWIM_TOP
	var feel: Vector3 = feet.feel if feet else Vector3(0, 1, 0)
	top *= feel.y                                               # ploughing through snow, dragging through mud
	if sprite:
		top = minf(top, sprite.top_speed(top, stance))          # each move's own pace (snow 0.72, limp 0.95, crawl 0.42 ...)
	_speed = move_toward(_speed, top * amount, (12.0 if feel.y > 0.9 else 5.0) * delta)
	var flat := move.normalized() * _speed if amount > 0.01 else Vector3.ZERO
	velocity = Vector3(flat.x, 0.0, flat.z)
	move_and_slide()
	# deep ground swallows the boots: standing to the shin in snow, kneeling and crawling ride higher
	var sink_k: float = [1.0, 0.55, 0.3][stance]
	_sink = move_toward(_sink, feel.x * sink_k, delta * 0.8)
	if swimming:
		# afloat; where the bed comes up (here or just ahead) his feet ride up over it, so he swims into the
		# shallows and stands up there instead of sticking on the slope
		var p := global_position
		var wy: float = lab.ground_y(p) + water_depth
		var ahead := p + (flat.normalized() * 0.45 if flat.length() > 0.01 else Vector3.ZERO)
		var fl := FLOAT if _speed > 0.15 else FLOAT_TREAD
		var fy := maxf(maxf(lab.ground_y(p), lab.ground_y(ahead) + 0.03), wy - fl)
		global_position.y = move_toward(p.y, fy, clampf(absf(fy - p.y) * 5.0, 0.05, 1.5) * delta)
		_swim(delta)
	else:
		var gy: float = lab.ground_y(global_position) - _sink
		global_position.y = gy if global_position.y <= gy + 0.02 else move_toward(global_position.y, gy, 2.0 * delta)
	water_sink = maxf(lab.ground_y(global_position) + water_depth - global_position.y, 0.0) if water_depth > 0.0 else 0.0
	if amount > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-move.x, -move.z), minf(1.0, 10.0 * delta))
	_animate(delta, Vector2(velocity.x, velocity.z).length())


func _animate(delta: float, spd: float) -> void:
	_k1 = move_toward(_k1, 1.0 if stance == 1 else 0.0, delta * 4.0)
	_k2 = move_toward(_k2, 1.0 if stance == 2 else 0.0, delta * 3.0)
	_mv = move_toward(_mv, 1.0 if spd > 0.1 else 0.0, delta * 4.0)
	var low: float = clampf((5.0 - fx.g) / 3.4, 0.0, 1.0) if fx else 0.0
	var feel: Vector3 = feet.feel if feet else Vector3(0, 1, 0)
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
	sprite.sink = water_sink if water_depth > 0.0 else _sink   # the water hides what is under the surface
	sprite.water_sink = water_sink
	sprite.push = 0.7
	if fx and fx.snow_depth(global_position) > 0.02:
		sprite.sink = _snow_hide()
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


## what he is walking in, the weather on him and how he is, for the sprite's move and his clothes
func _conditions(delta: float, spd: float) -> void:
	if fx == null:
		return
	var p := global_position
	var key: StringName = fx.surface_at(p)
	var depth: float = fx.depth_at(p)
	var feel: Vector3 = feet.feel if feet else Vector3(0, 1, 0)
	var indoor: bool = fx.is_indoor(p)
	var frozen: bool = fx.ice > 0.5 and (fx.wet > 0.2 or fx.puddles > 0.05)
	var g: StringName = &""
	if swimming:
		g = &"swim"
	elif depth > 0.3:
		g = &"wade"
	elif key == &"snow" and feel.x > 0.12:
		g = &"snow"
	elif key == &"mud" and feel.x > 0.08 and not frozen:
		g = &"mud"
	elif (slippery or frozen) and key in [&"hard", &"salt", &"dust", &"mud"]:
		g = &"ice"
	elif key == &"sand":
		g = &"sand"
	sprite.ground = g
	# the engine blast is wind too (Grigor 2026-12-13: people react to it with their body)
	var bw: Vector2 = fx.blast_wind(global_position)
	var bl := bw.length()
	if bl > 14.0 and _blast_was < 7.0:
		sprite.flinch()                      # the blast hits: a flinch, then he braces into it
	_blast_was = bl
	var wv: Vector2 = fx.wind + bw
	var wl := wv.length()
	var into := sprite.facing.normalized().dot(-wv / maxf(wl, 0.01))
	var wx: StringName = &""
	if not indoor:
		if bl > 10.0:
			wx = &"wind"
		elif lab.weather == "HAIL":
			wx = &"hail"
		elif lab.weather == "SANDSTORM":
			wx = &"dust"
		elif fx.rain > 0.35 and fx.temp > 1.0:
			wx = &"rain"
		elif fx.temp < 3.0:
			wx = &"cold"
		elif wl > 10.0 and (into > 0.2 or spd < 0.15):
			wx = &"wind"
		elif fx.temp > 32.0:
			wx = &"heat"
		# thunder in a storm, stones in hail: a duck now and then
		if lab.weather in ["STORM", "HAIL"]:
			_thunder -= delta
			if _thunder <= 0.0:
				_thunder = randf_range(6.0, 16.0) if lab.weather == "STORM" else randf_range(3.0, 8.0)
				sprite.flinch()
	sprite.weather = wx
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
	sprite.wear(delta, {"water": water_sink + (0.35 if swimming else 0.0), "ground": &"paving" if key == &"hard" else key, "sink": _sink, "speed": spd,
			"stance": stance, "rain": fx.rain, "snow": fx.snow, "wind": wl, "temp": fx.temp, "indoor": indoor,
			"age": fx.age_speed, "ground_wet": fx.wet})


## the water where he is: how deep, whether he swims; no kneeling or crawling in more than shin-deep water
func _water_state() -> void:
	water_depth = fx.depth_at(global_position) if fx else 0.0
	if swimming and water_depth < SWIM_OUT:
		swimming = false
	elif not swimming and water_depth > SWIM_IN:
		swimming = true
	if water_depth > 0.35 and stance != 0:
		set_stance(0)


## a ring off each stroke, a small ring now and then while he treads water
func _swim(delta: float) -> void:
	var p := global_position
	var wy: float = lab.ground_y(p) + water_depth
	var fwd := Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
	if _speed > 0.1:
		_stroke += _speed * delta
		if _stroke >= STROKE:
			_stroke = 0.0
			fx.ripple(Vector3(p.x, wy, p.z) + fwd * 0.55, 0.9)
			fx.splash(Vector3(p.x, wy, p.z) + fwd * 0.45, 0.18)
	else:
		_tread -= delta
		if _tread <= 0.0:
			_tread = randf_range(1.3, 2.2)
			fx.ripple(Vector3(p.x, wy, p.z) + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2)), 0.35)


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


## In snow he stands on the floor of the path he has cleared, so only what the snow between him and the
## camera covers is hidden: look from his feet toward the camera and find the highest snow top above
## the line of sight (the near wall of the path, or untouched snow when he faces the camera).
func _snow_hide() -> float:
	var cam_back := Vector3(0, 0.57, 0.82)
	if rig and rig.camera:
		cam_back = rig.camera.global_basis.z
	var flat := Vector3(cam_back.x, 0.0, cam_back.z)
	var slope := cam_back.y / maxf(flat.length(), 0.05)
	flat = flat.normalized()
	var floor_y := global_position.y
	var hide := 0.0
	for i in 33:
		var x := 0.05 * float(i)
		var q := global_position + flat * x
		var top: float = lab.ground_y(q)
		if fx.surface_at(q) == &"snow":
			top += -fx.deform.depth_at(q) + fx.deform.pile_at(q)
		hide = maxf(hide, top - floor_y - slope * x)
	return hide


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
