class_name LiveBody
extends Node
## One jointed body that the game draws itself, as pixel art (Grigor 2027-01-02: clothes changed on the go, a body that
## adapts "on the spot" to the ground, bumps, weather "and other physical things a body would react to", and "no need
## redraw characters anytime something changes"). See README.md.
##
## The drawn moves stay the base (the same joints they were rendered from). On top of them, every frame:
##   feet placed on the real ground · balance, catch steps, stumbles · falls that fold over what they hit ·
##   hands on walls · leaning into wind, shielding, hunching, shivering · load, tiredness, wounds · loose cloth
## The result is drawn into a small picture in the same form as a sheet, so CaptainSprite shows it like any other.
##
##   var b := LiveBody.new(); add_child(b); b.wear(Wardrobe.LOOKS["own"])
##   b.step(delta, where, facing, move, phase, speed) each frame, then b.picture() / b.frame

signal fell                                   # he went down (the game stops walking him)
signal up_again

var worn: Array = []
# --- what the world does to him (set by the game, or by BodyWorld)
var ground := Callable()                      # (x, z) -> height
var near := Callable()                        # (Vector2 at, reach) -> [[closest point xz, height of the thing], ...]
var wind := Vector3.ZERO                      # m/s, world
var sand := 0.0                               # 0..1 stinging
var rain := 0.0
var cold := 0.0
var heat := 0.0
var soft := 0.0                               # metres the ground gives (snow, mud): knees come up higher
var slick := 0.0                              # 0..1 ice
var load_k := 0.0                             # 0..1 heavy pack or crate
var tired := 0.0
var hurt := {}                                # "leg.L": 0..1, "arm.R": 0..1, "belly": 0..1, "head": 0..1
var deck_v := Vector3.ZERO                    # how the floor under him moves (m/s)
var look_at := Vector3.INF                    # something worth a glance, world
# --- what the game reads back
var drift := Vector2.ZERO                     # m/s he is carried by a shove, a slip, a stumble: the game moves him by it
var down := false                             # lying or getting up: no walking
var foot_hit := 0                             # +1 left foot just landed, -1 right
var foot_at := Vector3.ZERO
var say := ""                                 # what he is busy with, for tests and the trial page

const ANKLE := 0.075
const UP := Vector3.UP
const GAITS := ["walk", "run", "sand", "snow", "mud", "ice", "cold_walk", "wind_walk", "rain_walk", "dust_walk", "hail_walk", "tired_walk", "limp", "arm_walk", "dizzy_walk", "bleed_walk", "carry", "slope_up", "slope_down", "wade", "crouch", "lowrun", "squeeze"]
const STANDS := ["idle", "kneel", "cold_idle", "wind_idle", "heat_idle", "pant_idle", "arm_idle", "dizzy_idle", "headache_idle", "bleed_idle", "nausea_idle", "carry_idle", "talk", "work", "drink", "med", "point", "wave", "press"]
const LYING := ["crawl", "prone", "down", "slide_fwd", "slide_back"]
# joints
var R_ := 0
var _b := {}
var _sp := PackedInt32Array()
var _leg := []
var _arm := []
var _L: Array = []                            # joint turns in their parent, this frame
var _G: Array = []                            # ... in the body's own space
var _P := PackedVector3Array()                # joint places in the body's own space (feet at 0, he faces +z)
var _add: Array = []                          # extra turn per joint, body space
var _diff: Array = []                         # what is left of the last pose after a change of move
var _diff_root := Vector3.ZERO
var _diff_k := 0.0
var _diff_s := 0.22
var _last: Array = []
var _last_root := Vector3.ZERO
var _last_mv := ""
var _root := Vector3.ZERO
var _yaw := 0.0
var _at := Vector3.ZERO
var _was_at := Vector3.ZERO
var _vel := Vector3.ZERO
var _acc := Vector3.ZERO
var _t := 0.0
var _seed := randf() * 100.0
# feet
var _lock := [false, false]
var _lock_at := [Vector3.ZERO, Vector3.ZERO]
var _slip_off := [Vector3.ZERO, Vector3.ZERO]
var _foot_y := [0.0, 0.0]
var _foot_n := [UP, UP]
var _stepk := [-1.0, -1.0]                    # a catch step under way, 0..1
var _step_from := [Vector3.ZERO, Vector3.ZERO]
var _drop := 0.0
var _feet_k := 1.0
var _was_c := [0.0, 0.0]
# balance and knocks
var lean := Vector2.ZERO                      # chest off the feet, metres, world
var _lean_v := Vector2.ZERO
var _spin := Vector3.ZERO                     # a twist going through the trunk (body space) and its speed
var _spin_v := Vector3.ZERO
var _head := Vector3.ZERO
var _head_v := Vector3.ZERO
var _crouch := 0.0                            # knees giving after a landing
var _crouch_v := 0.0
var _gust := Vector2.ZERO
var _shiver := 0.0
var _squeeze := 0.0
var _flail := 0.0
# arms: where a hand wants to be and how much
var _hand_k := [0.0, 0.0]
var _hand_at := [Vector3.ZERO, Vector3.ZERO]
var _hand_why := ["", ""]
var _dress := {}                              # a change under way
var _rag: BodyFall = null
var _own := ""                                # a move the body plays by itself (getting up)
var _own_t := 0.0
# drawing
var vp: SubViewport
var frame := Vector4(0, 0, 0.5, 0.5)
var cells := Vector4(0.5, 0.0, 0.0, 0.5)
var texel := 1.0 / 60.0                       # metres per art pixel
var _skel: Skeleton3D
var _cam: Camera3D
var _inst := {}                               # piece -> MeshInstance3D
var _going := {}                              # pieces coming off
var _cloth := {}
var cell := 192


func _ready() -> void:
	BodyData.ready_up()
	var ix: Dictionary = BodyData.ix
	for s in ["spine05", "spine04", "spine03", "spine02", "spine01"]:
		_sp.append(ix[s])
	for s in [".L", ".R"]:
		var l := []
		for b in ["upperleg01", "upperleg02", "lowerleg01", "lowerleg02", "foot", "toe2-1"]:
			l.append(ix[b + s])
		_leg.append(l)
		var a := []
		for b in ["clavicle", "upperarm01", "upperarm02", "lowerarm01", "lowerarm02", "wrist", "shoulder01"]:
			a.append(ix[b + s])
		_arm.append(a)
	for i in BodyData.n:
		_L.append(Quaternion.IDENTITY)
		_G.append(Quaternion.IDENTITY)
		_add.append(Quaternion.IDENTITY)
		_diff.append(Quaternion.IDENTITY)
		_last.append(Quaternion.IDENTITY)
	_P.resize(BodyData.n)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.size = Vector2i(cell * 2, cell * 2)
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.positional_shadow_atlas_size = 0
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED                # (aim() asks for each picture)
	vp.gui_disable_input = true
	vp.disable_3d = false
	add_child(vp)
	_skel = Skeleton3D.new()
	vp.add_child(_skel)
	for i in BodyData.n:
		_skel.add_bone(BodyData.names[i])
	for i in BodyData.n:
		_skel.set_bone_parent(i, BodyData.parent[i])
		_skel.set_bone_rest(i, Transform3D(Basis(BodyData.rest_q[i]), BodyData.rest_p[i]))
		_skel.set_bone_pose_position(i, BodyData.rest_p[i])
	for i in BodyData.STRIPS * 6:
		_skel.add_bone("loose%d" % i)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.near = 0.1
	_cam.far = 30.0
	vp.add_child(_cam)
	_cam.current = true


