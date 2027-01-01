class_name ShipAloft
extends RefCounted
## He walks about inside her while Ines flies (Grigor 12-31: "a way for me to ask Ines to fly us to location while I still walk
## around the brass ... When I'm inside the brass, the outside should disappear and not be rendered ... that should be the view
## regardless of what it actually is facing"). Any ship with rooms (ShipKind.decks) can.
##
## While he is on his feet in her in the air (on), her inside stands still at NOWHERE, a flat empty spot no ship ever flies
## over: floors, doors, lift, ladders, crew, systems and beds work exactly as on the ground, because for all of them she is
## parked there (main._parked, main._ship_at). The flight itself runs on by itself in main.core, out in the real world; no
## picture of it is made, no land is loaded. Whoever has to know that she flies asks main.in_air() / main.landed(), and where
## he really is main.where().
##
## Between the two pictures the land goes dark (out_k, valley_main._day), and in the dark they trade places:
##   sit_down   the roof closes, the view goes out, she turns to her real heading, the land comes up
##   rise       the same backwards, then he gets up; Ines has her
##   lift       Ines takes her up off the ground while he walks about
##   touch_down she sets her down while he walks about

const NOWHERE := Vector3(-45000.0, 10.0, 0.0)      # outside every stretch of numbers the flight uses (Planet.jump)
const ROOM := 90.0
const DARK := Color(0.022, 0.026, 0.034)
const HIDE_S := 0.8
const SHOW_S := 1.0
## Grigor 2027-01-01: "make sure that the timing between rotating the ship and then revealing the interior isn't too long. It has
## a smooth transition too": the turn, the pods, the view and the light run into each other, nothing waits for another to end
const TURN_S := 1.2
const TURN_FROM := 0.3              # so dark it is when she starts to turn back ..
const SHOW_FROM := 0.7              # .. and so far round she is when the land starts to come up
const ROOF_S := 0.45                # s her roof takes to lift off, or close (WalkIn)
const VIEW_IN := 2.4                # how fast the view goes in and out meanwhile (the rig's own pace is 0.8)
const VIEW_OUT := 1.3
const PODS_S := 0.7                 # s her pods take to swing down or level on the parked picture
const UP_M := 60.0                  # m she climbs to when she only takes her up
const WAIT_S := 40.0                # s she waits for those who are still on their way in (he can see them come, so nobody is put there)
const CLEAR_S := 14.0               # s she waits for him to step off the ramp

## what the flight code moves when there is no picture of her: legs and pods
class Frame:
	var gear := 0.0
	var tilt := 1.0
	func set_tilt_goal(v: float) -> void:
		tilt = clampf(v, 0.0, 1.15)

var main
var on := false                      # on his feet inside, in the air
var phase := ""                      # "" or what is going on: close turn show | hide open | board leave | arrive
var out_k := 0.0                     # 0 the land as ever .. 1 dark
var turn_k := 1.0                    # how far the picture has turned from the landed way round (0) to her real heading (1)
var body := Frame.new()
var _t := 0.0
var _told := false
var shut := false                    # she is going: the ramp is not let down again for anybody
var _hidden := false
var _out := []                       # what went with the light
var _squares_out := false


func _init(m) -> void:
	main = m


## can he leave the seat now?
func can_rise() -> bool:
	return main.steps and main.sk.decks != null and main.sk.seat != null and main.core != null and main.ship != null and phase == "" \
		and not (main._landing and main.flight.alt < 40.0) and main.flight.alt > 12.0


## something is changing over: no other order just now
func busy() -> bool:
	return phase != ""


## walk_in: her roof is on during these, whoever sits in her
func roof_on() -> bool:
	return phase == "close"


## with her legs out the flying picture (BraskSprite) has its pods down, whatever their angle
func _pods_down(h) -> bool:
	return h.gear <= 0.5


## getting up: her pods swing level on the way, as they are on the picture her roof lifts off from
func levelling() -> bool:
	return phase == "hide"


## the crew come aboard (ShipYard)
func boarding() -> bool:
	return phase in ["board", "leave"]


