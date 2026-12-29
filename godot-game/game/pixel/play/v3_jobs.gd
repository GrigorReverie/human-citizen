class_name V3Jobs
extends Node
## Jobs and contracts in Sennet Wash (gameplay port round G2, 2026-12-20). Version 2's job board (systems/jobs.gd:
## offers made fresh every 8 game hours from a seed, standard / rush / fragile hauls, pay on delivery, late rush pays
## half, one job at a time, the giver remembers) plus the contracts Grigor shaped on 12-18 (find a person, rough area
## only, townsfolk rumours narrow it, "follow me", back to whoever asked). Rescues inside enemy camps wait for the
## fights round (G7).
##
## The board hangs by the cargo office door. Four kinds, each using the valley as it is (team: Lili play, Sam numbers,
## Wren words):
##   haul    crates from Halden pad to the forest camp up the creek. Round G8 (12-21): the crates are real (V3Cargo):
##           carry them up her ramp into the hold, or rack two on the rover, or hire Senna's crew (job_load, a fee);
##           land in the clearing, carry each to the camp fire (or the camp's people unload: job_unload, a fee). Fragile crates crack when she sets down on
##           sloping ground (Sam: more than 1 in 10 across her length). Rush: 3 game hours.
##   salvage the flight recorder from the wreck past the mesa: SEARCH the wreck, HAND OVER to Juno.
##   find    Kesh the surveyor went to the red butte and did not come back: rumours from townsfolk, find her by
##           the cave mouth, FOLLOW ME, bring her to Rhea (on foot, in the rover or in the Brask).
##   survey  a scan of the mesa for the Guild's book: SURVEY at the mesa's foot (or a rover ping that reaches it).
## Pay goes to credits (just a number until the economy round) and Halden's standing; the giver's tie grows.

const BOARD := Vector2(76.4, -28.8)
const REACH := 4.0
const REFRESH_HOURS := 8.0
const RUSH_HOURS := 3.0
const PAD_NEAR := 90.0          ## the Brask counts as "at Halden pad" this close to its centre
const CAMP_NEAR := 120.0        ## and "at the forest camp" this close to the clearing
const SHIP_REACH := 34.0        ## captain this close to the parked ship's middle can load / unload at her ramp
const WRECK_REACH := 18.0
const MESA_REACH := 70.0
const FRAGILE_SLOPE := 0.1
const HAND_R := 9.0             ## Kesh this close to Rhea for the hand-over
const LAG_CALL := 14.0          ## Kesh this far behind calls after him
var KESH_AT := PixelPlay.cave_mouth() + Vector2(5, 5)       # by the slot, against the butte out of the wind (slice polish 12-21; was 24 m out in open sand)

## [kind, sub, title, pay, giver]
const TEMPLATES := [
	["haul", "std", "Crates to the forest camp", 420, "senna"],
	["haul", "rush", "Rush crates to the forest camp", 580, "senna"],
	["haul", "frag", "Fragile instruments to the forest camp", 670, "senna"],
	["salvage", "", "Flight recorder from the wreck", 260, "juno"],
	["find", "", "Find Kesh the surveyor", 500, "rhea"],
	["survey", "", "Survey scan of the mesa", 180, "ivo"],
]
const TEXT := {
	"haul": "Four crates wait by the cargo netting on Halden pad. Get them to the camp fire in the forest clearing up the creek: carry them aboard, rack them on the rover, or pay the crew.",
	"salvage": "A hauler came down past the mesa. Its recorder is worth more to the Guild than the hull. Bring it to Juno.",
	"find": "Kesh went out to the red butte past the end of the road two days ago and has not come back. Ask around. Bring her to Rhea.",
	"survey": "The Guild's book wants a fresh scan of the mesa on the north rim. Stand at its foot and run the survey.",
}
const PITCH := {
	"senna": "Short a ship on the forest run. Crates, four of them, up the creek. Pays fair.",
	"juno": "There is a recorder in that wreck past the mesa. Bring it to me and I'll make it worth the walk.",
	"rhea": "Kesh is two days overdue from the red butte. The Watch has no ship. You do.",
	"ivo": "The board has a survey that suits you. A scan of the mesa, nothing more.",
}
const RUMOURS := {
	"lio": ["Kesh? Took the road east two days back. Said something about cold air coming out of the butte."],
	"nadia": ["Saw a lamp out by the red butte last night. Nobody lives out there."],
	"marlo": ["Kesh always talked about that slot in the butte. Never had the sense to take a rope."],
	"halvar": ["If Kesh went to the butte she followed the cairns. Past the end of the road, the stones lead you in."],
}

