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
##   find    Kesh the surveyor went to the red ledge and did not come back: rumours from townsfolk, find her by
##           the cave mouth, FOLLOW ME, bring her to Rhea (on foot, in the rover or in the Brask).
##           Slice run 12-29 (one full job, end to end): she sits by the slot with a hurt leg and asks for the 2209 survey
##           case down in Lowhollow (V3CaveDeep "cave_survey"); he fetches it or takes her straight home. Rhea pays for
##           her, Ivo for the case, then she asks for a lift to her camp in the forest clearing (the "lift" job below).
##   lift    fly Kesh home to Fernhollow: she walks to her fire and stays there; back on the pad the day is summed up.
##   survey  a scan of the mesa for the Guild's book: SURVEY at the mesa's foot (or a rover ping that reaches it).
##   book    everything else on the board (12-30): the library's recipes (pixel/library/job_book.gd), played by V3JobRun.
##           Two a day on the board, two more by word of mouth ("mouth": only the person who has it tells him).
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
var KESH_AT := PixelPlay.cave_mouth() + Vector2(5, 5)       # by the slot, out of the wind (slice polish 12-21; was 24 m out in open sand)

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
	"find": "Kesh the surveyor went out two days ago and has not come back. Ask round town where she was headed. The rover is quickest. Bring her to Rhea on the road.",
	"survey": "The Guild's book wants a fresh scan of the mesa on the north rim. Stand at its foot and run the survey.",
}
const PITCH := {
	"senna": "Short a ship on the forest run. Crates, four of them, up the creek. Pays fair.",
	"juno": "There is a recorder in that wreck past the mesa. Bring it to me and I'll make it worth the walk.",
	"rhea": "Kesh is two days overdue from the red ledge. The Watch has no ship. You do.",
	"ivo": "The board has a survey that suits you. A scan of the mesa, nothing more.",
}
const RUMOURS := {
	"lio": ["Kesh? Took the road out two days back, past where it ends. Said something about cold air coming out of the red ledge."],
	"nadia": ["Saw a lamp out by the red ledge last night. Nobody lives out there."],
	"marlo": ["Kesh always talked about that slot in the red ledge. Never had the sense to take a rope."],
	"halvar": ["If Kesh went to the red ledge she followed the cairns. Past the end of the road, the stones lead you in."],
}
const RHEA_LAST := "She signed out for the red ledge. Follow the road till it quits, then the cairns. Bring her back to me."
## what Kesh says on the way (the drive back had nothing in it): seconds aboard -> line
const RIDE_CASE := [[7.0, "Two days I sat by that slot, listening to water I couldn't see."],
	[24.0, "I read their log. 'Went on through the water. Back by dark.' Nobody ever went to look."],
	[44.0, "Halden says we were the first out here. That case says different."]]
const RIDE_NONE := [[7.0, "Two days I sat by that slot. I'd stopped looking at the road."],
	[24.0, "The old survey's case is still down there, below the ledge. Ivo would pay for it, if you ever go back."]]
const RIDE_LIFT := [[8.0, "Three years I've walked this valley. Never saw it from up here."],
	[26.0, "Look for smoke by the trees. If it's there, somebody kept my fire in."]]
const LIFT_PAY := 200
const CASE := "survey"
const BOARD_R := 7.0            ## she is aboard once she is this close to the rover (or the ship's ramp)
const WAIT_R := 60.0            ## he is further off than this: she sits down and waits for him
const HOME_R := 48.0            ## this close to her fire she walks to it by herself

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
var heard := false              ## somebody told him where Kesh went (then the map has a rough ring there)
var run := {}                   ## the run being played: {cr: earned so far, home: true once Kesh is at her fire}
var _ride_t := 0.0
var _ride_n := 0
var _call_cd := 0.0
var _offer_t := -1.0            ## seconds till Kesh asks for the lift
var book: V3JobRun              ## the library's jobs
const HOME := "halden"
var here := HOME                ## the town whose people and board he is near: Halden, or a generated place with people of its own
var _stocked := {}              ## the other towns that have put up their jobs this slot


## a town's own jobs go up as he comes near it, as many as it has people for
func _look_round() -> void:
	here = HOME
	if main.get("folk") == null or not play.on("people"):
		return
	for id in main.folk.groups:
		if main.folk.groups[id]["awake"] and main.folk.groups[id]["left"].is_empty():
			here = id
	if here == HOME or _wants_book or _stocked.has(here):
		return
	_stocked[here] = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 5200 + _slot * 53 + hash(here) % 1000
	var got: Array = book.offers_for(here, 4, rng)
	for k in got.size():
		got[k]["id"] = "%d_%s%d" % [_slot, here, k]
		if k >= 2:
			got[k]["mouth"] = true
		offers.append(got[k])


## where the board he is near hangs
func board() -> Vector2:
	return BOARD if here == HOME else book.places.spot(here, "board")


