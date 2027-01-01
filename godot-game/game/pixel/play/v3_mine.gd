class_name V3Mine
extends Node
## Cutting one rock (Grigor 2027-01-01, the mock-up he tried: "I like it ... implement it after that into the game"):
## the left thumb steers the beam along the seam, the right thumb holds the power in the sweet spot, which wanders. Off the
## seam the beam cracks the rock; too much of that and it blows up and hurts whoever is near (small rocks sooner, big ones
## harder). By hand it is one piece a cut; the rover's laser takes up to ten. The rover never moves for it: her turret
## turns, its neck rises, an arm unfolds and the lens opens.
## Lengths on the screen are in phone points, as in the mock-up; a spot on the rock is u, v (0..1 across its picture, v from
## the top). What is drawn in the land is V3MineFx, what lies on the glass V3MineView.

const N := 60                                      # steps along a seam
const JR := 56.0                                   # the joystick's reach
const AS := [0.5, 0.5, 0.3, 0.15]                  # how far the beam leans to the seam, by grade
const PL := [2.0, 2.0, 1.0, 0.5]
const TS := [20.0, 23.0, 19.0, 16.0]               # off the seam from here (points)
const SH := [0.17, 0.17, 0.14, 0.11]               # half the sweet spot, as good rock has it
const DR := [0.0, 0.1, 0.13, 0.16]                 # how fast it wanders
const LV := [0.0, 64.0, 58.0, 52.0]                # the rover's laser, points a second
const CLEAN := 0.72
const VY := 0.46                                   # the rock's middle, from the top of the screen
## where the scrap hangs together, on each wreck piece's own picture
const JOINTS := {"wreck_pod": [[0.24, 0.52], [0.52, 0.42], [0.76, 0.56]], "wreck_wing": [[0.36, 0.36], [0.52, 0.56], [0.62, 0.74]],
	"wreck_cargo": [[0.28, 0.48], [0.52, 0.44], [0.74, 0.56]], "wreck_plates": [[0.28, 0.5], [0.52, 0.5], [0.74, 0.6]], "wreck_tank": [[0.28, 0.42], [0.5, 0.52], [0.72, 0.6]]}

var main: Node3D
var play: Node
var fx: MeshInstance3D
var view: V3MineView

var on := false
var d := {}                          # the rock (V3Ore's)
var by_rover := false
var phase := ""                      # walk, park, out, cut, stow
var t := 0.0
var _t0 := 0.0
var _rng := RandomNumberGenerator.new()

# the cut
var seam: Array = []                 # N + 1 spots on the rock
var at_i := 0                        # how far along
var cur := Vector2.ZERO              # the beam's spot
var moving := 0.0                    # how hard the stick is pushed, 0..1
var off_line := false
var sliding := false                 # let go off the seam: going back to it, burning all the way
var bad_cuts := 0
var got := 0.0                       # how well this piece is going, 0..1
var power := 0.12                    # his slider
var spot := 0.55                     # the sweet spot's middle
var sweet := 0.0                     # 1 in its middle, 0 outside
var burning := false
var wait := 0.0                      # > 0: the next seam is not there yet
var over := 0.0                      # > 0: the last piece is done, soon the end
var flash := -9.0                    # when a piece last came off
var _spot_to := 0.55
var _spot_t := 0.0
var _wander = null
var _grace := 0.0
var _first := true
var _flip := false
var _crack := 0.0
var _line = null
var _full := false
var shake := 0.0
var joints: Array = []

# the thumbs (the view fills these in)
var stick := Vector2.ZERO            # -1..1, y down the screen

# the rover's arm
var arm := 0.0                       # 0 folded in the turret .. 1 out
var muzzle := Vector3.ZERO           # the beam's start, in the world
var heat := 0.0
var _tool := ""

var msg := ""
var msg_t := 0.0
var _mix := 0.0
var _size := 14.0
var _mine_view := false
var _side := 1.0
var _stuck := 0.0
var _last := Vector3.ZERO
var _thrown := []                    # [[what has a position, velocity, seconds left]]


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	name = "Mine"
	process_priority = 5                 # after the rig: the shake goes on top of its camera
	_rng.randomize()
	fx = preload("res://pixel/play/v3_mine_fx.gd").new()
	add_child(fx)
	fx.setup(m)
	fx.mine = self
	view = V3MineView.new(self)