var main: Node3D
var play: Node
var offers: Array = []
var active := {}                ## the job he holds: an offer copy + stage, accepted_at, carry
var credits := 1200
var standing := 0.0             ## Halden's view of him, 0..100
var done_count := 0
var _slot := -1
var _was_parked := true
var kesh: Dictionary = {}       ## the lost surveyor while a find job runs: {node, cs, state: lost|follow|aboard|home}
var _rng := RandomNumberGenerator.new()


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	name = "Jobs"


func game_hours() -> float:
	return float(play.day) * 24.0 + float(main.hour)


func _refresh(force := false) -> void:
	var slot := int(floor(game_hours() / REFRESH_HOURS))
	if slot == _slot and not force:
		return
	_slot = slot
	_rng.seed = 9100 + slot * 31
	offers.clear()
	# the slice's job first (Grigor 12-21: one finished slice = Halden, the Brask, one job, the cave): Find Kesh is on
	# the board until she is home; then always one haul, and the rest
	var hauls := [0, 1, 2]
	var pick: Array = [] if play.flags.get("kesh_home", false) or active.get("kind", "") == "find" else [4]
	pick.append(hauls[_rng.randi() % 3])
	var rest := [3, 4, 5]
	for j in range(rest.size() - 1, 0, -1):
		var r := _rng.randi() % (j + 1)
		var tmp = rest[j]
		rest[j] = rest[r]
		rest[r] = tmp
	for i in rest:
		if pick.size() >= 3:
			break
		if i == 4:
			continue
		pick.append(i)
	for i in pick:
		var t: Array = TEMPLATES[i]
		var pay := int(t[3] * _rng.randf_range(0.9, 1.15) / 10.0) * 10
		offers.append({"id": "%d_%d" % [slot, i], "kind": t[0], "sub": t[1], "title": t[2], "pay": pay, "giver": t[4], "text": TEXT[t[0]]})


func near_board() -> bool:
	return main.captain.visible and _cap2().distance_to(BOARD) < REACH


func _cap2() -> Vector2:
	return Vector2(main.captain.global_position.x, main.captain.global_position.z)


func _ship2() -> Vector2:
	return Vector2(main._ship_at.x, main._ship_at.z)


func board_lines() -> Array:
	var out := []
	for o in offers:
		out.append("%s · %d cr" % [o["title"], o["pay"]])
	return out


func accept(i: int) -> String:
	if not active.is_empty():
		return "Finish or drop the job you hold first."
	if i < 0 or i >= offers.size():
		return ""
	active = offers[i].duplicate()
	offers.remove_at(i)
	active["accepted_at"] = game_hours()
	active["stage"] = "load" if active["kind"] == "haul" else "go"
	active["cracked"] = 0
	if active["kind"] == "haul":
		play.cargo.start(4)
	if active["kind"] == "find":
		_start_find()
	play.note("Job taken: %s." % active["title"])
	return active["title"]


func accept_from(giver: String) -> String:
	for i in offers.size():
		if offers[i]["giver"] == giver:
			return accept(i)
	return ""


