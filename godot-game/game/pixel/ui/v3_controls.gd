class_name V3Controls
extends Node
## Grigor 12-20 19:59Z controls round (main.ctl):
## - MOVE MODE: "stick" (directional: push the way to go) or "tap" (tap the land = go there, as in Version 2; a finger
##   kept down and dragged leads him along). Works the same on foot, in the rover and in the Brask: a tap sets a goal
##   and the goal drives the same stick the thumb would, so every rule (slopes, water, solids, flight) still holds.
## - ALTITUDE MODE: "stick" (Version 2's twin sticks: the right thumb is the height stick, the throttle in FLIGHT;
##   the default since 12-21), "buttons" (the CLIMB / DESCEND rocker) or "slider" (an altimeter: drag to the height
##   wanted and she climbs or sinks to it and holds it there).
## Both are saved on the phone (user://v3_controls.cfg).
## ON FOOT the two move modes are Version 2's (Grigor 12-21 22:53Z: "I want it to work exactly how it worked in V2 ...
## switch between directional controls like joysticks ... or just simply tapping"), flipped by the corner switch:
##   "tap"   = CHILL (V2's default): tap = walk there, double tap = run there, drag anywhere = steer him directly (an
##             unseen stick), press and hold still = the action ring at that spot.
##   "stick" = ACTION: left thumb = the walk stick, right thumb = the look stick (he turns to face it), and the
##             bottom bar holds STANCE, ITEMS, ORDERS, PACK and MAP.

const CFG := "user://v3_controls.cfg"
const ALT_TOP := 1200.0             # the valley's FLIGHT ceiling (valley_main FLY_CEIL, 12-25); space comes with the space phase

var main: Node3D
var move_mode := "tap"                # V2's default on foot: Chill
var alt_mode := "stick"
const ALT_MODES := ["stick", "slider", "buttons"]
var goto = null                     # Vector3 on the land, or null
var goto_lead := false              # a finger is leading him (drag): keep walking toward it, never "arrive" early
var follow := false                ## he walks after somebody who leads (V3Asks): no ring on the ground
var alt_set = null                  # float m above ground (slider mode), or null = hold what she has
var _stuck_t := 0.0
var _last := Vector3.ZERO
var _best_left := INF               # on foot: the least way left so far, and how long since it shrank
var _best_goal = null
var _slow_t := 0.0
var routes_on := true               # link route=0: straight at it, as it was before 12-30
var _arrive_t := 0.0                # the goal ring fades out after arriving
var arrived_at := Vector3.ZERO
var used := false                   # he has tapped somewhere (the hint goes)
var goto_run := false               # on foot: a double tap runs there (V2); a single tap walks
var want_run := false               # set by the HUD for the next goto_screen (it saw a double tap)


## the bottom hint (TAP TO WALK ...) shows for HINT_S seconds in all, then never again (Grigor NOTE 12-24 15:07Z:
## "The hint at the bottom should disappear and not appear after a while"); saved, link hint=1 brings it back
const HINT_S := 14.0
var hint_t := 0.0
var hint_done := false


func hint_seen(dt: float) -> void:
	if hint_done:
		return
	hint_t += dt
	if hint_t >= HINT_S:
		hint_done = true
		_save()


var big_text := false               # settings (design system 12-24): text x1.3
var blue_crew := false              # settings: the crew colour blue 7cc4ff instead of teal


func setup(m: Node3D) -> void:
	main = m
	var c := ConfigFile.new()
	if c.load(CFG) == OK:
		big_text = bool(c.get_value("c", "big_text", false))
		blue_crew = bool(c.get_value("c", "blue_crew", false))
		hint_done = bool(c.get_value("c", "hint_done", false))
	if String(m.opts.get("hint", "0")) == "1":
		hint_done = false
	big_text = String(m.opts.get("bigtext", "1" if big_text else "0")) == "1"
	blue_crew = String(m.opts.get("bluecrew", "1" if blue_crew else "0")) == "1"
	V3Style.set_options(big_text, blue_crew)
	if c.load(CFG) == OK and not m.opts.has("move"):
		move_mode = String(c.get_value("c", "move2", "tap"))     # "move2" since Chill became the default (12-21)
		# "alt2" since the twin sticks came back (12-21): an old saved "buttons" was only ever the default, so it
		# moves to the sticks; a slider he chose stays
		var old := String(c.get_value("c", "alt", "buttons"))
		alt_mode = String(c.get_value("c", "alt2", "slider" if old == "slider" else "stick"))
	move_mode = String(m.opts.get("move", move_mode))
	alt_mode = String(m.opts.get("alt", alt_mode))
	routes_on = String(m.opts.get("route", "1")) != "0"


func _save() -> void:
	var c := ConfigFile.new()
	c.set_value("c", "move2", move_mode)
	c.set_value("c", "alt2", alt_mode)
	c.set_value("c", "big_text", big_text)
	c.set_value("c", "blue_crew", blue_crew)
	c.set_value("c", "hint_done", hint_done)
	c.save(CFG)


