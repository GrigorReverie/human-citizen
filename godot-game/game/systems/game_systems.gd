class_name GameSystems
extends Node
## The logic ports from the old HTML game, gathered in one node so the new game's own scripts only need two hooks:
## the HUD asks actions() for context buttons and hands unknown button ids to press(). Each sub-system is a plain
## node under this one. UI pieces (menus, cards) are the interface thread's job; these only supply data and actions.

var main: Node3D
var life: ShipLife
var clock: DayCycle
var lifeline: Lifeline
var pack: Pack
var gear: Gear
var jobs: ToolJobs
var marks: Marks
var aimfire: AimFire
var collar: DockingCollar
var wear: ShipWear
var jobboard: Jobs
var clues: Clues
var talk: TalkLearn
var crew: CrewLife
var world: WorldInfo
var marks_view: WorldMarks
var ghost: Ghost
var voyage: Voyage
var sound: GameSound


func setup(m: Node3D) -> void:
	main = m
	name = "Systems"
	clock = DayCycle.new()
	clock.name = "DayCycle"
	add_child(clock)
	clock.setup(m)
	lifeline = Lifeline.new()
	lifeline.name = "Lifeline"
	add_child(lifeline)
	lifeline.setup(m)
	SoundMix.apply()
	sound = GameSound.new()
	add_child(sound)
	sound.setup(m, self)
	pack = Pack.new("field")
	pack.add("water", 1)
	pack.add("meal", 1)
	pack.add("lamp", 1)
	pack.add("chalk", 3)
	pack.add("multitool", 1)
	pack.add("sidearm", 1)
	pack.add("ammo", 2)
	gear = Gear.new()
	marks = Marks.new()
	collar = DockingCollar.new()
	aimfire = AimFire.new()
	aimfire.name = "AimFire"
	add_child(aimfire)
	aimfire.setup(m, pack)
	aimfire.rounds = AimFire.MAG
	if m.get("t20") != null:
		life = ShipLife.new()
		life.name = "ShipLife"
		add_child(life)
		life.setup(m, m.t20)
	clues = Clues.new()
	talk = TalkLearn.new()
	if life:
		jobboard = Jobs.new()
		jobboard.name = "Jobs"
		add_child(jobboard)
		jobboard.setup(m)
	world = WorldInfo.new()
	world.name = "WorldInfo"
	add_child(world)
	world.setup(m)
	marks_view = WorldMarks.new()
	add_child(marks_view)
	marks_view.setup(m, self)
	voyage = Voyage.new()
	voyage.name = "Voyage"
	add_child(voyage)
	voyage.setup(m)
	ghost = Ghost.new()
	ghost.name = "Ghost"
	add_child(ghost)
	ghost.setup(m)
	crew = CrewLife.new()
	crew.name = "CrewLife"
	add_child(crew)
	crew.setup(m)
	jobs = ToolJobs.new(pack, [life.state.supplies, life.state.locker, life.state.hold] if life else [])
	if life:
		wear = ShipWear.new()
		wear.name = "ShipWear"
		add_child(wear)
		wear.setup(m, m.t20, life.state)


## context buttons from every system: [[label, id, main], ...]
func actions() -> Array:
	var out := []
	# (the cabin spots' options are floating icons now: ShipLife.markers(), no bottom buttons)
	if jobboard:
		if jobboard.at_pickup():
			out.append(["LOAD CRATES", "job_load", true])
		elif jobboard.at_drop():
			out.append(["UNLOAD", "job_unload", true])
		elif jobboard.near_board():
			if jobboard.active.is_empty():
				out.append(["TAKE JOB", "job_take", true])
			out.append(["NEXT JOB", "job_next", false])
	if wear and wear.near_shop():
		out.append(["SUPPLIES", "shop_buy", false])
	if aimfire and aimfire.fire_visible():
		out.append(["FIRE", "aim_fire", true])
	return out


func flight_actions(s: Node) -> Array:
	return voyage.flight_actions(s) if voyage else []