# ------------------------------------------------------------------ the frame (before anything else moves)
func tick(delta: float) -> void:
	delta = minf(delta, 0.1)
	if phase == "" and not on:
		return
	_t += delta
	match phase:
		"close":
			main._fly_view()
			main._pods_goal = 1.0 if _pods_down(body) else 0.0
			if (main.walk_in == null or main.walk_in.fade <= 0.0) and main._pods_k == main._pods_goal:
				_to_air()
		"turn":
			turn_k = minf(turn_k + delta / TURN_S, 1.0)
			if turn_k >= SHOW_FROM and (main.dressed(main.rig.camera.size * 0.7 + 40.0) or _t > 5.0):
				_go("show")
		"show":
			turn_k = minf(turn_k + delta / TURN_S, 1.0)
			out_k = maxf(out_k - delta / SHOW_S, 0.0)
			if out_k <= 0.0 and turn_k >= 1.0:
				_go("")
		"hide":
			out_k = minf(out_k + delta / HIDE_S, 1.0)
			turn_k = maxf(turn_k - delta / TURN_S, 0.0) if out_k > TURN_FROM else turn_k
			main.ship.tilt = move_toward(main.ship.tilt, 0.0, delta * 0.6)      # (and as much again by herself: levelling())
			if out_k >= 1.0 and turn_k <= 0.0 and (main.ship.tilt < 0.06 or _pods_down(main.ship)):
				_to_rooms()
		"open":
			if main.walk_in != null and main.walk_in.is_inside("ship") and main.walk_in.fade >= 1.0:
				_go("")
				main.aboard_parked = false
				main._leave_seat()
				main._auto_what = "Getting up"
		"board":
			_board()
		"leave":
			out_k = minf(out_k + delta / HIDE_S, 1.0)
			if out_k >= 1.0:
				_off_the_ground()
		"arrive":
			if _t < 0.4 or _t < 5.0 and not main.dressed():
				return
			out_k = maxf(out_k - delta / SHOW_S, 0.0)
			if out_k <= 0.0:
				_go("")
	main.rig.boost_s = VIEW_IN if phase in ["hide", "open"] else VIEW_OUT if phase in ["close", "turn"] else 0.8
	_dark()
	_put_out()
	if on and main.core != null:
		_hold()


func _go(p: String) -> void:
	shut = false
	_told = false
	phase = p
	_t = 0.0


## nowhere to go: she stops and hangs there. Somewhere to go: she goes
func _hold() -> void:
	var c: FlightCore = main.core
	if main._landing:
		return
	if not c.pilot:
		c.take_pilot(true)
	if c.dest != null:
		c.stop = false
		return
	c.stop = true
	if c.mode == "flight" and not c.locked():
		c.toggle_mode(main.flight.alt)


## the land and what grows on it is not drawn in the dark, and while he is at NOWHERE there is none
func _dark() -> void:
	var h := out_k >= 1.0
	if h == _hidden:
		return
	_hidden = h
	main.ground.visible = not h
	if main.grass != null:
		main.grass.visible = not h
	main.hf.mark_dirty()


## people, animals, trucks, fires and her rover out there have light of their own: they go as it gets dark and come back
## with it. In full dark the houses and lamps are not drawn either
func _put_out() -> void:
	var dark := out_k > 0.35 and not on
	if dark and _out.is_empty():
		var l := [main.folk, main.critters, main.get("fauna"), main.get("_fire"), main.get("_halo")]
		if main.rover != null and main.rover_zone() != "hold":
			l.append(main.rover)
		if main.land.traffic != null:
			for c in main.get_children():
				if c is Truck:
					l.append(c)
		for n in l:
			if n != null and n.visible:
				n.visible = false
				_out.append(n)
	elif not dark and not _out.is_empty():
		for n in _out:
			if is_instance_valid(n):
				n.visible = true
		_out = []
	if _hidden or _squares_out:
		_squares_out = _hidden
		for k in main.pieces.chunks:
			if k is Vector2i:
				main.pieces.chunks[k].visible = not _hidden