# ------------------------------------------------------------------------------------------------ clothes

## everything he has on, at once (no dressing)
func wear(list: Array) -> void:
	worn = list.duplicate()
	_dress = {}
	_refit()


## takes `pieces` on (and whatever sat in their slots off) while he goes on with what he is doing. Returns seconds
func change(list: Array) -> float:
	if not _dress.is_empty():
		wear(_dress["to"])
	var off := worn.filter(func(p): return not list.has(p))
	var on := list.filter(func(p): return not worn.has(p))
	if off.is_empty() and on.is_empty():
		return 0.0
	# in the order a person does it: what is over it comes off first, then on from the inside out
	var order := ["shirt", "legs", "full", "top", "neck", "gear", "over", "pack", "head"]
	var jobs := []
	var first := off.filter(func(p): return Wardrobe.SLOT[p] in ["head", "pack", "over", "gear", "neck"])
	if first.size() > 0 and (off.size() > first.size() or on.size() > 1):
		jobs.append({"slot": "gear" if first.any(func(p): return Wardrobe.SLOT[p] != "head") else "head", "off": first, "on": [], "s": 0.8})
		off = off.filter(func(p): return not first.has(p))
	for s in order:
		var a := off.filter(func(p): return Wardrobe.SLOT[p] == s)
		var b := on.filter(func(p): return Wardrobe.SLOT[p] == s)
		if not a.is_empty() or not b.is_empty():
			jobs.append({"slot": s, "off": a, "on": b, "s": float(Wardrobe.DON[s]) * (1.0 if not b.is_empty() else 0.6)})
	_dress = {"to": list.duplicate(), "jobs": jobs, "i": 0, "t": 0.0}
	var sum := 0.0
	for j in jobs:
		sum += j["s"]
	return sum


## one slot on the go: swap(&"top", "parka"), swap(&"over", "") takes it off
func swap(slot: String, piece: String) -> float:
	var l: Array = (_dress["to"] if not _dress.is_empty() else worn).filter(func(p): return Wardrobe.SLOT[p] != slot)
	if piece != "":
		l.append(piece)
	return change(l)


func dressing() -> bool:
	return not _dress.is_empty()


func _refit() -> void:
	var all: Array = Wardrobe.ALWAYS + worn
	for p in _inst.keys():
		if not all.has(p):
			_inst[p].queue_free()
			_inst.erase(p)
			_cloth.erase(p)
	for p in all:
		_hang(p)
	_cover(worn)


func _hang(p: String) -> MeshInstance3D:
	if _inst.has(p):
		return _inst[p]
	var mi := MeshInstance3D.new()
	mi.skin = BodyData.skin(p)
	var prev: ShaderMaterial = null
	for c in [3, 2, 1, 0]:
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("cell", c)
		m.next_pass = prev
		prev = m
	mi.material_override = prev
	mi.extra_cull_margin = 10.0
	_skel.add_child(mi)
	mi.skeleton = NodePath("..")
	_inst[p] = mi
	_shade_told = []
	for kind in BodyData.CHAINS:
		var s := BodyData.strips(p, kind)
		if not s.is_empty():
			_cloth[p] = BodyCloth.new(s, kind)
	return mi


const SHADER := preload("res://people/body/body.gdshader")


func _tell_piece(p: String, what: StringName, v: Variant) -> void:
	var m: ShaderMaterial = _inst[p].material_override
	while m != null:
		m.set_shader_parameter(what, v)
		m = m.next_pass


func _cover(on: Array) -> void:
	for p in _inst:
		var h := Wardrobe.hidden(p, on)
		_tell_piece(p, &"hide", h[0])
		_tell_piece(p, &"hide_top", h[1])
		_inst[p].set_meta("hide", h)
		_inst[p].mesh = BodyData.mesh(p, _plain, h[0], h[1])
		var t := Wardrobe.tint(p, on)
		_tell_piece(p, &"tint", Vector4(t.r, t.g, t.b, t.a))


func _tend_dress(dt: float) -> void:
	if _dress.is_empty():
		return
	var j: Dictionary = _dress["jobs"][_dress["i"]]
	if _dress["t"] == 0.0:
		for p in j["on"]:
			_hang(p)
		_cover(worn.filter(func(p): return not j["off"].has(p)))       # what is under shows while it is open
	_dress["t"] += dt / float(j["s"])
	var k := clampf(_dress["t"], 0.0, 1.0)
	# coats and hoods go on from the top down, trousers from the boots up
	var z := lerpf(-0.05, 1.10, smoothstep(0.1, 0.9, k)) if j["slot"] == "legs" else lerpf(2.0, 0.35, smoothstep(0.15, 0.9, k))
	var from_top: bool = j["slot"] != "legs"
	for p in j["on"]:
		_tell_piece(p, &"wipe", Vector2(z, 1.0 if from_top else 0.0))
	for p in j["off"]:
		if _inst.has(p):
			_tell_piece(p, &"wipe", Vector2(z, 0.0 if from_top else 1.0))
	if k >= 1.0:
		worn = worn.filter(func(p): return not j["off"].has(p)) + j["on"]
		for p in j["on"]:
			_tell_piece(p, &"wipe", Vector2(-1.0, 0.0))
		_refit()
		_dress["i"] += 1
		_dress["t"] = 0.0
		if _dress["i"] >= _dress["jobs"].size():
			worn = _dress["to"].duplicate()
			_dress = {}
			_refit()


# ------------------------------------------------------------------------------------------------ what hits him

## a push: `dv` metres a second given to the upper body, world. He rocks, steps, stumbles or falls by how hard it is
func shove(dv: Vector2, height := 1.3) -> void:
	if _rag != null:
		_rag.kick(Vector3(dv.x, 0.6, dv.y) * 0.8)
		return
	var fac := 1.0 - 0.35 * load_k + 0.5 * slick + 0.3 * tired
	_lean_v += dv * fac * clampf(height / 1.3, 0.3, 1.3)
	var l := _to_body(Vector3(dv.x, 0, dv.y))
	_spin_v += Vector3(l.z * 2.2, -l.x * 2.6, -l.x * 2.0) * clampf(height, 0.5, 1.6)
	_head_v += Vector3(-l.z * 3.0, l.x * 2.0, l.x * 3.0)
	if dv.length() * fac > 3.1:
		fall(Vector3(dv.x, 0.9, dv.y))