func _here(o: Dictionary) -> bool:
	return o.get("home", HOME) == here


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	name = "Jobs"
	if play.get("people") != null:
		play.people.said.connect(_on_said)
	book = V3JobRun.new()
	add_child(book)
	book.setup(m, p, self)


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
	_wants_book = true
	_stocked.clear()
	for i in pick:
		var t: Array = TEMPLATES[i]
		var pay := int(t[3] * _rng.randf_range(0.9, 1.15) / 10.0) * 10
		offers.append({"id": "%d_%d" % [slot, i], "kind": t[0], "sub": t[1], "title": t[2], "pay": pay, "giver": t[4], "text": TEXT[t[0]]})


## the library's jobs join the board once the town's people have their names (V3People casts them a moment after the start)
var _wants_book := false
func _add_book() -> void:
	if not _wants_book or play.get("world") == null or not play.people._bound:
		return
	_wants_book = false
	offers = offers.filter(func(o): return o["kind"] != "book")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5200 + _slot * 53
	var got: Array = book.offers_for(HOME, 4, rng, offers.map(func(o): return o["giver"]))
	for k in got.size():
		got[k]["id"] = "%d_b%d" % [_slot, k]
		if k >= 2:
			got[k]["mouth"] = true
		offers.append(got[k])


func near_board() -> bool:
	return main.captain.visible and _cap2().distance_to(board()) < REACH


func _cap2() -> Vector2:
	return Vector2(main.captain.global_position.x, main.captain.global_position.z)


func _ship2() -> Vector2:
	return Vector2(main._ship_at.x, main._ship_at.z)


func board_lines() -> Array:
	var out := []
	for o in offers:
		if not o.has("mouth") and _here(o):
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
	if active["kind"] == "book":
		book.start()
	play.note("Job taken: %s." % active["title"])
	if active["kind"] == "find":
		run = {"cr": 0}
		_crew_say(["Rook", "Kaia"], ["Road, then the cairns. I'll get us there quicker than your boots will.", "Somebody in town saw her go. Let's ask before we drive."])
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
		_end_find()
	if active["kind"] == "lift" and not kesh.is_empty():
		kesh["state"] = "town"
	if active["kind"] == "book":
		book.stop()
	if _hauling():
		play.cargo.clear()
	play.factions.did(active.get("home", HOME), active.get("recipe", "haul" if active["kind"] == "haul" else "job"), "gave", active.get("say", {}))
	if active.get("home", HOME) == HOME:
		standing = maxf(0.0, standing - 3.0)
	active = {}
	play.note("Job dropped: %s." % t)
	return t


## is he carrying crates for somebody: the forest camp's, or a haul from the library
func _hauling() -> bool:
	return active.get("kind", "") == "haul" or (book.on() and book.verb() == "haul")


func _pay(extra_note := "") -> String:
	var pay := int(active["pay"])
	if active["sub"] == "rush" and game_hours() - float(active["accepted_at"]) > float(active.get("limit", RUSH_HOURS)):
		pay = pay / 2
		extra_note += " Late: half pay."
	if int(active.get("cracked", 0)) > 0:
		pay = int(pay * 0.75)
		extra_note += " One crate cracked."
	credits += pay
	run["cr"] = int(run.get("cr", 0)) + pay
	if active.get("home", HOME) == HOME:
		standing = minf(100.0, standing + 4.0)
	if active["kind"] != "book":                  # (V3JobRun tells of its own)
		play.factions.did(HOME, active["kind"] if active["kind"] in ["haul", "find"] else "job", "good", {"who": "Kesh"})
	done_count += 1
	var ppl = play.get("people")
	if ppl != null:
		ppl.town_deed(active["giver"])
	var t := "Paid %d cr: %s.%s" % [pay, active["title"], extra_note]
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
			s += " (%s)" % _find_line()
		"lift":
			s += " (she's aboard: land in the forest clearing up the creek)" if kesh.get("state", "") == "aboard" else " (take her to the ship, then to the forest clearing up the creek)"
		"book":
			s += " (%s)" % book.line()
		"survey":
			s += " (run the survey at the mesa)"
	if active["sub"] == "rush":
		var left := float(active.get("limit", RUSH_HOURS)) - (game_hours() - float(active["accepted_at"]))
		s += " · %s" % ("late" if left < 0.0 else "%d:%02d left" % [int(left), int(fmod(left, 1.0) * 60.0)])
	return s


# ------------------------------------------------------------------ Kesh
# state: lost (by the slot, not met) -> wait (met, he is after the case) -> follow <-> aboard -> town (with Rhea, asks for
# a lift) -> follow / aboard again -> fire (home at her camp, for good)
func _start_find() -> void:
	_make_kesh(KESH_AT)
	_rumours(true)