# ------------------------------------------------------------------ the rock's picture in the world
func _axes() -> Basis:
	return main.rig.camera.global_basis


func wh() -> Vector2:
	var p: Dictionary = main.pieces.piece(d["piece"])
	return Vector2(p["rect"][2], p["rect"][3]) * float(p["m_per_px"])


## a spot of the picture, in the world
func P(uv: Vector2) -> Vector3:
	var p: Dictionary = main.pieces.piece(d["piece"])
	var k: float = p["m_per_px"]
	var b := _axes()
	var x := uv.x * float(p["rect"][2]) - float(p["anchor"][0])
	if d.get("flip", false):
		x = (1.0 - uv.x) * float(p["rect"][2]) - float(p["anchor"][0])
		x = -x
	return play.ore.pos3(d) + b.x * (x * k) + b.y * ((float(p["anchor"][1]) - uv.y * float(p["rect"][3])) * k)


## the same spot on the glass, in points
func S(uv: Vector2) -> Vector2:
	return main.rig.camera.unproject_position(P(uv)) / V3Style.unit


## points for one whole picture, across and down
func span() -> Vector2:
	var o := S(Vector2.ZERO)
	return (S(Vector2.ONE) - o).max(Vector2(1, 1))


func screen() -> Vector2:
	return main.hud.vsize() / V3Style.unit


# ------------------------------------------------------------------ begin and end
func begin(rock: Dictionary, riding: bool) -> String:
	if on:
		return ""
	on = true
	d = rock
	by_rover = riding
	t = 0.0
	power = 0.12
	spot = 0.55
	arm = 0.0
	heat = 0.0
	wait = 0.0
	over = 0.0
	_first = true
	_full = false
	_line = null
	stick = Vector2.ZERO
	msg_t = 0.0
	flash = -9.0
	joints.clear()
	if not d["known"]:
		play.ore.reveal(d["id"])
	main.hud.release_all()
	if d.has("wreck"):
		for e in JOINTS[d["piece"]]:
			joints.append({"uv": Vector2(1.0 - e[0] if d.get("flip", false) else e[0], e[1]), "per": _rng.randf_range(1.5, 2.1), "ph": _rng.randf() * 2.0, "ok": 0})
		phase = "cut"
	elif riding:
		phase = "park"
		var tu = main.rover.get("turret")
		if tu != null:
			_tool = tu.tool
			tu.tool = "light"
			tu.light_on = false
	else:
		phase = "walk"
		_t0 = 0.0
		_stuck = 0.0
		_last = main.captain.position
		_pick_side()
	if not d.has("wreck"):
		_bite()
	return ""


## his thumb on DONE, a fight, a fall: it ends here (the rover folds her arm first)
func finish() -> void:
	if not on:
		return
	burning = false
	stick = Vector2.ZERO
	if phase == "walk":
		main._stick = Vector2.ZERO
		if main._stick_id == 98:
			main._stick_id = -1
	if by_rover and phase != "stow" and arm > 0.0:
		phase = "stow"
		_snd("hinge", 1.2, 0.8)
		return
	_close()


func _close() -> void:
	on = false
	phase = ""
	burning = false
	if by_rover:
		var tu = main.rover.get("turret")
		if tu != null and _tool != "":
			tu.tool = _tool
			tu.light_on = false
		_fade(1.0)
		if main.rover.sprite != null and main.rover.sprite.get("lift") != null:
			main.rover.sprite.lift = 0.0
	if msg_t > 0.4:
		main.hud.toast(msg, 2.5)
	msg_t = 0.0
	play.ore.changed()


func hands_busy() -> bool:
	return on and not by_rover and phase == "cut"


## is the rover held where she stands
func holds_rover() -> bool:
	return on and by_rover


func say(s: String, sec := 1.6) -> void:
	msg = s
	msg_t = sec


func grade() -> int:
	return int(d["grade"])


func good_rock() -> float:
	return clampf(1.0 - float(d["st"]), 0.0, 1.0)


func half() -> float:
	return float(SH[grade()]) * (0.12 + 0.88 * good_rock())


## seconds off the seam until it blows: small rocks soon, big ones late, pure ones a little sooner
func fuse() -> float:
	return clampf(1.3 + (wh().x - 3.2) * 0.86, 1.15, 3.8) * float([1.0, 1.1, 1.0, 0.88][grade()])