## colours in the dark: everything but her own pictures (valley_main._day). [grade, haze colour, haze]
func shade(m: ShaderMaterial, gr: Color, haze: Color, k: float) -> Array:
	if out_k <= 0.0 or on or _hers().has(m):          # (on: whatever is drawn now stands in her)
		return [gr, haze, k]
	return [gr * (1.0 - out_k), haze.lerp(DARK, out_k), k * (1.0 - out_k)]


func _hers() -> Array:
	return _atlases().map(func(a): return main.pieces.mats[a])


## her own sheets: the parked picture, her decks and their doors
func _atlases() -> Array:
	var pre: String = main.sk.decks._pre + "_" if main.sk.decks != null else "?"
	return main.pieces.mats.keys().filter(func(a): return a in main.sk.pic_atlases() or String(a).begins_with(pre) and String(a).ends_with("_cut"))


# ------------------------------------------------------------------ the pilot's seat, in the air
## he is in the seat (valley_main._seat_then)
func sit_down() -> void:
	main.aboard_parked = true
	main._sit()
	_go("close")


## her roof is on: from here on she is the flying picture, out where she really is
func _to_air() -> void:
	var c: FlightCore = main.core
	carry(Vector3(c.pos.x, c.y, c.pos.y))
	main.aboard_parked = false
	on = false
	_nowhere(false)
	c.stop = main._landing
	main._make_ship()
	main.ship.gear = body.gear
	main.ship.tilt = main._pods_k                # (they swing down while she turns)
	main._rover_away()
	main.pieces.done_with(_atlases())
	turn_k = 0.0
	main._up_there()
	_go("turn")


## LEAVE SEAT in the air
func rise() -> void:
	if not can_rise():
		return
	var c: FlightCore = main.core
	if main.ctl:
		main.ctl.clear_goto()
		main.ctl.alt_set = null
	if not main._landing:
		c.vy_goal = null
	if not c.pilot and not main._landing:
		c.take_pilot(true)
		c.dest = null
	main.ines_says("I have her, Captain." if c.dest == null else "I have her. Stretch your legs, Captain.", 3.0)
	_go("hide")


func _to_rooms() -> void:
	body.gear = main.ship.gear
	body.tilt = main.ship.tilt
	var was: Vector3 = Vector3(main.core.pos.x, main.core.y, main.core.pos.y)
	main._hand_done()
	main.lights.landing.clear()
	main.ship.queue_free()
	main.ship = null
	main._shadow_card()
	_nowhere(true)
	main._ship_at = NOWHERE
	main.rig.shift(NOWHERE - was)
	on = true
	main._parked = true
	main.flight.phase = "ground"
	main.ramp_open = false
	main._ramp_want = false
	main._shut_k = 1.0
	main._pods_k = 1.0 if _pods_down(body) else 0.0
	main._pods_goal = 0.0
	main._set_parked_picture_at(NOWHERE)
	main._rover_back()
	main.aboard_parked = true
	main._sit()
	if main.sk.decks != null:
		main.sk.decks.level = "up"
	main.rig.target = main.captain
	main.rig.boost = 1.0
	main.rig.tier_boost = 1.0
	turn_k = 1.0
	_go("open")


# ------------------------------------------------------------------ up and down with him on his feet
## is he well inside her?
func aboard() -> bool:
	return main.captain.visible and main.sk.decks != null and main.sk.decks.level != "" and not main.aboard_parked


## Ines takes her up as soon as everybody is in and the ramp is shut. He goes on with what he is doing
func lift() -> String:
	if on or busy() or main.core != null or not aboard():
		return ""
	if main.ramp_open and main._rover_on_ramp():
		return "The rover stands on the ramp, so it can't come up. Drive it all the way in, or off."
	_go("board")
	return "Taking her up, Captain. Hold on to something."


