class_name V3Crew
extends Node
## The Brask's crew in the valley (gameplay port round G2, 2026-12-20): Version 2's squad orders and crew life
## (scripts/people.gd squad, systems/crew_life.gd, COMMS "come to me" and "call away team") for the people who are
## out in the valley today: the expedition team that rides the Burro (Rook Osei, driver-mechanic; Kaia Lund,
## surveyor; Mira Castell, field specialist). The rest of the crew (Ines, Tomas, Odile, Sefu) stay aboard the
## parked Brask until her decks are walkable (world track, phase 4); they are on the roster.
##
## The rover still owns its people for mounting up, riding and camp (pixel/burro/burro_rover.gd). An order here
## takes a member over (rover crew state "order"); MOUNT UP, CAMP or a rover ride hands them back.
## Orders: FOLLOW ME (a place behind him, a step to either side, run to catch up), HOLD HERE, COME TO ME (walk over,
## then hold), BACK TO THE SHIP (wait by her ramp; at night they kneel by it), and for everyone at once CALL AWAY
## TEAM, ALL FOLLOW, ALL HOLD, ALL TO THE SHIP. Followers close to the ship when he takes off ride along and step
## out beside him when he lands (seamless: nobody is left behind or teleported).
## Life: one of them keeps a night watch (stands); the others rest. What each is doing, in words, is on roster().

const ROLE := {"Rook": "Driver-mechanic", "Kaia": "Surveyor", "Mira": "Field specialist", "Odile": "Loadmaster", "Sefu": "Medic",
	"Ines": "Pilot", "Tomas": "Engineer"}
const ABOARD := [["Ines Varga", "Pilot"], ["Tomas Brell", "Engineer"]]     # 12-21: the rest are the away team
const SLOT := {"Rook": -1.6, "Kaia": 0.0, "Mira": 1.6, "Odile": -3.2, "Sefu": 3.2, "Ines": -4.8, "Tomas": 4.8}
const ORDER_R := 4.0
const WALK := 1.9
const RUN := 4.6
const SNEAK := 2.1              ## crouched, on their way through a plan

var main: Node3D
var play: Node
var orders := {}               ## name -> "follow" | "hold" | "come" | "ship" (absent = the rover's own)
var flown := {}                ## name -> true while riding along in the ship
var _hold_at := {}             ## name -> Vector3
var _was_vis := true
var _was_aboard := false
## Version 2's squad play (scripts/people.gd send / formation / _station / _run_then + ui/order_panel.gd), round G9 12-21:
var sel := {}                  ## name -> true: picked for the next order (none picked = everyone out)
var form := "line"             ## line | column | wedge | spread: how they stand at a spot and walk behind him
var careful := false           ## walk, never run (on their own moves: following him they keep his pace)
const RUN_MAX := 5.6            ## following: a touch faster than his run (5.0) so they close a gap
const ACCEL := 7.0              ## m/s2 speeding up, and DECEL slowing down: no snap between standing and moving
const DECEL := 10.0
var _mv := {}                   ## name -> current speed (m/s), eased
var _cap_prev := Vector3.INF
var cap_spd := 0.0              ## his ground speed, smoothed (tests read it)
var _cap_v := Vector2.ZERO      ## his ground velocity, smoothed: following, they match it plus a pull toward their place
var _form_f := Vector2.ZERO     ## the way the formation faces: turns after him, not in one snap with every flick of the stick
const TURN_RATE := 9.0          ## rad/s a crew member turns to face where they walk
var stance_of := {}            ## name -> relaxed | sneak | combat
var act := {}                  ## name -> what they are doing, in words
var _rel := {}                 ## name -> Vector2: their place kept round him (V2 "rel": he walks, the formation walks)
## Grigor 12-23: the places round him turn with the way he walks, after a few steps, not with every flick.
## _rel_h = the way he travels, read every 4 m walked and eased round at 1.2 rad/s; _rel_a = its angle when placed.
var _rel_h := Vector2.ZERO
## Grigor 12-23: a squad move he gives (drag: where, facing, spread) holds in a fight too, and they move as one block
var _own := {}                  ## name -> true: on his own move order (the fight's tactic waits till he sets one)
var _grp := {}                  ## name -> group id of the move they were sent on together
var _grp_far := {}              ## group id -> the furthest member's distance last frame (the block's pace)
var _grp_n := 0
## idle (he stands about): each wanders on their own, never beyond comms of him
const COMMS_R := 60.0
const WANDER_AFTER := 12.0       ## s he stands about (and no new squad order) before they drift off on their own
var _still_t := 0.0
var _wander := {}
## Grigor 12-23 15:36Z: "squad mates got stuck ... find a way to unstuck themselves. If stuck over a long period
## of time, then they should teleport a short distance where they can resume doing what they wanted to do"
var _stk := {}                  ## name -> {p: last check spot, w: s since check, t: s stuck, det: detour point, dt: s left}
const STUCK_DETOUR := 1.0       ## s with no headway before they look for a way round
const STUCK_HOP := 8.0          ## s stuck before a short hop to clear ground toward where they were going               ## name -> {p: Vector3, t: seconds left there}
var _rel_a := {}
var _trail_p := Vector2.INF
var _then := {}                ## name -> what they do on arrival: hold guard look scan hunt watch cover ship
var _face_to := {}             ## name -> Vector2 they turn to on arrival
var _queue := {}               ## name -> [Vector3] the look-round points
const STATION_SLACK := 0.9
const THEN := ["hold", "guard", "look", "scan", "hunt", "watch", "cover", "ship"]


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	name = "Crew"


# ------------------------------------------------------------------ who is with him (Grigor 12-31)
## "remember that the squad isn't automatically assigned to me. The squad is whoever I say comes with me, or when I
## call in the away team." and "I need the characters of Ines and Thomas created and integrated as well. I should be
## able to bring them with me if I want to, the same way I bring other squad mates when I tell them to follow me."
## The squad = the rover's crew list (members()); everyone else is aboard the ship, kept here in `home` (their bodies
## hidden in her; the ship's own thread may draw them at their posts: aboard() / home_node()). A new game starts with
## nobody out; scripted tests keep the old start (all five out) unless they ask for opts squad=pick.
const EVERYONE := ["Rook", "Kaia", "Mira", "Odile", "Sefu", "Ines", "Tomas"]
var home := {}                 ## name -> the rover-style crew entry {node, cs, state, seat} while aboard the ship
var _leaving := {}             ## name -> true: he sent them back to the ship; aboard, they leave the squad
var _homed := false
var errand := {}               ## name -> true: out on a job he gave from the watch (Rook and the rover), not in his squad
var posts := ShipPosts.new()  ## where they stand and walk aboard a ship with rooms (Grigor 12-31)
var yard := ShipYard.new()    ## and round his ships, in and out of them (Grigor 12-31: "Nobody should be just spawning out of nothing")
var picks := false            ## he picks his squad himself (the game; scripted tests ask with opts squad=pick)


func _make_home() -> void:
	_homed = true
	var rv = rover()
	var pick: bool = str(main.opts.get("squad", "all" if main.get_tree().get_script() != null else "pick")) == "pick"
	picks = pick
	for n in EVERYONE:
		if not rv.crew.has(n):
			home[n] = rv.make_member(n, main._ship_at)
			_stow(n)
		elif pick:
			leave(n)


func _stow(n: String) -> void:
	var c: Dictionary = home[n]
	c["state"] = "aboard"
	c["seat"] = -1
	if posts.has(n) or picks and yard.main != null:
		return                           # they walk to their place from where they stand
	var nd: Node3D = c["node"]
	nd.visible = false
	var p: Vector3 = main._ship_at + _hold_spot(n)
	nd.global_position = Vector3(p.x, main.ground.height_at(p.x, p.z), p.z)


## the people aboard the ship, not with him
func aboard() -> Array:
	return home.keys()


func home_node(n: String) -> Node3D:
	return home.get(n, {}).get("node")


## n comes with him: out of the ship and on his heels (aboard with him, they step out when he does)
func join(n: String) -> String:
	var rv = rover()
	if not home.has(n) or rv == null:
		return ""
	var cap: Node3D = main.captain
	var with_him: bool = not cap.visible or main.in_ship(cap.global_position) != ""
	if not main._parked and not with_him:
		return "%s: The ship's in the air, Captain." % n
	var c: Dictionary = home[n]
	var wait := 0.0
	if yard.on() and cap.visible:
		wait = yard.called(n, c)         # from where they are, on their own feet
	var still_out: bool = yard.on() and yard.at(n) == "" and not cap.visible and main._parked
	home.erase(n)
	rv.crew[n] = c
	c["state"] = "out"
	_leaving.erase(n)
	if still_out:
		yard.st.erase(n)
		order(n, "ship")                 # he sits in her: they come aboard and are with him from there
		return "%s comes with you." % n
	if with_him and not cap.visible:
		flown[n] = true                  # he's aboard: they go down the ramp with him
		act[n] = "aboard the ship"
		_say(n, "With you when we're down, Captain." if not main._parked else "Right behind you, Captain.")
		return "%s comes with you." % n
	var nd: Node3D = c["node"]
	if not posts.has(n) and not yard.on():      # (in her rooms: they come from their place on their own feet)
		var p: Vector3 = main._ship_at + (Vector3(-20.0, 0, 2.0) if main.sk.big else _hold_spot(n))
		nd.global_position = Vector3(p.x, main.ground.height_at(p.x, p.z), p.z)
		nd.visible = true
	order(n, "follow")
	if wait > 12.0:
		_say(n, "On my way. Give me a few minutes." if wait > 30.0 else "On my way, Captain. It's a bit of a walk.")
		act[n] = "on the way to you"
		return "%s comes with you." % n
	_say(n, {"Ines": "Stretching my legs. Lead on.", "Tomas": "She'll keep a while. Coming."}.get(n, "On my way, Captain."))
	return "%s comes with you." % n


## n leaves the ship for a job he gave from the watch, without joining him (Grigor 12-31: Rook parks the rover "even if
## he's not assigned to me as a squad mate"): out of her on their own feet, not on his faces; leave(n) when it's done
func borrow(n: String) -> bool:
	var rv = rover()
	if not home.has(n) or rv == null or not main.landed():
		return false
	var c: Dictionary = home[n]
	home.erase(n)
	rv.crew[n] = c
	errand[n] = true
	_leaving.erase(n)
	var nd: Node3D = c["node"]
	if yard.on():
		yard.called(n, c)                # from where they are, on their own feet
	elif not posts.has(n) or not nd.visible:
		var p: Vector3 = main._ship_at + _hold_spot(n)     # from inside her hold, down to where the job is
		nd.global_position = Vector3(p.x, main.ground.height_at(p.x, p.z), p.z)
		nd.visible = true
	orders[n] = "errand"                 # (no order of his: the job's own goal walks them; aboard, ShipPosts takes them out)
	c["state"] = "order"
	_hold_at[n] = nd.global_position
	act[n] = "on a job for you"
	return true


