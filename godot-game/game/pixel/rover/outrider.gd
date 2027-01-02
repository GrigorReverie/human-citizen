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

const IN_X := -2.5                   # past here (along her) somebody is inside and out of sight
const FOOT_X := -5.4                 # clear of the ramp's end
const TAIL_Z := 3.1                  # this far out they walk round her
const SPOTS := [Vector3(2.25, 0.9, -0.56), Vector3(2.25, 0.9, 0.56), Vector3(0.55, 0.9, -0.86), Vector3(0.55, 0.9, 0.86), Vector3(-0.2, 0.9, -0.86), Vector3(-0.2, 0.9, 0.86)]


# what she can do comes from parts any other vehicle can carry too (pixel/library/abilities/); the names under them are hers
var turret: TurretPart
var pole := MastPart.new()
var settle := SettlePart.new()
var low: float:
	get: return settle.low
	set(v): settle.low = v
var ramp: float:
	get: return settle.ramp
	set(v): settle.ramp = v
## the scanning mast (Grigor 12-30: "deploy the mast just for scanning and then retract it"): his to set, 0 down .. 1 up
var mast: float:
	get: return pole.k
	set(v): pole.k = v
var mast_want: bool:
	get: return pole.want
	set(v): pole.want = v
## Grigor NOTE 12-30: "I should have an option to lower and raise the rover so I can set if it stays up or down. When down
## it moves really slow and turn radius should be bigger". His to set; getting in and out never changes it. Low is the
## boarding height (12-30: "I want it to be ready for boarding low. Not a new low level")
var stay_low: bool:
	get: return settle.stay_low
	set(v): settle.stay_low = v
## "I want a way to get to the back and press a button to open the ramp": he opened it / he shut it, from outside
var ramp_want: bool:
	get: return settle.want
	set(v): settle.want = v
var ramp_shut: bool:
	get: return settle.shut
	set(v): settle.shut = v
var tool: String:
	get: return turret.tool
	set(v): turret.tool = v
var light_on: bool:
	get: return turret.light_on
	set(v): turret.light_on = v
var aim: float:
	get: return turret.aim
	set(v): turret.aim = v
var aim_want: float:
	get: return turret.aim_want
	set(v): turret.aim_want = v
## her paint, and the paints that are his (Grigor 12-30: "Default should be factory"; the others "I can later earn or purchase
## at stores": those call unlock_paint)
var paint := "factory"
var paints: Array = ["factory", "sand"]
var _use_t := 0.0                    # s left that somebody needs the way in
var _wait_said := -99.0
var _t := 0.0
var _go_t := {}                      # name -> s until they come down the ramp
var _outs: Array = []                # everybody getting out together: the ring
var _ring := false
var _swheel := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _squat := 0.0
var _v_was := 0.0


func _init() -> void:
	take(RoverKind.outrider())
	settle.low_v = kind.low_v


func _make_sprite() -> void:
	var o := OutriderSprite.new()
	o.name = "Outrider"
	o.pieces = main.pieces
	o.ghost = main.opts.get("rghost", "1") != "0"
	if main.opts.get("roverhd", "1") == "0":
		o.hd_pack = ""
	sprite = o
	add_child(o)
	_pics = o


# ------------------------------------------------------------------ how she is drawn (a trial, Grigor 01-01)
## "pictures" = as before; "solid" = the same rover as one real model (pixel/rover/outrider_solid.gd); "both" = the model
## stands and turns beside the pictures, nearer to the camera. TESTING, Ships, or link rover_look=solid|both
const LOOKS := [["pictures", "Today's"], ["solid", "3D"], ["both", "Side by side"]]
const BESIDE := 9.0                  # m apart
const SAME := ["heading", "pitch", "roll", "low", "mast", "ramp", "bob", "steer", "spin", "turret", "tool", "kick", "lamps", "hold", "lift"]
var look := "pictures"
var _pics: OutriderSprite
var _solid: OutriderSolid


func set_look(to: String) -> void:
	if to == look or _pics == null or not ["pictures", "solid", "both"].has(to):
		return
	look = to
	if to != "pictures" and _solid == null:
		_solid = OutriderSolid.new()
		_solid.name = "OutriderSolid"
		_solid.pieces = main.pieces
		_solid.key = "outrider_solid"
		_solid.ghost = main.opts.get("rghost", "1") != "0"
		add_child(_solid)
		_solid.set_paint(paint, true)
	_pics.visible = to != "solid"
	if _solid != null:
		_solid.visible = to != "pictures"
		_solid.aside = _pics._hb * BESIDE if to == "both" else Vector3.ZERO
	sprite = _solid if to == "solid" else _pics
	_shadow.blob_only = to == "solid"
	_place(0.0)


