extends BurroRover
class_name OutriderRover
## The Outrider (12-30, Grigor's mock-up rounds, "Looks good. Go"): the Brask's enclosed six-wheel expedition rover, in the
## Burro's place. She drives, plans her way, leaves tracks and dust with the Burro's own code (pixel/burro/burro_rover.gd)
## on her own numbers; what is hers is here:
##  - she stands high on six swing arms and settles on them: the body comes all the way down first, then the ramp; the ramp
##    shuts before she rises ("Just make sure the ramp lowers after the body has lowered")
##  - everybody gets in and out by that ramp, on foot, one after another ("I want the crew to load through a ramp at the
##    back and deploy there too"). Nobody rolls while it is down
##  - a turret he aims with the right stick: gun, scanner or light ("I should be able to select what I want to use")
## Link options: rover=burro (the old one), rover=0 (none).

const LOWER_S := 1.9
const RAMP_S := 1.2
const LOW_V := 3.5                   # m/s driving low (13 km/h, a jog)
const LOW_LOCK := 0.27               # rad at the front wheels driving low: about 14 m round instead of 6.4
const IN_X := -2.5                   # past here (along her) somebody is inside and out of sight
const FOOT_X := -5.4                 # clear of the ramp's end
const TAIL_Z := 3.1                  # this far out they walk round her
const GUN_REACH := 24.0
const GUN_HALF := 9.0                # degrees either side of the barrel it picks somebody up in
const BURST := 4
const TOOLS := ["gun", "scan", "light"]
const SPOTS := [Vector3(2.25, 0.9, -0.56), Vector3(2.25, 0.9, 0.56), Vector3(0.55, 0.9, -0.86), Vector3(0.55, 0.9, 0.86), Vector3(-0.2, 0.9, -0.86), Vector3(-0.2, 0.9, 0.86)]

const MAST_S := 2.6                  # s the scanning mast takes, up or down

var low := 0.0
var ramp := 0.0
## the scanning mast (Grigor 12-30: "deploy the mast just for scanning and then retract it"): his to set, 0 down .. 1 up
var mast := 0.0
var mast_want := false
## Grigor NOTE 12-30: "I should have an option to lower and raise the rover so I can set if it stays up or down. When down
## it moves really slow and turn radius should be bigger". His to set; getting in and out never changes it. Low is the
## boarding height (12-30: "I want it to be ready for boarding low. Not a new low level")
var stay_low := false
## "I want a way to get to the back and press a button to open the ramp": he opened it / he shut it, from outside
var ramp_want := false
var ramp_shut := false
## her paint, and the paints that are his (Grigor 12-30: "Default should be factory"; the others "I can later earn or purchase
## at stores": those call unlock_paint)
var paint := "factory"
var paints: Array = ["factory", "sand"]
var tool := "gun"
var light_on := false
var aim := PI                        # where the barrel points, and where he wants it (world)
var aim_want := PI
var _aim_t := 99.0
var _use_t := 0.0                    # s left that somebody needs the way in
var _wait_said := -99.0
var _t := 0.0
var _shots := 0                      # rounds left in this burst
var _shot_t := 0.0
var _kick := 0.0
var _go_t := {}                      # name -> s until they come down the ramp
var _outs: Array = []                # everybody getting out together: the ring
var _ring := false
var _spot: Lamp
var _swheel := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _squat := 0.0
var _v_was := 0.0


func _init() -> void:
	title = "Outrider"
	turret_on = true
	WHEELBASE = 3.9
	WR = 0.86
	TRACK = 2.1
	AXLE_F = 2.28
	AXLE_M = 0.32
	AXLE_R = -2.24
	RUT = 2.24
	FRONT = 5.0
	NOSE_W = 2.6
	WHEELS = {"wheel_FL": Vector2(2.28, -2.1), "wheel_FR": Vector2(2.28, 2.1), "wheel_ML": Vector2(0.32, -2.1), "wheel_MR": Vector2(0.32, 2.1),
		"wheel_RL": Vector2(-2.24, -2.1), "wheel_RR": Vector2(-2.24, 2.1)}
	BODY_X = Vector2(-3.55, 3.75)
	BODY_HW = 2.35
	BODY_H = 3.0