func _make_kesh(at: Vector2) -> void:
	if not kesh.is_empty():
		(kesh["node"] as Node3D).queue_free()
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
	cs.facing = Vector2(0.6, 0.8).normalized()
	cs.health = &"leg"
	kesh = {"node": n, "cs": cs, "state": "lost", "id": "kesh", "name": "Kesh", "role": "Surveyor", "said": [], "asked": []}
	_put_kesh(at)


func _put_kesh(at: Vector2) -> void:
	(kesh["node"] as Node3D).position = Vector3(at.x, main.ground.height_at(at.x, at.y), at.y)


func _rumours(on: bool) -> void:
	var ppl = play.get("people")
	for id in RUMOURS:
		if on:
			ppl.extra_lines[id] = RUMOURS[id]
		else:
			ppl.extra_lines.erase(id)
	if not on:
		heard = false
		play.world.rough.erase("kesh")


## the search is over. found: she is safe with Rhea and stays in the world (V3Story's scene ends the job this way too);
## otherwise the job was dropped and she goes with it
func _end_find(found := false) -> void:
	if found:
		_kesh_safe()
		return
	_rumours(false)
	if not kesh.is_empty():
		(kesh["node"] as Node3D).queue_free()
	kesh = {}


func _kesh_say(t: String) -> void:
	var ppl = play.get("people")
	if ppl == null or kesh.is_empty():
		return
	var who: Node3D = kesh["node"]
	if kesh["state"] == "aboard":               # her voice comes from what she rides in
		who = main.rover if main.rover != null and main.rover.aboard else main.get("ship")
		if who == null:
			return
	ppl.log.append(["Kesh", t])
	ppl.said.emit(who, "Kesh", t)


## one of these crew says it, the first who is out near him; lines pair with names
func _crew_say(names: Array, lines: Array) -> void:
	for i in names.size():
		var nd: Node3D = play.crew.node_of(names[i])
		if nd != null and nd.is_visible_in_tree() and nd.global_position.distance_to(main.captain.global_position) < 40.0:
			play.crew._say(names[i], lines[i])
			return


## a word about where she went, from anyone, however he asked: now the journal says it too, and the wrist map gets a
## rough ring (never the spot, nothing in the live view)
func _on_said(_who: Node3D, _name: String, t: String) -> void:
	if t == RHEA_LAST or RUMOURS.values().any(func(l): return l.has(t)):
		hear()


## he knows where she went (a conversation scene can call this too, V3Story)
func hear() -> void:
	if heard or kesh.get("state", "") != "lost":
		return
	heard = true
	play.world.rough_mark("kesh", KESH_AT, "Kesh?")
	play.note("Kesh was headed for the red ledge. There's a rough ring on your map.")


func _has_case() -> bool:
	return play.kit.pack.count(CASE) > 0


## the case is still down there (not taken and sold before he ever met her)
func _case_there() -> bool:
	return not _has_case() and play.kit.find_ready("cave_survey") and not play.kit.remain.has("cave_survey")


func _find_line() -> String:
	match kesh.get("state", "lost"):
		"lost":
			return "past the end of the road, follow the cairns to the red ledge" if heard else "ask round town where she went"
		"wait":
			return "take the case back to Kesh by the slot" if _has_case() else "the survey case is in Lowhollow, below the ledge past the scree"
		"aboard":
			return "Kesh is with you: drive her to Rhea on the Halden road"
	return "bring Kesh to Rhea on the Halden road"


func _kesh_by(pr: Dictionary) -> bool:
	return kesh.get("state", "") == "follow" and (kesh["node"] as Node3D).global_position.distance_to(play.people.pos_of(pr)) < HAND_R


func _want_case() -> String:
	if kesh.is_empty() or not kesh["state"] in ["lost", "wait"]:
		return ""
	_met()
	kesh["state"] = "wait"
	_kesh_say("Up the loose slope, there's a ledge with an iron stake. Tie your own rope, not theirs. And don't linger down there, the air's bad.")
	return ""


func _met() -> void:
	_rumours(false)


func _come_along() -> void:
	if kesh.is_empty() or not kesh["state"] in ["lost", "wait"]:
		return
	_met()
	kesh["state"] = "follow"
	if _has_case():
		_kesh_say("You got it. Look at that stencil: Survey three. Give me your arm, Captain. Let's go home.")
	else:
		_kesh_say("Thank the stars. My leg's bad, but I can walk if you go slow.")


func _kesh_talk() -> String:
	match kesh["state"]:
		"wait":
			return "Up the loose slope to the ledge. Your rope on the iron stake, then straight down to their camp. If you've no rope, a climber left one by the last cairns."
		"town":
			return "Rhea's had two cups of tea into me already. I'd sooner be at my own fire."
		"fire":
			return ["Sit, if you like. There's always something on the fire.", "I keep thinking about that water. They went on through it.", "Leg's mending. Give it a week and I'll be back in that slot. With a rope."][randi() % 3]
	return "A ledge in the slot gave way under me. I sat by the mouth, out of the wind."