## something strikes one side of him (a shot, a stone, a fist): `at` -1 his right .. 1 his left
func struck(dv: Vector2, at := 0.0, height := 1.3) -> void:
	shove(dv, height)
	_spin_v.y += at * dv.length() * 5.0
	_flail = maxf(_flail, 0.5)


## a blast or an engine's wash from a point
func blast(from: Vector3, power: float) -> void:
	var d := _at - from
	var r := maxf(Vector2(d.x, d.z).length(), 0.3)
	shove(Vector2(d.x, d.z) / r * power / (1.0 + r * 0.35), 1.2)


## comes down on his feet at `v` m/s
func land(v: float) -> void:
	_crouch_v += v * 0.9
	if v > 7.5:
		fall(Vector3(_vel.x * 0.6, 0.0, _vel.z * 0.6))


func fall(v: Vector3) -> void:
	if _rag != null or _own != "":
		return
	_rag = BodyFall.new()
	_rag.start(self, v + Vector3(_vel.x, 0.0, _vel.z) * 0.8)
	down = true
	fell.emit()


func _to_body(v: Vector3) -> Vector3:
	return v.rotated(UP, -_yaw)


func _to_world(v: Vector3) -> Vector3:
	return v.rotated(UP, _yaw)


func height(x: float, z: float) -> float:
	return float(ground.call(x, z)) if ground.is_valid() else 0.0


# ------------------------------------------------------------------------------------------------ one frame

func step(dt: float, at: Vector3, facing: Vector2, mv: String, phase: float, speed: float) -> void:
	if dt <= 0.0:
		return
	# one of many moves every other frame, turn and turn about
	if plain and _rag == null and _dress.is_empty():
		_held += dt
		if (Engine.get_process_frames() + _turn_i) % 2 == 1:
			return
		dt = _held
	_held = 0.0
	_due = true
	dt = minf(dt, 0.07)
	_t += dt
	var v := (at - _was_at) / dt if _was_at != Vector3.ZERO else Vector3.ZERO
	if v.length() > 14.0:                     # put somewhere else
		v = Vector3.ZERO
		_lock = [false, false]
	_was_at = at
	var ov := _vel
	_vel = _vel.lerp(v, 1.0 - exp(-dt * 14.0))
	_acc = _acc.lerp((_vel - ov) / dt, 1.0 - exp(-dt * 7.0))
	_at = at
	_tend_dress(dt)
	if _rag != null:
		_fall_frame(dt)
		return
	if facing.length() > 0.01 and _own == "":
		_yaw = lerp_angle(_yaw, atan2(facing.x, facing.y), 1.0 - exp(-dt * 13.0))
	if _own != "":
		var m: Dictionary = BodyData.moves[_own]
		_own_t += dt * float(m["fps"]) / float(m["n"]) * lerpf(1.25, 0.75, tired)
		mv = _own
		phase = minf(_own_t, 0.9999)
		speed = 0.0
		if _own_t >= 1.0:
			_own = ""
			down = false
			up_again.emit()
	_sample(mv, phase)
	_settle(mv, dt)
	for i in _add.size():
		_add[i] = Quaternion.IDENTITY
	say = ""
	var lying := mv in LYING
	var on_feet := mv in GAITS or mv in STANDS or mv.begins_with("getup")
	_feet_k = move_toward(_feet_k, 1.0 if on_feet and not mv.begins_with("getup") else 0.0, dt * 5.0)
	_balance(dt, speed, lying or not on_feet)
	_weather(dt, speed, lying, mv)
	_body_state(dt, speed, mv)
	if lying:
		_lie_on_ground()
	_solve()
	_feet(dt, mv, speed)
	_hands(dt, mv, speed, lying or not on_feet)
	_show(dt)


## the drawn move at this moment
func _sample(mv: String, phase: float) -> void:
	if not BodyData.moves.has(mv):
		mv = "idle"
	var m: Dictionary = BodyData.moves[mv]
	var n := int(m["n"])
	var a0 := int(m["at"])
	var once := mv in MoveBook.ONCE or mv.begins_with("getup") or mv.begins_with("fall")
	var x := phase * (n - 1 if once else n)
	var i0 := int(x) % n
	var i1 := mini(i0 + 1, n - 1) if once else (i0 + 1) % n
	var f := x - floorf(x)
	var nb := BodyData.n
	var o0 := (a0 + i0) * nb
	var o1 := (a0 + i1) * nb
	var ps := BodyData.poses
	for b in nb:
		var p := ps[o0 + b]
		var q := ps[o1 + b]
		if p.dot(q) < 0.0:
			q = -q
		p = p.lerp(q, f)
		_L[b] = Quaternion(p.x, p.y, p.z, p.w).normalized()
	_root = BodyData.root_at[a0 + i0].lerp(BodyData.root_at[a0 + i1], f)
	if mv != _last_mv:
		if _last_mv != "":
			for b in nb:
				_diff[b] = _last[b] * (_L[b] as Quaternion).inverse()
			_diff_root = _last_root - _root
			_diff_k = 1.0
			_diff_s = 0.34 if mv.begins_with("getup") else (0.2 if mv in GAITS else 0.28)
		_last_mv = mv


## a change of move runs out of the last pose instead of jumping
func _settle(_mv: String, dt: float) -> void:
	if _diff_k > 0.0:
		_diff_k = maxf(0.0, _diff_k - dt / _diff_s)
		var k := smoothstep(0.0, 1.0, _diff_k)
		for b in _L.size():
			_L[b] = (Quaternion.IDENTITY.slerp(_diff[b], k) * (_L[b] as Quaternion)).normalized()
		_root += _diff_root * k
	for b in _L.size():
		_last[b] = _L[b]
	_last_root = _root


func _turn(b: int, axis: Vector3, a: float) -> void:
	if absf(a) > 0.0005:
		_add[b] = Quaternion(axis, a) * (_add[b] as Quaternion)


## bend the trunk (body space: + forward, + to his left, + twist to his left), spread over the five joints
func _bend(fwd: float, side: float, twist := 0.0) -> void:
	for i in 5:
		_turn(_sp[i], Vector3.RIGHT, fwd * 0.2)
		_turn(_sp[i], Vector3.BACK, -side * 0.2)
		_turn(_sp[i], UP, twist * 0.2)


func _nod(fwd: float, side := 0.0, twist := 0.0) -> void:
	for n in ["neck01", "neck03", "head"]:
		_turn(BodyData.ix[n], Vector3.RIGHT, fwd / 3.0)
		_turn(BodyData.ix[n], Vector3.BACK, -side / 3.0)
		_turn(BodyData.ix[n], UP, twist / 3.0)


## all joints from the turns in _L and the extra turns in _add
func _solve() -> void:
	var par := BodyData.parent
	var rp := BodyData.rest_p
	for b in _L.size():
		var p := par[b]
		if p < 0:
			_G[b] = (_add[b] as Quaternion) * (_L[b] as Quaternion)
			_P[b] = _root
		else:
			var g: Quaternion = _G[p]
			_P[b] = _P[p] + g * rp[b]
			var w: Quaternion = (_add[b] as Quaternion) * g * (_L[b] as Quaternion)
			_G[b] = w
			_L[b] = (g.inverse() * w).normalized()