## CALL AWAY TEAM: the five who go out with him (Ines and Tomas only when he names them)
func join_team() -> String:
	var k := 0
	for n in V3Roles.AWAY:
		if home.has(n) and join(n).ends_with("comes with you."):
			k += 1
	for n in members():
		if not flown.has(n) and orders.get(n, "") != "follow" and not (members()[n]["state"] in ["in", "walk"]):
			order(n, "follow")
	return "Away team, to me." if k > 0 or not members().is_empty() else ""


## n stays with the ship: out of the squad (the rover lets go of them first)
func leave(n: String) -> void:
	var rv = rover()
	if rv == null or not rv.crew.has(n):
		return
	var c: Dictionary = rv.crew[n]
	if c.get("seat", -1) >= 0 and c["seat"] < rv.seats.size():
		rv.seats[c["seat"]] = ""
	rv.crew.erase(n)
	home[n] = c
	if yard.on():
		yard.let_go(n, flown.has(n) or posts.has(n))
	for d in [orders, flown, _hold_at, sel, stance_of, act, _rel, _rel_a, _own, _grp, _boarding, _leaving, _then, _queue, _mv, _wander, _face_to, errand]:
		(d as Dictionary).erase(n)
	_stow(n)


## he lets n go: out of the squad now, and they walk back to the others at the ship
func let_go(n: String) -> String:
	var c: Dictionary = members().get(n, {})
	if c.is_empty():
		return ""
	if c["state"] == "in" or c["state"] == "walk":
		return "%s is in the rover." % n
	leave(n)
	_say(n, "Heading back to the ship.")
	return "%s goes back to the ship." % n


func _home_tick() -> void:
	for n in _leaving.keys():
		if flown.has(n) and main.captain.visible:
			leave(n)                     # aboard and he's outside: they stay with her


func rover():
	return main.get("rover")


func members() -> Dictionary:
	var rv = rover()
	return {} if rv == null else rv.crew


func node_of(n: String) -> Node3D:
	var c: Dictionary = members().get(n, {})
	return c.get("node")


func order(n: String, ord: String) -> String:
	var c: Dictionary = members().get(n, {})
	if c.is_empty():
		return ""
	if c["state"] == "in" or c["state"] == "walk":
		return "%s is in the rover." % n
	_own.erase(n)
	_grp.erase(n)
	_still_t = 0.0
	if ord == "":
		orders.erase(n)
		c["state"] = "out"
		return ""
	orders[n] = ord
	c["state"] = "order"
	_hold_at[n] = (c["node"] as Node3D).global_position
	_rel.erase(n)
	_then.erase(n)
	_queue.erase(n)
	if ord in ["follow", "come", "keep"]:
		errand.erase(n)                  # he called them to him: in his squad now
	if ord != "ship":
		_boarding.erase(n)
		_leaving.erase(n)
	act[n] = {"follow": "following you", "hold": "holding position", "come": "coming to you", "ship": "going aboard", "ring": "on guard round you"}.get(ord, "")
	var line: String = {"follow": "On you, Captain.", "hold": "Holding here.", "come": "Coming.", "ship": "Going aboard.", "ring": "On guard."}.get(ord, "Aye.")
	_say(n, line)
	return line


## ON ME (Grigor NOTE 12-26): "When I say on me, they should remain in the distance and relation to me but keep pace.
## If I say on me again, they should come back to me on formation." Those he placed or told to hold keep their place
## round him at his pace ("keep"); returns their names. None placed: the caller brings everyone into formation.
func on_me_keep() -> Array:
	var cp: Vector3 = main.captain.global_position
	var out := []
	for n in orders.keys():
		if not (orders[n] in ["goto", "station", "hold"]) or flown.has(n) or _scan_job.has(n):
			continue
		var nd: Node3D = node_of(n)
		if nd == null:
			continue
		var at: Vector3 = _hold_at.get(n, nd.global_position)
		_rel[n] = Vector2(at.x - cp.x, at.z - cp.z)
		_rel_a[n] = _rel_h.angle() if _rel_h != Vector2.ZERO else 0.0
		orders[n] = "keep"
		_queue.erase(n)
		_then.erase(n)
		_grp.erase(n)
		_own.erase(n)
		act[n] = "keeping their place round you"
		out.append(n)
	if not out.is_empty():
		_say(out[0], "Keeping our spots round you.")
	return out


## the whole squad stepped out of the Burro (Grigor NOTE 12-26: "they should all dismount and do a 360 around the
## rover at about 10 meter distance"): each takes a point of a ring round her, facing out, on guard
const ROVER_RING := 10.0
## only = just this one of them goes now (they come down the Outrider's ramp one after another)
func ring_rover(names: Array, at: Vector3, heading: float, only := "") -> void:
	var k := names.size()
	for i in k:
		var n: String = names[i]
		if only != "" and n != only:
			continue
		var c: Dictionary = members().get(n, {})
		if c.is_empty():
			continue
		var a := heading + TAU * float(i) / maxf(k, 1)
		var out := Vector2(cos(a), sin(a))
		var t := Vector2(at.x, at.z) + out * ROVER_RING
		var q := _open_near(Vector3(t.x, main.ground.height_at(t.x, t.y), t.y))
		c["state"] = "order"
		orders[n] = "goto"
		_hold_at[n] = q
		_rel.erase(n)
		_then[n] = "guard"
		_queue.erase(n)
		_own[n] = true
		_grp.erase(n)
		_face_to[n] = out
		act[n] = "covering round the rover"


func order_all(ord: String) -> String:
	for n in members():
		order(n, ord)
	return {"follow": "Team, on me.", "hold": "Team, hold.", "come": "Away team, to me.", "ship": "Team, back to the ship.", "ring": "Team, on guard."}.get(ord, "")


var quiet := false
## Grigor 12-23 19:05Z: "they all follow the same path and they all bunch up ... I don't want them to be able to bunch
## up together in any other case as well. Like they go on top of each other basically."
const PERSONAL := 1.0          ## m: two of them never stand closer (him included); goals that close are moved apart
var _goals_now := {}           ## name -> goal this frame (later ones keep clear of earlier ones)
var _look_sec := {}
## Grigor 12-23 19:18Z: following while relaxed "a little bit more natural ... less like them really trying to be in that
## formation all the time. Formation is good for sneaking or combat ... when relaxed it should be a little more free."
const LOOSE_R := 1.8           ## m: how far a relaxed follower drifts from their formation slot
var _loose := {}               ## name -> {off: Vector2 now, want: Vector2, t: s till a new drift}            ## name -> [centre Vector2, angle, radius]: their own part of a searched area              ## a shout: one of them answers for all (V3Squad._answer), the rest keep quiet

## Grigor 12-24 05:30Z: "when I give orders to the squad, all of them reply the same exact thing. It should be a little
## bit different, or not all of them should say something". So: lines come in a few wordings, and in any short spell
## at most two of them speak, never the same words twice; the rest just do it (their act still reads on the crew page).
const CHORUS_S := 2.5          ## s (real time): one spell of replies
const CHORUS_MAX := 2          ## voices in a spell
const VARY := {
	"On you, Captain.": ["On you, Captain.", "Right behind you.", "With you.", "Moving.", "Copy, following."],
	"Holding here.": ["Holding here.", "Holding.", "Staying put.", "Copy, holding.", "Got it, I'll wait."],
	"Coming.": ["Coming.", "On my way.", "Coming to you.", "Be right there."],
	"Going aboard.": ["Going aboard.", "Heading in.", "Boarding.", "Up the ramp."],
	"Area checked.": ["Area checked.", "Clear here.", "Nothing over here.", "My side's clear."],
	"Taking cover.": ["Taking cover.", "Getting down!", "In cover.", "Down!"],
	"Looking around.": ["Looking around.", "Checking it out.", "Having a look."],
	"Heading back to the ship.": ["Heading back to the ship.", "Back to the ship.", "Going back."],
	"Coming down.": ["Coming down.", "Out we go.", "Down the ramp."],
	"On guard.": ["On guard.", "Watching my side.", "Eyes out.", "Got your back."],
}
var _chorus_t := -100000
var _chorus := []              ## words said in this spell


func _say(n: String, t: String) -> void:
	if quiet:
		return
	var now := Time.get_ticks_msec()
	if now - _chorus_t > int(CHORUS_S * 1000.0):
		_chorus_t = now
		_chorus = []
	if VARY.has(t):                            # only the stock replies to orders: a job's own news always speaks
		var opts: Array = (VARY[t] as Array).filter(func(w): return not _chorus.has(w))
		if opts.is_empty() or _chorus.size() >= CHORUS_MAX:
			return
		t = String(opts[(n.hash() + _chorus.size() + int(now / 997)) % opts.size()])
		_chorus.append(t)
	var ppl = play.get("people")
	if ppl != null:
		ppl.log.append([n, t])
		ppl.said.emit(node_of(n) if node_of(n) != null else home_node(n), n, t)


## Grigor NOTE 12-24 04:47Z: the squad matches his mode. When he switches RELAXED / SNEAK / COMBAT they all take it
## up; a stance he then gives one of them himself stays until his next switch.
var _mode_was := ""

## ON ME's column walks his own trail (Grigor NOTE 12-24 04:54Z: "in my footsteps"): a crumb every 0.7 m he walks
var trail := false
var _crumbs: Array = []          ## [Vector2], newest first
const CRUMB := 0.7
const RING_R := 2.6              ## ON GUARD: metres out from him


func _crumb_tick() -> void:
	var cp := Vector2(main.captain.global_position.x, main.captain.global_position.z)
	if _crumbs.is_empty() or cp.distance_to(_crumbs[0]) >= CRUMB:
		if not _crumbs.is_empty() and cp.distance_to(_crumbs[0]) > 12.0:
			_crumbs.clear()              # a jump (boarding, a load): start a fresh trail
		_crumbs.push_front(cp)
		if _crumbs.size() > 40:
			_crumbs.pop_back()


## the point on his trail this far behind him (straight back if the trail is short)
func trail_point(back: float, f2: Vector2) -> Vector2:
	var cp := Vector2(main.captain.global_position.x, main.captain.global_position.z)
	var left := back
	var prev := cp
	for q in _crumbs:
		var d := prev.distance_to(q)
		if d >= left and d > 0.001:
			return prev.lerp(q, left / d)
		left -= d
		prev = q
	return prev - f2 * left