func _make_sprite() -> void:
	var o := OutriderSprite.new()
	o.name = "Outrider"
	o.pieces = main.pieces
	o.ghost = main.opts.get("rghost", "1") != "0"
	if main.opts.get("roverhd", "1") == "0":
		o.hd_pack = ""
	sprite = o
	add_child(o)


func _ready() -> void:
	super()
	name = "Outrider"
	aim = heading
	aim_want = heading
	low = 1.0
	(_blob.mesh as QuadMesh).size = Vector2(9.0, 6.0)
	paint_from({"paint": main.opts.get("rover_paint", "factory"), "paints": str(main.opts.get("rover_paints", "")).split(",", false)})
	for i in _lamps.size():
		var side := -1.0 if i == 0 else 1.0
		_lamps[i].transform = Transform3D(Basis.looking_at(Vector3(1.0, -0.12, 0.08 * side).normalized(), Vector3.UP), Vector3(4.0, 1.7, 0.8 * side))
	_camp_lamp.position = Vector3(-3.1, 3.4, 0.0)
	_spot = Lamp.new()
	_spot.name = "TurretLight"
	_spot.on = false
	_spot.reach = 52.0
	_spot.cone_deg = 20.0
	_spot.core = 0.55
	_spot.power = 1.7
	_spot.color = Color(0.93, 0.96, 1.0)
	_spot.top_level = true
	add_child(_spot)


# ------------------------------------------------------------------ the scanning mast
## true while it is all the way up: her scan reaches furthest then (the ranges are the scan's own business)
func mast_up() -> bool:
	return mast >= 0.999


## up or down. What she says when it can't go up ("" = done)
func set_mast(on: bool) -> String:
	if on and (absf(speed) > 0.5 or auto_to != null):
		return "Stop her first, then the mast goes up."
	if on and main.get("_rover_hold") != null:
		return "No room for the mast in here."
	mast_want = on
	if on and aboard:
		tool = "scan"                        # the big button is the scan she is putting it up for
	return ""


func _mast_step(delta: float) -> void:
	if camp or main.get("_rover_hold") != null:
		mast_want = false                    # (the camp puts up its own)
	mast = move_toward(mast, 1.0 if mast_want else 0.0, delta / MAST_S)


# ------------------------------------------------------------------ paint
## Where she can be painted (Grigor 12-30: "only able to be applied when near a garage"): x, z on the land, and how near she
## has to stand (m). A new town's garage is one more line. Later also inside the Brask, with a way to configure her (his words, 12-30)
const GARAGES := [{"name": "Kofi's garage", "where": "at the north-east end of Halden", "at": Vector2(157.0, -35.0), "r": 22.0}]


## the garage she is parked at, {} when none
func garage() -> Dictionary:
	if aboard or auto_to != null or absf(speed) > 0.2 or main.get("_rover_hold") != null:
		return {}
	for g in GARAGES:
		if Vector2(position.x, position.z).distance_to(g["at"]) < g["r"]:
			return g
	return {}


func garage_hint() -> String:
	var here := Vector2(position.x, position.z)
	var best: Dictionary = GARAGES[0]
	for g in GARAGES:
		if here.distance_to(g["at"]) < here.distance_to(best["at"]):
			best = g
	return "Paint goes on at a garage. Park her by %s, %s." % [best["name"], best["where"]]


## put one of his paints on her. False when it isn't his (the garage is the button's business: valley_main r_paint)
func set_paint(id: String) -> bool:
	if not paints.has(id):
		return false
	paint = id
	(sprite as OutriderSprite).set_paint(id)
	return true


## a store or a reward hands him a paint
func unlock_paint(id: String) -> void:
	if OutriderSprite.PAINTS.has(id) and not paints.has(id):
		paints.append(id)