func _balance(dt: float, speed: float, off: bool) -> void:
	# pushes, slips, a floor that moves, his own speeding up and turning
	var moving := clampf(speed / 1.4, 0.0, 1.0)
	var want := Vector2(_acc.x, _acc.z).limit_length(9.0) * (0.022 if moving > 0.1 else 0.012)
	_lean_v += Vector2(deck_v.x, deck_v.z) * -dt * 2.0
	if slick > 0.1 and not off:
		_lean_v += Vector2(sin(_t * 2.3 + _seed), cos(_t * 1.7 + _seed)) * slick * dt * (0.5 + 1.5 * moving)
	var k := lerpf(31.0, 20.0, clampf(slick + tired * 0.5, 0.0, 1.0))
	_lean_v += ((want - lean) * k - _lean_v * 5.4) * dt
	lean += _lean_v * dt
	if off:
		lean = lean.move_toward(Vector2.ZERO, dt)
	# too far over to stand there: the feet go after the weight
	var over := maxf(lean.length() - 0.13, 0.0)
	var dir := lean.normalized()
	drift = drift.move_toward(Vector2.ZERO, dt * lerpf(7.0, 1.6, slick))
	if over > 0.0 and not off:
		drift = drift.lerp(dir * clampf(over * 19.0, 0.0, 2.8), 1.0 - exp(-dt * 16.0))
	if lean.length() > 0.62 and not off:
		fall(Vector3(lean.x, 0.3, lean.y) * 2.5)
		return
	_flail = maxf(move_toward(_flail, 0.0, dt * 1.6), clampf((lean.length() - 0.08) * 4.0 + _lean_v.length() * 0.22 - 0.1, 0.0, 1.0) if not off else 0.0)
	var l := _to_body(Vector3(lean.x, 0, lean.y))
	_root += Vector3(l.x, 0, l.z) * 0.55
	_root.y -= lean.length() * 0.22
	_bend(l.z * 0.75, -l.x * 0.75)
	_nod(-l.z * 0.8, l.x * 0.9)
	# a knock travelling through him
	_spin_v += (-_spin * 120.0 - _spin_v * 11.0) * dt
	_spin += _spin_v * dt
	_head_v += (-_head * 150.0 - _head_v * 12.0) * dt
	_head += _head_v * dt
	var s := _spin.clampf(-0.7, 0.7)
	_bend(s.x, s.z, s.y)
	var h := _head.clampf(-0.6, 0.6)
	_nod(h.x, h.z, h.y)
	_crouch_v += (-_crouch * 90.0 - _crouch_v * 13.0) * dt
	_crouch = clampf(_crouch + _crouch_v * dt, -0.05, 0.42)
	_root.y -= _crouch
	_bend(_crouch * 1.3, 0.0)
	if _flail > 0.02:
		say = "balance"
		for i in 2:
			var sd := 1.0 if i == 0 else -1.0
			var wob := sin(_t * 11.0 + i * 2.0) * 0.35
			var tip := clampf(-l.x * sd * 4.0, -0.4, 1.0)
			_turn(_arm[i][1], Vector3.BACK, sd * _flail * (0.75 + wob + tip * 0.6))
			_turn(_arm[i][1], Vector3.RIGHT, _flail * (-l.z * 3.0 - 0.2 + wob * 0.5))
			_turn(_arm[i][3], Vector3.RIGHT, -_flail * 0.5)


func _weather(dt: float, speed: float, lying: bool, mv: String) -> void:
	# gusts come and go; he leans into them, more when he is light on his feet or his coat catches them
	var w2 := Vector2(wind.x, wind.z)
	var gust := 0.72 + 0.34 * sin(_t * 0.9 + _seed) + 0.2 * sin(_t * 2.7 + _seed * 2.0) + 0.12 * sin(_t * 6.1)
	var catch_k := 0.7 + 0.6 * Wardrobe.feel(worn, 0)
	_gust = _gust.lerp(w2 * gust * catch_k, 1.0 - exp(-dt * 4.0))
	var l := _to_body(Vector3(_gust.x, 0, _gust.y))
	var force := _gust.length()
	var drawn := 0.45 if mv in ["wind_walk", "wind_idle", "dust_walk"] else 1.0        # these already lean ahead
	if force > 2.0 and not lying:
		var a := clampf((force - 2.0) / 22.0, 0.0, 1.0)
		var d := l.normalized()
		var into := Vector3(-d.x * a * 0.16, 0, -d.z * a * 0.16 * drawn)
		_root += into * 0.6
		_root.y -= a * 0.05
		_bend(-d.z * a * 0.55 * drawn, d.x * a * 0.42)
		_nod(a * 0.35 * maxf(-d.z, 0.0), d.x * a * 0.2, -d.x * a * 0.5)
		_flail = maxf(_flail, (a - 0.72) * 1.4)
		if a > 0.15:
			say = "wind"
	# rain and hail: shoulders up, chin down
	var wet := rain * (1.0 - 0.75 * Wardrobe.feel(worn, 2))
	var chill := clampf(cold * (1.0 - 0.8 * Wardrobe.feel(worn, 1)) + wet * 0.25, 0.0, 1.0)
	var hunch := clampf(wet * 0.8 + chill * 0.9, 0.0, 1.0)
	if hunch > 0.02:
		_bend(0.20 * hunch, 0.0)
		_nod(0.28 * hunch)
		for i in 2:
			_turn(_arm[i][0], Vector3.BACK, (1.0 if i == 0 else -1.0) * 0.22 * hunch)
		if say == "":
			say = "cold" if chill > wet else "rain"
	_shiver = move_toward(_shiver, smoothstep(0.35, 0.9, chill) * (1.0 - 0.6 * clampf(speed / 2.0, 0.0, 1.0)), dt * 0.7)
	if _shiver > 0.02:
		var bur := 0.5 + 0.5 * sin(_t * 1.3 + _seed) * sin(_t * 0.37)
		var q := _shiver * (0.35 + 0.65 * bur) * 0.050
		_bend(sin(_t * 47.0) * q, sin(_t * 53.0) * q * 0.8)
		_nod(sin(_t * 59.0) * q, sin(_t * 43.0) * q)
	if heat > 0.3 and speed < 0.3:
		_bend(0.10 * heat, 0.0)