func press(id: String) -> bool:
	if id.begins_with("voy_"):
		var said := voyage.press(id)
		if said != "":
			main.ui.toast(said)
		return true
	if id.begins_with("job_"):
		var said := ""
		match id:
			"job_take":
				said = jobboard.accept()
			"job_next":
				said = jobboard.next_offer()
			"job_load":
				said = jobboard.load_crates()
			"job_unload":
				said = jobboard.unload_crates()
		main.ui.toast(said)
		return true
	if id == "shop_buy":
		main.ui.toast(wear.buy(_next_buy()))
		return true
	if id == "aim_fire":
		var said := aimfire.fire()
		if said != "":
			main.ui.toast(said)
		return true
	if life and life.press(id):
		return true
	return false


## speed factor from the pack and what he wears (the captain multiplies his walk by it)
func speed_factor() -> float:
	var k := pack.speed_factor() if pack else 1.0
	if gear:
		k -= clampf((gear.kg() - 3.0) * 0.008, 0.0, 0.12)
	return maxf(0.5, k)


func now_hours() -> float:
	return clock.abs_hours() if clock else 0.0


## entries for the hold-on-the-captain ring: [label, Callable, main]
func self_items() -> Array:
	var out := []
	out.append(["PACK", func(): main.inventory.open(null), false])
	var fam := gear.set_of()
	out.append(["SUIT OFF" if fam != "" else "SUIT ON", func(): main.ui.toast(toggle_suit()), false])
	if jobboard:
		out.append(["JOB", func(): main.ui.toast(jobboard.status_line()), false])
		if not jobboard.active.is_empty():
			out.append(["DROP JOB", func(): main.ui.toast(jobboard.abandon()), false])
	out.append(["SCAN: " + scan_mode.to_upper(), func(): main.ui.toast(scan_here()), false])
	out.append(["GUIDE ME", func(): main.ui.toast(guide_me()), false])
	if pack.count("chalk") > 0:
		out.append(["CHALK", func(): main.ui.toast(drop_chalk()), false])
	return out


## entries for a tap on the ground ring: [label, Callable, main]
func ground_items(gp: Dictionary) -> Array:
	var out := []
	if aimfire and aimfire.has_gun() and gp.get("m", "") == "world":
		out.append(["AIM HERE", func(): main.ui.toast("Aiming. FIRE when you are ready." if aimfire.aim_at(gp["p"]) else aimfire.last_said), false])
	return out


func toggle_suit() -> String:
	if gear.sealed():
		for slot in ["top", "legs", "helmet", "gloves", "boots"]:
			gear.strip(slot)
		gear.wear_set("cl")
		return "Suit off. Clothes back on."
	var n := gear.wear_set("ps")
	return ("Suit on, sealed (%d%% air)." % int(gear.suit_air * 100.0)) if gear.sealed() else "No complete suit in the lockers (%d pieces on)." % n


func drop_chalk() -> String:
	if pack.take("chalk", 1) <= 0:
		return "No chalk."
	var c: Vector3 = main.captain.global_position
	marks.add("chalk", Vector2(c.x, c.z), now_hours())
	if marks_view:
		marks_view.refresh()
	return "Chalk mark left here. It fades in a day unless you come back."


func _process(delta: float) -> void:
	if collar:
		collar.tick(delta)
	if marks and Engine.get_process_frames() % 60 == 0:
		var c: Vector3 = main.captain.global_position
		marks.visit(Vector2(c.x, c.z), 6.0, now_hours())
		marks.prune(now_hours())
	if gear and main.get("vitals") != null:
		var cap = main.captain
		var air_out: bool = not (main.env_key == "space" and cap.mode == "world")
		gear.breathe(delta, air_out)


var _buy_i := 0