## the model beside her does what she does
func _twin() -> void:
	for p in SAME:
		_solid.set(p, _pics.get(p))
	_solid.global_position = position
	_solid.aside.y = main.ground.height_at(position.x + _solid.aside.x, position.z + _solid.aside.z) - position.y
	_solid.wheel_y = _pics.wheel_y.duplicate()
	_solid.pose()


func _ready() -> void:
	turret = TurretPart.new(main, self)
	super()
	name = "Outrider"
	turret.face(heading)
	low = 1.0
	(_shadow.blob.mesh as QuadMesh).size = Vector2(9.0, 6.0)
	paint_from({"paint": main.opts.get("rover_paint", "factory"), "paints": str(main.opts.get("rover_paints", "")).split(",", false)})
	for i in _lamps.size():
		var side := -1.0 if i == 0 else 1.0
		_lamps[i].transform = Transform3D(Basis.looking_at(Vector3(1.0, -0.12, 0.08 * side).normalized(), Vector3.UP), Vector3(4.0, 1.7, 0.8 * side))
	_camp_lamp.position = Vector3(-3.1, 3.4, 0.0)
	turret.add_light()
	set_look(str(main.opts.get("rover_look", "pictures")))


# ------------------------------------------------------------------ the scanning mast
## true while it is all the way up: her scan reaches furthest then (the ranges are the scan's own business)
func mast_up() -> bool:
	return pole.up()


## up or down. What she says when it can't go up ("" = done)
func set_mast(on: bool) -> String:
	var no := pole.ask(on, absf(speed) > 0.5 or auto_to != null, main.get("_rover_hold") != null)
	if no != "":
		return no
	if on and aboard:
		tool = "scan"                        # the big button is the scan she is putting it up for
	return ""


func _mast_step(delta: float) -> void:
	pole.step(delta, camp or main.get("_rover_hold") != null)      # (the camp puts up its own)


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
	if _solid != null and _solid != sprite:
		_solid.set_paint(id)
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
	if sprite == null or _shadow == null:
		return
	var o := sprite as OutriderSprite
	var b := Basis(Vector3.UP, heading)
	var i := 0
	# (she stands on her own wheels: each follows the land under it, as far as its arm reaches)
	var k := 1.0 - exp(-delta * 18.0) if delta > 0.0 else 1.0
	for w in WHEELS:
		var g: Vector2 = WHEELS[w]
		var p := position + b * Vector3(g.x, 0, g.y)
		var g_y: float = maxf(ride.body.bed[i], position.y - 0.10) if ride != null and ride.on else main.rover_ground(p.x, p.z) - steady.dig
		_swheel[i] = lerpf(_swheel[i], clampf(g_y - position.y, -0.75, 0.75), k)
		o.wheel_y[i] = _swheel[i]
		i += 1
	# the push and the brakes show: nose up as she pulls away, down as she stops
	if delta > 0.0:
		var ac := (speed - _v_was) / delta
		_v_was = speed
		_squat = lerpf(_squat, clampf(ac * 0.007, -0.05, 0.05), 1.0 - exp(-delta * 6.0))
	o.global_position = position
	o.heading = heading
	if ride != null:
		ride.paint(o)
	var sag: Vector2 = main.play.breaks.sag if main.get("play") != null and main.play.breaks != null else Vector2.ZERO
	o.pitch = _pitch + _squat + sag.y
	o.roll = _roll + sag.x                       # (right side up +. Until 01-01 it was turned round: on any side slope she leaned out over her low wheels)
	o.sunk = steady.dig if steady.dig > 0.03 and (ride == null or not ride.on) else 0.0
	o.low = _sits()
	o.ramp = ramp
	o.mast = mast
	o.steer = steer * 0.8
	o.spin = _spin
	o.bob = sin(_t * 37.0) * 0.006 if aboard and absf(speed) < 0.3 and low < 0.5 else 0.0
	o.turret = aim
	o.tool = tool
	o.kick = turret.kick
	o.hold = main.rover_indoors()


## how low her body sits: on its way down for the ramp, or drawn down into the water, her wheels tucked up, while she floats
func _sits() -> float:
	return maxf(low, ride.tuck) if ride != null else low