func toggle_option(which: String) -> void:
	if which == "big_text":
		big_text = not big_text
	elif which == "blue_crew":
		blue_crew = not blue_crew
	V3Style.set_options(big_text, blue_crew)
	_save()


func tap_mode() -> bool:
	return move_mode == "tap"


## does a tap on the land send what he moves there, now? (Grigor 12-23) On foot: his Chill pick. Driving: never (the
## left stick aims, the right lever drives). Flying: the stick always; a tap flies her there only with the gear down.
func taps_go() -> bool:
	match mover():
		"air":
			return not bool(main.get("_gear_up"))
		"rover":
			return false
	return tap_mode()


func set_move_mode(m: String) -> void:
	move_mode = m
	if m != "tap":
		clear_goto()
	_save()


func set_alt_mode(m: String) -> void:
	alt_mode = m
	alt_set = null
	_save()


func slider() -> bool:
	return alt_mode == "slider"


## the right thumb holds a height stick (Version 2's twin sticks)
func twin() -> bool:
	return alt_mode == "stick"


func next_alt_mode() -> String:
	var i := ALT_MODES.find(alt_mode)
	return ALT_MODES[(i + 1) % ALT_MODES.size()]


static func alt_label(m: String) -> String:
	return {"stick": "Height stick", "slider": "Height slider", "buttons": "Up/down buttons"}.get(m, m)


# ------------------------------------------------------------------ tap to go
## what moves now: "foot", "rover" (he drives), "air", or "" (nothing he steers)
func mover() -> String:
	if main.flight.phase == "air":
		return "air"
	if main.rover and main.rover.aboard:
		return "rover" if main.rover.driving else ""
	if main.riding() != null:
		return "rover" if main.play.rides.driving() else ""
	if main.captain.visible and not main.auto_busy():
		return "foot"
	return ""


func _at() -> Vector3:
	match mover():
		"air":
			return Vector3(main.core.pos.x, main.core.y, main.core.pos.y)
		"rover":
			return main.wheels().position
	return main.captain.position


## a tap (or a leading finger) on the screen: the land under it becomes the goal
func goto_screen(sp: Vector2, lead := false) -> bool:
	if mover() == "":
		return false
	if not lead and main.get("fleet") != null and not main.fleet.others.is_empty():
		var on = ground_hit(sp)
		if on != null:
			main.fleet.tapped(on)          # another of his ships: from here on she is the one he means
	if not lead and main.has_method("ship_tap") and main.ship_tap(sp):      # inside the ship: her deck, or the way out
		want_run = false
		used = true
		goto_lead = false
		goto_run = false
		_stuck_t = 0.0
		_last = _at()
		return true
	var hit = ground_hit(sp)
	if hit == null:
		return false
	goto = hit
	goto_lead = lead
	goto_run = want_run
	want_run = false
	used = true
	_stuck_t = 0.0
	_last = _at()
	return true


func clear_goto() -> void:
	if goto != null:
		arrived_at = goto
		_arrive_t = 0.6
	goto = null
	goto_lead = false


func ground_hit(sp: Vector2):
	var cam: Camera3D = main.rig.camera
	var o := cam.project_ray_origin(sp)
	var d := cam.project_ray_normal(sp)
	var t := 0.0
	var step := 1.5 if mover() != "air" else 4.0
	for i in 600:
		var p := o + d * t
		if p.y <= main.ground.height_at(p.x, p.z):
			return Vector3(p.x, main.ground.height_at(p.x, p.z), p.z)
		t += step
	return null