## the shop button buys the thing the ship is shortest of (meals, water, then spares for the worst part)
func _next_buy() -> String:
	var st: ShipState = life.state
	if st.supplies.count("meal") < 6:
		return "meal"
	if st.supplies.count("water") < 4:
		return "water"
	var w := wear.worst()
	if w != "" and st.parts[w] < 0.8:
		return ShipWear.PARTS[w][1]
	_buy_i += 1
	return ["meal", "water", "ammo", "chalk"][_buy_i % 4]


## ring entries on a person: WORK? (they pitch), TAKE JOB (their offer), ASK AROUND (a clue)
func person_items(who: Person) -> Array:
	var out := []
	if who.kind == "crew" and crew:
		for o in crew.orders_for(who):
			if o[1] in ["watch", "rest", "fix"]:
				var oid: String = o[1]
				out.append([o[0], func():
					var said := crew.order(who, oid)
					if said != "":
						main.people.say(who, said), false])
		return out
	if who.kind != "pad" or not main.people._can_talk(who):
		return out
	if jobboard:
		if jobboard.pending_from(who) and jobboard.active.is_empty():
			out.append(["TAKE JOB", func(): main.ui.toast(jobboard.accept_from(who)), false])
		elif Jobs.PITCH.has(who.role):
			out.append(["WORK?", func(): ask_work(who), false])
	out.append(["ASK AROUND", func(): ask_around(who), false])
	return out


func ask_work(who: Person) -> void:
	who.met = true
	var line := jobboard.pitch(who)
	if line == "":
		line = "Nothing going."
	talk.choose("work")
	main.people.say(who, line)
	if jobboard.pending_from(who):
		main.ui.toast(jobboard.describe(jobboard.offers[jobboard.sel]))


func ask_around(who: Person) -> void:
	who.met = true
	talk.choose("clue")
	var c := clues.next_for(who)
	if c.is_empty():
		main.people.say(who, "Nothing new from me." if who.tie > -10.0 else "Ask someone else.")
		return
	clues.learn(c, who.first)
	main.people.leads.append([who.first, c["text"]])
	main.people.say(who, c["text"])


## free typing at someone: matched or learned, then answered by the same code the buttons use
func say_to(who: Person, text: String) -> String:
	var r := talk.ask(text)
	if not r["known"]:
		main.people.say(who, "I am not sure what you mean. Try one of the questions.")
		return ""
	match r["topic"]:
		"work":
			ask_work(who)
		"clue":
			ask_around(who)
		"rumour":
			main.people.do(who, "rumour")
		"small":
			main.people.do(who, "small")
		_:
			main.people.do(who, "small")
	return r["topic"]


var scan_mode := "surface"


## ranges grow 6x from a flying ship (it sees a wide patch of ground from up there)
func scan_scale() -> float:
	var sky = main.get("sky")
	return 6.0 if sky != null and sky.flying else 1.0


## one SCAN button: it does the current mode, then moves to the next (surface, life, air). Works on foot and from the ship
## (a flying ship scans the ground under it).
func scan_here() -> String:
	var c: Vector3 = main.rig._focus if main.get("rig") != null else main.captain.global_position
	var k := scan_scale()
	var r := world.scan(scan_mode, Vector2(c.x, c.z), Vector2.ZERO, k)
	if marks_view:
		marks_view.ripple(Vector2(c.x, c.z), float(WorldInfo.SCAN_RANGE.get(scan_mode, 120.0)) * k, scan_mode)
		marks_view.refresh()
	var modes := ["surface", "life", "air"]
	scan_mode = modes[(modes.find(scan_mode) + 1) % 3]
	return r["text"]


## GUIDE ME walks to where the current job wants him, else to the job board
func guide_me() -> String:
	var id := "board"
	if jobboard and not jobboard.active.is_empty():
		var o: Dictionary = jobboard.active
		var spot: int = o["from"] if o["stage"] == "pickup" else o["to"]
		var v: Vector2 = jobboard.spot_vec(spot)
		main.captain.go_to("world", v, false)
		return "Guiding you to %s." % Jobs.SPOTS[spot][0]
	return world.guide_me(id)