func _body_state(dt: float, speed: float, mv: String) -> void:
	# weight on his back or in his arms: bent knees, trunk forward, a heavier sway
	if load_k > 0.02:
		_root.y -= 0.035 * load_k
		_bend(0.22 * load_k, sin(_t * 1.1) * 0.02 * load_k)
		_nod(-0.14 * load_k)
	var b := sin(_t * lerpf(1.5, 4.2, tired)) * lerpf(0.5, 1.6, tired)
	for p in _inst:
		_tell_piece(p, &"breath", Vector2(0.004, 0.002) * b)
	if tired > 0.05:
		_bend(0.14 * tired + b * 0.012, 0.0)
		_nod(0.10 * tired - b * 0.02)
	_turn(_arm[0][0], Vector3.BACK, b * 0.010)
	_turn(_arm[1][0], Vector3.BACK, -b * 0.010)
	if float(hurt.get("belly", 0.0)) > 0.1:
		_bend(0.25 * float(hurt["belly"]), 0.0)
	var hl := float(hurt.get("leg.L", 0.0)) - float(hurt.get("leg.R", 0.0))
	if absf(hl) > 0.05 and mv != "limp" and mv in GAITS:         # his weight stays off the bad leg
		var on := 1.0 - clampf((_P[_leg[0 if hl > 0.0 else 1][4]].y - ANKLE) / 0.08, 0.0, 1.0) if _P[0] != Vector3.ZERO else 0.0
		_root.y -= 0.04 * absf(hl) * on
		_bend(0.06, hl * -0.18 * on)
	elif absf(hl) > 0.05:
		_root.x += -signf(hl) * 0.05 * absf(hl)
		_bend(0.0, -hl * 0.08)
	# a glance at something: eyes first go with the head, the chest follows a little
	if look_at != Vector3.INF and not down:
		var d := _to_body(look_at - (_at + Vector3(0, 1.6, 0)))
		var yw := atan2(d.x, d.z)
		if absf(yw) < 1.9:
			yw = clampf(yw, -1.1, 1.1)
			_look.x = lerpf(_look.x, yw, 1.0 - exp(-dt * 6.0))
			_look.y = lerpf(_look.y, clampf(-atan2(d.y, Vector2(d.x, d.z).length()), -0.4, 0.5), 1.0 - exp(-dt * 6.0))
		else:
			_look = _look.lerp(Vector2.ZERO, 1.0 - exp(-dt * 4.0))
	else:
		_look = _look.lerp(Vector2.ZERO, 1.0 - exp(-dt * 4.0))
	_nod(_look.y, 0.0, _look.x * 0.75)
	_bend(0.0, 0.0, _look.x * 0.25)


var _look := Vector2.ZERO


## belly or back on a slope: the whole body lies along it
func _lie_on_ground() -> void:
	var f := _to_world(Vector3(0, 0, 0.7))
	var s := _to_world(Vector3(0.3, 0, 0))
	var hf := (height(_at.x + f.x, _at.z + f.z) - height(_at.x - f.x, _at.z - f.z)) / 1.4
	var hs := (height(_at.x + s.x, _at.z + s.z) - height(_at.x - s.x, _at.z - s.z)) / 0.6
	var q := Quaternion(Vector3.RIGHT, -atan(clampf(hf, -1.0, 1.0))) * Quaternion(Vector3.BACK, atan(clampf(hs, -0.6, 0.6)))
	_add[R_] = q * (_add[R_] as Quaternion)
	_root = q * _root


# ------------------------------------------------------------------------------------------------ feet

func _feet(dt: float, mv: String, speed: float) -> void:
	foot_hit = 0
	if _feet_k < 0.01:
		_lock = [false, false]
		_drop = lerpf(_drop, 0.0, 1.0 - exp(-dt * 8.0))
		return
	var gait := mv in GAITS and speed > 0.12
	var kneeling := mv == "kneel" or mv == "work"
	var hv := Vector3(_vel.x, 0, _vel.z)
	var tgt := [Vector3.ZERO, Vector3.ZERO]
	var low := 0.0
	var give := minf(soft, 0.45)
	for i in 2:
		var leg: Array = _leg[i]
		var p: Vector3 = _P[leg[4]]
		var toe: Vector3 = _P[leg[5]]
		var lift := minf(p.y - ANKLE, toe.y - 0.02) + _pelvis_extra()
		var on := clampf(1.0 - (lift - 0.012) / 0.045, 0.0, 1.0)
		if not gait:
			on = 1.0 if lift < 0.16 else 0.0
		# on steps and steep banks the strides get shorter
		var w := _at + _to_world(Vector3(p.x, 0, p.z * (1.0 - clampf(absf(_foot_y[i]) - 0.06, 0.0, 0.35) * 1.8)))
		if kneeling:
			on = 0.0
		# planted: it stays where it landed while the body goes on over it
		if _stepk[i] >= 0.0:
			_stepk[i] += dt / 0.20
			var goal := w + hv * 0.07 + Vector3(drift.x, 0, drift.y) * 0.10
			var k := smoothstep(0.0, 1.0, minf(_stepk[i], 1.0))
			var q: Vector3 = (_step_from[i] as Vector3).lerp(goal, k)
			lift = maxf(lift, sin(k * PI) * (0.10 + give * 0.5))
			w = Vector3(q.x, 0, q.z)
			if _stepk[i] >= 1.0:
				_stepk[i] = -1.0
				_lock[i] = true
				_lock_at[i] = w
				_tap(i, w)
		elif on > 0.5:
			if not _lock[i]:
				_lock[i] = true
				_lock_at[i] = w + _slip_off[i]
				if gait:
					_tap(i, w)
			if slick > 0.2:
				_lock_at[i] = (_lock_at[i] as Vector3).lerp(w, 1.0 - exp(-dt * 3.0 * slick))
			var off: Vector3 = (_lock_at[i] as Vector3) - w
			off.y = 0.0
			if gait:
				if off.length() > 0.17:
					off = off.limit_length(0.17)
					_lock_at[i] = w + off
			elif off.length() > 0.19 and _stepk[1 - i] < 0.0:
				_stepk[i] = 0.0
				_step_from[i] = w + off
			_slip_off[i] = off
			w += off
		else:
			_lock[i] = false
			_slip_off[i] = (_slip_off[i] as Vector3) * exp(-dt * 11.0)
			w += _slip_off[i]
		# the ground there; a foot in the air clears what it is about to pass
		var h := height(w.x, w.z) - _at.y
		if lift > 0.02 and hv.length() > 0.3:
			var ah := w + hv.normalized() * 0.11
			h = maxf(h, height(ah.x, ah.z) - _at.y)
			lift *= 1.0 - 0.6 * clampf(h * 4.0, 0.0, 1.0)         # (the step already lifts it)
			if give > 0.03:                          # out of the snow and over it, not through it
				lift += give * 0.75 * smoothstep(0.02, 0.10, lift)
		h = clampf(h, -0.55, 0.60)
		var fast := 26.0 if h > _foot_y[i] else 15.0
		_foot_y[i] = lerpf(_foot_y[i], h, 1.0 - exp(-dt * fast))
		# the sole lies on it
		var f := _to_world(_flat(_G[leg[4]] * Vector3.UP)) * 0.12
		var sd := Vector3(f.z, 0, -f.x) * 0.45
		var hf := height(w.x + f.x, w.z + f.z) - height(w.x - f.x * 0.7, w.z - f.z * 0.7)
		var hs := height(w.x + sd.x, w.z + sd.z) - height(w.x - sd.x, w.z - sd.z)
		var n := Vector3.UP
		if absf(hf) < 0.15 and absf(hs) < 0.10:       # (an edge: the foot stays level on it)
			n = (Vector3.UP - f.normalized() * (hf / 0.204) - sd.normalized() * (hs / 0.108)).normalized()
		_foot_n[i] = (_foot_n[i] as Vector3).lerp(n if on > 0.3 or _stepk[i] >= 0.0 else Vector3.UP, 1.0 - exp(-dt * 14.0)).normalized()
		var b := _to_body(w - _at)
		tgt[i] = Vector3(b.x, maxf(p.y, lift + ANKLE if _stepk[i] >= 0.0 else p.y) + _foot_y[i] + (lift - minf(p.y - ANKLE, toe.y - 0.02) if give > 0.03 and gait else 0.0), b.z)
		low = minf(low, _foot_y[i] * (on if gait else 1.0))
	# the lower foot decides how far the hips come down; on the way up they rise with the body
	var need := low
	for i in 2:
		var hip: Vector3 = _P[_leg[i][0]]
		var far := Vector2(tgt[i].x - hip.x, tgt[i].z - hip.z).length()
		var reach := sqrt(maxf(0.90 * 0.90 - far * far, 0.04))      # his leg is 0.90 m, hip to ankle
		need = minf(need, (tgt[i] as Vector3).y + reach - hip.y)
	_drop = lerpf(_drop, clampf(need, -0.55, 0.0), 1.0 - exp(-dt * 13.0))
	var dy := _drop * _feet_k
	if absf(dy) > 0.0005:
		_root.y += dy
		for b in _P.size():
			_P[b].y += dy
	for i in 2:
		var leg: Array = _leg[i]
		var t: Vector3 = (_P[leg[4]] as Vector3).lerp(tgt[i], _feet_k)
		var nn := _to_body(_foot_n[i])
		var tilt := Quaternion(Vector3.UP, nn) if nn.y < 0.9999 else Quaternion.IDENTITY
		_reach(leg, t, _G[leg[2]] * Vector3(0, 0, 1), Quaternion.IDENTITY.slerp(tilt, _feet_k))
		_was_c[i] = 1.0 if _lock[i] else 0.0