func _dress(delta: float) -> void:
	_t += delta
	_mast = 1.0                          # the scanner sits in the turret: always ready
	_ways(delta)
	_mast_step(delta)
	turret.step(delta)
	var o := sprite as OutriderSprite
	if o == null:
		return
	var night: float = main.get("night") if main.get("night") != null else 0.0
	o.lamps = 1.0 if _lamps[0].on or aboard else 0.25 + 0.5 * night
	o.turret = aim
	o.tool = tool
	o.kick = turret.kick
	o.sunk = steady.dig if steady.dig > 0.03 and (ride == null or not ride.on) else 0.0
	o.low = _sits()
	o.ramp = ramp
	o.mast = mast
	o.pose()
	if look == "both":
		_twin()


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
	return settle.down()


## the body first, all the way, then the ramp; up again the other way round. Empty and open she stays open
func _ways(delta: float) -> void:
	_use_t = maxf(0.0, _use_t - delta)
	settle.step(delta, speed, (_needed() or camp) and (ride == null or not ride.deep()), not aboard and crew_aboard() == 0, auto_to != null, driven())


## somebody has her under way: him at the wheel, or Rook on a trip. Otherwise she sits low (12-30: "If there is no one
## driving . It should be low by default")
func driven() -> bool:
	return driving or auto_to != null


func set_low(on: bool) -> void:
	stay_low = on


func _top() -> float:
	var load: float = main.play.ore.rover_factor() if main.get("play") != null and main.play.ore != null else 1.0      # (ore in her bed, a blast she took)
	if main.get("play") != null and main.play.breaks != null:
		load *= main.play.breaks.top()                    # (a flat tyre, a boiling engine: V3Breakdowns)
	return (kind.low_v if stay_low else lerpf(VMAX, kind.low_v, low)) * load


func _lock() -> float:
	if _unstick_t > 0.0:
		return STEER_MAX             # working herself off a rock: all the lock she has, or she never gets round it
	return lerpf(STEER_MAX, kind.low_lock, low)


func _held(_delta: float) -> bool:
	if main.get("play") != null and main.play.mine != null and main.play.mine.holds_rover():
		return true                      # cutting a rock: she stays exactly where he stopped her
	if pole.holds(driving and main._stick.length() > 0.3 or auto_to != null,          # off again with the mast up: it folds first, then she rolls
			func(): _say("Rook: Mast's coming down first." if crew.has("Rook") and crew["Rook"]["state"] == "in" else "Mast coming down first.")):
		return true
	if not _needed() and ramp <= 0.0:                    # (low is slow, but she rolls: she rises as she goes)
		return false
	if (driving and main._stick.length() > 0.3 or auto_to != null) and _needed() and _t - _wait_said > 7.0:
		_wait_said = _t
		_say("Rook: Hold on, the ramp's down." if crew.has("Rook") and crew["Rook"]["state"] == "in" else "The ramp is still down.")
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
	if _stay_dry():
		return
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
	var aboard_ship: bool = main.rover_zone() != ""            # (beside the ship's own RAMP UP / RAMP DOWN)
	if camp or ride != null and ride.deep():
		return {}
	if ramp_want and ramp < 1.0 or ramp_shut and ramp > 0.0:
		return {"label": "Ramp moving", "icon": "down" if ramp_want else "up", "off": true}
	if ramp > 0.0:
		return {"label": "Close rover" if aboard_ship else "Close ramp", "icon": "up", "off": _needed()}
	if at_back(main.captain.position):
		return {"label": "Open rover" if aboard_ship else "Open ramp", "icon": "down", "off": false}
	return {"label": "To the rover" if aboard_ship else "To the ramp", "icon": "legs", "off": false}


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
	var out := []
	if ride != null and ride.deep():                  # the ramp stays shut: up her side and in by the roof hatch
		var l := to_local(Vector3(main.captain.position.x, position.y, main.captain.position.z))
		out.append({"k": "walk", "to": to_global(Vector3(clampf(l.x, -2.0, 2.0), 0, TAIL_Z * (1.0 if l.z >= 0.0 else -1.0))), "max": 9.0})
		out.append({"k": "wait", "dur": 0.5})
		out.append({"k": "call", "fn": func(): get_in(at_wheel)})
		return out
	_use_t = 14.0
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
	if ride != null and ride.deep():                  # out by the roof hatch and over the side, into the water
		return [{"k": "wait", "dur": 0.5}, {"k": "call", "fn": func():
			get_out()
			var p := to_global(Vector3(0.4, 0, TAIL_Z))
			p.y = main.ground.height_at(p.x, p.z)
			main.captain.position = p}]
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
func muzzle() -> Vector3:
	return (sprite as OutriderSprite).muzzle() if sprite != null else position + Vector3(0, 3, 0)


func next_tool() -> void:
	turret.next_tool()


func fire_label() -> String:
	return turret.label()


func fire() -> void:
	turret.fire()


func scan() -> void:
	if _ping_t >= 0.0:
		return
	super()