## Rhea has paid: Kesh stays by her, and in a moment asks for a lift
func _kesh_safe() -> void:
	_rumours(false)
	play.flags["kesh_home"] = true          # found: the job never comes back on the board
	kesh["state"] = "town"
	_offer_t = 7.0
	if _has_case():
		play.note("Ivo, in the office by the job board, buys what comes out of Lowhollow.")


func _take_lift() -> String:
	if kesh.get("state", "") != "town":
		return ""
	if not active.is_empty():
		return "Finish or drop the job you hold first."
	active = {"id": "lift", "kind": "lift", "sub": "", "title": "Fly Kesh home", "pay": LIFT_PAY, "giver": "rhea", "stage": "go",
		"accepted_at": game_hours(), "cracked": 0}
	kesh["state"] = "follow"
	_kesh_say("You're a good one, Captain. Set down in the clearing up the creek, there's room for a ship.")
	play.note("Job taken: Fly Kesh home.")
	play.world.find("clearing", "Kesh put it on your map")
	return ""


## he lifts or drives with her still on the ground (the ship's crew say so before lift-off)
func kesh_outside() -> bool:
	return kesh.get("state", "") == "follow" and active.get("kind", "") in ["find", "lift"]


func _open_at(p: Vector2) -> bool:
	var q := Vector3(p.x, 0, p.y)          # (not on the ship's ramp: its raised edges would pen her in)
	return not main._solid(q) and main.ground.kinds_at(p.x, p.y).g < 0.3 and (not main._parked or main.in_ship(q) == "")


func _spot_by_him() -> Vector2:
	var c := _cap2()
	for i in 12:
		var q := c + Vector2(-2.0, 0.6).rotated(TAU * (i % 6) / 6.0) * (1.0 if i < 6 else 2.2)
		if _open_at(q):
			return q
	return c


## one limping step toward goal, sliding round what stands in the way (slice polish 12-21: she stood behind a cairn
## calling out while he walked on, 225 m)
## (12-29: the sliding alone hung her up in the nook between the ship's legs, so when she gets no nearer for a while she
## picks a side and goes round, longer each time)
## (12-30: for anyone who walks with him, V3JobRun's people too)
func _limp(goal: Vector2, spd: float, delta: float, kesh := self.kesh) -> void:
	var n: Node3D = kesh["node"]
	var d := goal - Vector2(n.position.x, n.position.z)
	if d.length() < 0.05:
		return
	if d.length() < float(kesh.get("near", INF)) - 0.4 or goal.distance_to(kesh.get("near_g", Vector2.INF)) > 2.0:
		# nearer, or he has walked on (keeping pace behind him is not being stuck)
		kesh["near_g"] = goal
		kesh["near"] = d.length()
		kesh["near_t"] = 0.0
		if not float(kesh.get("round_t", 0.0)) > 0.0:
			kesh["tries"] = 0
	else:
		kesh["near_t"] = float(kesh.get("near_t", 0.0)) + delta
	if float(kesh.get("near_t", 0.0)) > 1.5:
		kesh["tries"] = int(kesh.get("tries", 0)) + 1
		kesh["round_t"] = 1.5 + 1.5 * int(kesh["tries"])
		kesh["near_t"] = -float(kesh["round_t"])
	var way := d
	if d.length() > 1.5:                      # the shared way-finder (12-30): round what stands between them, planned ahead
		var aim: Vector3 = main.walker().steer(kesh["id"], n.position, Vector3(goal.x, n.position.y, goal.y), delta)
		if Vector2(aim.x - n.position.x, aim.z - n.position.z).length() > 0.05:
			way = Vector2(aim.x - n.position.x, aim.z - n.position.z)
	if float(kesh.get("round_t", 0.0)) > 0.0:
		kesh["round_t"] = float(kesh["round_t"]) - delta
		way = d.rotated(1.7 if int(kesh["tries"]) % 2 == 1 else -1.7)
	var step := way.normalized() * minf(spd * delta, d.length())     # (d: she stops at him, not at a corner)
	var pen: bool = main._solid(n.position)      # something was put down on top of her (the ship, the rover): just walk out
	for a in [0.0, 0.6, -0.6, 1.1, -1.1, 1.6, -1.6]:
		var st := step.rotated(a) * (1.0 if a == 0.0 else cos(minf(absf(a), 1.2)))
		var q := n.position + Vector3(st.x, 0, st.y)
		if pen or not main._solid(q):
			n.position = q
			break
	(kesh["cs"] as CaptainSprite).facing = way.normalized()