## ON GUARD: their place in the ring round him, Sefu at his back, the rest spread evenly
func ring_spot(n: String) -> Vector2:
	var cp := Vector2(main.captain.global_position.x, main.captain.global_position.z)
	var f2: Vector2 = main.captain.facing if main.captain.get("facing") != null else Vector2(0, -1)
	if f2.length() < 0.01:
		f2 = Vector2(0, -1)
	var names: Array = _out_names("ring")
	var others: Array = names.filter(func(x): return x != "Sefu")
	var back := f2.angle() + PI
	if n == "Sefu" and names.has("Sefu"):
		return cp + Vector2.from_angle(back) * RING_R
	var k := others.find(n)
	var cnt := maxi(others.size(), 1)
	var gap := TAU / float(cnt + (1 if names.has("Sefu") else 0))
	var a := back + gap * float(k + (1 if names.has("Sefu") else 0)) if names.has("Sefu") else f2.angle() + gap * float(k)
	return cp + Vector2.from_angle(a) * RING_R


func _match_mode() -> void:
	var cb = play.get("combat")
	if cb == null:
		return
	var st := String(cb.status)
	if st == _mode_was:
		return
	var first := _mode_was == ""
	_mode_was = st
	if first or not (st in ["relaxed", "sneak", "combat"]):
		return
	for n in members():
		stance_of[n] = st


func night() -> bool:
	var h: float = main.hour
	return h >= 22.0 or h < 6.0


## walking aboard: to the foot of the ramp, up it, to their place in the hold; there they're aboard (hidden)
var _boarding := {}
func _board_goal(n: String, nd: Node3D) -> Vector3:
	if not main._parked:
		return nd.global_position
	var sl := float(SLOT.get(n, 0.0))
	var foot: Vector3 = main._ship_at + main.sk.crew_foot + Vector3(0, 0, sl * main.sk.crew_gap)
	var place: Vector3 = main._ship_at + _hold_spot(n)
	var here := Vector2(nd.global_position.x, nd.global_position.z)
	var st := int(_boarding.get(n, 0))
	if not main.sk.big:
		return _file_aboard(n, nd, st, foot, place)
	if st == 0 and (here.distance_to(Vector2(foot.x, foot.z)) < 1.8 or main.in_ship(nd.global_position) != ""):
		st = 1
	if st == 1 and not bool(main.get("ramp_open") if main.get("ramp_open") != null else true):
		st = 0                         # the ramp's up: wait at its foot
	_boarding[n] = st
	if st == 1 and here.distance_to(Vector2(place.x, place.z)) < 1.4:
		flown[n] = true                # in her hold: aboard
		nd.visible = false
		posts.take(n, nd)              # (her rooms: they walk on from right here)
		act[n] = "aboard the ship"
		_boarding.erase(n)
		return nd.global_position
	var g: Vector3 = place if st == 1 else foot
	g.y = main.ground.height_at(g.x, g.z)
	return g


## a small ship's ramp is one person wide: they gather at its foot, step up to the middle of it one at a time, walk
## up in file and on to a jump seat. 0 = to the foot, 1 = lining up, 2 = on the ramp, 3 = to the seat
func _file_aboard(n: String, nd: Node3D, st: int, foot: Vector3, place: Vector3) -> Vector3:
	var here := Vector2(nd.global_position.x, nd.global_position.z)
	var zn: String = main.in_ship(nd.global_position)
	var line: Vector3 = main._ship_at + main.sk.crew_foot
	var top: Vector3 = main._ship_at + main.sk.ramp_top + Vector3(0.5, 0, 0)
	if not main.ramp_open:
		st = 3 if zn in ["hold", "cabin"] else 0      # the ramp's up: wait at its foot
	elif zn in ["hold", "cabin"]:
		st = 3
	elif zn == "ramp":
		st = maxi(st, 2)
	elif st == 0 and here.distance_to(Vector2(line.x, line.z)) < 2.4 and not _boarding.values().has(1):
		st = 1
	elif st == 1 and here.distance_to(Vector2(line.x, line.z)) < 0.6:
		st = 2
	_boarding[n] = st
	if st == 3 and here.distance_to(Vector2(place.x, place.z)) < 0.6:
		flown[n] = true
		nd.visible = false
		act[n] = "aboard the ship"
		_boarding.erase(n)
		return nd.global_position
	var g: Vector3 = [foot, line, top, place][st]
	g.y = main.ground.height_at(g.x, g.z)
	return g


## aboard a small ship on the ground with her roof off: they are there to see, on the jump seats along the far wall
func _ride(n: String, c: Dictionary, delta: float) -> void:
	if main.sk.big and main.sk.decks == null:
		return
	var nd: Node3D = c["node"]
	nd.visible = main._parked and main.walk_in != null and main.walk_in.is_inside("ship") and (main.sk.decks == null or main.sk.decks.level == "main")
	if not nd.visible:
		return
	var at: Vector3 = _hold_spot(n)
	var sit: bool = at.z < -0.9
	var p: Vector3 = main._ship_at + at + Vector3(0, 0, -0.32 if sit else 0.0)
	nd.global_position = Vector3(p.x, main._ship_at.y + main.sk.floor_y + (0.25 if sit else 0.0), p.z)
	c["cs"].facing = Vector2(0, 1) if sit else Vector2(0, -1)
	c["cs"].drive(delta, 0.0, 1 if sit else 0)


## their place in the hold: the Brask's row on the floor, or a jump seat (sk.crew_at)
func _hold_spot(n: String) -> Vector3:
	var at: Array = main.sk.crew_at
	if at.is_empty():
		var sl := float(SLOT.get(n, 0.0))
		return Vector3(-18.0 + sl, 0, 1.5 + absf(sl) * 0.6)
	return at[maxi(SLOT.keys().find(n), 0) % at.size()]


## her inside was moved by d, and everybody in it (ShipAloft)
func carry(d: Vector3) -> void:
	for n in posts.who:
		if _hold_at.has(n):
			_hold_at[n] += d
	posts.carry(d)
	if _cap_prev != Vector3.INF:
		_cap_prev += d


## she lifts with him on his feet inside: those of his squad who are close come along
func all_aboard() -> void:
	yard.all_in()
	for n in orders.keys():
		if orders[n] in ["follow", "keep", "come", "ring", "ship"] and not posts.has(n) and node_of(n).global_position.distance_to(main._ship_at) < 45.0:
			flown[n] = true
			node_of(n).visible = false
			act[n] = "aboard the ship"


## everyone aboard steps out: from the hold, down the ramp, to him
func disembark() -> String:
	if flown.is_empty() or not main._parked:
		return ""
	var k := 0
	for n in flown.keys():
		if posts.has(n):
			order(n, "follow")           # down the ramp from where they stand in her
			continue
		var nd := node_of(n)
		var p: Vector3 = main._ship_at + (Vector3(-20.0 + k * 1.3, 0, 2.0 + (k % 2) * 1.4) if main.sk.big else _hold_spot(n))
		nd.global_position = Vector3(p.x, main.ground.height_at(p.x, p.z), p.z)
		nd.visible = true
		order(n, "follow")
		k += 1
	flown.clear()
	_leaving.clear()
	return "Coming down."


## who is outside her, not on the way in (he's about to lift)
func left_outside() -> Array:
	var out := []
	for n in orders.keys():
		if flown.has(n):
			continue
		if orders[n] in ["follow", "keep", "ship"] and node_of(n).global_position.distance_to(main._ship_at) < 45.0:
			continue
		out.append(n)
	if play.get("jobs") != null and play.jobs.kesh_outside():
		out.append("Kesh")               # his passenger counts too (12-29)
	if play.get("jobs") != null:
		out.append_array(play.jobs.book.outside())
	return out


func _ramp(n: String) -> Vector3:
	var p: Vector3 = main._ship_at + main.sk.foot + Vector3(main.sk.crew_out, 0, float(SLOT.get(n, 0.0)) * 1.4)
	p.y = main.ground.height_at(p.x, p.z)
	return p


# ------------------------------------------------------------------ the frame
## Kaia's beacon scan (Grigor NOTE 12-25 15:53Z): kneel and plant the beacon, it pings, she reports what is worth
## checking (over the radio when he is far), the finds go on the chart for 5 min, then she packs the beacon up again
## (Grigor 12-24: crew leave nothing in the world). World thread draws the beacon and ping: main.scan_beacon(pos) ->
## Node3D, main.scan_ping(pos, r), main.scan_beacon_lift(node).
var _scan_job := {}              ## name -> {t, stage kneel|ping|report|pack, pos, order, beacon}
var last_scan_report := ""
var scan_kind := ""              ## what he sent her to look for (V3Scan)
const SCAN_KNEEL := 2.0
const SCAN_PING := 4.0
const SCAN_PACK := 8.0

func _scan_tick(delta: float) -> void:
	for n in _scan_job.keys():
		var j: Dictionary = _scan_job[n]
		var nd: Node3D = node_of(n)
		if nd == null or orders.get(n, "") != j["order"] or nd.global_position.distance_to(j["pos"]) > 6.0:
			_scan_lift(n)                # sent elsewhere: she takes the beacon with her
			_scan_job.erase(n)
			continue
		j["t"] = float(j["t"]) + delta
		match String(j["stage"]):
			"kneel":
				if j["t"] >= SCAN_KNEEL:
					if main.has_method("scan_beacon"):
						j["beacon"] = main.scan_beacon(j["pos"])
					act[n] = "scanning from the beacon"
					j["stage"] = "ping"
					j["t"] = 0.0
			"ping":
				if j["t"] >= 0.5 and not j.has("pinged"):
					j["pinged"] = true
					var w0 = play.get("world")
					if main.has_method("scan_ping"):
						main.scan_ping(j["pos"], float(w0.BEACON_R) if w0 != null else V3World.BEACON_R, ScanKinds.of(scan_kind)["col"])
				if j["t"] >= 0.5 + SCAN_PING:
					_scan_report(n, j["pos"])
					j["stage"] = "pack"
					j["t"] = 0.0
			"pack":
				if j["t"] >= SCAN_PACK:
					_scan_lift(n)
					act[n] = "holding by the scan spot"
					_say(n, "Beacon's packed.")
					_scan_job.erase(n)


func _scan_lift(n: String) -> void:
	var j: Dictionary = _scan_job.get(n, {})
	var b = j.get("beacon")
	if b != null and is_instance_valid(b):
		if main.has_method("scan_beacon_lift"):
			main.scan_beacon_lift(b)
		else:
			b.queue_free()
	j["beacon"] = null