# ------------------------------------------------------------------ a new piece
func _bite() -> void:
	_flip = not _flip
	var n := 4 + grade()
	var pts: Array = []
	var y := _rng.randf_range(0.4, 0.62)
	for i in n:
		pts.append(Vector2((0.15 if by_rover else 0.2) + (0.7 if by_rover else 0.6) * i / (n - 1.0), clampf(y, 0.3, 0.76)))
		y += (1.0 if i % 2 else -1.0) * (_rng.randf_range(0.1, 0.21) if by_rover else _rng.randf_range(0.1, 0.26)) * (-1.0 if _flip else 1.0)
	seam.clear()
	for i in N + 1:
		var u := float(i) / N * (n - 1)
		var a := mini(n - 2, int(u))
		var q: Vector2 = (pts[a] as Vector2).lerp(pts[a + 1], u - a)
		seam.append(q + Vector2(0, sin(i * 1.9) * 0.008))
	if _rng.randf() < 0.5:
		seam.reverse()
	at_i = 0
	cur = seam[0]
	moving = 0.0
	off_line = false
	sliding = false
	bad_cuts = 0
	_crack = 0.0
	_line = null
	got = 0.0
	sweet = 0.0
	_spot_to = _rng.randf_range(0.34, 0.74)
	if absf(_spot_to - spot) > 0.25:
		_spot_to = spot + signf(_spot_to - spot) * 0.25
	if _first:
		_spot_to = 0.55
	_grace = 1.6 if _first else 0.8
	_wander = null
	_spot_t = 1.0
	_first = false
	wait = 0.0


# ------------------------------------------------------------------ the frame
func _process(delta: float) -> void:
	if main == null:
		return
	var dt := minf(delta, 0.05)
	_throw(dt)
	if on:
		t += dt
		msg_t = maxf(0.0, msg_t - dt)
		_work(dt)
	# a rock left alone settles
	for q in play.ore._up.values():
		if float(q["st"]) > 0.0 and not (on and q == d and burning):
			q["st"] = maxf(0.0, float(q["st"]) - dt * 0.04)
	_camera(delta)
	fx.draw(delta)


func _work(dt: float) -> void:
	# what ends it: he falls, a fight starts, he or she is elsewhere
	if over <= 0.0 and (play.body.dead or not by_rover and (not main.captain.visible or play.moves.holds(main.cs)) or by_rover and not main.rover.aboard or play.combat.in_fight()):
		if by_rover:
			arm = 0.0
		finish()
		return
	if phase == "walk":
		_walk(dt)
		return
	if not by_rover:
		if over <= 0.0:
			_face()
	else:
		_arm(dt)
		if not on or phase != "cut":
			return
	if over > 0.0:
		burning = false
		over -= dt
		if over <= 0.0:
			if _full:
				say("The rover's bed is full." if by_rover else "Your pack is full.", 2.0)
			finish()
		return
	if d.has("wreck"):
		burning = false
		return
	if not by_rover or phase == "cut":
		if _wander == null:
			spot = lerpf(spot, _spot_to, 1.0 - exp(-dt * 2.5))
	if wait > 0.0:
		burning = false
		heat = maxf(0.0, heat - dt * 3.0)
		wait -= dt
		if wait <= 0.0:
			_bite()
		return
	var m := _steer(dt)
	if not on or over > 0.0:
		return
	burning = m > 0.0
	heat = lerpf(heat, 0.15 + power * 0.9 if burning else 0.0, 1.0 - exp(-dt * 8.0))
	if burning and not off_line and _rng.randf() < dt * 45.0:
		fx.spark(P(cur), 1, Color("fff3cf"))
	if burning and _rng.randf() < dt * (4.0 + float(d["st"]) * 20.0):
		fx.smoke(P(cur))
	if by_rover:
		shake = maxf(shake, float(d["st"]) * 1.2)
	if at_i >= 58:
		_pop()


# ------------------------------------------------------------------ on foot: round to the rock's side, then hands on it
func _pick_side() -> void:
	var r := _axes().x
	var c: Vector3 = play.ore.pos3(d)
	_side = 1.0 if (main.captain.position - c).dot(r) > 0.0 else -1.0
	if main._solid(_stand(_side)):
		_side = -_side