func _pelvis_extra() -> float:
	return _crouch + lean.length() * 0.22 + 0.035 * load_k          # how far the hips were let down before the feet are asked


func _tap(i: int, w: Vector3) -> void:
	foot_hit = 1 if i == 0 else -1
	foot_at = Vector3(w.x, height(w.x, w.z), w.z)


func _flat(v: Vector3) -> Vector3:
	v.y = 0.0
	return v.normalized() if v.length() > 0.01 else Vector3.BACK


## two bones to a point: hip-knee-ankle or shoulder-elbow-wrist. `pole` = the way the joint bends if it is straight now
func _reach(c: Array, t: Vector3, pole: Vector3, end_turn: Quaternion) -> void:
	var a := _P[c[0]]
	var k := _P[c[2]]
	var e := _P[c[4]]
	var l1 := (k - a).length()
	var l2 := (e - k).length()
	var to := t - a
	var d := clampf(to.length(), absf(l1 - l2) + 0.02, (l1 + l2) * 0.998)
	var dir := to.normalized()
	var old := (e - a).normalized()
	var bend := (k - a) - old * (k - a).dot(old)
	if bend.length() < 0.012:
		bend = pole - old * pole.dot(old)
	bend = (Quaternion(old, dir) * bend.normalized()) if old.dot(dir) > -0.999 else bend.normalized()
	bend = (bend - dir * bend.dot(dir)).normalized()
	var x := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var h := sqrt(maxf(l1 * l1 - x * x, 0.0))
	_set_limb(c, a, a + dir * x + bend * h, a + dir * d, end_turn)


func _set_limb(c: Array, a: Vector3, nk: Vector3, ne: Vector3, end_turn: Quaternion) -> void:
	var r1 := _arc(_P[c[2]] - _P[c[0]], nk - a)
	var r2 := _arc(_P[c[4]] - _P[c[2]], ne - nk)
	var g0: Quaternion = _G[BodyData.parent[c[0]]]
	_G[c[0]] = (r1 * (_G[c[0]] as Quaternion)).normalized()
	_G[c[1]] = (r1 * (_G[c[1]] as Quaternion)).normalized()
	_G[c[2]] = (r2 * (_G[c[2]] as Quaternion)).normalized()
	_G[c[3]] = (r2 * (_G[c[3]] as Quaternion)).normalized()
	_G[c[4]] = (end_turn * (_G[c[4]] as Quaternion)).normalized()
	_P[c[1]] = a + r1 * (_P[c[1]] - _P[c[0]])
	_P[c[3]] = nk + r2 * (_P[c[3]] - _P[c[2]])
	_P[c[0]] = a
	_P[c[2]] = nk
	_P[c[4]] = ne
	_L[c[0]] = (g0.inverse() * (_G[c[0]] as Quaternion)).normalized()
	for i in range(1, 5):
		_L[c[i]] = ((_G[c[i - 1]] as Quaternion).inverse() * (_G[c[i]] as Quaternion)).normalized()


func _arc(a: Vector3, b: Vector3) -> Quaternion:
	a = a.normalized()
	b = b.normalized()
	if a.dot(b) > 0.99999:
		return Quaternion.IDENTITY
	if a.dot(b) < -0.9999:
		return Quaternion(Vector3.UP if absf(a.y) < 0.9 else Vector3.RIGHT, PI)
	return Quaternion(a, b)


# ------------------------------------------------------------------------------------------------ hands

