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

const ROLE := {"Rook": "Driver-mechanic", "Kaia": "Surveyor", "Mira": "Field specialist"}
const ABOARD := [["Ines Varga", "Pilot"], ["Tomas Brell", "Engineer"], ["Odile Marr", "Loadmaster"], ["Sefu Achterberg", "Medic"]]
const SLOT := {"Rook": -1.6, "Kaia": 0.0, "Mira": 1.6}
const ORDER_R := 4.0
const WALK := 1.9
const RUN := 4.6

var main: Node3D
var play: Node
var orders := {}               ## name -> "follow" | "hold" | "come" | "ship" (absent = the rover's own)
var flown := {}                ## name -> true while riding along in the Brask
var _hold_at := {}             ## name -> Vector3
var _was_vis := true
var _was_aboard := false


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	name = "Crew"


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
	if ord == "":
		orders.erase(n)
		c["state"] = "out"
		return ""
	orders[n] = ord
	c["state"] = "order"
	_hold_at[n] = (c["node"] as Node3D).global_position
	var line: String = {"follow": "On you, Captain.", "hold": "Holding here.", "come": "Coming.", "ship": "Back to the ship."}.get(ord, "Aye.")
	_say(n, line)
	return line


func order_all(ord: String) -> String:
	for n in members():
		order(n, ord)
	return {"follow": "Team, on me.", "hold": "Team, hold.", "come": "Away team, to me.", "ship": "Team, back to the ship."}.get(ord, "")


func _say(n: String, t: String) -> void:
	var ppl = play.get("people")
	if ppl != null:
		ppl.log.append([n, t])
		ppl.said.emit(node_of(n), n, t)


func night() -> bool:
	var h: float = main.hour
	return h >= 22.0 or h < 6.0


func _ramp(n: String) -> Vector3:
	var p: Vector3 = main._ship_at + Vector3(-31.0, 0, 3.0 + float(SLOT.get(n, 0.0)) * 1.4)
	p.y = main.ground.height_at(p.x, p.z)
	return p


# ------------------------------------------------------------------ the frame
func _process(delta: float) -> void:
	if main == null or rover() == null:
		return
	var cap: Node3D = main.captain
	# he boards the Brask: followers near her ride along; he steps off: they step off with him
	if _was_vis and not cap.visible and not main._parked:
		for n in orders.keys():
			if orders[n] == "follow" and node_of(n).global_position.distance_to(main._ship_at) < 45.0:
				flown[n] = true
				node_of(n).visible = false
	if not _was_vis and cap.visible:
		for n in flown.keys():
			var nd := node_of(n)
			var p := cap.global_position + Vector3(-1.5, 0, float(SLOT.get(n, 0.0)) * 1.2 + 1.5)
			nd.global_position = Vector3(p.x, main.ground.height_at(p.x, p.z), p.z)
			nd.visible = true
		flown.clear()
	_was_vis = cap.visible
	var rv = rover()
	# he gets into the rover while they follow: they climb in too (the rover's MOUNT UP takes "order" people)
	if rv.aboard and not _was_aboard and orders.values().has("follow"):
		rv.mount_up()
	_was_aboard = rv.aboard
	for n in orders.keys():
		var c: Dictionary = members()[n]
		if c["state"] != "order":
			orders.erase(n)          # the rover took them back (mount up, camp)
			continue
		if flown.has(n):
			continue
		_step(n, c, delta)