## what a saved game (or the link: rover_paint=, rover_paints=night,moss) says
func paint_from(d: Dictionary) -> void:
	for p in d.get("paints", []):
		unlock_paint(str(p))
	var id := str(d.get("paint", "factory"))
	paint = id if paints.has(id) else "factory"
	(sprite as OutriderSprite).set_paint(paint, true)


## the paint list (V3Hud.open_stack): the one she wears, his others, and the ones still locked
func paint_rows() -> Array:
	var rows := []
	for id in OutriderSprite.PAINTS:
		var p: Dictionary = OutriderSprite.PAINTS[id]
		var his: bool = paints.has(id)
		rows.append({"id": "r_paint:" + id, "label": p["name"], "swatch": p["see"], "locked": not his, "tone": "fine" if id == paint else "",
			"value": "On her now" if id == paint else "Yours" if his else "Locked"})
	return rows


# ------------------------------------------------------------------ how she sits, turns and settles
func _place(delta: float) -> void:
	super(delta)
	if sprite == null or _blob == null:
		return
	var o := sprite as OutriderSprite
	var b := Basis(Vector3.UP, heading)
	var i := 0
	# (she stands on her own wheels: each follows the land under it, as far as its arm reaches)
	var k := 1.0 - exp(-delta * 18.0) if delta > 0.0 else 1.0
	for w in WHEELS:
		var g: Vector2 = WHEELS[w]
		var p := position + b * Vector3(g.x, 0, g.y)
		_swheel[i] = lerpf(_swheel[i], clampf(main.ground.height_at(p.x, p.z) - position.y, -0.75, 0.75), k)
		o.wheel_y[i] = _swheel[i]
		i += 1
	# the push and the brakes show: nose up as she pulls away, down as she stops
	if delta > 0.0:
		var ac := (speed - _v_was) / delta
		_v_was = speed
		_squat = lerpf(_squat, clampf(ac * 0.007, -0.05, 0.05), 1.0 - exp(-delta * 6.0))
	o.global_position = position
	o.heading = heading
	o.pitch = _pitch + _squat
	o.roll = -_roll
	o.low = low
	o.ramp = ramp
	o.mast = mast
	o.steer = steer * 0.8
	o.spin = _spin
	o.bob = sin(_t * 37.0) * 0.006 if aboard and absf(speed) < 0.3 and low < 0.5 else 0.0
	o.turret = aim
	o.tool = tool
	o.kick = _kick


func _dress(delta: float) -> void:
	_t += delta
	_mast = 1.0                          # the scanner sits in the turret: always ready
	_ways(delta)
	_mast_step(delta)
	_turret_step(delta)
	var o := sprite as OutriderSprite
	if o == null:
		return
	var night: float = main.get("night") if main.get("night") != null else 0.0
	o.lamps = 1.0 if _lamps[0].on or aboard else 0.25 + 0.5 * night
	o.turret = aim
	o.tool = tool
	o.kick = _kick
	o.low = low
	o.ramp = ramp
	o.mast = mast
	o.pose()
	if parts.has("scanner"):
		pass


## somebody is on the way in or out
func _needed() -> bool:
	for n in crew:
		var st: String = crew[n]["state"]
		if st == "leave" or crew[n].has("exit"):
			return true
		if st == "walk" and crew[n]["node"].global_position.distance_to(position) < 40.0:
			return true
	return _use_t > 0.0


func ramp_down() -> bool:
	return ramp >= 0.999


## the body first, all the way, then the ramp; up again the other way round. Empty and open she stays open
func _ways(delta: float) -> void:
	_use_t = maxf(0.0, _use_t - delta)
	var need := _needed()
	var empty := not aboard and crew_aboard() == 0
	if auto_to != null:
		ramp_want = false
	if need or camp or ramp_want:
		ramp_shut = false
	var open := need or camp or ramp_want or empty and ramp > 0.0 and not ramp_shut
	if auto_to != null and not need:
		open = false
	if open and absf(speed) < 0.15:
		low = move_toward(low, 1.0, delta / LOWER_S)
		if low >= 1.0:
			ramp = move_toward(ramp, 1.0, delta / RAMP_S)
	elif not open:
		ramp = move_toward(ramp, 0.0, delta / RAMP_S)
		if ramp <= 0.0:
			# (at speed she comes down gently, while the brakes take it off)
			low = move_toward(low, 1.0 if stay_low or not driven() else 0.0, delta / LOWER_S * clampf(1.0 - (speed - LOW_V) / 9.0, 0.25, 1.0))