func _hands(dt: float, mv: String, speed: float, off: bool) -> void:
	var want := ["", ""]
	var at := [Vector3.ZERO, Vector3.ZERO]
	var chest := _P[_sp[3]]
	var head := _P[BodyData.ix["head"]]
	var face: Vector3 = _G[BodyData.ix["head"]] * Vector3(0, 0, 1)
	if not off and not mv.begins_with("carry"):
		# a wall within reach: a hand goes out to it when he stands close, sidles past or is thrown at it
		if near.is_valid():
			var l: Array = near.call(Vector2(_at.x, _at.z), 0.75)
			var left := 9.0
			var right := 9.0
			for o in l:
				var q: Vector2 = o[0]
				if float(o[1]) < 0.75:
					continue
				var b := _to_body(Vector3(q.x - _at.x, 0, q.y - _at.z))
				var dd := b.length()
				if b.x > 0.1:
					left = minf(left, dd)
				if b.x < -0.1:
					right = minf(right, dd)
				var i := 0 if b.x >= 0.0 else 1
				var thrown := lean.dot(Vector2(q.x - _at.x, q.y - _at.z)) > 0.02
				if dd < 0.62 and (speed < 1.9 or thrown) and want[i] == "" and b.z > -0.30:
					want[i] = "wall"
					var hh := clampf(minf(1.18, float(o[1]) + 0.02), 0.8, 1.3)
					var fw := _to_body(Vector3(_vel.x, 0, _vel.z)) * 0.08
					at[i] = Vector3(b.x, hh, b.z + 0.16) + fw - Vector3(b.x, 0, b.z).normalized() * (0.05 if float(o[1]) > 1.2 else -0.06)
			# a gap hardly wider than his shoulders: he turns side on
			var tight := 1.0 if left < 0.40 and right < 0.40 else 0.0
			_squeeze = move_toward(_squeeze, tight, dt * 4.0)
			if tight > 0.5:
				say = "squeeze"
		else:
			_squeeze = move_toward(_squeeze, 0.0, dt * 4.0)
		# sand in his eyes, or a gale head on: an arm before the face
		var l2 := _to_body(wind)
		var head_on := clampf(-l2.normalized().z + 0.35, 0.0, 1.0) if wind.length() > 2.0 else 0.0
		var goggles := 0.3 if worn.has("goggles") or worn.has("helmet") else 1.0
		if maxf(sand * goggles, clampf((wind.length() - 16.0) / 10.0, 0.0, 1.0)) * head_on > 0.25 and not (mv == "dust_walk"):
			var i := 0 if l2.x < 0.0 else 1
			if want[i] == "" or want[i] == "wall":
				want[i] = "shield"
				at[i] = head + Vector3((0.05 if i == 0 else -0.05), 0.10, 0) + Vector3(-l2.normalized().x, 0, maxf(-l2.normalized().z, 0.5)).normalized() * 0.24
		# freezing and standing still: arms round himself
		if _shiver > 0.35 and speed < 0.25:
			for i in 2:
				if want[i] == "":
					want[i] = "hug"
					var s := 1.0 if i == 0 else -1.0
					at[i] = chest + Vector3(-0.10 * s, -0.03 + 0.045 * s + sin(_t * 5.0) * 0.02, 0.19 + 0.02 * s)
		if float(hurt.get("belly", 0.0)) > 0.3 and want[1] == "":
			want[1] = "hold"
			at[1] = _P[_sp[1]] + (_G[_sp[1]] as Quaternion) * Vector3(0.02, 0.04, 0.17)
		if float(hurt.get("arm.L", 0.0)) > 0.3:
			want[0] = "sling"
			at[0] = chest + Vector3(-0.02, -0.10, 0.22)
			if want[1] == "":
				want[1] = "hold"
				at[1] = _P[_arm[0][3]] + Vector3(-0.04, 0.0, 0.08)
	# dressing: the hands follow the piece
	if not _dress.is_empty():
		var j: Dictionary = _dress["jobs"][_dress["i"]]
		var k := clampf(_dress["t"], 0.0, 1.0)
		var w := sin(clampf(k * 1.02, 0.0, 1.0) * PI)
		for i in 2:
			var s := 1.0 if i == 0 else -1.0
			want[i] = "dress"
			match j["slot"]:
				"head": at[i] = head + Vector3(0.13 * s, lerpf(0.26, 0.02, k), 0.03)
				"neck": at[i] = chest + Vector3(0.10 * s * cos(k * 9.0), 0.20, 0.17)
				"legs": at[i] = Vector3(0.20 * s, lerpf(0.55, 0.98, k), 0.16)
				"pack": at[i] = chest + Vector3(0.14 * s, lerpf(0.02, 0.14, w), lerpf(-0.12, 0.17, k))
				_:
					# one arm in, the other, then both close the front
					var turn_ := k * 3.0 - (0.0 if i == 0 else 0.55)
					if turn_ < 1.0:
						at[i] = chest + Vector3(0.38 * s, 0.10 + 0.16 * sin(clampf(turn_, 0.0, 1.0) * PI), -0.10 + 0.3 * clampf(turn_, 0.0, 1.0))
					else:
						at[i] = chest + Vector3(0.05 * s, lerpf(-0.22, 0.10, clampf((k - 0.6) / 0.4, 0.0, 1.0)), 0.21)
			if j["slot"] == "legs":
				_root.y -= 0.0
		say = "dressing"
	for i in 2:
		if want[i] != "" and want[i] != _hand_why[i] and _hand_k[i] < 0.05:
			_hand_at[i] = at[i]
		if want[i] != "":
			_hand_why[i] = want[i]
			_hand_at[i] = (_hand_at[i] as Vector3).lerp(at[i], 1.0 - exp(-dt * 16.0))
			if say == "" or say == "wind":
				say = want[i]
		_hand_k[i] = move_toward(_hand_k[i], 1.0 if want[i] != "" else 0.0, dt * (7.0 if want[i] == "wall" else 4.5))
		var k: float = smoothstep(0.0, 1.0, _hand_k[i])
		if k > 0.01:
			var c: Array = [_arm[i][1], _arm[i][2], _arm[i][3], _arm[i][4], _arm[i][5]]
			var t := (_P[c[4]] as Vector3).lerp(_hand_at[i], k)
			var s := 1.0 if i == 0 else -1.0
			_reach_arm(c, t, Vector3(0.45 * s, -1.0, 0.25) if _hand_why[i] in ["hug", "hold", "sling"] else Vector3(0.55 * s, -1.0, -0.35), k)
	# side on through the gap: shoulders turn, legs follow less
	if _squeeze > 0.01:
		_side_on(_squeeze)
	if face.y < -2.0:
		pass


## the arm with its elbow kept down and out, whatever it did before
func _reach_arm(c: Array, t: Vector3, pole: Vector3, k: float) -> void:
	var a := _P[c[0]]
	var l1 := (_P[c[2]] - a).length()
	var l2 := (_P[c[4]] - _P[c[2]]).length()
	var to := t - a
	var d := clampf(to.length(), 0.12, (l1 + l2) * 0.985)
	var dir := to.normalized()
	var was := (_P[c[2]] - a).normalized()
	var p := was.lerp(pole.normalized(), k)
	p = (p - dir * p.dot(dir)).normalized()
	var x := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var h := sqrt(maxf(l1 * l1 - x * x, 0.0))
	_set_limb(c, a, a + dir * x + p * h, a + dir * d, _arc(_P[c[4]] - _P[c[2]], (a + dir * d) - (a + dir * x + p * h)))


func _side_on(k: float) -> void:
	var q := Quaternion(UP, 0.95 * k)
	var g: Quaternion = _G[R_]
	_L[R_] = (q * (_L[R_] as Quaternion)).normalized()
	_G[R_] = q * g
	_root = Vector3((q * _root).x, _root.y, (q * _root).z)


# ------------------------------------------------------------------------------------------------ falling