## each frame, before the walk / drive / flight step: the goal drives the stick when no thumb is on it
func pre(delta: float) -> void:
	_arrive_t = maxf(_arrive_t - delta, 0.0)
	if main.rover:
		main.rover.no_reverse = false
	if goto == null:
		return
	var mv := mover()
	if mv == "" or (main.hud != null and main.hud.stick_on):
		if mv == "":
			goto = null
		return
	var at := _at()
	var d := Vector2(goto.x - at.x, goto.z - at.z)
	var dist := d.length()
	var near: float = {"foot": 0.45, "rover": 4.0, "air": 9.0}[mv]
	# on foot he finds his way (Grigor 12-30 05:17Z "not have my character run into walls"): pixel/play/v3_walk.gd gives the
	# next corner to head for and how far there is still to go. A finger leading him steers him directly, as before
	var nav := {}
	if mv == "foot" and not goto_lead and routes_on:
		nav = main.walker().lead(at, goto, delta)
		if bool(nav["wait"]):
			main._stick = Vector2.ZERO
			_stuck_t = 0.0
			_last = at
			return
		dist = nav["left"]
		d = Vector2(nav["aim"].x - at.x, nav["aim"].z - at.z)
	if dist < near and not goto_lead and (mv != "air" or (main.core.vel as Vector2).length() < 3.0):
		clear_goto()
		main._stick = Vector2.ZERO
		return
	# stuck against something (a wall, the cliff, deep water) for a moment: stop trying
	if Vector2(at.x - _last.x, at.z - _last.z).length() < 0.02 * maxf(delta * 30.0, 1.0):
		_stuck_t += delta
	else:
		_stuck_t = 0.0
	_last = at
	if not nav.is_empty():
		# no nearer for a while (sliding to and fro against something the way-finder does not know): look for another way
		if dist < _best_left - 0.3 or goto != _best_goal:
			_best_left = dist
			_best_goal = goto
			_slow_t = 0.0
		elif play_free():
			_slow_t += delta
		if _stuck_t > 0.5 or _slow_t > 3.0:
			_stuck_t = 0.0
			_slow_t = 0.0
			_best_left = INF
			if not main.walker().stuck(at, nav["aim"]):
				BugReports.tell("gave up walking", "near %d, %d" % [roundi(at.x / 5.0) * 5, roundi(at.z / 5.0) * 5], {"to": str(goto)})
				clear_goto()
			main._stick = Vector2.ZERO
			return
	elif mv != "air" and _stuck_t > (1.4 if mv == "foot" else 3.0):
		clear_goto()
		main._stick = Vector2.ZERO
		return
	# ground direction -> stick (the inverse of the walk's camera mapping: x along screen right, y along screen up)
	var cam: Camera3D = main.rig.camera
	var r := Vector2(cam.global_basis.x.x, cam.global_basis.x.z).normalized()
	var u := Vector2(-cam.global_basis.z.x, -cam.global_basis.z.z).normalized()
	var w := d.normalized()
	if not nav.is_empty() and dist > 0.6:
		w = _shoulder(at, w)
	var sv := Vector2(w.dot(r), w.dot(u))
	var mag := 0.0
	match mv:
		"foot":
			mag = (1.0 if goto_run else 0.84) if dist > 1.5 else 0.5     # V2: walk there, double tap runs; last steps slow
		"rover":
			mag = clampf(dist / 25.0, 0.35, 1.0)
			main.rover.no_reverse = dist > 30.0          # a short hop back = reverse; far behind = turn round
			# off the gas once she could only just stop in time (thumb-off brakes at ~4 m/s2)
			if absf(float(main.rover.speed)) > sqrt(2.0 * 3.4 * maxf(dist - near * 0.5, 0.0)):
				var fwd := Vector2(cos(main.rover.heading), -sin(main.rover.heading))
				if fwd.dot(w) > 0.7:
					main._stick = Vector2.ZERO
					return
		"air":
			# a big ship has to start braking early: aim for the speed she can still stop from, push against her drift
			var vel: Vector2 = main.core.vel
			var want := w * minf(45.0, sqrt(2.0 * 2.2 * maxf(dist - near * 0.5, 0.0)))
			var e := want - vel
			var es := Vector2(e.dot(r), e.dot(u)) / 9.0
			main._stick = es.limit_length(1.0)
			return
	main._stick = sv.normalized() * mag


## a corner under his shoulder on the way: he steps round it instead of leaning on it
func _shoulder(at: Vector3, w: Vector2) -> Vector2:
	if main._solid(at):
		return w
	for turn in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
		var q := w.rotated(turn)
		if not [0.24, 0.16, 0.08].any(func(l): return main._solid(at + Vector3(q.x, 0.0, q.y) * l)):      # (the ramp's rail is thin)
			return q
	return w


## can he walk at all just now (not knocked down, sliding or getting up)?
func play_free() -> bool:
	return main.play == null or not main.play.on("moves") or not main.play.moves.holds(main.cs)


## the destination ring's strength (1 while going, fades after arriving)
func ring_alpha() -> float:
	if follow:
		return 0.0
	if goto != null:
		return 1.0
	return _arrive_t / 0.6


func ring_at() -> Vector3:
	return goto if goto != null else arrived_at


# ------------------------------------------------------------------ altitude slider
## slider value 0..1 <-> metres above ground (more room low down, where it matters)
## the ceiling of the slider: the planet's when there is one
static var planet_top := 0.0
static func top() -> float:
	return maxf(ALT_TOP, planet_top)


static func alt_of(v: float) -> float:
	v = clampf(v, 0.0, 1.0)
	return top() * v * v


static func v_of(alt: float) -> float:
	return sqrt(clampf(alt / top(), 0.0, 1.0))


## flight step: hold or chase the set height (slider mode)
func fly_goal() -> Variant:
	if not slider() or alt_set == null:
		return null
	var err: float = float(alt_set) - float(main.flight.alt)
	if absf(err) < 0.3:
		return 0.0
	# brisk far off, gentle close in (a big freighter settling onto her height)
	var up_max := 16.0
	var down_max := 12.0
	return clampf(err * 0.45, -down_max, up_max)