## somebody has her under way: him at the wheel, or Rook on a trip. Otherwise she sits low (12-30: "If there is no one
## driving . It should be low by default")
func driven() -> bool:
	return driving or auto_to != null


func set_low(on: bool) -> void:
	stay_low = on


func _top() -> float:
	return LOW_V if stay_low else lerpf(VMAX, LOW_V, low)


func _lock() -> float:
	if _unstick_t > 0.0:
		return STEER_MAX             # working herself off a rock: all the lock she has, or she never gets round it
	return lerpf(STEER_MAX, LOW_LOCK, low)


func _held(_delta: float) -> bool:
	if mast > 0.0 and (driving and main._stick.length() > 0.3 or auto_to != null):
		# off again with the mast up: it folds first, then she rolls
		if mast_want:
			_say("Rook: Mast's coming down first." if crew["Rook"]["state"] == "in" else "Mast coming down first.")
		mast_want = false
	if mast > 0.0:
		return true
	if not _needed() and ramp <= 0.0:                    # (low is slow, but she rolls: she rises as she goes)
		return false
	if (driving and main._stick.length() > 0.3 or auto_to != null) and _needed() and _t - _wait_said > 7.0:
		_wait_said = _t
		_say("Rook: Hold on, the ramp's down." if crew["Rook"]["state"] == "in" else "The ramp is still down.")
	return true


## the ramp's surface at x along her (from her own ground), and her floor inside
func deck_y(x: float) -> float:
	var top := OutriderSprite.HINGE.y + OutriderSprite.LIFT - OutriderSprite.LOW
	var run := sqrt(OutriderSprite.RAMP_L * OutriderSprite.RAMP_L - top * top)
	return clampf(top * (x + 3.3 + run) / run, 0.0, top)


func _on_deck(x: float, z: float) -> Vector3:
	var p := to_global(Vector3(x, 0, z))
	var foot: float = main.ground.height_at(p.x, p.z)
	var y := deck_y(x)
	p.y = maxf(foot, position.y + y) if y > 0.0 else foot
	return p


## behind the ramp: where people come to get in, and stand once they are out
func _door(seat: int) -> Vector3:
	return to_global(Vector3(FOOT_X - 0.45 * int(seat / 2.0), 0, -0.55 if seat % 2 == 0 else 0.55))


## the corners to walk round from p to her tail, never through her
func way_round(p: Vector3) -> Array:
	var l := to_local(Vector3(p.x, position.y, p.z))
	var out := []
	if l.x > FOOT_X + 0.6:
		var s := 1.0 if l.z >= 0.0 else -1.0
		if absf(l.z) < TAIL_Z - 0.4:
			out.append(to_global(Vector3(l.x, 0, TAIL_Z * s)))
		out.append(to_global(Vector3(FOOT_X + 0.2, 0, TAIL_Z * s)))
	out.append(_door(0).lerp(_door(1), 0.5))
	return out


# ------------------------------------------------------------------ the squad, up and down the ramp
func mount_up(only: Array = []) -> void:
	super(only)
	for n in crew:
		if crew[n]["state"] == "walk" and not crew[n].has("way"):
			crew[n]["way"] = way_round(crew[n]["node"].global_position)