func _scan_report(n: String, pos: Vector3) -> void:
	var w = play.get("world")
	var r: Dictionary = w.scan_from(pos, scan_kind) if w != null and w.has_method("scan_from") else {"lines": []}
	var lines: Array = r.get("lines", [])
	var t := ""
	if r.has("text"):
		t = String(r["text"])
	elif lines.is_empty():
		t = "Ping's back. Nothing worth the walk out here."
	else:
		t = "Ping's back. Worth a look: " + "; ".join(lines.slice(0, 3)) + "."
		if lines.size() > 3:
			t += " %d more on your map." % (lines.size() - 3)
		else:
			t += " It's on your map."
	last_scan_report = t
	_say(n, t)
	var cp: Vector3 = main.captain.global_position
	if node_of(n).global_position.distance_to(cp) > 20.0 and main.get("hud") != null:
		main.hud.toast(String(n).to_upper() + ": " + t, 6.0)     # far off: he hears it on the radio


func _process(delta: float) -> void:
	if main == null or rover() == null:
		return
	if not _homed:
		_make_home()
	_home_tick()
	if posts.main == null:
		posts.setup(main, self)
		yard.setup(main, self)
	yard.tick(delta)
	posts.tick(delta)
	var cap: Node3D = main.captain
	_match_mode()
	if cap.visible:
		_crumb_tick()
	if not _scan_job.is_empty():
		_scan_tick(delta)
	# he boards the Brask: followers near her ride along; he steps off: they step off with him
	# Grigor 12-24 05:23Z: BOARD / DISEMBARK by walking the ramp, nobody left behind. He goes aboard: those following
	# walk up the ramp after him. She lifts: anyone still on the way in (following, or sent aboard) comes along.
	if _was_vis and not cap.visible and main._parked and bool(main.get("aboard_parked")):
		for n in orders.keys():
			if orders[n] in ["follow", "keep"] and node_of(n).global_position.distance_to(main._ship_at) < 45.0:
				order(n, "ship")
	if not main._parked:
		for n in orders.keys():
			if orders[n] in ["follow", "keep", "ship"] and not flown.has(n) and node_of(n).global_position.distance_to(main._ship_at) < 45.0:
				flown[n] = true
				node_of(n).visible = false
				act[n] = "aboard the ship"
	_was_vis = cap.visible
	# his pace (Grigor 12-21: they should run when he runs and walk as slow as he walks, without stop-start)
	var cp := cap.global_position
	var v_now := Vector2.ZERO
	if _cap_prev != Vector3.INF and delta > 0.0 and cap.visible:
		v_now = Vector2(cp.x - _cap_prev.x, cp.z - _cap_prev.z) / delta
		if v_now.length() > 12.0:
			v_now = Vector2.ZERO           # a jump (respawn, set down), not a pace
	cap_spd = lerpf(cap_spd, v_now.length(), minf(1.0, delta * 8.0))
	_cap_v = _cap_v.lerp(v_now, minf(1.0, delta * 8.0))
	_cap_prev = cp
	_travel(Vector2(cp.x, cp.z), delta)
	_still_t = _still_t + delta if cap_spd < 0.15 else 0.0
	if _still_t == 0.0:
		_wander.clear()
	var far_now := {}
	for nm in _grp:
		var nd0: Node3D = node_of(nm)
		if nd0 != null and orders.get(nm, "") == "goto":
			var g0: Vector3 = _hold_at.get(nm, nd0.global_position)
			var dd0 := Vector2(g0.x - nd0.global_position.x, g0.z - nd0.global_position.z).length()
			far_now[_grp[nm]] = maxf(float(far_now.get(_grp[nm], 0.0)), dd0)
	_grp_far = far_now
	var cf: Vector2 = cap.facing
	if _form_f == Vector2.ZERO:
		_form_f = cf
	elif cap_spd > 0.3:
		var a := _form_f.angle_to(cf)
		_form_f = cf if absf(a) <= 1.5 * delta else _form_f.rotated(signf(a) * 1.5 * delta)
	var rv = rover()
	# he gets into the rover while they follow: they climb in too (the rover's MOUNT UP takes "order" people)
	if rv.aboard and not _was_aboard and orders.values().has("follow"):
		rv.mount_up()
	_was_aboard = rv.aboard
	_goals_now.clear()
	for n in orders.keys():
		var c: Dictionary = members()[n]
		if c["state"] != "order":
			orders.erase(n)          # the rover took them back (mount up, camp)
			continue
		if yard.bring(n, c, delta) or posts.step(n, c, delta):
			continue
		if flown.has(n):
			_ride(n, c, delta)
			continue
		# they swim where he swims (12-29): in after him, and out again wherever they are; else deep water is walked round
		var sf = play.get("surface") if play.on("surface") else null
		main.walker().swim = sf != null and (sf.swam_t < 20.0 or bool(sf.of(c["cs"])["swim"]))
		var his: bool = main.scatter.below
		_his_level = his
		main.scatter.below = _level(n, c["node"])
		_step(n, c, delta)
		_under[n][0] = main.scatter.level_at(c["node"].global_position.x, c["node"].global_position.z, _under[n][0])
		main.scatter.below = his
		main.walker().swim = false
		_unseen(n, c["node"])


# ------------------------------------------------------------------ in the cave or over it (12-30, ValleyScatter.below)
var _under := {}                 ## name -> [under the rock, where they were last frame, hidden by us]
func _level(n: String, nd: Node3D) -> bool:
	var p := Vector2(nd.global_position.x, nd.global_position.z)
	if not _under.has(n):
		_under[n] = [false, Vector2.INF, false]
	var u: Array = _under[n]
	var sc = main.scatter
	if p.distance_to(u[1]) > 3.0:            # put here (a loaded game, out of the rover): where he is, if there is a floor for it
		u[0] = sc.below and sc.over_cave(p.x, p.y)
		var cp: Vector3 = main.captain.global_position
		if sc.below and not u[0] and p.distance_to(Vector2(cp.x, cp.z)) < 12.0 and sc.over_cave(cp.x, cp.z):
			nd.global_position = cp                # beside him in there would be in the rock: right by him, they step apart
			p = Vector2(cp.x, cp.z)
			u[0] = true
	u[0] = sc.level_at(p.x, p.y, u[0])
	u[1] = p
	return u[0]


## he is on top and they are still below, or the other way round: the rock is between them
func _unseen(n: String, nd: Node3D) -> void:
	var u: Array = _under[n]
	var p := Vector2(nd.global_position.x, nd.global_position.z)
	u[1] = p
	var hide: bool = u[0] != main.scatter.below and CaveSite.rect.grow(4.0).has_point(p) and main.scatter._cut(p.x - CaveSite.at.x, CaveSite.at.y - p.y).y > 0.1
	if hide and nd.visible:
		nd.visible = false
		u[2] = true
	elif not hide and u[2]:
		u[2] = false
		nd.visible = not flown.has(n)


## on the other side of the rock from him: to the cut first, down it or up it
## placed = a spot he put them at: it stays on the side of the rock it was on when he did
var _spot := {}                  ## name -> [the spot, was he in the cave then]
func _by_the_cut(n: String, goal: Vector3, placed: bool) -> Vector3:
	var u: Array = _under.get(n, [])
	if u.is_empty():
		return goal
	var g := Vector2(goal.x, goal.z)
	var over: bool = main.scatter.over_cave(g.x, g.y)
	var want := _his_level and over
	if placed:
		if not _spot.has(n) or g.distance_to(_spot[n][0]) > 0.5:
			_spot[n] = [g, _his_level]
		want = _spot[n][1] and over
	else:
		_spot.erase(n)
		var cp: Vector3 = main.captain.global_position
		if _his_level and not over and g.distance_to(Vector2(cp.x, cp.z)) < 14.0 and main.scatter.over_cave(cp.x, cp.z):
			want = true                      # a place round him that falls in the rock: still in there with him
	if u[0] == want:
		return goal
	var q := V3Cave.pt(-0.4, 4.6) if want else V3Cave.pt(-7.6, -2.6)
	return Vector3(q.x, goal.y, q.y)


## the floor under them, a cave's raised and sunken ones too (01-01: up on a ledge beside him they stood on the floor 4 m
## below it, inside the rock, pale see-through shapes under his feet). Up or down a face they climb, they don't jump
const FACE_V := 3.0
var _stood := {}                 ## name -> where they stood last
func _stand(n: String, nd: Node3D, delta: float) -> void:
	var p := Vector2(nd.global_position.x, nd.global_position.z)
	var y: float = main.ground.height_at(p.x, p.y) + main.scatter.cave_floor_dy(p.x, p.y)
	if main.scatter.below and p.distance_to(_stood.get(n, Vector2.INF)) < 0.6:
		y = move_toward(nd.global_position.y, y, FACE_V * delta)
	_stood[n] = p
	nd.global_position.y = y


