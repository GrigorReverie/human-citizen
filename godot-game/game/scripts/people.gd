extends Node
class_name People
## The Brask's crew and the people of the Halden pad, brought over from the HTML game's designs:
##  - crew (crew design doc + squad demo): seven professionals with posts, flight stations, things to say
##    that fit where they are, face-to-face orders (With me / Hold / Follow / Back to post), a squad that
##    follows the captain's exact path in single file, tap a spot to send the selected ones there
##  - pad people (NPC Life): jobs and work spots, breaks at hangouts chosen by who is there, ties that
##    grow when they talk and sour between rivals, a memory of what the captain did, witnesses who judge
##    by their tie to the person, gossip along friendships. Nothing is drawn over the live view: you learn
##    it from how they act and from the talk card.
## Bodies are placeholders until the 8-direction sprites are rendered.

const DEPT := {"Flight": Color("5d7186"), "Engineering": Color("a85a32"), "Cargo": Color("b08a3a"),
	"Medical": Color("3f7f7a"), "Expedition": Color("6c7044")}
const TALK_RANGE := 3.5
const WITNESS_RANGE := 14.0

const CREW := [
	{"id": "ines", "name": "Ines Varga", "role": "Pilot", "dept": "Flight", "skin": "a9785a", "hair": "1e1a18",
		"post": "pilot", "spots": ["pilot", "deck_aft2", "galley_b"], "acts": ["at the helm", "reading the pad weather", "on a coffee break"],
		"topics": [["deck", "She flies heavy and honest. Push the stick where you want to go, wait for the nose, and then she carries you."],
			["deck", "Below thirty metres I let her line up on the pad heading herself. Fighting it only costs fuel."],
			["galley", "Odile makes the coffee strong enough to count as reaction mass."],
			["any", "Tessaly's day is short. Lift at dusk, follow the terminator west, and we keep the light two hours longer."]]},
	{"id": "tomas", "name": "Tomas Brell", "role": "Engineer", "dept": "Engineering", "skin": "c79a7c", "hair": "6b4a32",
		"post": "systems", "spots": ["systems", "hold_far", "galley_c"], "acts": ["at the systems desk", "listening to the hull frames", "eating"],
		"topics": [["deck", "The burners hold a contained arc. The blue you see at idle is ionised air, not fuel."],
			["hold", "Listen when she kneels. A healthy hull groans once and settles. Twice means I go looking."],
			["out", "Dust gets into every seal out here. I check the pod bearings after each landing."],
			["any", "Four pods, four burners. Lose one and she still hovers. Lose two on one side and I would rather we walked."]]},
	{"id": "odile", "name": "Odile Marr", "role": "Loadmaster", "dept": "Cargo", "skin": "8a5f44", "hair": "17130f",
		"post": "hold_ramp", "spots": ["hold_ramp", "hold_mid", "out_ramp", "galley_d"], "acts": ["watching the ramp", "checking the tie-down rails", "on harbour watch at the ramp foot", "pouring coffee"],
		"topics": [["hold", "Tie-down rails are rated nine tonnes a pair. The deck plate dents before they let go."],
			["ramp", "The ramp plate is a honeycomb sandwich. Light and stiff, and it hates point loads, so nobody drags a crate on its corner."],
			["out", "Pad concrete here is sintered regolith. It sheds heat fast, so the burners do not spall it."],
			["any", "The hold is empty, Captain. An empty hold earns nothing."]]},
	{"id": "sefu", "name": "Sefu Achterberg", "role": "Medic", "dept": "Medical", "skin": "5e4233", "hair": "100d0b",
		"post": "med", "spots": ["med", "med_door", "galley_a"], "acts": ["restocking the med bay", "checking the corridor first-aid box", "planning the menu"],
		"topics": [["med", "Low gravity is kind to joints and unkind to bone. Everyone does their loading hours. You included."],
			["galley", "I plan the menu around iron and calcium. Nobody notices, which is the idea."],
			["any", "Dry air like Halden's pulls a litre out of you before you feel thirsty. Drink on the clock."]]},
	{"id": "kaia", "name": "Kaia Lund", "role": "Surveyor", "dept": "Expedition", "skin": "d2a888", "hair": "c9b48a",
		"post": "galley_a", "spots": ["galley_c", "crew", "hold_fwd"], "acts": ["marking up survey maps", "packing her field kit", "checking the sample cases"],
		"topics": [["out", "This flat is an old lake bed. The salt crust tells you which way the last water ran."],
			["galley", "The survey maps of this basin are forty years out of date. Good. That means there is work."],
			["any", "I want a magnetometer pass on the way out. Lake beds hide iron bands."]]},
	{"id": "rook", "name": "Rook Osei", "role": "Driver-mechanic", "dept": "Expedition", "skin": "6b4a36", "hair": "0f0d0c",
		"post": "hold_fwd", "spots": ["hold_fwd", "hold_line", "out_gear", "galley_b"], "acts": ["measuring the rover bay", "walking the lashing line", "looking over the landing gear", "eating"],
		"topics": [["hold", "The rover goes here once we have one. I have measured the bay twice."],
			["out", "Kneeling takes 2.6 metres off the gear. The controller eases the last hand's width so nothing bounces."],
			["any", "Auto line-up is a simple loop: heading error in, yaw rate out, capped at ten degrees a second."]]},
	{"id": "mira", "name": "Mira Castell", "role": "Field specialist", "dept": "Expedition", "skin": "b98a6a", "hair": "3a2a22",
		"post": "suit", "spots": ["suit", "corr_mid", "galley_d"], "acts": ["checking the suits", "walking the corridor", "reading"],
		"topics": [["lift", "Suits are checked. Each scrubber canister is good for six hours of hard work."],
			["out", "Smell that? Ozone from the burners and gypsum dust. Harmless, but mask up if the wind lifts it."],
			["any", "Give me an hour wherever we land and I will tell you what lives there and what it eats."]]},
]
const STATION := {"ines": "pilot", "tomas": "systems", "odile": "hold_far", "sefu": "med", "kaia": "galley_a", "rook": "galley_c", "mira": "suit"}