func dismount() -> void:
	auto_to = null
	var outside := 0
	var riders := []
	var turned := 0
	for n in crew:
		var c: Dictionary = crew[n]
		if c["state"] == "in":
			riders.append(n)
		elif c["state"] == "walk":
			if c["seat"] >= 0:
				seats[c["seat"]] = ""
			c["seat"] = -1
			c.erase("way")
			var x: float = to_local(c["node"].global_position).x
			if x > -4.9 and absf(to_local(c["node"].global_position).z) < 1.0 and ramp > 0.0:
				riders.append(n)               # already on the ramp: down again with the others
			else:
				c["state"] = "out"             # on the way in: they just stop where they are
				turned += 1
		elif c["state"] != "leave":
			outside += 1
	if riders.is_empty():
		if turned > 0:
			_say("Out." if turned == 1 else "Everyone out.")
		return
	# the back seats go first
	riders.sort_custom(func(a, b): return crew[a]["seat"] > crew[b]["seat"])
	_ring = outside == 0 and turned == 0
	_outs = riders.duplicate()
	var t := 0.0
	for n in riders:
		var c: Dictionary = crew[n]
		if c["seat"] >= 0:
			seats[c["seat"]] = ""
		c["seat"] = -1
		c["state"] = "leave"
		_go_t[n] = t
		t += 0.6
	var pc = main.get("play")
	if _ring and pc != null and pc.get("crew") != null:
		_say("Everyone out. Ring round the %s." % title)
	else:
		_say("Out." if riders.size() == 1 else "Everyone out.")


## out to make camp (V3Camp): down the ramp like the others, but theirs to order about from the start
func by_ramp(n: String, seated := true) -> void:
	var c: Dictionary = crew[n]
	c["seat"] = -1
	c["state"] = "out"
	c["exit"] = true
	if not seated:
		return
	c["node"].visible = false
	c["node"].global_position = to_global(Vector3(IN_X, 0.9, 0))
	_outs = crew.keys()
	_go_t[n] = 0.6 * _outs.filter(func(m): return m != n and crew[m].has("exit")).size()


func _crew_own(n: String, c: Dictionary, delta: float) -> bool:
	var node: Node3D = c["node"]
	var cs: CaptainSprite = c["cs"]
	if c.has("exit"):
		if c["state"] in ["in", "walk", "leave"]:
			c.erase("exit")
		else:
			_walk_out(n, c, node, cs, delta)
			return true
	match c["state"]:
		"in":
			node.visible = false
			node.global_position = to_global(SPOTS[clampi(c["seat"], 0, 5)])
			return true
		"walk":
			_walk_in(n, c, node, cs, delta)
			return true
		"leave":
			_walk_out(n, c, node, cs, delta)
			return true
	c.erase("way")
	return false


func _step_to(node: Node3D, cs: CaptainSprite, to: Vector3, spd: float, delta: float) -> bool:
	var d := Vector2(to.x - node.global_position.x, to.z - node.global_position.z)
	if d.length() < 0.12:
		cs.drive(delta, 0.0, 0)
		return true
	var dir := d.normalized()
	node.global_position += Vector3(dir.x, 0, dir.y) * minf(spd * delta, d.length())
	cs.facing = dir
	cs.drive(delta, spd, 0)
	return false