func _kesh_step(delta: float) -> void:
	if kesh.is_empty():
		return
	var n: Node3D = kesh["node"]
	var cs: CaptainSprite = kesh["cs"]
	var st: String = kesh["state"]
	var cap: Node3D = main.captain
	_call_cd -= delta
	if st == "aboard":
		_ride(delta)
		if cap.visible:
			kesh["state"] = "follow"
			_put_kesh(_spot_by_him())
			n.visible = true
		return
	var here := Vector2(n.position.x, n.position.z)
	var foc: Vector3 = (cap if cap.visible else main.rig.target).global_position
	var off := here.distance_to(Vector2(foc.x, foc.z))
	n.position.y = main.ground.height_at(n.position.x, n.position.z)
	if st in ["lost", "wait", "town", "fire"]:
		if off > 250.0:
			return                                # nobody sees her: no work
		cs.drive(delta, 0.0, 0 if st == "town" else 1)
		if not cap.visible:
			return
		if st == "lost" and off < 11.0 and not kesh.get("called", false):
			kesh["called"] = true
			_kesh_say("Captain! Over here. My leg's done." + (" And I was so close. The old survey's case is down in that cave. Would you?" if _case_there() else ""))
		elif st == "wait" and _has_case() and not kesh.get("case_told", false):
			kesh["case_told"] = true
			play.note("That's the case. Kesh is waiting outside, by the slot.")
			_crew_say(["Kaia", "Odile", "Mira"], ["Survey three. They were real, then.", "Heavy little thing. Let's get it up that rope.", "Their last camp. Nobody came for them."])
		elif st == "town" and _offer_t > 0.0 and off < 14.0:
			_offer_t -= delta
			if _offer_t <= 0.0:
				_kesh_say("I camp up at Fernhollow, in the forest. It's a long way on one leg. Would you fly me?")
		return
	# follow: to him, or to the rover's side / the ship's ramp when he has got in
	var spd := 0.0
	if not cap.visible:
		var t := _ride_at()
		if t != Vector2.INF:
			var dt := here.distance_to(t)
			if dt < BOARD_R:
				kesh["state"] = "aboard"
				n.visible = false
				_ride_t = 0.0
				_ride_n = 0
				play.note("Kesh is aboard.")
				return
			if dt < WAIT_R:
				spd = 4.0
				_limp(t, spd, delta)
				if _call_cd <= 0.0:
					_call_cd = 12.0
					_kesh_say("Hold on! I'm coming, I'm coming.")
			elif not kesh.get("left", false):
				_left()
	elif active.get("kind", "") == "lift" and here.distance_to(ValleyScatter.camp_fire()) < HOME_R:
		var seat := _seat(here)
		if here.distance_to(seat) < 0.8:
			_at_fire()
			return
		spd = 1.6
		if here.y < seat.y - 8.0:             # off the ship's side first: her legs and hull stand between the ramp and the fire
			_limp(Vector2(here.x, seat.y - 5.0), spd, delta)
		else:
			_limp(seat, spd, delta)
	elif off > WAIT_R or play.cave.inside:
		if off > WAIT_R and not kesh.get("left", false):
			_left()                               # too far on that leg: she stays put till he comes back for her
	else:
		kesh.erase("left")
		var goal := _cap2() - Vector2(cap.facing.x, cap.facing.y) * 2.2
		var dl := here.distance_to(goal)
		if dl > 0.6:
			# a hurt leg: she walks slow beside him, hobbles faster to catch up, but a running captain leaves her
			# behind, and she calls after him
			spd = 4.0 if dl > 7.0 else 1.6
			if play.on("surface"):
				spd = play.surface.slowed(n.position, spd)       # mud and water slow her too
			if dl > LAG_CALL and _call_cd <= 0.0:
				_call_cd = 15.0
				_kesh_say(["Captain! Slow down, my leg!", "Wait for me!", "Not so fast, Captain!"][randi() % 3])
			_limp(goal, spd, delta)
	if play.on("surface"):
		n.position = play.surface.swept(n.position, spd > 0.05, delta)
	n.position.y = main.ground.height_at(n.position.x, n.position.z)
	cs.drive(delta, spd * 0.8, 1 if kesh.has("left") else 0)


## where she gets in: the rover's side, or the foot of the parked ship's ramp; INF once the ship is up
func _ride_at() -> Vector2:
	if main.rover != null and main.rover.aboard:
		return Vector2(main.rover.position.x, main.rover.position.z)
	if main.landed():
		var r: Vector3 = play.kit.ramp()
		return Vector2(r.x - 3.0, r.z)
	return Vector2.INF


func _left() -> void:
	kesh["left"] = true
	play.note("Kesh can't keep up on that leg. She sits down to wait for you.")


## on the way: she talks a little, once each
func _ride(delta: float) -> void:
	_ride_t += delta
	var lines: Array = RIDE_LIFT if active.get("kind", "") == "lift" else (RIDE_CASE if _has_case() else RIDE_NONE)
	if active.get("kind", "") == "lift" and main.landed():
		_ride_t = 0.0                         # still on the ground: nothing to look at yet
	if _ride_n < lines.size() and _ride_t >= float(lines[_ride_n][0]):
		_kesh_say(lines[_ride_n][1])
		_ride_n += 1