## pad people: work spots are world (x, z) on the apron, outside the 66 m landing ring
const PAD := [
	{"id": "wenna", "name": "Wenna", "role": "Pad crew", "group": "Locals", "suit": "8a6a3c", "skin": "c79a7c", "hair": "7a5a3a",
		"work": [[26.9, 27.9, "checking the pad lights"], [39.0, -3.0, "checking the pad lights"], [27.9, -26.9, "checking the pad lights"]]},
	{"id": "halvar", "name": "Halvar", "role": "Pad crew", "group": "Locals", "suit": "8a6a3c", "skin": "a9785a", "hair": "2a2622",
		"work": [[-36.0, 13.0, "watching the pad"], [-27.9, 27.4, "hauling fuel lines"]]},
	{"id": "juno", "name": "Juno", "role": "Mechanic", "group": "Locals", "suit": "4f5a66", "skin": "8a5f44", "hair": "17130f",
		"work": [[-36.2, -14.6, "sorting parts"], [-35.5, -20.4, "sorting parts"]], "ship": [[-20.0, 11.5, "looking over the Brask's rear gear"]]},
	{"id": "senna", "name": "Senna", "role": "Cargo hand", "group": "Locals", "suit": "7a7a66", "skin": "d2a888", "hair": "8a5a3a",
		"work": [[-41.8, -14.8, "stacking crates"], [-38.6, -14.6, "checking manifests"]], "ship": [[-33.0, -5.5, "waiting on the Brask's manifest"]]},
	{"id": "ivo", "name": "Ivo", "role": "Clerk", "group": "Corrie Traders' Guild", "suit": "6b5d7a", "skin": "c79a7c", "hair": "c0c0b8",
		"work": [[42.5, -35.6, "taking docking fees"], [39.2, -35.8, "pinning notices"]]},
	{"id": "rhea", "name": "Rhea", "role": "Watch guard", "group": "Union Watch", "suit": "3d4146", "skin": "6b4a36", "hair": "0f0d0c",
		"work": [[46.0, 0.0, "on patrol"], [0.0, 46.0, "on patrol"], [-46.0, 0.0, "on patrol"], [0.0, -46.0, "on patrol"]], "patrol": true},
	{"id": "teodor", "name": "Teodor", "role": "Trader", "group": "Corrie Traders' Guild", "suit": "7a4a3a", "skin": "b98a6a", "hair": "3a2a22",
		"work": [[37.0, -33.0, "counting credits"], [-35.2, -16.2, "haggling over crates"]]},
	{"id": "nadia", "name": "Nadia", "role": "Drifter", "group": "Drifters", "suit": "5b5a4a", "skin": "a9785a", "hair": "5a3a2a",
		"work": [[40.6, -34.4, "reading the job board"], [-34.5, 20.0, "asking around for work"]]},
]
const HANGOUTS := [[-39.5, -11.5, "by the crate stack"], [36.5, -31.0, "outside the pad office"], [3.0, 44.5, "at the south edge, looking at the flat"]]
## seeded ties between pad people (-100..100)
const TIES := [["wenna", "halvar", 58.0], ["juno", "senna", 88.0], ["ivo", "teodor", 46.0], ["rhea", "nadia", -42.0],
	["halvar", "teodor", -36.0], ["wenna", "juno", 30.0], ["senna", "nadia", 22.0]]
const SMALL := {
	"Pad crew": ["Lamp six is out again. Dust in the housing.", "A ship your size wants the whole ring. We keep people off it when you move."],
	"Mechanic": ["Your rear gear takes the weight when she kneels. Seals looked dry to me.", "Parts come in on the Corrie run. Slowly."],
	"Cargo hand": ["Crates are a metre and a quarter a side. Four fit across your ramp.", "Manifests first, lifting second. That is the rule here."],
	"Clerk": ["Docking is by the day. The Guild keeps the book.", "Notices go on the board. Work, lost dogs, the lot."],
	"Watch guard": ["Quiet shift. I like them quiet.", "The Watch keeps the ring clear and the office honest."],
	"Trader": ["Everything on this pad has a price and I know most of them.", "Empty hold? We should talk when you are buying."],
	"Depot hand": ["Stock is counted twice a day. Short a crate and I hear about it.", "Parts, water, rations. If it is not on the shelf it is two weeks out."],
	"Bartender": ["Water is free. Everything else has a price.", "People come in off the flats and tell me where they have been. I listen."],
	"Prospector": ["I read the rock, not the map. Maps lie about caves.", "Steep ground, cold air coming out of it: that is a cave."],
	"Settler": ["We came out here for the quiet. You are not quiet, Captain.", "Dust is the only neighbour I trust."],
	"Drifter": ["Any work going on that ship of yours?", "I have crewed worse than a Brask Heavy."],
}

var main: Node3D
var crew: Array[Person] = []
var pad: Array[Person] = []
var everyone: Array[Person] = []
var by_id := {}
var squad: Array[Person] = []
var ties := {}
var deeds := []
var leads: Array = []             # town news passed on to the captain (the JOBS app's journal lists them)
var card_person: Person
var _rng := RandomNumberGenerator.new()
var _nav_wait := -1
var _chat_tick := 0.0
var _marshal_spot := Vector2(-37.0, 9.0)


func _ready() -> void:
	_rng.seed = 5807
	for d in CREW:
		var p := _make(d, "crew")
		p.group = d["dept"]
		p.setup(Color(d["skin"]), Color(d["hair"]), Body.BASE, DEPT[d["dept"]])
		p.color = DEPT[d["dept"]]
		p.station = {"m": "ship", "p": Interior.spot(STATION[d["id"]])}
		for i in d["spots"].size():
			p.spots.append({"key": d["spots"][i], "act": d["acts"][i]})
		p.place("ship", Interior.spot(d["post"]))
		p.at_spot = 0
		p.act = d["acts"][0]
		p.dwell = _rng.randf_range(8.0, 30.0)
		p.yaw = -PI * 0.5
		p.set_meta("topics", d["topics"])
		crew.append(p)
	for d in PAD:
		var p := _make(d, "pad")
		p.group = d["group"]
		p.setup(Color(d["skin"]), Color(d["hair"]), Color(d["suit"]), Color(0, 0, 0, 0))
		p.color = Color(d["suit"]).lightened(0.25)
		for w in d["work"]:
			p.spots.append({"m": "world", "p": Vector2(w[0], w[1]), "act": w[2]})
		for w in d.get("ship", []):
			p.spots.append({"m": "world", "p": Vector2(w[0], w[1]), "act": w[2], "ship": true})
		p.set_meta("patrol", d.get("patrol", false))
		p.place("world", p.spots[0]["p"])
		p.at_spot = 0
		p.act = p.spots[0]["act"]
		p.dwell = _rng.randf_range(4.0, 20.0)
		p.yaw = _rng.randf() * TAU
		pad.append(p)
	for t in TIES:
		ties[_key(t[0], t[1])] = t[2]
	main.flight.took_off.connect(_on_took_off)
	main.flight.touched_down.connect(_on_touched_down)
	main.flight.low_pass.connect(_on_low)