func _walk_in(n: String, c: Dictionary, node: Node3D, cs: CaptainSprite, delta: float) -> void:
	node.visible = true
	cs.push = 0.85
	cs.sink = 0.0
	cs.shadow_on = true
	if not c.has("way"):
		c["way"] = way_round(node.global_position)
	var way: Array = c["way"]
	var l := to_local(node.global_position)
	if way.size() > 1 or l.x < FOOT_X - 0.1 and way.size() == 1 and absf(l.z) > 0.9 or way.size() == 1 and l.x > FOOT_X + 0.7 and absf(l.z) > 1.0:
		var left := node.global_position.distance_to(way[-1])
		if _step_to(node, cs, way[0], 4.2 if left > 5.0 else 2.4, delta):
			way.pop_front()
		node.global_position.y = main.ground.height_at(node.global_position.x, node.global_position.z)
		return
	# in line behind the ramp: they go up it one after another, once it lies on the ground
	var first := _queue_of(n)
	var on_ramp := l.x > FOOT_X + 0.15 and absf(l.z) < 0.9
	if not on_ramp and (not ramp_down() or first > 0 and _ramp_busy(n)):
		var spot := to_global(Vector3(FOOT_X - 0.1 - 0.75 * first, 0, 0.35 if first % 2 == 0 else -0.35))
		if _step_to(node, cs, spot, 1.9, delta):
			var f := global_basis.x
			cs.facing = Vector2(f.x, f.z).normalized()
		node.global_position.y = main.ground.height_at(node.global_position.x, node.global_position.z)
		return
	var goal := to_global(Vector3(minf(l.x + 0.8, IN_X + 0.5), 0, move_toward(l.z, 0.0, 0.5)))
	_step_to(node, cs, goal, 2.1, delta)
	l = to_local(node.global_position)
	node.global_position.y = _on_deck(l.x, l.z).y
	if l.x >= IN_X:
		c["state"] = "in"
		c.erase("way")
		node.visible = false
		cs.push = 0.7


## how many of those getting in stand nearer the ramp
func _queue_of(n: String) -> int:
	var k := 0
	var my := to_local(crew[n]["node"].global_position)
	for m in crew:
		if m != n and crew[m]["state"] == "walk":
			var o := to_local(crew[m]["node"].global_position)
			var d := Vector2(o.x - FOOT_X, o.z).length() - Vector2(my.x - FOOT_X, my.z).length()
			if o.x > my.x and absf(o.z) < 0.9 and o.x > FOOT_X or d < -0.01 or absf(d) <= 0.01 and m < n:
				k += 1
	return k


func _ramp_busy(n: String) -> bool:
	for m in crew:
		if m != n and crew[m]["state"] in ["walk", "leave"] and crew[m]["node"].visible:
			var o := to_local(crew[m]["node"].global_position)
			if o.x > FOOT_X + 0.1 and o.x < -4.0 and absf(o.z) < 0.9:
				return true
	return false


func _walk_out(n: String, c: Dictionary, node: Node3D, cs: CaptainSprite, delta: float) -> void:
	if not node.visible:
		if ramp_down():
			_go_t[n] = float(_go_t.get(n, 0.0)) - delta
		if not ramp_down() or float(_go_t[n]) > 0.0:
			node.global_position = to_global(Vector3(IN_X, 0.9, 0))
			return
		node.global_position = _on_deck(IN_X, 0.0)
		node.visible = true
	cs.push = 0.85
	cs.sink = 0.0
	cs.shadow_on = true
	var i := _outs.find(n)
	var foot := to_global(Vector3(FOOT_X - 0.3, 0, 0.9 * (1.0 if i % 2 == 0 else -1.0) if to_local(node.global_position).x < -4.6 else 0.0))
	var done := _step_to(node, cs, foot, 3.0, delta)
	var l := to_local(node.global_position)
	node.global_position.y = _on_deck(l.x, l.z).y
	if l.x < -4.85 or absf(l.z) > 1.1:
		c["off_t"] = float(c.get("off_t", 0.0)) + delta        # off the ramp, but somebody stands on his spot: good enough
	if not done and l.x > FOOT_X + 0.1 and float(c.get("off_t", 0.0)) < 1.0:
		return
	c.erase("off_t")
	cs.push = 0.7
	_go_t.erase(n)
	if c.has("exit"):
		c.erase("exit")
		return
	c["state"] = "out"
	var pc = main.get("play")
	var cr = pc.get("crew") if pc != null else null
	if _ring and cr != null and cr.has_method("ring_rover"):
		cr.ring_rover(_outs, global_position, heading, n)       # straight on to their own place in the ring


# ------------------------------------------------------------------ the captain, up and down the ramp
func at_back(p: Vector3) -> bool:
	var l := to_local(Vector3(p.x, position.y, p.z))
	return l.x < BODY_X.x - 0.2 and absf(l.z) < 2.6