func _stand(side: float) -> Vector3:
	var b := _axes()
	var r := Vector3(b.x.x, 0, b.x.z).normalized()
	var f := Vector3(b.z.x, 0, b.z.z).normalized()
	var p: Vector3 = play.ore.pos3(d) + r * side * (wh().x * 0.5 + 0.55) + f * 0.35
	p.y = main.ground.height_at(p.x, p.z)
	return p


func _walk(dt: float) -> void:
	_t0 += dt
	var c: Vector3 = play.ore.pos3(d)
	var to := _stand(_side)
	var p: Vector3 = main.captain.position
	var left := Vector2(to.x - p.x, to.z - p.z)
	_stuck = _stuck + dt if p.distance_to(_last) < 0.25 * dt else 0.0
	_last = p
	if left.length() < 0.22 or _t0 > 6.0 or _stuck > 0.5:
		main._stick = Vector2.ZERO
		if main._stick_id == 98:
			main._stick_id = -1
		phase = "cut"
		_snd("item", 1.0, 0.9)
		return
	# round the rock, never through it
	var a := Vector2(p.x - c.x, p.z - c.z)
	var b := Vector2(to.x - c.x, to.z - c.z)
	var go := left
	var turn := a.angle_to(b)
	if absf(turn) > 0.5:
		var n := a.rotated(signf(turn) * 0.45).normalized() * maxf(b.length() + 0.3, minf(a.length(), b.length() + 1.0))
		go = n - a
	var cb := _axes()
	var r := Vector2(cb.x.x, cb.x.z).normalized()
	var u := Vector2(-cb.z.x, -cb.z.z).normalized()
	go = go.normalized() * (0.55 if left.length() < 0.8 else 0.8)
	main._stick_id = 98
	main._stick = Vector2(go.dot(r), go.dot(u))


func _face() -> void:
	var c: Vector3 = play.ore.pos3(d)
	var v := Vector2(c.x - main.captain.position.x, c.z - main.captain.position.z)
	if v.length() > 0.1:
		main.cs.facing = v.normalized()
		main.captain.facing = v.normalized()


## where his cutter's beam starts
func _hands() -> Vector3:
	var f: Vector2 = main.cs.facing
	return main.captain.position + Vector3(f.x * 0.45, 0.95, f.y * 0.45)


# ------------------------------------------------------------------ the rover's arm
func _arm(dt: float) -> void:
	var rv = main.rover
	var c := P(cur if not seam.is_empty() else Vector2(0.5, 0.5))
	var tu = rv.get("turret")
	if tu != null:
		var v: Vector3 = play.ore.pos3(d) - rv.position
		tu.aim_want = atan2(-v.z, v.x) if phase != "stow" or arm > 0.35 else rv.heading
		tu._aim_t = 0.0
	var was := arm
	match phase:
		"park":
			if t > 0.7 and (tu == null or absf(angle_difference(tu.aim, tu.aim_want)) < 0.2 or t > 2.5):
				phase = "out"
				_snd("hinge", 1.6, 0.7)
		"out":
			arm = minf(1.0, arm + dt / 1.7)
			for k in [0.22, 0.62, 0.96]:
				if was < k and arm >= k:
					_snd("rover_bump", 0.8, 1.2 + k * 0.5)
					shake = maxf(shake, 1.6)
			if arm >= 1.0:
				phase = "cut"
				_snd("ui_confirm", 0.5, 1.2)
		"stow":
			burning = false
			heat = 0.0
			arm = maxf(0.0, arm - dt / 1.1)
			if arm <= 0.0:
				_snd("rover_bump", 0.8, 1.1)
				_close()
				return
	if rv.sprite != null and rv.sprite.get("lift") != null:
		rv.sprite.lift = smoothstep(0.05, 0.3, arm) * 0.5
	# standing before the rock she goes see-through, so he still sees the seam
	var b := _axes()
	var o: Vector3 = rv.position - play.ore.pos3(d)
	var before := o.dot(Vector3(b.z.x, 0, b.z.z)) > -0.6 and absf(o.dot(b.x)) < wh().x * 0.5 + 3.8
	_fade(1.0 if not before else 1.0 - arm * 0.68 if phase == "stow" else lerpf(1.0, 0.32, minf(1.0, t / 0.7)))
	if c == Vector3.ZERO:
		return