func _make(d: Dictionary, kind: String) -> Person:
	var p := Person.new()
	p.main = main
	p.id = d["id"]
	p.pname = d["name"]
	p.first = String(d["name"]).get_slice(" ", 0)
	p.role = d["role"]
	p.kind = kind
	p.name = "P_" + p.id
	add_child(p)
	everyone.append(p)
	by_id[p.id] = p
	return p


## a person of a remote settlement (world/planet/town_folk.gd): same body and talk card as the pad people
func add_local(d: Dictionary) -> Person:
	var p := _make({"id": d["id"], "name": d["name"], "role": d["role"]}, "pad")
	p.group = d["group"]
	p.setup(Color(d["skin"]), Color(d["hair"]), Color(d["suit"]), Color(0, 0, 0, 0))
	p.color = Color(d["suit"]).lightened(0.25)
	return p


## the Halden pad people stay at Halden when the captain travels (planet landings away from home)
func drop_pad() -> void:
	for p in pad.duplicate():
		pad.erase(p)
		remove_local(p)


func remove_local(p: Person) -> void:
	everyone.erase(p)
	by_id.erase(p.id)
	if card_person == p:
		card_person = null
	p.queue_free()


func _key(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a


func tie_of(a: Person, b: Person) -> float:
	return ties.get(_key(a.id, b.id), 0.0)


func all_aboard() -> void:
	for p in crew:
		p.place(p.station["m"], p.station["p"])
		p.order = ""


# ------------------------------------------------------------------ talking (voices, not overlays)
func say(p: Person, line: String) -> void:
	# the captain's own line stays on the card only for the answer it asked for
	if p.get_meta("you_pending", false):
		p.set_meta("you_pending", false)
	elif p.has_meta("you_said"):
		p.remove_meta("you_said")
	p.log.append(line)
	if p.log.size() > 12:
		p.log.pop_front()
	main.hud.caption(p.first, line, p.color)


func _on_took_off() -> void:
	say(by_id["ines"], "Ramp is up, gear is clear. Lifting.")


func _on_low() -> void:
	say(by_id["ines"], "Thirty metres. She is lining up on the pad heading.")


func _on_touched_down() -> void:
	say(by_id["ines"], "Down. Kneeling, then the ramp comes open.")


func on_captain_sat() -> void:
	say(by_id["ines"], "Captain has the chair." if main.flight.phase == "parked" else "Captain has the ship.")


func on_captain_stood() -> void:
	if main.flight.airborne():
		say(by_id["ines"], "I have the ship. Holding course and height.")


## the ship may not lift while one of her crew is on the pad: they are called aboard first
func takeoff_block() -> String:
	var out: Array[String] = []
	for p in crew:
		if p.mode == "world" or (p.mode == "ship" and p.lp.x < -22.0):
			out.append(p.first)
			leave_squad(p)
			p.order = ""
			p.dwell = 0.0
			p.go_to("ship", p.station["p"], true)
	if out.is_empty():
		return ""
	say(by_id["odile"], "%s still on the pad. Coming aboard, give us a moment." % " and ".join(out))
	return "%s %s still outside. Called aboard: try again when the ramp is clear." % [", ".join(out), "is" if out.size() == 1 else "are"]


# ------------------------------------------------------------------ per frame
func _physics_process(_delta: float) -> void:
	# keep the pad grid in step with the ship: solid where she is parked, clear when she lifts
	var fl: Flight = main.flight
	if fl.parked_ready() and not main.nav.ship_in:
		if _nav_wait < 0:
			_nav_wait = 3
		elif _nav_wait == 0:
			main.nav.add_ship(main.get_world_3d().direct_space_state)
			_nav_wait = -1
		else:
			_nav_wait -= 1
	elif fl.phase != "parked" and main.nav.ship_in:
		main.nav.remove_ship()


var _sleep_frame := 0


func _process(delta: float) -> void:
	var dt := minf(delta, 0.1)
	var cap: Node3D = main.captain
	var cpos: Vector3 = cap.global_position
	for p in crew:
		_crew_brain(p, dt, cpos)
	for p in pad:
		_pad_brain(p, dt, cpos)
	_make_room(dt)
	_chat_tick -= dt
	if _chat_tick <= 0.0:
		_chat_tick = 1.0
		_find_chats()
	# quick win 6 (2026-12-18): people well outside the view step a quarter as often (with the time they missed), so the crowd costs
	# little where nobody can see it. Level 0 and anyone near the camera step every frame.
	var every := QualityGovernor.sleep_every
	var focus: Vector3 = main.rig._focus if every > 1 else cpos
	var reach := maxf(60.0, float(main.rig.size) * 1.3)
	_sleep_frame += 1
	var idx := 0
	for p in everyone:
		p.selected = p.get_meta("sel", false)
		idx += 1
		if every > 1 and not p.selected and p != card_person:
			var rel := p.world_pos() - focus
			if Vector2(rel.x, rel.z).length() > reach:
				var acc: float = p.get_meta("sleep_dt", 0.0) + dt
				if (_sleep_frame + idx) % every != 0:
					p.set_meta("sleep_dt", acc)
					continue
				p.set_meta("sleep_dt", 0.0)
				p.step(acc)
				continue
		p.set_meta("sleep_dt", 0.0)
		p.step(dt)


## round 3 (tap to move): someone standing about as the captain walks at them takes a step to the side (ramp,
## corridors, the pad), then goes back to where they stood (and faces the way they did) once he has passed.
## Walking people, his squad on his trail, the one he is talking to and crew sitting a flight out don't.
const ROOM_NEAR := 1.4
const ROOM_STEP := 1.1
func _make_room(dt: float) -> void:
	var cap = main.captain
	var cpos: Vector3 = cap.global_position
	var moving: bool = cap.mode != "seat" and cap.moving_speed > 0.4
	var fwd := Vector3(cap.facing.x, 0.0, cap.facing.y)
	if main.flight.phase != "parked":
		# the ship is getting ready or flying: crew go to their stations, nobody steps aside or walks back
		for p in everyone:
			p.remove_meta("room_back")
			p.set_meta("room_go", false)
		return
	for p in everyone:
		var cd: float = p.get_meta("room_cd", 0.0)
		if cd > 0.0:
			p.set_meta("room_cd", cd - dt)
		var back: Dictionary = p.get_meta("room_back", {})
		var rel := p.world_pos() - cpos
		var flat := Vector2(rel.x, rel.z)
		if not back.is_empty():
			# he has gone by: back to the spot (unless their own day moved them on meanwhile)
			if p.arrived() and flat.length() > 2.6 and absf(rel.y) < 2.0:
				if p.mode == back["m"] and p.lp.distance_to(back["p"]) > 0.15:
					if p.go_to(back["m"], back["p"]):
						p.set_meta("room_go", true)
					else:
						p.remove_meta("room_back")
				else:
					p.yaw = back["yaw"]
					p.remove_meta("room_back")
			elif not p.arrived() and p.get_meta("room_go", false) == false:
				p.remove_meta("room_back")          # off on their own errand
			continue
		if not moving or cd > 0.0 or p == card_person or not p.visible or not p.arrived():
			continue
		if p.order == "follow" or p.act == "at flight station":
			continue
		if absf(rel.y) > 1.2 or flat.length() > ROOM_NEAR:
			continue
		var f2 := Vector2(fwd.x, fwd.z)
		if f2.dot(flat) < -0.2:
			continue                               # behind him
		var side := Vector2(-f2.y, f2.x)
		var sgn := 1.0 if side.dot(flat) >= 0.0 else -1.0
		var home := {"m": p.mode, "p": p.lp, "yaw": p.yaw}
		var moved := false
		for k in [sgn, -sgn]:
			var wd: Vector2 = side * k * ROOM_STEP + f2 * 0.35
			var tgt: Vector2 = p.lp + wd
			if p.mode == "ship":
				var lv: Vector3 = main.ship.global_transform.basis.inverse() * Vector3(wd.x, 0.0, wd.y)
				tgt = p.lp + Vector2(lv.x, lv.z)
				if not main.interior.walkable(tgt):
					continue
			if p.go_to(p.mode, tgt):
				moved = true
				break
		p.set_meta("room_cd", 2.5)
		if moved:
			p.set_meta("room_back", home)
			p.set_meta("room_go", true)
			p.chat_with = null
	for p in everyone:
		if p.get_meta("room_go", false) and p.arrived():
			p.set_meta("room_go", false)


func _near(p: Person, cpos: Vector3) -> float:
	if not p.visible:
		return INF
	return p.world_pos().distance_to(cpos)


func _notice_captain(p: Person, dt: float, cpos: Vector3) -> void:
	p.greet_cd = maxf(0.0, p.greet_cd - dt)
	p.look_t = maxf(0.0, p.look_t - dt)
	var d := _near(p, cpos)
	if p == card_person:
		p.face(cpos)
		return
	if d < 2.6 and p.greet_cd <= 0.0 and p.path.is_empty() and main.captain.mode != "seat":
		p.greet_cd = 40.0
		p.look_t = 1.8
		if p.kind == "crew":
			if _rng.randf() < 0.35:
				say(p, ["Captain.", "Captain. All quiet.", "Morning, Captain."][_rng.randi() % 3])
		else:
			if not p.met:
				p.met = true
			if p.tie >= 20.0:
				p.wave_t = 1.4
			elif p.tie <= -15.0:
				p.look_t = -1.5      # turns away
	if p.look_t > 0.0:
		p.face(cpos)
	elif p.look_t < 0.0:
		p.look_t = minf(0.0, p.look_t + dt)
		var away := p.world_pos() * 2.0 - cpos
		p.face(away)


# ------------------------------------------------------------------ crew
func _spot_of(p: Person, i: int) -> Dictionary:
	if p.spots[i].has("m"):          # plain world spot (crew around the T-20)
		return {"m": p.spots[i]["m"], "p": p.spots[i]["p"]}
	var key: String = p.spots[i]["key"]
	if key == "out_ramp":
		var w: Vector3 = main.ship.global_transform * Vector3(Interior.FOOT_X - 3.2, 0, 5.6)
		return {"m": "world", "p": Vector2(w.x, w.z)}
	if key == "out_gear":
		var w2: Vector3 = main.ship.global_transform * Vector3(-21.4, 0, -11.5)
		return {"m": "world", "p": Vector2(w2.x, w2.z)}
	return {"m": "ship", "p": Interior.spot(key)}


func _crew_brain(p: Person, dt: float, cpos: Vector3) -> void:
	var fl: Flight = main.flight
	_notice_captain(p, dt, cpos)
	if p == card_person:
		return
	match p.order:
		"follow":
			_follow(p, dt)
			return
		"hold":
			_station(p, dt)
			return
		"goto":
			_station(p, dt)
			if p.arrived() and _next_queued(p):
				return
			if p.arrived():
				var rel: Variant = p.get_meta("rel", null)
				p.order = "hold"                      # (the setter drops the kept place: put it back)
				if rel != null:
					p.set_meta("rel", rel)
				p.act = "holding where you sent them"
				var f: Vector2 = p.get_meta("face_to", Vector2.ZERO)
				if f != Vector2.ZERO:
					# ship space shares the world axes while she sits at the landing heading (person.gd)
					p.yaw = atan2(-f.x, -f.y)
				_run_then(p)
			return
	if fl.phase != "parked":
		# flight stations
		if p.arrived() and (p.mode != p.station["m"] or p.lp.distance_to(p.station["p"]) > 0.5):
			p.go_to(p.station["m"], p.station["p"], true)
		p.act = "at flight station"
		p.at_spot = -1
		if p.arrived():
			p.yaw = -PI * 0.5
		return
	if not p.arrived():
		return
	p.dwell -= dt
	if p.dwell > 0.0:
		return
	# next spot of the routine (the post comes up most often)
	var i := 0 if (p.at_spot != 0 and _rng.randf() < 0.5) else _rng.randi() % p.spots.size()
	if i == p.at_spot:
		i = (i + 1) % p.spots.size()
	var s := _spot_of(p, i)
	if s["m"] == "world" and not fl.parked_ready():
		p.dwell = 4.0
		return
	if p.go_to(s["m"], s["p"]):
		p.at_spot = i
		p.act = p.spots[i]["act"]
		p.dwell = _rng.randf_range(22.0, 48.0)
	else:
		p.dwell = 5.0


func _rank(p: Person) -> int:
	var r := 0
	for q in squad:
		if q == p:
			break
		if q.order == "follow":
			r += 1
	return r


## single file along the captain's exact path (his rule), each a stride and a half behind the next
func _follow(p: Person, dt: float) -> void:
	var cap = main.captain
	var crumbs: Array = cap.crumbs
	if crumbs.is_empty():
		return
	var cm: String = "world" if cap.mode == "world" else "ship"
	var last := crumbs.size() - 1
	p.act = "with you"
	if not p.get_meta("trail", false):
		# not on his trail yet (just joined, or left behind): walk a route to him, join the trail on the way
		var joined := false
		if p.mode == cm and p.lp.distance_to(cap.pos2()) < 3.0:
			p.crumb_i = last + 1
			joined = true
		else:
			for k in range(last, maxi(-1, last - 80), -1):
				if crumbs[k]["m"] == p.mode and crumbs[k]["p"].distance_to(p.lp) < 0.9:
					p.crumb_i = k + 1
					joined = true
					break
		if joined:
			p.set_meta("trail", true)
			p.path.clear()
		else:
			p.repath -= dt
			if p.repath <= 0.0 or p.arrived():
				p.repath = 2.0
				p.go_to(cm, cap.pos2(), true)
			return
	var gap := 1.4 * float(_rank(p) + 1)
	var want := last - int(round(gap / 0.5))
	while p.crumb_i <= want:
		p.path.append({"m": crumbs[p.crumb_i]["m"], "p": crumbs[p.crumb_i]["p"]})
		p.crumb_i += 1
	p.run = p.path.size() > 10 or cap.moving_speed > 2.4
	if p.arrived() and cap.moving_speed < 0.1:
		p.face(cap.global_position)


## ---- a place kept round the captain (Grigor 2026-12-17) ----
## A member sent to a spot (People.send) keeps the spot RELATIVE TO THE CAPTAIN (meta "rel", world metres): when he walks
## they re-aim at captain + rel, so the squad stays in the same formation round him and follows him, in or out of
## the tactical view. Any other order, a HOLD, calling them back, cover/overwatch or a talk drops it (Person.order and
## Person.go_to clear the meta). Only in the world and only while he is in the world; staged detours (look) wait.
const STATION_SLACK := 0.9
func _station(p: Person, dt: float) -> void:
	if not p.has_meta("rel"):
		return
	var cap = main.captain
	if cap.mode != "world" or p.mode != "world" or p.hp <= 0.0:
		return
	if not (p.get_meta("queue", []) as Array).is_empty() or p.get_meta("then", "") == "looked":
		return
	var want: Vector2 = cap.pos2() + (p.get_meta("rel") as Vector2)
	var dist := p.lp.distance_to(want)
	if dist <= STATION_SLACK:
		if p.arrived() and p.get_meta("st_move", false):
			p.set_meta("st_move", false)
			var f: Vector2 = p.get_meta("face_to", Vector2.ZERO)
			if f != Vector2.ZERO:
				p.yaw = atan2(-f.x, -f.y)
		return
	p.repath -= dt
	var dest: Vector2 = (p.path[-1]["p"] as Vector2) if not p.path.is_empty() else p.lp
	if p.repath > 0.0 and not p.arrived():
		return
	if not p.arrived() and dest.distance_to(want) <= STATION_SLACK * 0.8:
		return
	p.repath = 0.35
	p.keep_station = true
	var ok := p.go_to("world", want, dist > 5.0 or cap.moving_speed > 2.4)
	p.keep_station = false
	if ok:
		p.set_meta("st_move", true)
		if p.order == "hold":
			p.act = "keeping their place round you"


## ---- staged orders (the crew demo's "Then, once there"): what they do when they get to the spot ----
## then: hold | guard | look | scan | hunt | watch | cover | ship (set by the order panel, run on arrival)
func _next_queued(p: Person) -> bool:
	var q: Array = p.get_meta("queue", [])
	if q.is_empty():
		return false
	var nx: Vector2 = q.pop_front()
	p.set_meta("queue", q)
	if not p.go_to(p.mode, nx, false):
		return false
	return true


func _run_then(p: Person) -> void:
	var t: String = p.get_meta("then", "")
	p.set_meta("then", "")
	if t == "" or t == "hold":
		return
	var rel: Variant = p.get_meta("rel", null)
	if t == "looked":
		rel = p.get_meta("rel_back", null)
	if t in ["guard", "watch", "scan", "looked"]:
		_run_then_keep.call_deferred(p, rel)       # (their set order drops it; put it back after)
	if t == "look":
		p.set_meta("rel_back", rel)
	match t:
		"guard", "watch":
			if p.status == "relaxed":
				p.status = "sneak"
			p.order = "hold"
			p.act = "on guard here" if t == "guard" else "watching from here"
			say(p, "On guard here." if t == "guard" else "Watching from here.")
		"scan":
			p.order = "hold"
			p.act = "scanning the ground"
			say(p, "Scanning the area.")
		"look":
			var o: Vector2 = p.lp
			var pts: Array = []
			for a in [0.0, 2.1, 4.2]:
				pts.append(o + Vector2(cos(a), sin(a)) * 3.5)
			pts.append(o)
			p.set_meta("queue", pts)
			p.order = "goto"
			p.act = "looking round the spot"
			p.set_meta("then", "looked")
			say(p, "Looking around.")
			_next_queued(p)
		"looked":
			p.order = "hold"
			p.act = "area checked"
			say(p, "Area checked.")
		"hunt":
			p.status = "combat"
			p.roe = "will"
			p.order = "hold"
			p.act = "clearing the area"
			var c = main.get("combat")
			var best = null
			var bd := 60.0
			if c != null:
				for h in c.alive_hostiles():
					var d: float = p.world_pos().distance_to(h.global_position)
					if d < bd:
						bd = d
						best = h
			if best != null:
				p.face(best.global_position)
				if bd > 12.0 and p.mode == "world":
					var tp := Vector2(best.global_position.x, best.global_position.z)
					var dir := (tp - p.lp).normalized()
					p.go_to("world", tp - dir * 9.0, false)
					p.order = "goto"
			say(p, "Clearing it." if best != null else "Nothing to clear. Holding.")
		"cover":
			if p.status == "relaxed":
				p.status = "sneak"
			main.hud._take_cover(p)
		"ship":
			var sp: Vector2 = Interior.spot("hold_mid")
			if p.go_to("ship", sp, false):
				p.order = "goto"
				p.set_meta("face_to", Vector2.ZERO)
				p.act = "heading back to the ship"
				say(p, "Heading back to the ship.")


func _run_then_keep(p: Person, rel: Variant) -> void:
	if rel != null and is_instance_valid(p) and (p.order == "hold" or p.order == "goto"):
		p.set_meta("rel", rel)


func join_squad(p: Person) -> void:
	if not squad.has(p):
		squad.append(p)
	p.order = "follow"
	p.status = String(main.get("status")) if main.get("status") != null else "relaxed"
	p.set_meta("trail", false)
	p.repath = 0.0
	p.path.clear()
	main.hud.refresh_squad()


func leave_squad(p: Person) -> void:
	squad.erase(p)
	p.set_meta("sel", false)
	main.hud.refresh_squad()


func selected() -> Array[Person]:
	var out: Array[Person] = []
	for p in squad:
		if p.get_meta("sel", false):
			out.append(p)
	return out


## send the selected crew to a spot; they hold there. Once they are on their way the selection clears and the
## finger is the captain's again (Grigor 2026-12-14 07:43Z, replacing round 1's "selection stays").
## facing (optional, same space as target): a hold-drag on the spot. They stand in a line across that direction,
## 1.2 m apart, and turn that way when they arrive; without it they gather round the spot as before.
func send(m: String, target: Vector2, facing := Vector2.ZERO, spacing := 1.2, form := "line") -> bool:
	var sel := selected()
	var ok := false
	var slots := formation(target, facing, sel.size(), spacing, form)
	for i in sel.size():
		var p := sel[i]
		if p.hp <= 0.0:
			continue                      # down: no orders
		var t: Vector2 = slots[i]
		if m == "ship" and not main.interior.walkable(t):
			t = target
		if p.go_to(m, t, false):
			p.order = "goto"
			p.act = "moving to the spot you pointed at"
			p.set_meta("face_to", facing.normalized() if facing.length() > 0.01 else Vector2.ZERO)
			if m == "world" and main.captain.mode == "world":
				p.set_meta("rel", t - main.captain.pos2())       # this place, kept round him as he walks
				p.set_meta("st_move", true)
			ok = true
	if ok and not sel.is_empty():
		say(sel[0], "Moving." if sel.size() == 1 else "Moving, Captain.")
		for p in sel:
			p.set_meta("sel", false)
	main.hud.refresh_squad()
	return ok


## where each of n people stands for a send (the hold-drag arc draws the same slots)
## form (the crew demo's four): line across the facing (default), column behind the leader, wedge, spread (line, wider)
static func formation(target: Vector2, facing: Vector2, n: int, spacing := 1.2, form := "line") -> Array:
	var out := []
	if facing.length() > 0.01:
		var f := facing.normalized()
		var side := Vector2(-f.y, f.x)
		for i in n:
			match form:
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


## nobody selected any more: the finger is the captain's again
func clear_selection() -> void:
	for p in squad:
		p.set_meta("sel", false)
	main.hud.refresh_squad()


# ------------------------------------------------------------------ pad people
func _pad_brain(p: Person, dt: float, cpos: Vector3) -> void:
	var fl: Flight = main.flight
	_notice_captain(p, dt, cpos)
	if p == card_person:
		p.path.clear()
		return
	# Halvar marshals the ship in
	if p.id == "halvar" and fl.airborne() and fl.alt < 90.0 and fl.pos.distance_to(fl.pad) < 160.0:
		if p.lp.distance_to(_marshal_spot) > 1.0:
			if p.arrived():
				p.go_to("world", _marshal_spot, true)
		else:
			p.face(main.ship.global_position)
			p.wave_t = 0.5
		p.act = "guiding the Brask in"
		p.chat_with = null
		return
	# Defilade-style: with the ship coming or going, pad people near it duck behind a real rock or crate stack on
	# the far side of it (not a painted zone) and crouch there until she has settled
	var fo = main.get("foliage")
	if fl.phase != "parked" and fo != null and fl.pos.distance_to(p.lp) < 60.0:
		var spot = p.get_meta("cover_spot", null)
		if spot == null:
			spot = _cover_behind(fo, p.lp, fl.pos)
			p.set_meta("cover_spot", spot if spot != null else Vector2.INF)
		if spot is Vector2 and spot != Vector2.INF:
			if p.lp.distance_to(spot) > 0.5:
				if p.arrived():
					p.go_to("world", spot, true)
				p.act = "ducking behind cover"
			else:
				p.crouch = true
				p.face(main.ship.global_position)
				p.act = "keeping low behind cover"
			p.chat_with = null
			return
	elif p.crouch or p.has_meta("cover_spot"):
		p.crouch = false
		p.remove_meta("cover_spot")
		p.dwell = minf(p.dwell, 2.0)
	# nobody stays inside the landing ring while the ship is moving
	if fl.phase != "parked" and p.lp.length() < 35.5:
		if p.arrived() or p.act != "clearing the pad":
			p.go_to("world", p.lp.normalized() * 38.5 if p.lp.length() > 1.0 else Vector2(38.5, 0), true)
			p.act = "clearing the pad"
		p.chat_with = null
		return
	if p.chat_with:
		p.chat_t -= dt
		p.face(p.chat_with.world_pos())
		if p.chat_t <= 0.0 or p.chat_with.chat_with != p:
			p.chat_with = null
		return
	if not p.arrived():
		return
	p.dwell -= dt
	if p.dwell > 0.0:
		return
	var on_break: bool = p.get_meta("brk", false)
	if on_break or p.get_meta("patrol", false):
		# back to work: the next work spot in turn (a visit to the ship only while she is parked)
		for n in p.spots.size():
			p.at_spot = (p.at_spot + 1) % p.spots.size()
			if not p.spots[p.at_spot].get("ship", false) or fl.parked_ready():
				break
		var s: Dictionary = p.spots[p.at_spot]
		if p.go_to("world", s["p"]):
			p.act = s["act"]
		p.dwell = _rng.randf_range(16.0, 34.0) if not p.get_meta("patrol", false) else _rng.randf_range(3.0, 7.0)
		p.set_meta("brk", false)
	else:
		# a break: the hangout with friends at it, away from rivals, and away from a captain they dislike
		var best := -1
		var best_s := -INF
		for i in HANGOUTS.size():
			var hp := Vector2(HANGOUTS[i][0], HANGOUTS[i][1])
			var sc := _rng.randf() * 1.2 - hp.distance_to(p.lp) * 0.012
			for q in pad:
				if q != p and q.lp.distance_to(hp) < 5.0:
					var t := tie_of(p, q)
					sc += 1.6 if t >= 35.0 else (-2.2 if t <= -30.0 else 0.2)
			if p.tie <= -15.0 and Vector2(cpos.x, cpos.z).distance_to(hp) < 8.0:
				sc -= 2.0
			if sc > best_s:
				best_s = sc
				best = i
		var hp2 := Vector2(HANGOUTS[best][0], HANGOUTS[best][1]) + Vector2(_rng.randf_range(-1.6, 1.6), _rng.randf_range(-1.6, 1.6))
		if p.go_to("world", hp2):
			p.act = "on a break " + HANGOUTS[best][2]
		p.dwell = _rng.randf_range(12.0, 22.0)
		p.set_meta("brk", true)


## the nearest rock within 25 m whose far side (away from the ship) is outside the landing ring; the spot is just
## behind it. Null when nothing there is big enough to hide a crouching person (about 0.9 m).
func _cover_behind(fo, from: Vector2, ship: Vector2) -> Variant:
	var best = null
	var best_d := 25.0
	for r in fo.blockers:
		if r["h"] < 0.9:
			continue
		var rp := Vector2(r["pos"].x, r["pos"].z)
		var d := rp.distance_to(from)
		if d >= best_d:
			continue
		var away := (rp - ship)
		if away.length() < 6.0:
			continue
		var spot: Vector2 = rp + away.normalized() * (r["r"] + 0.8)
		if spot.length() < 36.0:
			continue
		best_d = d
		best = spot
	return best


## two idle people close together talk: ties grow (or sour between rivals), friends pass on news of the captain
func _find_chats() -> void:
	for i in pad.size():
		var a := pad[i]
		if a.chat_with or not a.arrived() or a == card_person:
			continue
		for j in range(i + 1, pad.size()):
			var b := pad[j]
			if b.chat_with or not b.arrived() or b == card_person:
				continue
			if a.lp.distance_to(b.lp) > 3.2:
				continue
			var k := _key(a.id, b.id)
			var t: float = ties.get(k, 0.0)
			if t <= -30.0:
				# rivals: a few sharp words, the tie drops, the one who came last leaves
				ties[k] = maxf(-100.0, t - 1.5)
				(a if a.dwell < b.dwell else b).dwell = 0.5
				continue
			a.chat_with = b
			b.chat_with = a
			a.chat_t = _rng.randf_range(5.0, 9.0)
			b.chat_t = a.chat_t
			ties[k] = minf(100.0, t + (2.0 if t < 60.0 else 0.6))
			if t >= 35.0:
				_gossip(a, b)
				_gossip(b, a)
			break


func _gossip(from: Person, to: Person) -> void:
	for d in deeds:
		if from.known.has(d["id"]) and not to.known.has(d["id"]):
			to.known[d["id"]] = true
			var target: Person = by_id[d["target"]]
			if to == target:
				continue
			var lean := clampf(tie_of(to, target) / 60.0, -1.0, 1.0)
			if absf(lean) < 0.15:
				lean = 0.3
			to.tie = clampf(to.tie + d["delta"] * 0.4 * lean, -100.0, 100.0)
			_remember(to, "Heard from %s that you %s %s." % [from.first, d["verb"], target.first])


func _remember(p: Person, line: String) -> void:
	p.memory.append(line)
	if p.memory.size() > 4:
		p.memory.pop_front()


## something the captain did to a pad person: they remember, witnesses judge by their tie to that person
func _deed(target: Person, delta: float, verb: String) -> void:
	var d := {"id": deeds.size() + 1, "target": target.id, "delta": delta, "verb": verb}
	deeds.append(d)
	target.tie = clampf(target.tie + delta, -100.0, 100.0)
	target.known[d["id"]] = true
	_remember(target, "You %s them." % verb)
	for w in pad:
		if w == target or not w.visible:
			continue
		if w.world_pos().distance_to(target.world_pos()) > WITNESS_RANGE:
			continue
		w.known[d["id"]] = true
		var lean := clampf(tie_of(w, target) / 60.0, -1.0, 1.0)
		if absf(lean) < 0.15:
			lean = 0.3
		w.tie = clampf(w.tie + delta * 0.5 * lean, -100.0, 100.0)
		w.look_t = 2.0
		_remember(w, "Saw that you %s %s." % [verb, target.first])


static func mood(t: float, met: bool) -> String:
	if t <= -30.0:
		return "Hostile"
	if t <= -10.0:
		return "Cold"
	if t < 10.0:
		return "Knows your face" if met else "Stranger"
	if t < 30.0:
		return "Friendly"
	return "Likes you"


# ------------------------------------------------------------------ the talk card
func _can_talk(p: Person) -> bool:
	if squad.has(p):
		return true         # by radio
	return _near(p, main.captain.global_position) <= TALK_RANGE + 1.0


func nearest_talkable() -> Person:
	var best: Person = null
	var bd := TALK_RANGE
	for p in everyone:
		var d := _near(p, main.captain.global_position)
		if d < bd:
			bd = d
			best = p
	return best


func _where(p: Person) -> String:
	if p.mode == "ship":
		return Interior.ROOM_NAMES.get(p.room(), "aboard")
	return "out on the pad"


func card(p: Person) -> Dictionary:
	var c := {"title": p.pname.to_upper(), "lines": [], "chips": []}
	var last: String = p.log[-1] if not p.log.is_empty() else ""
	if p.kind == "crew":
		c["sub"] = "%s · %s" % [p.role, p.group]
		c["status"] = "%s, %s." % [_where(p).capitalize(), p.act]
		c["said"] = last
		c["chips"].append(["TALK", "talk", false])
		c["chips"].append(["REPORT", "report", false])
		if not squad.has(p):
			c["chips"].append(["WITH ME", "follow", true])
		else:
			if p.order == "follow":
				c["chips"].append(["HOLD HERE", "hold", false])
			else:
				c["chips"].append(["FOLLOW", "follow", true])
			c["chips"].append(["BACK TO POST", "post", false])
	else:
		c["sub"] = "%s · %s" % [p.role, p.group]
		c["status"] = "%s. %s." % [mood(p.tie, p.met), p.act.capitalize()]
		c["said"] = last
		for m in p.memory.slice(maxi(0, p.memory.size() - 2)):
			c["lines"].append(m)
		c["chips"].append(["GREET", "greet", false])
		c["chips"].append(["SMALL TALK", "small", false])
		c["chips"].append(["RUMOURS", "rumour", false])
		c["chips"].append(["HELP", "help", true])
		c["chips"].append(["RUDE", "rude", false])
	return c


func do(p: Person, action: String) -> void:
	p.met = true
	match action:
		"talk":
			say(p, _topic(p))
		"report":
			say(p, _report(p))
		"follow":
			if main.flight.phase != "parked" and p.mode == "ship" and STATION[p.id] in ["pilot"] and main.flight.airborne() and main.captain.mode != "seat":
				say(p, "Not while I am flying her, Captain.")
				return
			join_squad(p)
			say(p, "With you, Captain.")
		"hold":
			p.order = "hold"
			p.path.clear()
			p.act = "holding here"
			say(p, "Holding here.")
		"come":
			# come to the captain and wait beside him (does not join the squad)
			var cap = main.captain
			var cm: String = "world" if cap.mode == "world" else "ship"
			if main.flight.airborne() and p.mode != cm:
				say(p, "Not while we're in the air, Captain.")
				return
			if not p.go_to(cm, cap.pos2() + Vector2(1.2, 0.8), false):
				say(p, "Can't find a way to you, Captain.")
				return
			p.order = "goto"
			p.set_meta("face_to", Vector2.ZERO)
			p.act = "coming to you"
			say(p, "On my way, Captain.")
		"post":
			leave_squad(p)
			p.order = ""
			p.dwell = 0.0
			p.at_spot = -1
			say(p, "Back to my post.")
		"greet":
			if p.tie <= -30.0:
				say(p, "Not now.")
			else:
				if p.greet_cd < 100.0:
					p.tie = minf(100.0, p.tie + 2.0)
				p.greet_cd = 160.0
				say(p, ["Captain.", "Good to see you, Captain.", "Welcome to Halden Flats." if p.get_meta("home", Vector2.INF) == Vector2.INF else "Welcome, Captain."][clampi(int(p.tie / 12.0), 0, 2)])
		"small":
			if p.tie <= -10.0:
				say(p, "I have work to do.")
			else:
				p.tie = minf(100.0, p.tie + 3.0)
				var lines: Array = SMALL[p.role]
				say(p, lines[p.topic_i % lines.size()])
				p.topic_i += 1
		"rumour":
			if p.tie <= -10.0:
				say(p, "Ask someone else.")
			else:
				var line := _rumour(p)
				say(p, line)
				if line != "Nothing worth passing on." and not leads.has([p.first, line]):
					leads.append([p.first, line])
		"help":
			_deed(p, 8.0, "helped")
			say(p, "Thanks for the hand with %s. I will remember that." % _gerund(p))
		"rude":
			_deed(p, -12.0, "were rude to")
			say(p, "Right. That is how it is, then.")


func _gerund(p: Person) -> String:
	var a := p.act
	if a.begins_with("on a break") or a == "on patrol" or a == "clearing the pad":
		return "the work"
	return a.trim_prefix("checking ").trim_prefix("sorting ").trim_prefix("stacking ").trim_prefix("taking ")


func _zone(p: Person) -> String:
	if p.mode == "world":
		return "out"
	var r := p.room()
	return "hold" if r == "stairs" else r


## crew only talk about what fits where they stand (situational awareness rule)
func _topic(p: Person) -> String:
	var z := _zone(p)
	var topics: Array = p.get_meta("topics")
	var fit := []
	for t in topics:
		if t[0] == z or t[0] == "any":
			fit.append(t[1])
	var line: String = fit[p.topic_i % fit.size()]
	p.topic_i += 1
	return line


func _report(p: Person) -> String:
	var fl: Flight = main.flight
	var ship: Brask = main.ship
	var z := _zone(p)
	if z == "out":
		var d := p.world_pos().distance_to(main.ship.global_position)
		return "Out on the pad, %d metres from the ship. Air is dry, dust is settling." % roundi(d)
	match p.id:
		"ines":
			if fl.airborne():
				return "Height %d metres, heading %03d, %d metres a second.%s" % [roundi(fl.alt), fl.heading_deg(), roundi(fl.speed()), " She is lining up." if fl.alt < Flight.ALIGN_ALT else ""]
			return "Parked on pad one, heading %03d, kneeling, ramp %s." % [fl.heading_deg(), "down" if fl.ramp > 0.5 else "up"]
		"tomas":
			var f: Dictionary = ship.model.flight(ship.state(), main.env_key)
			var hurt := []
			for zn in ship.levels:
				if int(ship.levels[zn]) > 0:
					hurt.append(String(ship.info["zones"][zn]["label"]).to_lower())
			if hurt.is_empty():
				return "All thirteen zones clean. Hover thrust to weight %.2f." % f["tw"]
			return "Damage in %s. Hover thrust to weight %.2f%s." % [", ".join(hurt.slice(0, 3)), f["tw"], "" if f["can_hover"] else ", and that will not lift her"]
		"odile":
			return "Hold is empty, rails clear. Ramp is %s." % ("down" if fl.ramp > 0.5 else "up and locked")
		"sefu":
			return "Crew of seven, all fit. Med bay is stocked."
	return "Nothing to report from %s." % _where(p).trim_prefix("in ").trim_prefix("on ")


func _rumour(p: Person) -> String:
	# town news from the ties, or what they heard about the captain
	var opts := []
	if p.has_meta("rumours"):
		opts.append_array(p.get_meta("rumours"))
	for q in pad:
		for r in pad:
			if q.id >= r.id:
				continue
			var t := tie_of(q, r)
			if t >= 80.0:
				opts.append("%s and %s are together. Have been a while." % [q.first, r.first])
			elif t >= 35.0:
				opts.append("%s and %s are thick as thieves." % [q.first, r.first])
			elif t <= -30.0:
				opts.append("%s will not share a bench with %s." % [q.first, r.first])
	for m in p.memory:
		if m.begins_with("Heard") or m.begins_with("Saw"):
			opts.append(m.replace("Heard from", "Word from").replace("Saw that you", "I saw that you"))
	if opts.is_empty():
		return "Nothing worth passing on."
	var line: String = opts[p.topic_i % opts.size()]
	p.topic_i += 1
	# a raider rumour carries the camp it is about: hearing it puts the camp on the map
	var tag := line.find(" [raid:")
	if tag >= 0:
		var key := line.substr(tag + 7, line.length() - tag - 8)
		line = line.substr(0, tag)
		if main.get("systems") != null and main.systems.world != null:
			main.systems.world.found_raiders(key)
	return line


# ------------------------------------------------------------------ shadows
func shadow_capsules(focus: Vector3) -> Array:
	var list := []
	for p in everyone:
		if not p.visible or (p.mode == "ship" and p.lp.x > -22.0):
			continue
		var w := p.world_pos()
		list.append([w.distance_squared_to(focus), Vector4(w.x, w.y, w.z, 0.22)])
	list.sort_custom(func(a, b): return a[0] < b[0])
	var out := []
	for i in mini(7, list.size()):
		out.append(list[i][1])
	return out