## the ramp's own button for him on foot: it takes him to the back, opens it there, shuts it again. {} = none now
func ramp_button() -> Dictionary:
	if camp:
		return {}
	if ramp_want and ramp < 1.0 or ramp_shut and ramp > 0.0:
		return {"label": "Ramp moving", "icon": "down" if ramp_want else "up", "off": true}
	if ramp > 0.0:
		return {"label": "Close ramp", "icon": "up", "off": _needed()}
	if at_back(main.captain.position):
		return {"label": "Open ramp", "icon": "down", "off": false}
	return {"label": "To the ramp", "icon": "legs", "off": false}


## what that button does, as steps for valley_main
func ramp_steps() -> Array:
	if ramp > 0.0:
		ramp_want = false
		ramp_shut = true
		return []
	var out := []
	var here: Vector3 = main.captain.position
	var l := to_local(Vector3(here.x, position.y, here.z))
	if not at_back(here):
		for w in way_round(here):
			out.append({"k": "walk", "to": w, "max": 9.0})
		out.append({"k": "call", "fn": func(): _face(main.captain, main.cs)})
		return out
	if l.x > FOOT_X + 0.3 and absf(l.z) < 1.5:          # it would come down on him: a step back first
		out.append({"k": "walk", "to": to_global(Vector3(FOOT_X, 0, l.z)), "max": 3.0, "cancel": false})
	out.append({"k": "call", "fn": func():
		_face(main.captain, main.cs)
		ramp_want = true})
	return out


func _face(body: Node3D, cs: CaptainSprite) -> void:
	var f := global_basis.x
	cs.facing = Vector2(f.x, f.z).normalized()
	body.facing = cs.facing


func _use() -> bool:
	_use_t = 1.2
	return ramp_down()


## the steps valley_main plays for him: round to the ramp, wait for it, up it and out of sight
func board_steps(at_wheel: bool) -> Array:
	_use_t = 14.0
	var out := []
	var here: Vector3 = main.captain.position
	for w in way_round(here):
		out.append({"k": "walk", "to": w, "max": 9.0})
	out.append({"k": "until", "fn": _use, "max": 12.0})
	out.append({"k": "call", "fn": func(): main.cs.push = 0.85})
	out.append({"k": "deck", "to": IN_X, "spd": 1.9, "rover": self})
	out.append({"k": "call", "fn": func():
		main.cs.push = 0.7
		_use_t = 0.4
		get_in(at_wheel)})
	return out


var _told := false
func get_in(at_wheel := true) -> void:
	super(at_wheel)
	ramp_want = false
	if aboard and not _told and main.get("hud") != null:
		_told = true
		main.hud.toast("Left thumb drives. Right thumb aims the turret." if driving else "Right thumb aims the turret.", 5.0)


func leave_steps() -> Array:
	_use_t = 3.0
	return [{"k": "until", "fn": _use, "max": 14.0},
		{"k": "call", "fn": func():
			get_out()
			main.captain.position = _on_deck(IN_X, 0.0)
			main.cs.push = 0.85},
		{"k": "deck", "to": FOOT_X, "spd": 1.9, "rover": self},
		{"k": "call", "fn": func(): main.cs.push = 0.7}]


## one frame of walking along her deck and ramp towards x. true = there
func deck_walk(body: Node3D, x: float, spd: float, delta: float) -> bool:
	_use_t = maxf(_use_t, 1.0)
	var l := to_local(body.position)
	l.x = move_toward(l.x, x, spd * delta)
	l.z = move_toward(l.z, 0.0, spd * 0.4 * delta)
	body.position = _on_deck(l.x, l.z)
	return absf(l.x - x) < 0.01


func blocks(p: Vector3) -> bool:
	if super(p):
		return true
	if _checking or ramp < 0.3:
		return false
	var l := to_local(p)
	return l.x > -4.85 and l.x <= BODY_X.x and absf(l.z) < 0.85 + PERSON_R and p.y < position.y + 2.5