func abandon() -> String:
	if active.is_empty():
		return ""
	var t: String = active["title"]
	if active["kind"] == "find":
		_end_find(false)
	if active["kind"] == "haul":
		play.cargo.clear()
	active = {}
	standing = maxf(0.0, standing - 3.0)
	play.note("Job dropped: %s." % t)
	return t


func _pay(extra_note := "") -> String:
	var pay := int(active["pay"])
	if active["sub"] == "rush" and game_hours() - float(active["accepted_at"]) > RUSH_HOURS:
		pay = pay / 2
		extra_note += " Late: half pay."
	if int(active.get("cracked", 0)) > 0:
		pay = int(pay * 0.75)
		extra_note += " One crate cracked."
	credits += pay
	standing = minf(100.0, standing + 4.0)
	done_count += 1
	var ppl = play.get("people")
	if ppl != null:
		ppl.town_deed(active["giver"])
	var t := "Paid %d cr for %s.%s" % [pay, active["title"], extra_note]
	active = {}
	play.note(t)
	return t


func status_line() -> String:
	if active.is_empty():
		return "No job." if offers.is_empty() else "%d jobs on the board." % offers.size()
	var s: String = active["title"]
	match active["kind"]:
		"haul":
			s += " (%s)" % play.cargo.progress()
		"salvage":
			s += " (search the wreck)" if active["stage"] == "go" else " (bring the recorder to Juno)"
		"find":
			s += " (ask around, look by the red butte)" if kesh.get("state", "lost") == "lost" else " (bring Kesh to Rhea)"
		"survey":
			s += " (run the survey at the mesa)"
	if active["sub"] == "rush":
		var left := RUSH_HOURS - (game_hours() - float(active["accepted_at"]))
		s += " · %s" % ("late" if left < 0.0 else "%d:%02d left" % [int(left), int(fmod(left, 1.0) * 60.0)])
	return s


# ------------------------------------------------------------------ the find job: Kesh by the cave mouth
func _start_find() -> void:
	var n := Node3D.new()
	n.name = "Kesh"
	add_child(n)
	var cs := CaptainSprite.new()
	cs.ghost_on = false
	cs.camera = main.rig.camera
	n.add_child(cs)
	var look := [Color(0.62, 0.45, 0.34, 1), Color(0.55, 0.38, 0.20, 1), Color(0.70, 0.55, 0.22, 1), Color(0.30, 0.30, 0.28, 1), Color(0.70, 0.55, 0.22, 1)]
	var names := ["look_skin", "look_hair", "look_jacket", "look_pants", "look_harness"]
	for i in 5:
		var c: Color = look[i]
		cs._mat.set_shader_parameter(names[i], Vector4(c.r, c.g, c.b, c.a))
	n.position = Vector3(KESH_AT.x, main.ground.height_at(KESH_AT.x, KESH_AT.y), KESH_AT.y)
	cs.facing = Vector2(0.6, 0.8).normalized()
	cs.health = &"leg"
	kesh = {"node": n, "cs": cs, "state": "lost", "id": "kesh", "name": "Kesh", "role": "Surveyor", "said": []}
	var ppl = play.get("people")
	if ppl != null:
		for id in RUMOURS:
			ppl.extra_lines[id] = RUMOURS[id]


func _end_find(home: bool) -> void:
	var ppl = play.get("people")
	if ppl != null:
		for id in RUMOURS:
			ppl.extra_lines.erase(id)
	if not kesh.is_empty():
		(kesh["node"] as Node3D).queue_free()
	kesh = {}
	if home:
		play.flags["kesh_home"] = true


func _kesh_say(t: String) -> void:
	var ppl = play.get("people")
	if ppl != null and not kesh.is_empty():
		ppl.log.append(["Kesh", t])
		ppl.said.emit(kesh["node"], "Kesh", t)