var _his_level := false
func _step(n: String, c: Dictionary, delta: float) -> void:
	var nd: Node3D = c["node"]
	var cs: CaptainSprite = c["cs"]
	var cap: Node3D = main.captain
	var ord: String = orders[n]
	var cb = play.get("combat")
	if cb != null and cb.crew_down.has(n):
		_stand(n, nd, delta)
		cs.drive(delta, 0.0, 0 if cs.draws("down") and play.on("moves") else 1)      # down in a fight: they lie where they fell until he helps them up
		return
	if play.on("moves") and play.moves.holds(cs):
		_stand(n, nd, delta)
		_mv[n] = 0.0
		cs.drive(delta, 0.0, 0)          # getting up, or sliding down a bank
		return
	var was_face: Vector2 = cs.facing
	var goal: Vector3 = _hold_at.get(n, nd.global_position)
	if _queue.has(n) and not (_queue[n] as Array).is_empty():
		goal = (_queue[n] as Array)[0]
	elif _rel.has(n) and cap.visible and ord == "keep":
		var w: Vector2 = Vector2(cap.global_position.x, cap.global_position.z) + rel_now(n)
		goal = Vector3(w.x, 0, w.y)
	match ord:
		"follow":
			if cap.visible:
				# V2 formations behind him: line abreast (default), column, wedge, spread
				var f2: Vector2 = _form_f if _form_f != Vector2.ZERO else cap.facing
				var names: Array = _out_names("follow")
				var i := maxi(names.find(n), 0)
				var slots: Array = formation(Vector2(cap.global_position.x, cap.global_position.z) - f2 * 2.8, f2, names.size(), 1.4, form)
				var sp: Vector2 = slots[i] if form != "column" else (trail_point(2.2 + 1.5 * i, f2) if trail else Vector2(cap.global_position.x, cap.global_position.z) - f2 * (2.4 + 1.6 * i))
				if _relaxed(n) and not (trail and form == "column"):     # in his footsteps: no wandering off the trail
					sp += _drift(n, f2, delta)
				else:
					_loose.erase(n)
				goal = Vector3(sp.x, 0, sp.y)
		"come":
			goal = cap.global_position if cap.visible else goal
		"ring":
			if cap.visible:
				var rs := ring_spot(n)
				goal = Vector3(rs.x, 0, rs.y)
				if nd.global_position.distance_to(Vector3(rs.x, nd.global_position.y, rs.y)) < 0.6:
					_face_to[n] = (rs - Vector2(cap.global_position.x, cap.global_position.z)).normalized()   # facing out
		"ship":
			goal = _board_goal(n, nd)
			if flown.has(n):
				return
	# he is in her rooms: up her ramp after him (ShipPosts has them from its foot on)
	var rgl: Variant = posts.ramp_goal(n) if ord in ["follow", "come", "keep", "ring"] else null
	if rgl != null:
		goal = rgl
	# in a fight the squad works by its tactic (V3Combat.crew_goal: cover by him, attack, flank, suppress)
	# HOLD (Grigor NOTE 12-26, always on offer) means hold in a fight too: they fight from where they stand
	var fg: Variant = cb.crew_goal(n) if cb != null and ord != "ship" and (ord != "hold" or cb.plan_has(n)) and not (_own.has(n) and ord in ["goto", "station"]) else null
	# idle wander: he has stood about a while, no fight, no job, following or holding plainly
	var idle: bool = fg == null and _still_t > WANDER_AFTER and (ord == "follow" or ord == "station" and not _own.has(n)) and _then.get(n, "hold") == "hold" \
		and not act.get(n, "") in ["on guard here", "watching from here", "in cover", "covering the scan"] and (cb == null or not cb.in_fight())
	if idle:
		goal = _wander_goal(n, nd, goal, delta)
	elif _wander.has(n):
		_wander.erase(n)
	if fg != null:
		goal = fg
	# a role job of their own (patching him up, reviving someone, carrying the hurt, fetching the rover) comes first
	var rl = play.get("roles")
	var rg: Variant = rl.goal(n) if rl != null and play.on("roles") else null
	if rg != null:
		goal = rg
		fg = rg
		idle = false                     # a job is no stroll: they ambled at 1 m/s to a pump while he stood waiting
	var planned: bool = rg == null and cb != null and cb.plan_has(n)      # the plan map placed them: exactly there
	var filing: bool = ord == "ship" and rg == null and fg == null and not main.sk.big and int(_boarding.get(n, 0)) > 0
	if rg == null and not planned and not filing:
		goal = _own_spot(n, goal)          # a job spot (the pump, a hurt man) stays put: the others make room
	else:
		_goals_now[n] = Vector2(goal.x, goal.z)
	if ord != "hold" or fg != null or rg != null:
		goal = _by_the_cut(n, goal, ord in ["goto", "station"] and fg == null and rg == null)
	var meant := _open_near(goal) if not filing else goal
	# plan the way round ahead (Grigor 12-25 20:18Z "path finding needs to be better"): a rock or a wall between them
	# and the goal gets a route before they walk into it; _unstick stays for what still goes wrong
	if not filing and Vector2(meant.x - nd.global_position.x, meant.z - nd.global_position.z).length() > 1.5:
		goal = main.walker().steer("crew_" + n, nd.global_position, meant, delta)
	if not filing:
		goal = _unstick(n, nd, goal, delta)
	var detour := goal.distance_to(meant) > 0.3      # on the way round: reaching this point is not arriving
	var d := Vector2(goal.x - nd.global_position.x, goal.z - nd.global_position.z)
	var spd := 0.0
	var stop := 1.6 if ord == "come" and fg == null else (0.3 if filing else 0.5)
	if rg != null:
		stop = float(rl.task.get(n, {}).get("stop", 1.15))      # sitting down is on the spot itself
	if ord in ["goto", "station"] and fg == null:
		stop = STATION_SLACK
	if ord == "keep" and fg == null:
		stop = 0.9
	if ord == "follow" and fg == null and _loose.has(n):
		stop = 0.9                       # relaxed: near enough is fine, no shuffling to the exact spot; their drift (up to 1.8 m) still moves them
	if detour and not pace_ord(ord, fg):
		stop = 0.3                       # a corner on the way round must be reached, not "near enough" (a route cut short at
		                                 # ROUTE_R ended a metre off them and they stood there for good: Odile's carry, 12-29)
	var cur: float = _mv.get(n, 0.0)
	var dist := d.length()
	if detour and dist > 0.05:
		dist += main.walker().beyond("crew_" + n)      # their pace goes by the whole way left, not by the next corner
	var want := 0.0
	var pace: bool = ord in ["follow", "come", "keep"] and fg == null and cap.visible and not idle
	if pace:
		# keep his pace: his speed plus a catch-up for how far they are off their place, easing in as they reach it.
		# Standing, they only set off once he has moved off a little (no shuffle on the spot); walking, they keep
		# walking with him however slow (12-21: at a slow walk they used to step, stop, step, stop)
		var with_him := cap_spd > 0.15 and (cur > 0.05 or dist > stop)
		var go := with_him or dist > stop * 2.0 or (cur > 0.05 and dist > stop * 0.5)
		if go:
			var lim := RUN_MAX
			if low(n) and dist < 9.0:
				lim = maxf(cap_spd, WALK * 0.7) + 0.4       # low and slow with him, but they don't lose him
			if with_him:
				# walk WITH him: his velocity plus a pull toward their place, so near their place they walk his way
				# at his speed instead of stopping, turning on the spot and setting off again
				var pull := d.normalized() * maxf(dist - stop * 0.5, 0.0) * 0.9 if dist > 0.01 else Vector2.ZERO
				var vv := _cap_v + pull
				want = minf(vv.length(), lim)
				if vv.length() > 0.01:
					d = vv.normalized() * maxf(dist, 1.0)
					dist = d.length()
			else:
				want = minf(cap_spd + maxf(dist - stop * 0.5, 0.0) * 0.9, lim)
			if cap_spd < 2.2 and dist < 5.0:
				want = minf(want, 2.3)          # he walks: they close up at a brisk walk, not a run-walk-run shuffle
	elif dist > stop:
		var far := dist > (5.0 if ord in ["goto", "station"] else 9.0)
		want = RUN if (far or fg != null) and not careful else WALK
		if fg != null and rg == null:
			var pc: String = cb.crew_pace(n)
			if cur < 0.1 and dist < 1.4 or pc == "walk":
				want = WALK                  # a step or two: no dash
			elif pc == "sneak":
				want = SNEAK
		if ord == "goto" and _grp.has(n) and fg == null:
			# the block: nobody runs ahead of the one with furthest to go, so the shape holds on the way
			var gf: float = float(_grp_far.get(_grp[n], dist))
			# measured to their final spot like gf (not to a corner on the way round, which read as "nearly there" and
			# held the one with furthest to go to a crawl)
			var dm := Vector2(meant.x - nd.global_position.x, meant.z - nd.global_position.z).length()
			if gf > 0.5:
				want *= clampf(dm / gf, 0.4, 1.0)
		if rg != null and rl.pace_limit(n) > 0.0:
			want = minf(want, rl.pace_limit(n))      # someone over her shoulders: a heavy walk
		if idle:
			want = WALK * 0.55                # an amble
		if low(n):
			# crouched on their own way somewhere, the three paces he has: a long way off they get up and run (never in
			# sight of the raiders' camp), nearer they go bent double, and the last steps are slow and quiet
			if dist > LOW_RUN_R and not careful and not _camp_near(nd.global_position):
				want = RUN
			else:
				want = SNEAK if dist > LOW_SLOW_R else WALK * 0.7
	if fg != null and want > 0.0:
		want = minf(want, sqrt(2.0 * DECEL * maxf(dist - stop * (1.0 if rg != null else 0.6), 0.02)))      # brake in time: nobody runs past their spot or into someone
	if play.on("surface"):
		want = play.surface.slowed(nd.global_position, want)      # water and mud slow them as they slow him
	if play.on("moves"):
		want = play.moves.slowed(cs, want)                        # so do a bad leg and a steep bank
	cur = move_toward(cur, want, (ACCEL if want > cur else DECEL) * delta)
	if dist > 0.05 and cur > 0.01:
		spd = cur
		var dir := d.normalized()
		var moved := false
		var sep := _apart(n, nd.global_position) if rg == null and not filing else Vector2.ZERO   # on a job: the others make room
		for turn in [0.0, 0.7, -0.7, 1.4, -1.4]:
			var dd := dir.rotated(turn)
			var np := nd.global_position + Vector3(dd.x, 0, dd.y) * minf(spd * delta, dist) + Vector3(sep.x, 0, sep.y) * delta
			if _open(np):
				nd.global_position = np
				cs.facing = _turn(cs.facing, dd, delta)
				moved = true
				break
		if not moved:
			spd = 0.0
			cur = 0.0
	else:
		cur = 0.0
		var sep2 := _apart(n, nd.global_position) if rg == null else Vector2.ZERO
		if sep2.length() > 0.05:
			# standing on someone: step off them (a slow shuffle, not a shove)
			var np2 := nd.global_position + Vector3(sep2.x, 0, sep2.y) * delta
			if _open(np2):
				nd.global_position = np2
	_mv[n] = cur
	if play.on("surface"):
		var fl: Vector2 = play.surface.drift(nd.global_position, spd > 0.05)
		if fl != Vector2.ZERO and _open(nd.global_position + Vector3(fl.x, 0, fl.y) * delta):
			nd.global_position += Vector3(fl.x, 0, fl.y) * delta          # the current takes them too
	if spd > 0.0 or dist > stop or rg != null or detour:
		pass
	elif ord == "goto" and fg == null:
		_arrive(n, c)
	elif ord == "come" and fg == null:
		orders[n] = "hold"
		_hold_at[n] = nd.global_position
		cs.facing = Vector2(cap.global_position.x - nd.global_position.x, cap.global_position.z - nd.global_position.z).normalized()
	_stand(n, nd, delta)
	if main.scatter.in_cut(nd.global_position):
		cs.push = ValleyScatter.CUT_PUSH
	elif cs.push == ValleyScatter.CUT_PUSH:
		cs.push = 0.7
	if main.get("trail") != null:              # Grigor 12-21: the crew leave boot prints like the captain
		var gp := nd.global_position
		main.trail.feet("crew_" + n, gp, gp.y, nd.visible and main._parked and main.in_ship(gp) == "")
	var stance := 0
	if spd == 0.0 and ord == "ship" and night() and n != _watch():
		stance = 1
	if low(n) or (spd == 0.0 and act.get(n, "") in ["on guard here", "watching from here", "in cover"]):
		stance = 1
	if spd == 0.0 and ord in ["station", "ring"] and _face_to.has(n) and fg == null:
		cs.facing = _face_to[n]
	if rg != null and rl.kneeling(n):
		stance = 1                        # down on one knee at the work
	if cb != null and rg == null:
		if fg != null and spd == 0.0 and cb.crew_low(n):
			stance = 1                    # down in cover (up again for each burst)
			cb.crew_kneel[n] = true
		else:
			cb.crew_kneel.erase(n)
			if fg != null and cb.crew_pace(n) == "sneak":
				stance = 1
	if cb != null and rg == null and spd < 2.4:      # weapon and body stay on the one they fight; flat out they face where they run
		var ff: Vector2 = cb.crew_face(n)
		if ff != Vector2.ZERO:
			cs.facing = _turn(was_face, ff, delta)
	cs.steady_gait = true
	cs.drive(delta, spd, stance)