func _fade(k: float) -> void:
	var sp = main.rover.sprite
	if sp != null and sp.get("_mat") != null:
		sp._mat.set_shader_parameter("fade_k", k)


# ------------------------------------------------------------------ the left thumb: the beam over the rock
func _steer(dt: float) -> float:
	var g := grade()
	var l := minf(stick.length(), 1.0)
	var m := 0.0 if l < 0.12 else l
	moving = m
	var o := S(Vector2.ZERO)
	var sp := span()
	var p := o + cur * sp
	var b := at_i
	var bd := 1e9
	for i in range(maxi(0, at_i - 12), mini(N, at_i + 11) + 1):
		var e := (o + (seam[i] as Vector2) * sp).distance_to(p)
		if e < bd:
			bd = e
			b = i
	var near_s: Vector2 = o + (seam[b] as Vector2) * sp
	if m > 0.0:
		var v: float = (LV[g] * (0.4 + 0.8 * m) if by_rover else (84.0 - g * 6.0) * (0.35 + 0.65 * m)) * dt
		var dir := stick.normalized()
		var tan: Vector2 = (((seam[mini(N, b + 4)] as Vector2) - (seam[maxi(0, b - 1)] as Vector2)) * sp).normalized()
		var by := dir.dot(tan) > 0.25 and bd < float(TS[g]) * 1.5
		var lean: float = AS[g] if by else 0.0
		p += v * (dir * (1.0 - lean) + tan * lean) + (near_s - p) * (PL[g] * dt if by else 0.0)
		var uv := (p - o) / sp
		var e := ((uv - Vector2(0.5, 0.56)) / Vector2(0.44, 0.4)).length()
		if e > 1.06:
			uv = Vector2(0.5, 0.56) + (uv - Vector2(0.5, 0.56)) / e * 1.06
		cur = uv
	# let go off the line: it slides back to where it left, and burns all the way
	sliding = false
	if m <= 0.0:
		var to: Vector2 = o + (seam[at_i] as Vector2) * sp
		var far := p.distance_to(to)
		if far > 2.0 and (off_line or far < float(TS[g]) * 1.6):
			p = p.move_toward(to, 95.0 * dt)
			cur = (p - o) / sp
			bd = p.distance_to(to)
			b = at_i
			sliding = off_line
	var was := off_line
	var i0 := at_i
	off_line = bd > float(TS[g]) * (0.75 if was else 1.0)
	if off_line and not was and m > 0.0:
		_strain(0.12 / fuse())
		if not on or over > 0.0:
			return 0.0
	if not off_line:
		_line = null
		at_i = maxi(at_i, b)
	if off_line and (m > 0.0 or sliding):
		sweet = 0.0
		_stray(dt)
		return m if m > 0.0 else 0.8
	if m > 0.0:
		_match(dt, at_i - i0)
	else:
		sweet = 0.0
	return m


## the right thumb: the nearer the sweet spot's middle, the more he gets; outside it the spot shrinks
func _match(dt: float, steps: int) -> void:
	var h := half()
	_spot_t -= dt
	if _spot_t <= 0.0:
		var a := (1.0 if _rng.randf() < 0.5 else -1.0) * _rng.randf_range(0.12, 0.26)
		var b: float = spot if _wander == null else float(_wander)
		_wander = b - a if b + a < 0.24 or b + a > 0.8 else b + a
		_spot_t = _rng.randf_range(1.5, 2.6)
	if _wander != null:
		spot = move_toward(spot, float(_wander), float(DR[grade()]) * dt)
		_spot_to = spot
	_grace -= dt
	var q := power - spot
	var inside := absf(q) <= h + 0.012
	sweet = 1.0 - absf(q) / (h + 0.012) if inside else 0.0
	got += float(steps) / N * (0.65 + 0.35 * minf(1.0, sweet * 1.8) if inside else 0.5 if _grace > 0.0 else 0.1)
	if inside:
		_grace = maxf(_grace, 0.25)
		return
	if _grace > 0.0:
		return
	if _rng.randf() < dt * 16.0:
		fx.smoke(P(cur))
	if q > 0.0:
		shake = maxf(shake, 1.0)
	_strain(dt * (0.7 if q > 0.0 else 0.4) / fuse())