func _kesh_step(delta: float) -> void:
	if kesh.is_empty():
		return
	var n: Node3D = kesh["node"]
	var cs: CaptainSprite = kesh["cs"]
	var st: String = kesh["state"]
	var cap: Node3D = main.captain
	if st == "lost":
		n.position.y = main.ground.height_at(n.position.x, n.position.z)
		cs.drive(delta, 0.0, 1)
		return
	if st == "follow":
		if not cap.visible:
			# he boarded the ship or the rover: she gets in too if she is close behind
			var t: Node3D = main.rig.target
			if t != null and n.global_position.distance_to(t.global_position) < 40.0:
				kesh["state"] = "aboard"
				n.visible = false
			return
		var goal := cap.global_position - Vector3(cap.facing.x, 0, cap.facing.y) * 2.2
		var d := Vector2(goal.x - n.position.x, goal.z - n.position.z)
		var spd := 0.0
		if d.length() > 0.6:
			# a hurt leg: she walks slow beside him, hobbles faster to catch up, but a running captain leaves her
			# behind, and she calls after him (slice polish 12-21: she fell 48 m back and he was paid anyway)
			spd = 4.0 if d.length() > 7.0 else 1.6
			if play.on("surface"):
				spd = play.surface.slowed(n.position, spd)
			kesh["call_cd"] = float(kesh.get("call_cd", 0.0)) - delta
			if d.length() > LAG_CALL and float(kesh["call_cd"]) <= 0.0:
				kesh["call_cd"] = 15.0
				_kesh_say(["Captain! Slow down, my leg!", "Wait for me!", "Not so fast, Captain!"][randi() % 3])
			var step := d.normalized() * minf(spd * delta, d.length())
			var np := n.position + Vector3(step.x, 0, step.y)
			if not main._solid(np):
				n.position = np
			else:
				# round a cairn, a rock or a wall the way he slid past it (slice polish 12-21: she stood behind a
				# cairn calling out while he walked on, 225 m)
				for a in [0.6, -0.6, 1.1, -1.1, 1.6, -1.6]:
					var st2 := step.rotated(a) * cos(minf(absf(a), 1.2))
					var q := n.position + Vector3(st2.x, 0, st2.y)
					if not main._solid(q):
						n.position = q
						break
			cs.facing = d.normalized()
		if play.on("surface"):
			n.position = play.surface.swept(n.position, spd > 0.05, delta)
		n.position.y = main.ground.height_at(n.position.x, n.position.z)
		cs.drive(delta, spd * 0.8, 0)
		return
	if st == "aboard" and cap.visible:
		kesh["state"] = "follow"
		n.position = cap.position + Vector3(1.6, 0, 1.2)
		n.visible = true


# ------------------------------------------------------------------ floating icons (the interface draws them)
func markers() -> Array:
	var out := []
	if main.captain.visible and _cap2().distance_to(BOARD) < 20.0:
		var items := []
		for i in offers.size():
			items.append(["TAKE: %s · %d cr" % [offers[i]["title"], offers[i]["pay"]], "job_take:%d" % i, i == 0])
		if not active.is_empty():
			items.append(["DROP: %s" % active["title"], "job_drop", false])
		out.append({"title": "Job board", "key": "job_board", "pos": Vector3(BOARD.x, main.ground.height_at(BOARD.x, BOARD.y) + 1.6, BOARD.y), "icon": "board", "r": REACH, "items": items})
	if active.is_empty() or not main.captain.visible:
		return out
	var cp := _cap2()
	var ramp: Vector3 = main._ship_at + Vector3(-30.0, 1.0, 3.0)
	match active["kind"]:
		"haul":
			pass     # the crates carry their own rings (V3Cargo.markers): pick up, stow, hand over, hire hands
		"salvage":
			if active["stage"] == "go" and cp.distance_to(ValleyMap.WRECK) < WRECK_REACH + 6.0:
				out.append({"title": "Wreck", "key": "job_search", "pos": Vector3(ValleyMap.WRECK.x, main.ground.height_at(ValleyMap.WRECK.x, ValleyMap.WRECK.y) + 1.5, ValleyMap.WRECK.y), "icon": "search", "r": WRECK_REACH, "items": [["SEARCH THE WRECK", "job_search", true]]})
		"find":
			if not kesh.is_empty() and kesh["state"] == "lost":
				var kp: Vector3 = kesh["node"].global_position
				if cp.distance_to(Vector2(kp.x, kp.z)) < 8.0:
					out.append({"key": "job_kesh", "pos": kp + Vector3(0, 1.9, 0), "icon": "talk", "r": 3.5, "items": [["FOLLOW ME", "job_follow", true], ["TALK", "job_kesh_talk", false]], "node": kesh["node"], "name": "Kesh"})
		"survey":
			if cp.distance_to(ValleyMap.MESA) < MESA_REACH + 10.0:
				out.append({"title": "Survey", "key": "job_survey", "pos": main.captain.global_position + Vector3(0, 2.2, 0), "icon": "scan", "r": MESA_REACH, "items": [["RUN THE SURVEY", "job_survey", true]]})
	return out