## going low: told to sneak, or he has crouched and they are keeping to him (Grigor 12-30: "The npc and squad mates should
## have the same dynamic"). How fast they go decides the rest: CaptainSprite.drive() gets them up to run and down again
const LOW_WITH_R := 25.0            ## m from him they still crouch because he does
const LOW_RUN_R := 12.0             ## further than this to go: up and running
const LOW_SLOW_R := 3.0             ## nearer than this: slow and quiet
func low(n: String) -> bool:
	if stance_of.get(n, "relaxed") == "sneak":
		return true
	if int(main.get("stance_pick")) != 1 or not main.captain.visible or not orders.get(n, "") in ["follow", "keep", "come", "ring"]:
		return false
	return node_of(n).global_position.distance_to(main.captain.global_position) < LOW_WITH_R


func _camp_near(p: Vector3) -> bool:
	var cb = play.get("combat")
	return cb != null and Vector2(p.x, p.z).distance_to(cb.CAMP) < 70.0 and not cb.alive().is_empty()


## relaxed and no fight about: the loose way of following
func _relaxed(n: String) -> bool:
	var cb = play.get("combat")
	if cb != null and (cb.in_fight() or String(cb.status) != "relaxed"):
		return false
	return stance_of.get(n, "relaxed") == "relaxed" and not careful


## each their own slow drift round their slot: a new aim every 3-8 s, eased toward at a stroll, a little more to the
## sides and back than ahead (they hang back, look about, fall in beside someone)
func _drift(n: String, f2: Vector2, delta: float) -> Vector2:
	var l: Dictionary = _loose.get(n, {})
	if l.is_empty():
		l = {"off": Vector2.ZERO, "want": Vector2.ZERO, "t": 0.0}
		_loose[n] = l
	l["t"] = float(l["t"]) - delta
	if float(l["t"]) <= 0.0:
		var side := f2.orthogonal()
		l["want"] = side * randf_range(-LOOSE_R, LOOSE_R) - f2 * randf_range(-0.4, LOOSE_R)
		l["t"] = randf_range(3.0, 8.0)
	l["off"] = (l["off"] as Vector2).move_toward(l["want"], 0.35 * delta)
	return l["off"]


## keep their goal clear of the ones already placed this frame and of him: a slot that lands on someone moves
## to the side, so no two ever aim for the same patch of ground
func _own_spot(n: String, goal: Vector3) -> Vector3:
	var cp: Vector3 = main.captain.global_position
	var g := Vector2(goal.x, goal.z)
	var taken: Array = _goals_now.values()
	if main.captain.visible:
		taken.append(Vector2(cp.x, cp.z))
	for k in 6:
		var clash := Vector2.INF
		for q in taken:
			if g.distance_to(q) < PERSONAL:
				clash = q
				break
		if clash == Vector2.INF:
			break
		var away := g - clash
		if away.length() < 0.05:
			away = Vector2.from_angle(float(hash(n) % 628) / 100.0)
		g = clash + away.normalized() * (PERSONAL + 0.15)
	_goals_now[n] = g
	return Vector3(g.x, goal.y, g.y)


## a push away from anyone within PERSONAL (m/s, strongest when right on top of them)
func _apart(n: String, p: Vector3) -> Vector2:
	var push := Vector2.ZERO
	var others := []
	for m2 in orders.keys():
		if m2 != n:
			var o: Node3D = node_of(m2)
			if o != null and o.visible:
				others.append(o.global_position)
	if main.captain.visible:
		others.append(main.captain.global_position)
	for o in others:
		var v := Vector2(p.x - o.x, p.z - o.z)
		var d := v.length()
		if d < PERSONAL:
			if d < 0.02:
				v = Vector2.from_angle(float(hash(n) % 628) / 100.0)
				d = 0.02
			push += v / d * (PERSONAL - d) * 2.4
	return push


## clear ground to stand on: not inside a building, rock or deep water
func _open(q: Vector3) -> bool:
	return main.walk_open(q)                   # the one shared answer (pixel/play/v3_walk.gd)


## the nearest open spot to q (q itself when open): a slot that lands in a wall moves out of it
func _open_near(q: Vector3, far := 5.0) -> Vector3:
	if _open(q):
		return q
	var r := 0.8
	while r <= far:
		for k in 12:
			var a := TAU * k / 12.0
			var c := Vector3(q.x + cos(a) * r, q.y, q.z + sin(a) * r)
			if _open(c):
				return c
		r += 0.8
	return q


## following him at his pace (their stop distance is their own then)
func pace_ord(ord: String, fg) -> bool:
	return ord in ["follow", "come", "keep"] and fg == null


## a straight walk from a to b crosses nothing (checked every half metre)
func _clear_walk(a: Vector3, b: Vector3) -> bool:
	return main.walker().clear(a, b)


## no headway toward their goal: first a way round (the open spot nearby that gets them closest), and if they
## are still stuck after STUCK_HOP seconds, a short hop to open ground on the way so they carry on with the order
func _unstick(n: String, nd: Node3D, goal: Vector3, delta: float) -> Vector3:
	var p := nd.global_position
	goal = _open_near(goal)
	var s: Dictionary = _stk.get(n, {})
	if s.is_empty():
		s = {"p": p, "w": 0.0, "t": 0.0}
		_stk[n] = s
	var gd := Vector2(goal.x - p.x, goal.z - p.z).length()
	s["w"] = float(s["w"]) + delta
	if float(s["w"]) >= 0.5:
		var lp: Vector3 = s["p"]
		var prog := Vector2(p.x - lp.x, p.z - lp.z).length()
		if gd > 2.5 and prog < 0.2 * float(s["w"]) / 0.5:
			s["t"] = float(s["t"]) + float(s["w"])
		elif prog > 0.5:
			s["t"] = maxf(0.0, float(s["t"]) - float(s["w"]) * 2.0)
		if gd <= 2.5:
			s["t"] = 0.0
			s.erase("det")
		s["p"] = p
		s["w"] = 0.0
	if float(s["t"]) >= STUCK_HOP:
		var hop := _hop_spot(p, goal)
		if hop != Vector3.INF:
			nd.global_position = Vector3(hop.x, main.ground.height_at(hop.x, hop.z), hop.z)
		s["t"] = 0.0
		s["p"] = nd.global_position
		s.erase("det")
		return goal
	if s.has("det"):
		var dp: Vector3 = s["det"]
		s["dt"] = float(s["dt"]) - delta
		if Vector2(dp.x - p.x, dp.z - p.z).length() < 0.6 and not (s.get("path", []) as Array).is_empty():
			s["det"] = (s["path"] as Array).pop_front()
			s["dt"] = 4.0
			return s["det"]
		if float(s["dt"]) <= 0.0 or Vector2(dp.x - p.x, dp.z - p.z).length() < 0.6:
			s.erase("det")
			s.erase("path")
		else:
			return dp
	if float(s["t"]) >= STUCK_DETOUR and not s.has("det"):
		var path := _route(p, goal)
		if path.size() > 0:
			s["path"] = path
			s["det"] = path.pop_front()
			s["dt"] = 4.0
			s["t"] = float(s["t"]) * 0.5        # give the way round a chance before counting on to the hop
			return s["det"]
	return goal


## a way round on a 1 m grid (A*, at most ROUTE_R m out from them): the corners where the line turns, or [] when
## no way is found close by (then the hop takes over)
func _route(a: Vector3, b: Vector3) -> Array:
	return main.walk_route(a, b)


## a short hop (2-6 m) onto open ground toward the goal; INF when nothing near is open
func _hop_spot(p: Vector3, goal: Vector3) -> Vector3:
	var v := Vector2(goal.x - p.x, goal.z - p.z)
	var gd := v.length()
	if gd < 6.0 and _open(goal):
		return goal
	var dir := v / gd if gd > 0.01 else Vector2(1, 0)
	for r in [3.0, 4.5, 6.0, 2.0]:
		for turn in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]:
			var dd: Vector2 = dir.rotated(turn) * r
			var q := Vector3(p.x + dd.x, p.y, p.z + dd.y)
			if _open(q) and _open(q + Vector3(0.5, 0, 0)) and _open(q + Vector3(-0.5, 0, 0)) and _open(q + Vector3(0, 0, 0.5)) and _open(q + Vector3(0, 0, -0.5)):
				return q
	return Vector3.INF


## turn from one facing toward another at TURN_RATE (a walk round a rock or a slot shuffle no longer flicks them about)
static func _turn(from: Vector2, to: Vector2, delta: float) -> Vector2:
	if from == Vector2.ZERO:
		return to
	var a := from.angle_to(to)
	var stepa := TURN_RATE * delta
	return to if absf(a) <= stepa else from.rotated(signf(a) * stepa)


## who keeps the night watch (the first one at the ship)
func _watch() -> String:
	for n in ["Odile", "Mira", "Sefu", "Rook", "Kaia"]:
		if orders.get(n, "") == "ship":
			return n
	return ""


# ------------------------------------------------------------------ for the interface
func markers() -> Array:
	var out := []
	if not main.captain.visible:
		return out
	var cp: Vector3 = main.captain.global_position
	for n in members():
		var c: Dictionary = members()[n]
		if c["state"] == "in" or c["state"] == "walk" or flown.has(n):
			continue
		var nd: Node3D = c["node"]
		if not nd.visible or nd.global_position.distance_to(cp) > ORDER_R + 2.0:
			continue
		var o: String = orders.get(n, "")
		var items := [["FOLLOW ME", "crew:follow:" + n, o != "follow"], ["HOLD HERE", "crew:hold:" + n, false], ["BACK TO THE SHIP", "crew:ship:" + n, false]]
		if o != "" and not picks:
			items.append(["AS YOU WERE", "crew::" + n, false])
		var rl = play.get("roles")
		if rl != null and play.on("roles"):
			items = rl.items_for(n) + items
		if play.get("care") != null:
			items = play.care.items(n) + items       # aboard: maintenance, checkups
		out.append({"key": "crew_" + n, "pos": nd.global_position + Vector3(0, 2.0, 0), "icon": "person", "r": ORDER_R, "items": items, "node": nd, "name": n})
	out.append_array(posts.markers())
	out.append_array(yard.markers())
	return out