## the power is wrong and hurting the rock right now (the band goes red)
func wrong() -> bool:
	return sliding or moving > 0.0 and (off_line or sweet <= 0.0 and _grace <= 0.0)


# ------------------------------------------------------------------ bad cuts
func _on_rock(uv: Vector2) -> bool:
	return ((uv - Vector2(0.5, 0.56)) / Vector2(0.44, 0.4)).length() < 1.0


func _branch(from: Vector2, a: float, l: float) -> void:
	var uv := from
	var line := [uv]
	for i in 5:
		a += _rng.randf_range(-0.8, 0.8)
		uv += Vector2(cos(a), sin(a)) * l / 5.0
		if not _on_rock(uv):
			break
		line.append(uv)
	if line.size() > 1 and (d["cr"] as Array).size() < 40:
		d["cr"].append(line)


func _stray(dt: float) -> void:
	if _line == null:
		_line = []
		if (d["cr"] as Array).size() < 40:
			d["cr"].append(_line)
	var w := wh()
	if _line.is_empty() or ((_line[-1] as Vector2) * w).distance_to(cur * w) > 0.2:
		_line.append(cur + Vector2(_rng.randf_range(-0.008, 0.008), _rng.randf_range(-0.012, 0.012)))
		if _rng.randf() < 0.28:
			_branch(cur, _rng.randf() * TAU, _rng.randf_range(0.06, 0.15))
	if _rng.randf() < dt * 36.0:
		fx.spark(P(cur), 2, Color("ff7a4a"))
	if _rng.randf() < dt * 11.0:
		fx.smoke(P(cur))
	shake = maxf(shake, 1.2)
	_strain(dt * 0.92 / fuse())


func _strain(a: float) -> void:
	d["st"] = float(d["st"]) + a
	_crack += a
	if _crack >= 0.2:
		_crack -= 0.2
		bad_cuts += 1
		if int(d["left"]) > 1:
			d["left"] = maxi(1, int(d["left"]) - (4 if d["big"] else 1))      # a crack spoils ore in the rock too
		shake = 6.0
		_snd("cave_stone", 2.4, 0.8)
		var p := P(cur)
		fx.chips(p, 8, _rock_col())
		fx.spark(p, 10, Color("ff9a6a"))
		_branch(cur, _rng.randf() * TAU, _rng.randf_range(0.14, 0.24))
	if float(d["st"]) >= 1.0:
		_blow()


func _rock_col() -> Color:
	return Color("3a3f52") if grade() == 3 else Color("7a5240")


# ------------------------------------------------------------------ a piece comes off
func _pop() -> void:
	var o: V3Ore = play.ore
	var clean := got >= CLEAN and bad_cuts == 0
	var n := 0
	var cost := 1
	var q := grade()
	var ore: String = d["ore"]
	if by_rover:
		cost = mini(10, int(d["left"]))
		n = mini(maxi(1, roundi(cost * got * (0.5 if ore == "crystal" else 1.0))), o.room(true))
	else:
		n = 0 if got < 0.3 else 1
		if got < 0.65:
			q = maxi(1, q - 1)
	var p := P(cur)
	for i in n:
		if o.store("%s%d" % [ore, q], by_rover) == "":
			break
	d["left"] = int(d["left"]) - cost
	d["st"] = float(d["st"]) * 0.5
	flash = t
	heat = 0.0
	fx.spark(p, 22 if by_rover else 12, Color("ffe7ae"))
	fx.chips(p, 10 if by_rover else 5, _rock_col())
	fx.lumps(p, mini(n, 10), V3Ore.COL[ore], main.rover if by_rover or o.rover_by() else main.captain)
	_snd("crate" if n > 1 else "stone", 2.0, 0.9)
	if clean:
		_snd("ui_confirm", 0.6, 1.0)
	if by_rover and ore == "crystal":
		say("The laser shatters crystal. Cut it by hand.", 2.4)
	elif n == 0:
		say("It crumbled. Nothing left.")
	else:
		say(("Clean. +%d" if clean else "It cracked. +%d" if bad_cuts > 0 else "Weak cut. +%d") % n + ("" if by_rover else " " + V3Ore.GRADES[q]))
	o.keep(d)
	if int(d["left"]) <= 0:
		d["left"] = 0
		o.keep(d)
		o.changed()
		over = 0.75
	elif o.room(by_rover) <= 0:
		over = 0.9
		_full = true
	else:
		wait = 0.55
	burning = false