## extra hold-ring entries on a townsperson: WORK? when they have a job on the board, HAND OVER when it is theirs
func items_for_person(pr: Dictionary) -> Array:
	var id: String = pr["id"]
	var out := []
	if active.is_empty():
		for o in offers:
			if o["giver"] == id:
				out.append(["WORK?", "job_pitch:" + id, false])
				break
	elif active["giver"] == id:
		if active["kind"] == "salvage" and active["stage"] == "carry":
			out.append(["HAND OVER", "job_hand:" + id, true])
		elif active["kind"] == "find" and not kesh.is_empty() and kesh["state"] == "follow" \
				and (kesh["node"] as Node3D).global_position.distance_to(play.people.pos_of(pr)) < HAND_R:
			out.append(["KESH IS HERE", "job_hand:" + id, true])      # only once she is really there with him
	return out


func press(id: String) -> String:
	var parts := id.split(":")
	var cmd := parts[0]
	var arg := parts[1] if parts.size() > 1 else ""
	match cmd:
		"job_take":
			return accept(int(arg))
		"job_drop":
			return abandon()
		"job_pitch":
			var ppl = play.get("people")
			if ppl != null and ppl.by_id.has(arg):
				ppl.say(ppl.by_id[arg], PITCH.get(arg, "I might have work."))
			return accept_from(arg)
		"job_load":
			if active.get("kind", "") == "haul" and main._parked and _ship2().distance_to(ValleyMap.PAD) < PAD_NEAR:
				var n: int = play.cargo.hire_load()
				if n > 0:
					credits -= V3Cargo.HIRE_LOAD
					active["stage"] = "aboard"
					play.note("Senna's crew carries %d crate%s up the ramp. %d cr." % [n, "" if n == 1 else "s", V3Cargo.HIRE_LOAD])
					return "loaded"
		"job_unload":
			if active.get("kind", "") == "haul" and main._parked and _ship2().distance_to(ValleyMap.CLEARING) < CAMP_NEAR:
				var n2: int = play.cargo.hire_unload()
				if n2 > 0:
					credits -= V3Cargo.HIRE_UNLOAD
					play.note("The camp's people carry %d crate%s down to their fire. %d cr." % [n2, "" if n2 == 1 else "s", V3Cargo.HIRE_UNLOAD])
					return _check_haul()
				return ""
		"job_search":
			if active.get("stage", "") == "go":
				active["stage"] = "carry"
				play.note("Under a buckled panel: the flight recorder, scorched but whole.")
				return "found"
		"job_follow":
			if not kesh.is_empty():
				kesh["state"] = "follow"
				_kesh_say("Captain? Thank the stars. My leg's bad, but I can walk if you go slow.")
				return "follow"
		"job_kesh_talk":
			_kesh_say("A ledge in the slot gave way under me. I sat by the mouth out of the wind.")
			return "talk"
		"job_hand":
			if active.is_empty() or active["giver"] != arg:
				return ""
			var ppl = play.get("people")
			if active["kind"] == "find":
				if ppl != null and ppl.by_id.has(arg):
					ppl.say(ppl.by_id[arg], "Kesh! You found her. The Watch owes you, Captain.")
				_end_find(true)
			elif ppl != null and ppl.by_id.has(arg):
				ppl.say(ppl.by_id[arg], "That's it. That's the one. Here, for your trouble.")
			return _pay()
		"job_survey":
			if active.get("kind", "") == "survey":
				return _pay(" Survey filed by radio.")
	return ""