## an open spot by her fire on the side she comes from (logs and crates stand round it), not where he stands; kept once found
func _seat(from: Vector2) -> Vector2:
	if kesh.has("seat"):
		return kesh["seat"]
	var fire := ValleyScatter.camp_fire()
	var best := fire + Vector2(0, -3.0)
	var bd := INF
	for r in [2.2, 3.0]:
		for i in 12:
			var q: Vector2 = fire + Vector2(0, -r).rotated(TAU * i / 12.0)
			var d: float = q.distance_to(Vector2(from.x, fire.y - 5.0)) + float(r) * 4.0
			if d < bd and _open_at(q) and _open_at(q + (q - fire).normalized()) and q.distance_to(_cap2()) > 1.4:
				bd = d
				best = q
	kesh["seat"] = best
	return best


func _at_fire() -> void:
	kesh["state"] = "fire"
	(kesh["cs"] as CaptainSprite).facing = (ValleyScatter.camp_fire() - Vector2(kesh["node"].position.x, kesh["node"].position.z)).normalized()
	_kesh_say("Somebody kept it in. Thank you, Captain. If you're ever cold out here, you know where I am.")
	_pay()
	run["home"] = true


## the run ends where it began: back on the pad with Kesh at her fire
func _day_done() -> void:
	if not run.get("home", false) or _ship2().distance_to(ValleyMap.PAD) > PAD_NEAR:
		return
	play.note("Day %d. Kesh is home. You made %d cr." % [play.day, int(run.get("cr", 0))])
	run = {}


func _kesh_markers() -> Array:
	if kesh.is_empty():
		return []
	var items := []
	match kesh["state"]:
		"lost", "wait":
			if _has_case():
				items = [["GOT THE CASE. COME ON", "job_follow", true]]
			elif kesh["state"] == "wait":
				items = [["WHERE IS IT?", "job_kesh_talk", true], ["LEAVE IT. COME WITH ME", "job_follow", false]]
			elif _case_there():
				items = [["I'LL GET THE CASE", "job_case", true], ["COME WITH ME", "job_follow", false], ["TALK", "job_kesh_talk", false]]
			else:
				items = [["FOLLOW ME", "job_follow", true], ["TALK", "job_kesh_talk", false]]
		"town":
			items = [["FLY HER HOME · %d cr" % LIFT_PAY, "job_lift", true], ["TALK", "job_kesh_talk", false]]
		"fire":
			items = [["TALK", "job_kesh_talk", true]]
	var kp: Vector3 = kesh["node"].global_position
	if items.is_empty() or _cap2().distance_to(Vector2(kp.x, kp.z)) > 8.0:
		return []
	return [{"key": "job_kesh", "pos": kp + Vector3(0, 1.9, 0), "icon": "talk", "r": 3.5, "items": items, "node": kesh["node"], "name": "Kesh"}]


# ------------------------------------------------------------------ floating icons (the interface draws them)
func markers() -> Array:
	var out := []
	var bd := board()
	if main.captain.visible and _cap2().distance_to(bd) < 20.0:
		var items := []
		items.append_array(book.board_items())
		for i in offers.size():
			if offers[i].has("mouth") or not _here(offers[i]):
				continue
			items.append(["TAKE: %s · %d cr" % [offers[i]["title"], offers[i]["pay"]], "job_take:%d" % i, items.is_empty()])
		if not active.is_empty():
			items.append(["DROP: %s" % active["title"], "job_drop", false])
		out.append({"title": "Job board", "key": "job_board", "pos": Vector3(bd.x, main.ground.height_at(bd.x, bd.y) + 1.6, bd.y), "icon": "board", "r": REACH, "items": items})
	if main.captain.visible:
		out.append_array(_kesh_markers())
		out.append_array(book.markers())
	if active.is_empty() or not main.captain.visible:
		return out
	var cp := _cap2()
	match active["kind"]:
		"haul":
			pass     # the crates carry their own rings (V3Cargo.markers): pick up, stow, hand over, hire hands
		"salvage":
			if active["stage"] == "go" and cp.distance_to(ValleyMap.WRECK) < WRECK_REACH + 6.0:
				out.append({"title": "Wreck", "key": "job_search", "pos": Vector3(ValleyMap.WRECK.x, main.ground.height_at(ValleyMap.WRECK.x, ValleyMap.WRECK.y) + 1.5, ValleyMap.WRECK.y), "icon": "search", "r": WRECK_REACH, "items": [["SEARCH THE WRECK", "job_search", true]]})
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
		elif active["kind"] == "find" and _kesh_by(pr):
			out.append(["KESH IS HERE", "job_hand:" + id, true])      # only once she is really there with him
	return out