func _board() -> void:
	if main._ramp_move > 0.0:
		return
	if not aboard():
		_stay("You're still out there, Captain. I'll wait.")
		return
	var cr = main.play.crew if main.play != null else null
	if main.ramp_open:
		if cr != null and cr.yard.boarding() and _t < WAIT_S:
			if not _told:
				_told = true
				main.ines_says("A moment, Captain. Somebody's still on the way in.", 3.5)
			return
		if main._on_ramp() != "":
			if _t > WAIT_S + CLEAR_S:
				_stay("Somebody's on the ramp. Tell me when it's clear.")
			return
		main.ramp_toggle(false)
		shut = true
		return
	if main.sk.decks.riding():
		return
	main.sk.decks.car_to = maxf(main.sk.decks.car_to, main.sk.decks.stop_y("main"))       # the lift comes up off the ground
	if main.sk.decks.car_y < main.sk.decks.stop_y("main") - 0.01:
		return
	_go("leave")


func _stay(line: String) -> void:
	_go("")
	main.ines_trip = false
	main.ines_says(line, 4.0)


func _off_the_ground() -> void:
	var at: Vector3 = main._ship_at
	main._make_core()
	body.gear = 0.0
	body.tilt = 1.0
	main.core.pos = Vector2(at.x, at.z)
	main.core.y = at.y
	main.core.h = 0.0
	main.core.vy_goal = 6.0
	main.core.take_pilot(true)
	main._landing = false
	if main.play != null and main.play.crew != null:
		main.play.crew.all_aboard()
	_nowhere(true)
	carry(NOWHERE)
	on = true
	_bump(0.10)
	_go("")


## the legs touch (valley_main._fly_core)
func touch_down(gy: float) -> void:
	var at := Vector3(main.core.pos.x, gy, main.core.pos.y)
	var belly: bool = body.gear > 0.5
	main.lights.landing.clear()
	main.core = null
	on = false
	_nowhere(false)
	carry(at)
	main._landing = false
	main._pad_snap = false
	main._gear_up = false
	main.flight.alt = 0.0
	main.engines_on = false
	if belly:
		main.belly_landing()
	_bump(0.18)
	main.ines_says("We're down, Captain.", 3.0)
	_go("arrive")


## a saved game: he was on his feet in here
func wake(lv: String, at: Vector2) -> void:
	out_k = 1.0
	_to_rooms()
	main.aboard_parked = false
	main.captain.visible = true
	main._stand_up()
	main.sk.decks.wake(lv, Vector2(NOWHERE.x, NOWHERE.z) + at)
	main.core.take_pilot(true)
	main.rig.snap()
	_go("")


# ------------------------------------------------------------------ changing places
func _nowhere(there: bool) -> void:
	main.ground.nowhere = Rect2(NOWHERE.x - ROOM, NOWHERE.z - ROOM, ROOM * 2.0, ROOM * 2.0) if there else Rect2()
	main.ground.nowhere_y = NOWHERE.y


## her inside and all in it to another place in the world, in one frame, the view with it: nothing on the screen moves
func carry(to: Vector3) -> void:
	var d: Vector3 = to - main._ship_at
	var rover_in: bool = main.rover_zone() == "hold"
	main._ship_at = to
	main.captain.position += d
	if main._seat != null:
		main._seat.position += d
	if main._foot_last != Vector3.INF:
		main._foot_last += d
	if main._auto_pos != null:
		main._auto_pos += d
	for s in main._auto:
		for k in ["to", "from"]:
			if s.get(k) is Vector3:
				s[k] += d
	if main.ctl:
		main.ctl.clear_goto()
	main.rig.shift(d)
	if rover_in:
		main.rover.position += d
	if main.play != null:
		if main.play.crew != null:
			main.play.crew.carry(d)
		if main.play.wear != null and main.play.wear.has_method("carry"):
			main.play.wear.carry(d)
		if main.play.cargo != null:
			main.play.cargo._dirty = true
		if main.play.kit != null:
			main.play.kit._work_at += Vector2(d.x, d.z)
	if main._pose != "":
		main._put_pose(to)
	main._place_room()
	main.hf.mark_dirty()


## felt through the floor
func _bump(k: float) -> void:
	main.rig._focus.y -= k           # the view drops with him and settles again