# ------------------------------------------------------------------ salvage: between the sparks
func live(j: Dictionary) -> bool:
	return fposmod(t + float(j["ph"]), float(j["per"])) / float(j["per"]) < 0.56


func tap(p: Vector2) -> void:
	if not on or over > 0.0 or not d.has("wreck"):
		return
	for j in joints:
		if int(j["ok"]) != 0 or S(j["uv"]).distance_to(p) > 34.0:
			continue
		var hot := live(j)
		j["ok"] = -1 if hot else 1
		if hot:
			shake = 7.0
			_snd("rover_bump", 1.4, 1.3)
			fx.spark(P(j["uv"]), 24, Color("9fdcff"))
			say("It was live.", 1.2)
		else:
			_snd("item", 1.4, 1.0)
			fx.spark(P(j["uv"]), 8, Color("ffe7ae"))
		if joints.all(func(k): return int(k["ok"]) != 0):
			var bad: int = joints.filter(func(k): return int(k["ok"]) < 0).size()
			for i in 4 - bad:
				play.ore.store("scrap0", false)
			if bad == 0:
				play.ore.store("part0", false)
				_snd("ui_confirm", 0.8, 1.0)
			d["left"] = 0
			play.ore.keep(d)
			fx.chips(P(Vector2(0.5, 0.5)), 10, Color("d9b48a"))
			fx.lumps(P(Vector2(0.5, 0.5)), 4 - bad, V3Ore.COL["scrap"], main.captain)
			say("+%d scrap" % (4 - bad) if bad > 0 else "+4 scrap and a working part", 2.2)
			over = 1.0
		return


# ------------------------------------------------------------------ it blows up
func _blow() -> void:
	var c: Vector3 = play.ore.pos3(d)
	var big: bool = d["big"]
	var small: bool = wh().x < 3.6
	d["left"] = 0
	d["st"] = 0.0
	d["cr"] = []
	play.ore.keep(d)
	play.ore.changed()
	burning = false
	shake = 30.0 if big else 20.0
	_snd("thunder", 1.5, 1.5)
	_snd("cave_stone", 3.0, 0.6)
	_snd("shot_tail", 2.0, 0.7)
	fx.blast(c, 1.5 if big else 1.0, _rock_col())
	say("It blew up.", 2.2)
	if not by_rover or not main.rover.aboard:
		var k: float = _reach(c, main.captain.position, big)
		if k > 0.0 and main.captain.visible:
			var v: Vector3 = main.captain.position - c
			v.y = 0.0
			play.body.damage((0.6 if small else 0.45) * k, "caught in the blast of a rock")
			main.cs.jolt(Vector2(v.x, v.z))
			if not play.body.dead:
				play.moves.knock(main.cs, 1.2)
			_thrown.append([main.captain, v.normalized() * 5.0 * k, 0.4])
	elif by_rover:
		play.body.damage(0.1, "caught in the blast of a rock")
	var rv = main.get("rover")
	if rv != null and rv.visible:
		var k: float = _reach(c, rv.position, big)
		if k > 0.0:
			play.ore.rover_hp = maxf(0.0, play.ore.rover_hp - 0.3 * k)
			fx.spark(rv.position + Vector3(0, 2.0, 0), 14, Color("ffe7ae"))
	for n in play.crew.members():
		var m: Dictionary = play.crew.members()[n]
		if String(m.get("state", "")) != "out" or m.get("node") == null or not (m["node"] as Node3D).visible:
			continue
		var k: float = _reach(c, m["node"].global_position, big)
		if k > 0.15:
			var v: Vector3 = m["node"].global_position - c
			play.combat._crew_hit(n, v.normalized())
			if m.get("cs") is CaptainSprite:
				play.moves.knock(m["cs"], 1.4)
	if main.critters != null:
		for a in main.critters.animals:
			if a["state"] != "flee" and (a["pos"] as Vector3).distance_to(c) < 90.0:
				main.critters._bolt(a, Vector2(c.x, c.z))
	if main.get("fauna") != null:
		main.fauna.scare(Vector2(c.x, c.z), 90.0)
	over = 1.4