## the captain's own ring (hold on the captain): orders for everyone
func self_items() -> Array:
	if members().is_empty():
		return [["CALL AWAY TEAM", "crew_all:come", true]] if V3Roles.AWAY.any(func(n): return home.has(n)) else []
	var nxt: String = {"line": "column", "column": "wedge", "wedge": "spread", "spread": "line"}[form]
	return [["CALL AWAY TEAM", "crew_all:come", true], ["ALL FOLLOW", "crew_all:follow", false], ["ALL HOLD", "crew_all:hold", false], ["ALL TO THE SHIP", "crew_all:ship", false],
		["FORMATION: %s" % nxt.to_upper(), "crew_form:" + nxt, false], ["CAREFUL: %s" % ("OFF" if careful else "ON"), "crew_careful:" + ("0" if careful else "1"), false]]


func press(id: String) -> String:
	var p := id.split(":")
	match p[0]:
		"crew_pick":                       # crew_pick:<name> toggles, crew_pick:all, crew_pick:none
			var a: String = p[1] if p.size() > 1 else ""
			if a == "none":
				sel.clear()
			elif a == "all":
				for n in members():
					sel[n] = true
			elif members().has(a):
				if sel.has(a):
					sel.erase(a)
				else:
					sel[a] = true
			return ""
		"crew_send":                       # crew_send:<x>:<z>:<fx>:<fz>:<then>[:<spacing m>]
			if p.size() >= 3:
				var fc := Vector2(float(p[3]), float(p[4])) if p.size() >= 5 else Vector2.ZERO
				var sp := clampf(float(p[6]), 0.5, 6.0) if p.size() >= 7 else 1.2
				return send(Vector2(float(p[1]), float(p[2])), fc, p[5] if p.size() >= 6 else "hold", sp)
		"crew_form":
			_still_t = 0.0
			if p.size() > 1 and p[1] in ["line", "column", "wedge", "spread"]:
				form = p[1]
				trail = false
				return "Formation: %s." % form
		"crew_careful":
			careful = p.size() > 1 and p[1] == "1"
			return "Careful: walk, don't run." if careful else "Move at speed."
		"crew_stance":                     # crew_stance:<name|all>:<relaxed|sneak|combat>
			if p.size() == 3 and p[2] in ["relaxed", "sneak", "combat"]:
				var who: Array = picked() if p[1] == "all" else [p[1]]
				for n in who:
					stance_of[n] = p[2]
				return "%s: %s." % ["Team" if p[1] == "all" else p[1], p[2]]
	if p[0] == "crew_join" and p.size() == 2:      # crew_join:<name> | crew_join:team
		return join_team() if p[1] == "team" else join(p[1])
	if p[0] == "crew_word" and p.size() == 2:
		if yard.on() and yard.at(p[1]) == "" and home.has(p[1]):
			yard.word(p[1])
		else:
			posts.word(p[1])
		return ""
	if p[0] == "crew" and p.size() == 3:
		if home.has(p[2]) and p[1] in ["follow", "come"]:
			return join(p[2])
		if p[1] == "ship" and yard.on() and main.captain.visible:
			return let_go(p[2])
		var r := order(p[2], p[1])
		if p[1] == "ship" and main.captain.visible and members().has(p[2]):
			_leaving[p[2]] = true        # he sent them back: aboard, they stay with her
		return r
	if p[0] == "crew_all" and p.size() == 2:
		if p[1] == "come":
			return join_team()
		if p[1] == "ship" and yard.on() and main.captain.visible:
			for n in members().keys():
				let_go(n)
			return "Team, back to the ship."
		var r2 := order_all(p[1])
		if p[1] == "ship" and main.captain.visible:
			for n in members():
				_leaving[n] = true
		return r2
	return ""


# ------------------------------------------------------------------ Version 2's squad play (round G9, 2026-12-21)
## Grigor 12-21: "there were some aspects from the previous version that were pretty good in terms of the squad
## gameplay". This is V2's own logic (scripts/people.gd + ui/order_panel.gd), not a new take: pick members (or none =
## everyone out), point at a spot (optionally the way to face), they go there in the formation and KEEP THAT PLACE
## ROUND HIM as he walks; on arrival they do the staged order (THEN): hold, guard (sneak + kneel, watching), look
## (walk three points round the spot, then "area checked"), scan, hunt (weapons free, close to 9 m on the nearest
## raider), watch, cover (into the nearest cover and kneel), ship. Settings: stance per member (relaxed / sneak /
## combat), formation (line / column / wedge / spread, also how they walk behind him on FOLLOW), careful (no running).
## The interface draws faces, the hold-drag arc and the order panel; it calls send() / press ids below.

func _out_names(ord := "") -> Array:
	var out := []
	for n in members():
		if orders.has(n) and (ord == "" or orders[n] == ord) and not flown.has(n):
			out.append(n)
	return out


## who the next order is for: the picked ones, else everyone out of the rover (taking them over from it)
func picked() -> Array:
	var out := []
	for n in sel:
		if members().has(n):
			out.append(n)
	if out.is_empty():
		for n in members():
			var c: Dictionary = members()[n]
			if not (c["state"] in ["in", "walk"]) and not flown.has(n):
				out.append(n)
	return out


## V2 People.formation: where each of n people stands at a spot (facing optional: without it they gather round it)
## the way he travels (for places kept round him): a new reading every 4 m he walks, eased toward
func _travel(p: Vector2, delta: float) -> void:
	if _trail_p == Vector2.INF or p.distance_to(_trail_p) > 30.0:
		_trail_p = p                     # first frame, or a jump (respawn, set down)
		return
	if _rel_h == Vector2.ZERO:
		_rel_h = main.captain.facing if main.captain.facing.length() > 0.1 else Vector2(0, 1)
	if p.distance_to(_trail_p) >= 4.0:
		var want := (p - _trail_p).normalized()
		_trail_p = p
		_rel_want = want
	if _rel_want != Vector2.ZERO and cap_spd > 0.3:
		var a := _rel_h.angle_to(_rel_want)
		_rel_h = _rel_want if absf(a) <= 1.2 * delta else _rel_h.rotated(signf(a) * 1.2 * delta)

var _rel_want := Vector2.ZERO


func set_rel(n: String, off: Vector2) -> void:
	_rel[n] = off
	# Grigor NOTE 12-26 "When I put a squad mate to a location, they should stay there until I say on me again": the
	# spot is a place on the land now; the offset is kept for ON ME (then they keep that place round him, "keep")
	var cp: Vector3 = main.captain.global_position
	var t := Vector2(cp.x, cp.z) + off
	_hold_at[n] = Vector3(t.x, main.ground.height_at(t.x, t.y), t.y)
	_rel_a[n] = _rel_h.angle() if _rel_h != Vector2.ZERO else 0.0


## their place round him now: the offset given, turned as far as his way of travel has turned since
func rel_now(n: String) -> Vector2:
	var off: Vector2 = _rel.get(n, Vector2.ZERO)
	if _rel_h == Vector2.ZERO or not _rel_a.has(n):
		return off
	return off.rotated(_rel_h.angle() - float(_rel_a[n]))


static func formation(target: Vector2, facing: Vector2, n: int, spacing := 1.2, fm := "line") -> Array:
	var out := []
	if facing.length() > 0.01:
		var f := facing.normalized()
		var side := Vector2(-f.y, f.x)
		for i in n:
			match fm:
				"column":
					out.append(target - f * i * spacing)
				"wedge":
					var k := (i + 1) / 2
					var sgn := 1.0 if i % 2 == 1 else -1.0
					out.append(target + side * sgn * k * spacing - f * k * spacing * 0.8)
				"spread":
					out.append(target + side * (i - (n - 1) * 0.5) * spacing * 1.8)
				_:
					out.append(target + side * (i - (n - 1) * 0.5) * spacing)
		return out
	for i in n:
		out.append(target + (Vector2(cos(i * 2.4), sin(i * 2.4)) * 0.9 if i > 0 else Vector2.ZERO))
	return out


## send the picked members to a ground spot (facing: a hold-drag's way to face), then do `then` there
## spacing: metres between them (the interface's drag length spreads or narrows the formation, Grigor 12-21)
func send(target: Vector2, facing := Vector2.ZERO, then := "hold", spacing := 1.2) -> String:
	_still_t = 0.0
	var who := picked()
	var cb = play.get("combat")
	who = who.filter(func(n): return cb == null or not cb.crew_down.has(n))
	if who.is_empty():
		return ""
	if then == "scan" and who.size() > 1:
		return _send_scan(who, target, spacing)
	var slots := formation(target, facing, who.size(), spacing, form)
	if then == "look" and who.size() > 1:
		# a search: each takes their own slice of the area round the spot, by their own way in
		var sr := maxf(4.0, spacing * 3.5)
		var from := Vector2(main.captain.global_position.x, main.captain.global_position.z) - target
		var a0 := from.angle() if from.length() > 0.5 else 0.0
		for i in who.size():
			var a := a0 + TAU * (i + 0.5) / who.size()
			slots[i] = target + Vector2.from_angle(a) * sr
			_look_sec[who[i]] = [target, a, sr, TAU / who.size()]
	else:
		for n0 in who:
			_look_sec.erase(n0)
	var cap: Node3D = main.captain
	_grp_n += 1
	for i in who.size():
		var n: String = who[i]
		var c: Dictionary = members()[n]
		if c["state"] in ["in", "walk"]:
			continue
		orders[n] = "goto"
		c["state"] = "order"
		var t: Vector2 = slots[i]
		_hold_at[n] = Vector3(t.x, main.ground.height_at(t.x, t.y), t.y)
		set_rel(n, t - Vector2(cap.global_position.x, cap.global_position.z))
		_then[n] = then if then in THEN else "hold"
		_queue.erase(n)
		_own[n] = true
		if who.size() > 1:
			_grp[n] = _grp_n
		else:
			_grp.erase(n)
		if facing.length() > 0.01:
			_face_to[n] = facing.normalized()
		else:
			_face_to.erase(n)
		act[n] = "moving to the spot you pointed at"
	sel.clear()
	var line := "Moving." if who.size() == 1 else "Moving, Captain."
	_say(who[0], line)
	return line