## the shadow: the wheels' footprint low down, the body higher and narrower
func _shadow_pts(b: Basis, run: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var h := 2.42 + (sprite as OutriderSprite).ride().x if sprite != null else BODY_H
	for e in [[-3.1, 3.15, 2.35, 0.0], [-3.0, 3.0, 2.3, 1.6], [-3.35, 2.9, 1.25, h], [-3.5, 3.7, 1.6, h * 0.55]]:
		for cx in [e[0], e[1]]:
			for cz in [-float(e[2]), float(e[2])]:
				var w := b * Vector3(cx, 0.0, cz)
				pts.append(Vector2(position.x + w.x, position.z + w.z) + run * (float(e[3]) / BODY_H))
	return pts


# ------------------------------------------------------------------ the turret
## the right stick: which way on the screen, as the left one steers her
func _turret_step(delta: float) -> void:
	_kick = move_toward(_kick, 0.0, delta * 9.0)
	var hs := Vector2.ZERO
	if aboard and main.get("hud") != null:
		hs = main.hud.hstick_raw
	if hs.length() > 0.25:
		var cam: Camera3D = main.rig.camera
		var r := Vector3(cam.global_basis.x.x, 0, cam.global_basis.x.z).normalized()
		var u := Vector3(-cam.global_basis.z.x, 0, -cam.global_basis.z.z).normalized()
		var w := r * hs.x + u * hs.y
		aim_want = atan2(-w.z, w.x)
		_aim_t = 0.0
	else:
		_aim_t += delta
		if _aim_t > (7.0 if aboard else 1.5) and _shots == 0 and not light_on:
			aim_want = heading                   # nobody aiming: it looks where she goes
	aim = rotate_toward(aim, aim_want, delta * 3.4)
	if _shots > 0:
		_shot_t -= delta
		if _shot_t <= 0.0:
			_shot_t = 0.11
			_shots -= 1
			_round()
	_spot.on = light_on and tool == "light"
	if _spot.on:
		_spot.power = lerpf(0.35, 1.7, clampf(float(main.get("night")) if main.get("night") != null else 0.0, 0.0, 1.0))
		var d := Vector3(cos(aim), -0.24, -sin(aim)).normalized()
		_spot.global_transform = Transform3D(Basis.looking_at(d, Vector3.UP), position + Vector3(cos(aim) * 1.1, 3.2, -sin(aim) * 1.1))


func next_tool() -> void:
	tool = TOOLS[(TOOLS.find(tool) + 1) % TOOLS.size()]
	light_on = tool == "light"
	_shots = 0


func fire_label() -> String:
	return {"gun": "Fire", "scan": "Scan", "light": "Light off" if light_on else "Light on"}[tool]


## the button (never the stick: "Aim-then-fire")
func fire() -> void:
	match tool:
		"scan":
			scan()
		"light":
			light_on = not light_on
		"gun":
			if ValleyMap.OUTPOST.grow(6.0).has_point(Vector2(position.x, position.z)):
				main.hud.toast("Not in town, Captain. The gun stays quiet here.")
				return
			if _shots == 0:
				_shot_t = 0.0
			_shots = mini(_shots + BURST, BURST * 2)
			_aim_t = 0.0


func _round() -> void:
	_kick = 1.0
	var pc = main.get("play")
	var cb = pc.get("combat") if pc != null else null
	if cb != null and cb.has_method("rover_shot"):
		var r: Dictionary = cb.rover_shot((sprite as OutriderSprite).muzzle() if sprite != null else position + Vector3(0, 3, 0), Vector2(cos(aim), -sin(aim)), GUN_REACH, GUN_HALF)
		r["car"] = Vector3(cos(heading), 0, -sin(heading)) * speed
	if main.critters != null:
		var rp := Vector2(position.x, position.z)
		for a in main.critters.animals:
			var ap: Vector3 = a["pos"]
			if a["state"] != "flee" and Vector2(ap.x, ap.z).distance_to(rp) < 110.0:
				main.critters._bolt(a, rp)


func scan() -> void:
	if _ping_t >= 0.0:
		return
	super()