## the captain's own lines about the job, first among the reply chips in a talk (V3Talk.replies puts them there):
## [[chip, press id, his line]]. Before, telling Rhea "Kesh is here" was only in the hold ring, so a plain talk with her
## led nowhere, and "What's new?" gave a rumour about Kesh only sometimes.
func talk_chips(pr: Dictionary) -> Array:
	var id: String = pr["id"]
	var out := []
	var k: String = active.get("kind", "")
	if k == "find" and _kesh_by(pr) and active["giver"] == id:
		out.append(["Kesh is here.", "job_hand:" + id, "Here she is. Go easy on the leg."])
	elif k == "find" and kesh.get("state", "") == "lost" and not (kesh.get("asked", []) as Array).has(id):
		out.append(["Seen Kesh?", "job_ask:" + id, "I'm looking for Kesh, the surveyor. Seen her?"])
	elif k == "salvage" and active["stage"] == "carry" and active["giver"] == id:
		out.append(["Got the recorder.", "job_hand:" + id, "One flight recorder. A bit scorched."])
	if id == "ivo" and play.kit.pack.count(CASE) > 0:
		out.append(["The 2209 case.", "job_case_sell:" + id, "This was down in Lowhollow. Survey three, 2209."])
	return out


## who to try next when this one knows nothing: somebody with a word about her who is out and about
func _ask(pr: Dictionary) -> String:
	(kesh["asked"] as Array).append(pr["id"])
	if RUMOURS.has(pr["id"]):
		return RUMOURS[pr["id"]][0]
	if pr["id"] == active.get("giver", ""):
		return RHEA_LAST
	var best := {}
	var bd := INF
	for id in RUMOURS:
		var o: Dictionary = play.people.by_id.get(id, {})
		if o.is_empty() or (kesh["asked"] as Array).has(id) or not play.people.shown(o):
			continue
		var d: float = play.people.pos_of(o).distance_to(main.captain.global_position)
		if d < bd:
			bd = d
			best = o
	if pr.has("seen"):
		return String(pr["seen"]) % "Rhea"
	if V3FolkMore.SEEN.has(pr["id"]):                # everyone says it their own way (Grigor 12-30)
		return String(V3FolkMore.SEEN[pr["id"]]) % ("Rhea" if best.is_empty() else "Marlo in the cantina" if best["id"] == "marlo" else String(best["name"]))
	if best.is_empty():
		return "Not me. Ask Rhea, she signs people in and out."
	return "Not me. Try %s, the %s%s." % [best["name"], String(best["role"]).to_lower(), " in the cantina" if best["id"] == "marlo" else ""]


func press(id: String) -> String:
	var parts := id.split(":")
	var cmd := parts[0]
	var arg := parts[1] if parts.size() > 1 else ""
	match cmd:
		"job_run":
			return book.press(id)
		"job_take":
			if int(arg) < offers.size() and offers[int(arg)]["kind"] == "book":
				var t: String = offers[int(arg)]["text"]
				return t if accept(int(arg)) == active.get("title", "") and not active.is_empty() else ""
			return TEXT[active["kind"]] if accept(int(arg)) != "" and not active.is_empty() and active["kind"] in TEXT else ""
		"job_drop":
			abandon()                     # (it says so itself)
		"job_pitch":
			var ppl = play.get("people")
			if ppl != null and ppl.by_id.has(arg):
				var t2: String = PITCH.get(arg, "I might have work.")
				for o in offers:
					if o["giver"] == arg:
						t2 = o["text"] if o["kind"] == "book" else t2
						break
				ppl.say(ppl.by_id[arg], t2)
			return accept_from(arg)
		"job_load":
			if _hauling() and main.landed() and _ship2().distance_to(ValleyMap.PAD) < PAD_NEAR:
				var n: int = play.cargo.hire_load()
				if n > 0:
					credits -= V3Cargo.HIRE_LOAD
					active["stage"] = "aboard"
					play.note("Senna's crew carries %d crate%s up the ramp. %d cr." % [n, "" if n == 1 else "s", V3Cargo.HIRE_LOAD])
					return ""
		"job_unload":
			if _hauling() and main.landed() and play.cargo.ship_there():
				var n2: int = play.cargo.hire_unload()
				if n2 > 0:
					credits -= V3Cargo.HIRE_UNLOAD
					play.note("%s %d crate%s down. %d cr." % ["The camp's people carry" if play.cargo.to.is_empty() else "Many hands carry", n2, "" if n2 == 1 else "s", V3Cargo.HIRE_UNLOAD])
					return _check_haul()
				return ""
		"job_search":
			if active.get("stage", "") == "go":
				active["stage"] = "carry"
				play.note("Under a buckled panel: the flight recorder, scorched but whole.")
				return "Juno will want to see this."
		"job_ask":
			if not kesh.is_empty() and play.people.by_id.has(arg):
				play.people.say(play.people.by_id[arg], _ask(play.people.by_id[arg]))
		"job_case":
			return _want_case()
		"job_follow":
			_come_along()
		"job_lift":
			return _take_lift()
		"job_kesh_talk":
			_kesh_say(_kesh_talk())
		"job_case_sell":
			var cr := credits
			var sold: String = play.body.sell(CASE, arg)
			if sold != "":
				run["cr"] = int(run.get("cr", 0)) + credits - cr
				play.people.say(play.people.by_id[arg], "Twenty-two oh nine. Then somebody was here before all of us. The Guild will not like that. I do.")
			return sold
		"job_hand":
			if active.is_empty() or active["giver"] != arg:
				return ""
			var ppl = play.get("people")
			if active["kind"] == "find":
				if ppl != null and ppl.by_id.has(arg):
					ppl.say(ppl.by_id[arg], "Kesh! Two days, you stubborn... Sit down. The Watch owes you, Captain.")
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
	_add_book()
	_look_round()
	_kesh_step(delta)
	var parked: bool = main.landed()
	if parked and not _was_parked:
		_day_done()
	if active.get("kind", "") == "haul":
		if active.get("stage", "") == "load" and play.cargo.count("stack") + play.cargo.count("ground") == 0:
			active["stage"] = "aboard"
		_check_haul()
	if parked and not _was_parked and _hauling() and active.get("sub", "") == "frag" and play.cargo.count("hold") > 0:
		if landing_slope() > FRAGILE_SLOPE:
			active["cracked"] = 1
			play.note("A hard set-down on the slope. Something in the hold cracked.")
	_was_parked = parked
	# a rover ping that reaches the mesa does the survey too
	if active.get("kind", "") == "survey":
		var rv = main.get("rover")
		if rv != null and float(rv.get("_ping_t")) >= 0.0 and Vector2(rv.position.x, rv.position.z).distance_to(ValleyMap.MESA) < float(rv._ping_r):
			_pay(" The rover's ping reached the mesa: survey filed.")