## how hard it hits somebody there: all of it within 3 m, nothing from 11 (big rocks 16)
func _reach(c: Vector3, p: Vector3, big: bool) -> float:
	var r := Vector2(p.x - c.x, p.z - c.z).length()
	return clampf(((16.0 if big else 11.0) - r) / 8.0, 0.0, 1.0)


func _throw(dt: float) -> void:
	for i in range(_thrown.size() - 1, -1, -1):
		var e: Array = _thrown[i]
		var p: Vector3 = e[0].position + (e[1] as Vector3) * dt
		if not main._solid(p):
			p.y = main.ground.height_at(p.x, p.z)
			e[0].position = p
		e[2] = float(e[2]) - dt
		if float(e[2]) <= 0.0:
			_thrown.remove_at(i)


# ------------------------------------------------------------------ the view: close on the rock while he works
func _camera(delta: float) -> void:
	var rig = main.rig
	if on and phase != "stow":
		if not _mine_view:
			_mine_view = true
			_size = rig.size
		var w := wh()
		var sc := screen()
		var ppm: float
		var aside := 0.0
		if by_rover:
			var dx: float = (main.rover.position - play.ore.pos3(d)).dot(_axes().x)
			if phase == "cut":
				ppm = clampf(sc.x / (w.x + 5.6), 16.0, 60.0)
				aside = clampf(dx / 5.4, -1.0, 1.0) * 2.5
			else:
				ppm = clampf(sc.x / (absf(dx) + w.x * 0.5 + 6.6), 16.0, 43.0)
				aside = clampf(dx / 5.4, -1.0, 1.0) * 3.5
			ppm = minf(ppm, sc.y * 0.42 / w.y)
		else:
			ppm = clampf(minf(sc.x * 0.94 / (w.x + 2.7), sc.y * 0.36 / w.y), 16.0, 83.0)
			if d.has("wreck"):
				var x: float = (main.captain.position - play.ore.pos3(d)).dot(_axes().x)
				ppm = clampf(minf(sc.x * 0.94 / maxf(w.x, absf(x) + w.x * 0.5 + 1.0), ppm), 16.0, 83.0)
				aside = clampf(x * 0.5, -2.5, 2.5)
			else:
				aside = _side * 0.9
		_size = lerpf(_size, sc.y / ppm, 1.0 - exp(-delta * 4.0))
		_mix = minf(1.0, _mix + delta * 1.8)
		rig.view_size = _size
		rig.view_mix = smoothstep(0.0, 1.0, _mix)
		var b := _axes()
		var want := P(Vector2(0.5, 0.55)) + b.x * aside - b.y * ((0.5 - VY) * _size)
		rig.look_held = true
		rig.look = want - rig.target.global_position - rig.focus_offset
	elif _mine_view:
		rig.look = Vector3.ZERO
		rig.look_held = false
		_mix = maxf(0.0, _mix - delta * 1.4)
		rig.view_mix = smoothstep(0.0, 1.0, _mix)
		if _mix <= 0.0:
			_mine_view = false
	if shake > 0.1:
		var b := _axes()
		rig.camera.global_position += (b.x * _rng.randf_range(-1, 1) + b.y * _rng.randf_range(-1, 1)) * shake * 0.012
		shake *= exp(-delta * 6.0)


# ------------------------------------------------------------------ light and sound
func lamps() -> Array:
	var out := []
	if on and burning and phase == "cut":
		out.append([P(cur) + _axes().z * 0.6, Color(1.0, 0.62, 0.28) * (1.3 + heat * 1.6), 5.0 + heat * 2.5, 0.25])
	if fx.boom > 0.0:
		out.append([fx.boom_at + Vector3(0, 1.0, 0), Color(1.0, 0.6, 0.25) * 6.0 * fx.boom, 14.0, 0.1])
	return out


func _snd(n: String, vol := 1.0, pitch := 1.0) -> void:
	if play.sound != null and play.sound.life != null and not d.is_empty():
		play.sound.life.at(n, play.ore.pos3(d), vol, pitch)


## the beam's hiss and hum (V3Sound asks each frame, after its own places)
func hum(life) -> void:
	if not on or not burning:
		return
	var p := P(cur)
	life._bed("sizzle", 0.9 + heat * 0.4, 0.8 + heat * 0.5 if by_rover else 1.0 + heat * 0.5, p)
	life._bed("hum_box", (1.0 if by_rover else 0.5) * (0.5 + power), 0.9 + power * 0.9, p)