func _fall_frame(dt: float) -> void:
	say = "fall"
	_rag.step(dt)
	_rag.pose(self)
	_show(dt)
	if _rag.still > 0.55:
		# up again the way he lies: face down over the knees, on his back by sitting up
		var up: String = "getup_back" if _rag.on_back() else "getup_fwd"
		if not BodyData.moves.has(up):
			up = "getup"
		var hips: Vector3 = _at + _to_world(_P[R_])
		var neck: Vector3 = _at + _to_world(_P[BodyData.ix["neck01"]])
		var old := []
		for b in _G:
			old.append(Quaternion(UP, _yaw) * (b as Quaternion))
		_sample(up, 0.0)
		for i in _add.size():
			_add[i] = Quaternion.IDENTITY
		_solve()
		var ld := _P[BodyData.ix["neck01"]] - _P[R_]
		var wd := neck - hips
		_yaw = atan2(wd.x, wd.z) - atan2(ld.x, ld.z)
		var off := hips - _to_world(_P[R_])
		carried = Vector3(off.x - _at.x, 0.0, off.z - _at.z)
		_at += carried
		_was_at = _at
		# the pose he lies in, told in the new frame, runs out into the drawn getting up
		var inv := Quaternion(UP, -_yaw)
		for b in _L.size():
			var p := BodyData.parent[b]
			var l: Quaternion = inv * (old[b] as Quaternion) if p < 0 else (old[p] as Quaternion).inverse() * (old[b] as Quaternion)
			_last[b] = l.normalized()
			_diff[b] = _last[b] * (_L[b] as Quaternion).inverse()
		_diff_root = Vector3(0, hips.y - _at.y - _root.y, 0)
		_diff_k = 1.0
		_diff_s = 0.45
		_last_mv = up
		_rag = null
		_own = up
		_own_t = 0.0
		lean = Vector2.ZERO
		_lean_v = Vector2.ZERO
		_spin = Vector3.ZERO
		_spin_v = Vector3.ZERO
		_head = Vector3.ZERO
		_head_v = Vector3.ZERO
		drift = Vector2.ZERO
		_drop = 0.0
		_lock = [false, false]


var carried := Vector3.ZERO                   # how far a fall took him: the game moves him there once, then clears it


# ------------------------------------------------------------------------------------------------ drawing

func _show(dt: float) -> void:
	_skel.transform = Transform3D(Basis(UP, _yaw), Vector3.ZERO)
	_skel.set_bone_pose_position(0, _root)
	for b in _L.size():
		_skel.set_bone_pose_rotation(b, _L[b])
	for p in _cloth:
		var c: BodyCloth = _cloth[p]
		c.step(dt, self)
		var o := BodyData.n + int(BodyData.CHAINS[c.kind])
		for i in BodyData.STRIPS * 3:
			_skel.set_bone_pose_position(o + i, c.out_p[i])
			_skel.set_bone_pose_rotation(o + i, c.out_q[i])


## joint in the world
func joint(n: String) -> Vector3:
	return _at + _to_world(_P[BodyData.ix[n]])


## points the little camera like the game's, its pixels on the game's own pixel grid. Returns where the middle of the
## picture sits from his feet, along the camera's right and up
func aim(cam_basis: Basis, foot: Vector3, metres_per_pixel: float, half_x := 0.0, half_y := 0.0) -> Vector2:
	texel = metres_per_pixel
	var pl := plain or texel > 1.0 / 42.0
	if pl != _plain:
		_plain = pl
		for p in _inst:
			var h: Array = _inst[p].get_meta("hide", [0, 0.0])
			_inst[p].mesh = BodyData.mesh(p, pl, h[0], h[1])
	var want := 160 if texel > 1.0 / 52.0 else (224 if texel > 1.0 / 74.0 else 320)
	if want != cell:
		cell = want
		vp.size = Vector2i(cell * 2, cell * 2)
	var fx := foot.dot(cam_basis.x) / texel
	var fy := foot.dot(cam_basis.y) / texel
	var ox := roundf(fx - half_x) + half_x - fx
	var oy := roundf(fy - half_y) + half_y - fy + floorf(cell * 0.20)
	# lying, he may reach further than the picture: its middle goes with his hips
	var hip := _to_world(_P[R_]) + _at - foot
	var far := clampf((0.75 - _P[R_].y) * 2.5, 0.0, 1.0) if down or _feet_k < 0.5 else 0.0
	mid = (Vector2(hip.dot(cam_basis.x) / texel, hip.dot(cam_basis.y) / texel - floorf(cell * 0.20)) * far).round()
	under = Vector3(hip.x, 0, hip.z) * far
	if far > 0.0:
		under.y = height(foot.x + under.x, foot.z + under.z) - foot.y
		var to := Vector3(cam_basis.z.x, 0, cam_basis.z.z).normalized()
		for n in ["head", "wrist.L", "wrist.R", "foot.L", "foot.R", "root"]:
			if BodyData.ix.has(n):
				front = maxf(front, (_to_world(_P[BodyData.ix[n]]) + _at - foot).dot(to) + 0.25)
		front *= 0.82 * far
	ox += mid.x
	oy += mid.y
	if not _due:
		return Vector2(ox, oy) * texel
	_due = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_cam.size = cell * texel
	_cam.transform = Transform3D(cam_basis, cam_basis.x * (ox * texel) + cam_basis.y * (oy * texel) + cam_basis.z * 12.0)
	return Vector2(ox, oy) * texel


var _held := 0.0
var _due := false
var _turn_i := randi() % 2
var plain := false                            # one of many: the lighter make of everything is enough
var _plain := false
var mid := Vector2.ZERO                       # art pixels the picture is moved off his feet


var under := Vector3.ZERO                     # from his feet to the ground under his hips, lying: his shadow starts there
var front := 0.0                              # metres he lies nearer to the camera than his feet: the picture comes that much forward


## the light he stands in, as CaptainSprite lays its shadow card: `right` across it, `run` along the ground per metre of
## picture height. The fourth quarter of the picture is then his true shadow, also lying down or half way through a fall
func shade(right: Vector3, run: Vector3, cos_e: float) -> void:
	var half := cell * texel * 0.5
	var rl := maxf(Vector2(run.x, run.z).length(), 0.25)
	var rh := Vector3(run.x, 0, run.z).normalized()
	var u := Vector4(right.x, 0.0, right.z, 1.0 / half)
	var v := Vector4(rh.x / rl, cos_e, rh.z / rl, cell * texel * 0.20)
	if not _shade_told.is_empty() and u.is_equal_approx(_shade_told[0]) and v.is_equal_approx(_shade_told[1]) and under.is_equal_approx(_shade_told[2]):
		return
	_shade_told = [u, v, under]
	for p in _inst:
		var m: ShaderMaterial = _inst[p].material_override
		while m.next_pass != null:
			m = m.next_pass
		m.set_shader_parameter("su", u)
		m.set_shader_parameter("sv", v)
		m.set_shader_parameter("so", under)


var _shade_told := []


func shade_sheet() -> Dictionary:
	return {"cw": cell, "ch": cell, "ax": cell * 0.5, "ay": cell * 0.70, "n": 1, "pxm": 1.0 / texel, "fps": 12}


func picture() -> ViewportTexture:
	return vp.get_texture()


## the sheet facts CaptainSprite works with
func sheet() -> Dictionary:
	return {"cw": cell, "ch": cell, "ax": cell * 0.5 - mid.x, "ay": cell * 0.70 + mid.y, "n": 1, "pxm": 1.0 / texel, "fps": 12}