## Grigor 12-23: "a scan at a location: the one best suited scans, the rest spread out and cover her"
func _send_scan(who: Array, target: Vector2, spacing: float) -> String:
	var rl = play.get("roles")
	var best: String = who[0]
	var bs := -1.0
	for n in who:
		var sk: float = rl.skill(n, "surveyor") + rl.skill(n, "field") * 0.4 if rl != null else (1.0 if n == "Kaia" else 0.0)
		if sk > bs:
			bs = sk
			best = n
	var cap: Node3D = main.captain
	var others: Array = who.filter(func(q): return q != best)
	var r := maxf(5.0, spacing * 3.0)
	_grp_n += 1
	var place := func(n: String, t: Vector2, th: String, face: Vector2) -> void:
		orders[n] = "goto"
		members()[n]["state"] = "order"
		_hold_at[n] = Vector3(t.x, main.ground.height_at(t.x, t.y), t.y)
		set_rel(n, t - Vector2(cap.global_position.x, cap.global_position.z))
		_then[n] = th
		_queue.erase(n)
		_own[n] = true
		_grp[n] = _grp_n
		if face.length() > 0.01:
			_face_to[n] = face
		else:
			_face_to.erase(n)
	place.call(best, target, "scan", Vector2.ZERO)
	act[best] = "going to scan"
	scan_kind = play.scan.kind
	var from := (Vector2(cap.global_position.x, cap.global_position.z) - target).normalized()
	if from.length() < 0.1:
		from = Vector2(0, 1)
	for i in others.size():
		var a := TAU * (i + 0.5) / others.size()
		var out := from.rotated(a)
		place.call(others[i], target + out * r, "guard", out)
		act[others[i]] = "covering the scan"
	sel.clear()
	_say(best, "I'll scan it. Cover me.")
	return "I'll scan it. Cover me."


## an idle spot of their own: near where they'd stand, a fresh one every 8-16 s, never past comms of him
func _wander_goal(n: String, nd: Node3D, base: Vector3, delta: float) -> Vector3:
	var w: Dictionary = _wander.get(n, {})
	if not w.is_empty():
		w["t"] = float(w["t"]) - delta
		if float(w["t"]) > 0.0:
			return w["p"]
	var cp: Vector3 = main.captain.global_position
	var home := Vector2(base.x, base.z)
	var p := home
	for k in 6:
		var a := randf() * TAU
		var q := home + Vector2(cos(a), sin(a)) * randf_range(2.0, 7.0)
		var q3 := Vector3(q.x, main.ground.height_at(q.x, q.y), q.y)
		if Vector2(q.x - cp.x, q.y - cp.z).length() < COMMS_R - 5.0 and not main._solid(q3) and main.ground.kinds_at(q.x, q.y).g < 0.3:
			p = q
			break
	var out := Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)
	_wander[n] = {"p": out, "t": randf_range(8.0, 16.0)}
	return out


## on arrival: the staged order (V2 People._run_then)
func _arrive(n: String, c: Dictionary) -> void:
	if _queue.has(n) and not (_queue[n] as Array).is_empty():
		(_queue[n] as Array).pop_front()
		if not (_queue[n] as Array).is_empty():
			return
		_queue.erase(n)
		orders[n] = "station"
		act[n] = "area checked"
		_say(n, "Area checked.")
		return
	var t: String = _then.get(n, "hold")
	_then.erase(n)
	orders[n] = "station"
	var nd: Node3D = c["node"]
	match t:
		"hold":
			act[n] = "keeping their place round you"
		"guard", "watch":
			if stance_of.get(n, "relaxed") == "relaxed":
				stance_of[n] = "sneak"
			act[n] = "on guard here" if t == "guard" else "watching from here"
			_say(n, "On guard here." if t == "guard" else "Watching from here.")
		"scan":
			act[n] = "planting the beacon"
			_say(n, "Setting the beacon.")
			_scan_job[n] = {"t": 0.0, "stage": "kneel", "pos": nd.global_position, "order": orders.get(n, ""), "beacon": null}
		"look":
			var o := nd.global_position
			var pts := []
			if _look_sec.has(n):
				# their own slice: out to its far edge, across it, back in near the middle, then their spot
				var sec: Array = _look_sec[n]
				var tc: Vector2 = sec[0]
				var a: float = sec[1]
				var r: float = sec[2]
				var wdt: float = minf(float(sec[3]) * 0.35, 0.9)
				for e in [[a - wdt, r * 1.8], [a + wdt, r * 1.8], [a + wdt * 0.5, r * 0.6], [a - wdt * 0.5, r * 1.1]]:
					var q2: Vector2 = tc + Vector2.from_angle(float(e[0])) * float(e[1])
					pts.append(_open_near(Vector3(q2.x, main.ground.height_at(q2.x, q2.y), q2.y)))
				_look_sec.erase(n)
			else:
				for a in [0.0, 2.1, 4.2]:
					var q := o + Vector3(cos(a), 0, sin(a)) * 3.5
					pts.append(Vector3(q.x, main.ground.height_at(q.x, q.z), q.z))
			pts.append(o)
			_queue[n] = pts
			orders[n] = "goto"
			act[n] = "looking round the spot"
			_say(n, "Looking around.")
		"hunt":
			stance_of[n] = "combat"
			act[n] = "clearing the area"
			var cb = play.get("combat")
			var best: Variant = null
			var bd := 60.0
			if cb != null:
				for r in cb.alive():
					var rp: Vector3 = (r["node"] as Node3D).position
					var d := rp.distance_to(nd.global_position)
					if d < bd:
						bd = d
						best = rp
			if best != null and bd > 12.0:
				var dir := Vector2(best.x - nd.global_position.x, best.z - nd.global_position.z).normalized()
				var tp := Vector2(best.x, best.z) - dir * 9.0
				set_rel(n, tp - Vector2(main.captain.global_position.x, main.captain.global_position.z))
				orders[n] = "goto"
			_say(n, "Clearing it." if best != null else "Nothing to clear. Holding.")
		"cover":
			if stance_of.get(n, "relaxed") == "relaxed":
				stance_of[n] = "sneak"
			act[n] = "in cover"
			var cb2 = play.get("combat")
			if cb2 != null:
				var me := Vector2(nd.global_position.x, nd.global_position.z)
				var sp = cb2._cover_spot(me, me + Vector2(main.captain.facing.x, main.captain.facing.y) * 20.0)
				if sp != null:
					set_rel(n, (sp as Vector2) - Vector2(main.captain.global_position.x, main.captain.global_position.z))
					orders[n] = "goto"
			_say(n, "Taking cover.")
		"ship":
			orders[n] = "ship"
			_rel.erase(n)
			act[n] = "heading back to the ship"
			_say(n, "Heading back to the ship.")


## who fires by their own stance (hunt / combat stance = weapons free for them)
func weapons_free(n: String) -> bool:
	return stance_of.get(n, "relaxed") == "combat"


## the HUD's squad faces: [{name, role, order, act, stance, picked, down}]
func squad() -> Array:
	var out := []
	var cb = play.get("combat")
	for n in members():                  # the rover's order: Rook, Kaia, Mira, Odile, Sefu
		if not members().has(n) or errand.has(n):
			continue                     # (out on a job from the watch: not in his squad)
		var c: Dictionary = members()[n]
		var o: String = orders.get(n, "")
		out.append({"name": n, "role": ROLE.get(n, ""), "order": o, "act": act.get(n, "with the rover" if o == "" else ""),
			"stance": stance_of.get(n, "relaxed"), "picked": sel.has(n), "down": cb != null and cb.crew_down.has(n),
			"in_rover": c["state"] in ["in", "walk"], "node": c["node"]})
	return out


func roster() -> Array:
	var out := []
	for n in members():
		var c: Dictionary = members()[n]
		var o: String = orders.get(n, "")
		var doing := "with the rover"
		if c["state"] == "in":
			doing = "riding in the rover"
		elif c["state"] == "camp":
			doing = "at the rover's camp"
		elif flown.has(n):
			doing = "aboard the ship"
		elif o == "follow":
			doing = "following you" if not yard._coming.has(n) else "on the way to you"
		elif o == "hold":
			doing = "holding position"
		elif o == "come":
			doing = "coming to you"
		elif o in ["goto", "station"]:
			doing = act.get(n, "keeping their place round you")
		elif o == "ship":
			doing = ("keeping the night watch" if n == _watch() else "resting by the ship") if night() else "waiting by the ship"
		out.append(_with_role({"name": n, "role": ROLE.get(n, ""), "doing": doing}, n))
	for n in EVERYONE:
		if home.has(n):
			out.append(_with_role({"name": n, "role": ROLE.get(n, ""), "doing": (yard.doing(n) if yard.on() else posts.doing(n)) if posts.main != null else "aboard the ship"}, n))
	return out


## the roles card: full name, what their role does, their backup role and its item, military (V3Roles.info)
func _with_role(e: Dictionary, n: String) -> Dictionary:
	var rl = play.get("roles")
	if rl != null:
		var i: Dictionary = rl.info(n)
		for k in i:
			if k != "name":
				e[k] = i[k]
	return e


# ------------------------------------------------------------------ the save
func save_state() -> Dictionary:
	var d := {}
	for n in members():
		var nd: Node3D = members()[n]["node"]
		var so: String = orders.get(n, "")
		d[n] = {"order": "hold" if so in ["goto", "station"] else so, "x": nd.global_position.x, "z": nd.global_position.z}
	d["_home"] = home.keys() + errand.keys()     # who stayed aboard (Grigor 12-31: the squad is who he took); a job from the watch ends with the save
	return d


func load_state(d) -> void:
	if typeof(d) == TYPE_DICTIONARY:
		call_deferred("_restore", d)


func _restore(d: Dictionary) -> void:
	if not _homed and rover() != null:
		_make_home()
	if d.has("_home"):
		# a save from 12-31 on: everyone not listed aboard was with him
		var stay: Array = d["_home"]
		for n in EVERYONE:
			if stay.has(n) and members().has(n):
				leave(n)
			elif not stay.has(n) and home.has(n):
				var c: Dictionary = home[n]
				home.erase(n)
				rover().crew[n] = c
				c["state"] = "out"
				(c["node"] as Node3D).visible = true
	else:
		for n in members().keys():        # older saves: nobody was picked, so nobody is out (he calls them)
			leave(n)
	for n in d:
		if n == "_home":
			continue
		var nd := node_of(n)
		if nd == null:
			continue
		var e: Dictionary = d[n]
		var o: String = e.get("order", "")
		if o == "":
			continue
		var x := float(e.get("x", nd.global_position.x))
		var z := float(e.get("z", nd.global_position.z))
		nd.global_position = Vector3(x, main.ground.height_at(x, z), z)
		order(n, o)