## every crate handed over at the forest camp: paid
func _check_haul() -> String:
	if active.get("kind", "") == "haul" and play.cargo.all_done():
		return _pay(" The forest camp signs for all %d crates." % play.cargo.crates.size())
	return ""


## how much the ground under the parked ship slopes across her length (rise over run)
func landing_slope() -> float:
	var a: Vector3 = main._ship_at
	var g = main.ground
	var dx: float = absf(g.height_at(a.x + 25.0, a.z) - g.height_at(a.x - 25.0, a.z)) / 50.0
	var dz: float = absf(g.height_at(a.x, a.z + 10.0) - g.height_at(a.x, a.z - 10.0)) / 20.0
	return maxf(dx, dz)


# ------------------------------------------------------------------ the save
func save_state() -> Dictionary:
	var k := {}
	if not kesh.is_empty():
		k = {"state": kesh["state"], "x": kesh["node"].position.x, "z": kesh["node"].position.z,
			"asked": kesh["asked"], "case_told": kesh.get("case_told", false)}
	return {"active": active.duplicate(), "kesh": k, "heard": heard, "run": run, "credits": credits, "standing": standing, "book": book.save_state(),
		"done": done_count, "slot": _slot, "offers": offers}


func load_state(d) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	credits = int(d.get("credits", credits))
	standing = float(d.get("standing", 0.0))
	done_count = int(d.get("done", 0))
	_slot = int(d.get("slot", -1))
	offers = Array(d.get("offers", []))
	heard = bool(d.get("heard", false))
	run = Dictionary(d.get("run", {}))
	active = Dictionary(d.get("active", {})).duplicate()
	var k: Dictionary = d.get("kesh", {})
	if k.is_empty():
		k = active.get("kesh", {})          # saves from before 12-29 kept her inside the job
	active.erase("kesh")
	_wants_book = not offers.any(func(o): return o["kind"] == "book") and _slot >= 0
	book.load_state(d.get("book", {}))
	if active.get("kind", "") == "find" or not k.is_empty():
		call_deferred("_restore_kesh", k)


func _restore_kesh(k: Dictionary) -> void:
	if active.get("kind", "") == "find":
		_start_find()
	else:
		_make_kesh(KESH_AT)
	if k.is_empty():
		return
	var st: String = k.get("state", "lost")
	kesh["asked"] = Array(k.get("asked", []))
	kesh["case_told"] = bool(k.get("case_told", false))
	var at := Vector2(float(k.get("x", KESH_AT.x)), float(k.get("z", KESH_AT.y)))
	if st == "aboard" and main.captain.visible:
		st = "follow"                      # he comes back standing beside the ship or the rover, and so does she
		at = _spot_by_him()
	kesh["state"] = st
	(kesh["node"] as Node3D).visible = st != "aboard"
	_put_kesh(at)
	if st != "lost":
		_rumours(false)