# ------------------------------------------------------------------ the frame
func _process(delta: float) -> void:
	if main == null:
		return
	_refresh()
	_kesh_step(delta)
	var parked: bool = main._parked
	if active.get("kind", "") == "haul":
		if active.get("stage", "") == "load" and play.cargo.count("stack") + play.cargo.count("ground") == 0:
			active["stage"] = "aboard"
		_check_haul()
	if parked and not _was_parked and active.get("kind", "") == "haul" and active.get("sub", "") == "frag" and play.cargo.count("hold") > 0:
		if landing_slope() > FRAGILE_SLOPE:
			active["cracked"] = 1
			play.note("A hard set-down on the slope. Something in the hold cracked.")
	_was_parked = parked
	# a rover ping that reaches the mesa does the survey too
	if active.get("kind", "") == "survey":
		var rv = main.get("rover")
		if rv != null and float(rv.get("_ping_t")) >= 0.0 and Vector2(rv.position.x, rv.position.z).distance_to(ValleyMap.MESA) < float(rv.ping_range()) + 40.0:
			_pay(" The rover's ping reached the mesa: survey filed.")


## every crate handed over at the forest camp: paid
func _check_haul() -> String:
	if active.get("kind", "") == "haul" and play.cargo.all_done():
		return _pay(" The forest camp signs for all %d crates." % play.cargo.crates.size())
	return "unloaded"


## how much the ground under the parked ship slopes across her length (rise over run)
func landing_slope() -> float:
	var a: Vector3 = main._ship_at
	var g = main.ground
	var dx: float = absf(g.height_at(a.x + 25.0, a.z) - g.height_at(a.x - 25.0, a.z)) / 50.0
	var dz: float = absf(g.height_at(a.x, a.z + 10.0) - g.height_at(a.x, a.z - 10.0)) / 20.0
	return maxf(dx, dz)


# ------------------------------------------------------------------ the save
func save_state() -> Dictionary:
	var a := active.duplicate()
	if not kesh.is_empty():
		a["kesh"] = {"state": kesh["state"], "x": kesh["node"].position.x, "z": kesh["node"].position.z}
	return {"active": a, "credits": credits, "standing": standing, "done": done_count, "slot": _slot, "offers": offers}


func load_state(d) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	credits = int(d.get("credits", credits))
	standing = float(d.get("standing", 0.0))
	done_count = int(d.get("done", 0))
	_slot = int(d.get("slot", -1))
	offers = Array(d.get("offers", []))
	var a: Dictionary = d.get("active", {})
	if not a.is_empty():
		var k: Dictionary = a.get("kesh", {})
		a.erase("kesh")
		active = a
		if active.get("kind", "") == "find":
			call_deferred("_restore_kesh", k)


func _restore_kesh(k: Dictionary) -> void:
	_start_find()
	if k.is_empty():
		return
	var st: String = k.get("state", "lost")
	kesh["state"] = "follow" if st == "aboard" else st
	var x := float(k.get("x", KESH_AT.x))
	var z := float(k.get("z", KESH_AT.y))
	if st == "follow" or st == "aboard":
		var c: Vector3 = main.captain.position
		x = c.x + 1.6
		z = c.z + 1.2
	kesh["node"].position = Vector3(x, main.ground.height_at(x, z), z)