func _step(n: String, c: Dictionary, delta: float) -> void:
	var nd: Node3D = c["node"]
	var cs: CaptainSprite = c["cs"]
	var cap: Node3D = main.captain
	var ord: String = orders[n]
	var cb = play.get("combat")
	if cb != null and cb.crew_down.has(n):
		nd.global_position.y = main.ground.height_at(nd.global_position.x, nd.global_position.z)
		cs.drive(delta, 0.0, 1)          # down in a fight: kneels where they fell until he helps them up
		return
	var goal: Vector3 = _hold_at.get(n, nd.global_position)
	match ord:
		"follow":
			if cap.visible:
				var f := Vector3(cap.facing.x, 0, cap.facing.y)
				var side := Vector3(-f.z, 0, f.x)
				goal = cap.global_position - f * 2.6 + side * float(SLOT.get(n, 0.0))
		"come":
			goal = cap.global_position if cap.visible else goal
		"ship":
			goal = _ramp(n)
	var d := Vector2(goal.x - nd.global_position.x, goal.z - nd.global_position.z)
	var spd := 0.0
	var stop := 1.6 if ord == "come" else 0.5
	if d.length() > stop:
		spd = RUN if d.length() > 9.0 else WALK
		var dir := d.normalized()
		var moved := false
		for turn in [0.0, 0.7, -0.7, 1.4, -1.4]:
			var dd := dir.rotated(turn)
			var np := nd.global_position + Vector3(dd.x, 0, dd.y) * minf(spd * delta, d.length())
			if not main._solid(np) and main.ground.kinds_at(np.x, np.z).g < 0.45:
				nd.global_position = np
				cs.facing = dd
				moved = true
				break
		if not moved:
			spd = 0.0
	elif ord == "come":
		orders[n] = "hold"
		_hold_at[n] = nd.global_position
		cs.facing = Vector2(cap.global_position.x - nd.global_position.x, cap.global_position.z - nd.global_position.z).normalized()
	nd.global_position.y = main.ground.height_at(nd.global_position.x, nd.global_position.z)
	if main.get("trail") != null:              # Grigor 12-21: the crew leave boot prints like the captain
		var gp := nd.global_position
		main.trail.feet("crew_" + n, gp, gp.y, nd.visible and main._parked and main.in_ship(gp) == "")
	var stance := 0
	if spd == 0.0 and ord == "ship" and night() and n != _watch():
		stance = 1
	cs.drive(delta, spd, stance)


## who keeps the night watch (the first one at the ship)
func _watch() -> String:
	for n in ["Mira", "Rook", "Kaia"]:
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
		if o != "":
			items.append(["AS YOU WERE", "crew::" + n, false])
		out.append({"key": "crew_" + n, "pos": nd.global_position + Vector3(0, 2.0, 0), "icon": "person", "r": ORDER_R, "items": items, "node": nd, "name": n})
	return out


## the captain's own ring (hold on the captain): orders for everyone
func self_items() -> Array:
	if members().is_empty():
		return []
	return [["CALL AWAY TEAM", "crew_all:come", true], ["ALL FOLLOW", "crew_all:follow", false], ["ALL HOLD", "crew_all:hold", false], ["ALL TO THE SHIP", "crew_all:ship", false]]


func press(id: String) -> String:
	var p := id.split(":")
	if p[0] == "crew" and p.size() == 3:
		return order(p[2], p[1])
	if p[0] == "crew_all" and p.size() == 2:
		return order_all(p[1])
	return ""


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
			doing = "aboard the Brask"
		elif o == "follow":
			doing = "following you"
		elif o == "hold":
			doing = "holding position"
		elif o == "come":
			doing = "coming to you"
		elif o == "ship":
			doing = ("keeping the night watch" if n == _watch() else "resting by the ship") if night() else "waiting by the ship"
		out.append({"name": n, "role": ROLE.get(n, ""), "doing": doing})
	for a in ABOARD:
		out.append({"name": a[0], "role": a[1], "doing": "aboard the Brask"})
	return out


# ------------------------------------------------------------------ the save
func save_state() -> Dictionary:
	var d := {}
	for n in members():
		var nd: Node3D = members()[n]["node"]
		d[n] = {"order": orders.get(n, ""), "x": nd.global_position.x, "z": nd.global_position.z}
	return d


func load_state(d) -> void:
	if typeof(d) == TYPE_DICTIONARY:
		call_deferred("_restore", d)


func _restore(d: Dictionary) -> void:
	for n in d:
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
