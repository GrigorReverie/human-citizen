class_name PixelPlay
extends Node
## Version 3's gameplay, ported from Version 2 one round at a time (thread "Port all gameplay into Version 3",
## plan doc section "Gameplay port"). One node under the valley (main.play) holds every gameplay system, the same way
## Version 2's GameSystems did, so valley_main.gd only needs three hooks: PixelPlay.pre_load(opts) before the valley
## is built, PixelPlay.new() + setup(self) at the end of _ready, and nothing else (it reads the valley's own state).
##
## Screens and buttons belong to the interface track. They use:
##   press(id) -> String     "save", "new_game", "photo" (photo mode on/off), "photo_shot", "mute" / "unmute"
##   actions() -> Array      context buttons [[label, id, main], ...] (empty in round G1)
##   clock_text() -> String  "Day 2 · 19:12"
##   status() -> Dictionary  saved_at, continued, day, muted, photo, sound_ready
##
##   markers() -> Array      floating icons in the Version 2 interaction standard: [{key, pos, icon, r, items:
##                           [[label, press id, main], ...]}] for people, the job board, crates, the wreck, Kesh, crew
##   self_items() -> Array   the captain's own hold ring (crew orders for everyone)
##   signal said(node, name, text)   someone speaks (talk bubbles); signal noted(text)   a game notice (a toast)
##   journal() -> Dictionary the job held, clues heard, standing, credits, the crew roster
##
## Round G1 (2026-12-20): saving (PlaySave), sound (PixelSound), the day count and clock line, photo mode.
## Round G2 (2026-12-20): people with names, talk, ask around and clues (V3People), the job board and contracts
## (V3Jobs), crew orders and crew life (V3Crew).
## Rounds G3-G6: items and gear (V3Kit), body and survival (V3Body), ship wear (V3Wear), rough ground, ropes and
## swimming (V3Ground), places, scanner, radar and field guide (V3World).
## Round G7: fights, cover, sneaking and factions with the Scour raider camp east of the wreck (V3Combat: status
## relaxed/sneak/combat, auto-fire cone, cones()/hostiles()/fight()/factions()), ship lights (wear), the crash
## monitor (V3BlackBox, crash_report()).
## Desktop keys while testing: P photo mode, O photo shot (in photo mode), M mute, T talk to the nearest person,
## Y ask them around, J take the first job (at the board) or use the nearest icon's main action.

signal said(who: Node3D, name: String, text: String)
signal noted(text: String)

var main: Node3D
var save := PlaySave.new()
var sound: PixelSound
var people: V3People
var jobs: V3Jobs
var factions: V3Factions       ## who runs what and what they think of him (library, 12-31)
var crew: V3Crew
var kit: V3Kit
var body: V3Body
var wear: V3Wear
var ground: V3Ground
var world: V3World
var combat: V3Combat
var story: V3Story             ## conversations with something at stake, the captain's traits and skills (12-29)
var roles: V3Roles             ## the crew's roles: who patches him up, reads tracks, carries the hurt (12-21)
var rides: V3Rides             ## the trucks and pickups that stand about: lock, wires, owners, lifts (2027-01-02)
var asks: V3Asks               ## everything he can ask the squad for that isn't fighting (12-30)
var encounters: V3Encounters         # whom he meets on the road and in the open (12-31)
var breaks: V3Breakdowns      ## what gives up on the rover and on the road, and his hands on it (2027-01-02)
var care: V3ShipCare           ## Tomas's maintenance and Sefu's checkups aboard (2027-01-01)
var ideas: V3Ideas             ## problems in town and the crew's plans for them (12-29)
var camp: V3Camp                      ## camps, the charging station, cooking (12-29)
var cave: V3Cave
var props: V3Props
var cargo: V3Cargo
var scan: V3Scan                    # what he scans for, echoes, the forecast (2027-01-01)
var ore: V3Ore                      # ore in the land, what he carries of it, what the ship makes of it
var mine: V3Mine                    # cutting a rock
var surface: V3Surface         ## water, mud, wet and cold for everyone (12-29)
var lava: V3Lava               ## what lava does to people and the rover (01-01)
var moves: V3Moves                    # the earlier versions' moves, one set of rules for everyone
var black_box: V3BlackBox
var testing: V3Testing                # the test menu's switches (YOU, Testing)
var flags := {}                  ## story flags (kesh_home ...)
var notes: Array = []            ## the last notices
var day := 1
var continued := false           ## this run carried on from a save
var photo := false
var _auto := 0.0
var _last_hour := -1.0
var _photo_time_run := true
var _vis_cb                      ## the page-hidden callback (kept alive)
var _pending := {}               ## what the save says, applied once the valley stands
## systems switched off by the link (stability round 12-21: play_off=combat,props,... or play_off=all to find what
## crashes the phone by halving). An off system is still made (so nothing that asks it breaks) but never runs, draws
## nothing of its own and drops out of every hook (markers, ring items, pace, stance, lights, steps).
const SYSTEMS := ["sound", "people", "jobs", "crew", "kit", "cargo", "ore", "mine", "body", "wear", "care", "ground", "world", "props", "cave", "combat", "roles", "story", "ideas", "encounters", "rides", "breaks", "asks", "camp", "surface", "moves"]
var off := {}


## called by valley_main right after reading its link options: may fill at= / t= / rover_at= from the save
## Where the cave is entered: round 7, the open end of the slot canyon in the butte north of the valley floor (the
## slot runs north-east from here to the dark mouth; the valley floor is south of this point).
static func cave_mouth() -> Vector2:
	return Vector2(ValleyMap.CAVE.x - 6.0, ValleyMap.CAVE.y + 1.0)


## the foot of the south cliff band (the old cave's place): the steep ground for the climbing rope
static func cliff_foot() -> Vector2:
	return Vector2(ValleyMap.CAVE_OLD.x, ValleyMap.creek_z(ValleyMap.CAVE_OLD.x) * 0.35 + 236.0)


static func pre_load(opts: Dictionary, tree: SceneTree) -> PlaySave:
	V3BlackBox.early(opts)              # the crash monitor's first record, before the heavy loading starts
	var s := PlaySave.new()
	var in_test: bool = tree != null and tree.get_script() != null
	s.pre_load(opts, in_test)
	return s


func setup(m: Node3D, pre: PlaySave = null) -> void:
	main = m
	name = "Play"
	var o = m.get("opts")
	for w in str(o.get("play_off", "") if o is Dictionary else "").split(",", false):
		if w == "all":
			for n in SYSTEMS:
				off[n] = true
		elif w in SYSTEMS:
			off[w] = true
	if pre != null:
		save = pre
	continued = not save.loaded.is_empty()
	testing = V3Testing.new(m, self)
	sound = PixelSound.new()
	add_child(sound)
	sound.setup(m, self)
	SoundMix.apply()
	people = V3People.new()
	add_child(people)
	people.setup(m, self)
	people.said.connect(func(w, n, t): said.emit(w, n, t))
	factions = V3Factions.new(self)
	jobs = V3Jobs.new()
	add_child(jobs)
	jobs.setup(m, self)
	crew = V3Crew.new()
	add_child(crew)
	crew.setup(m, self)
	kit = V3Kit.new()
	add_child(kit)
	kit.setup(m, self)
	cargo = V3Cargo.new()
	add_child(cargo)
	cargo.setup(m, self)
	ore = V3Ore.new()
	add_child(ore)
	ore.setup(m, self)
	mine = V3Mine.new()
	add_child(mine)
	mine.setup(m, self)
	body = V3Body.new()
	add_child(body)
	body.setup(m, self)
	wear = V3Wear.new() if m.sk.systems.is_empty() else V3ShipSys.new()
	add_child(wear)
	wear.setup(m, self)
	care = V3ShipCare.new()
	add_child(care)
	care.setup(m, self)
	ground = V3Ground.new()
	add_child(ground)
	ground.setup(m, self)
	scan = V3Scan.new()
	add_child(scan)
	scan.setup(m, self)
	world = V3World.new()
	add_child(world)
	world.setup(m, self)
	props = V3Props.new()
	add_child(props)
	props.setup(m, self)
	cave = V3Cave.new()
	add_child(cave)
	cave.setup(m, self)
	combat = V3Combat.new()
	add_child(combat)
	combat.setup(m, self)
	roles = V3Roles.new()
	add_child(roles)
	roles.setup(m, self)
	story = V3Story.new()
	add_child(story)
	story.setup(m, self)
	ideas = V3Ideas.new()
	add_child(ideas)
	ideas.setup(m, self)
	encounters = V3Encounters.new()
	add_child(encounters)
	encounters.setup(m, self)
	rides = V3Rides.new()
	add_child(rides)
	rides.setup(m, self)
	breaks = V3Breakdowns.new()
	add_child(breaks)
	breaks.setup(m, self)
	asks = V3Asks.new()
	add_child(asks)
	asks.setup(m, self)
	camp = V3Camp.new()
	add_child(camp)
	camp.setup(m, self)
	surface = V3Surface.new()
	add_child(surface)
	surface.setup(m, self)
	lava = V3Lava.new()
	add_child(lava)
	lava.setup(m, self)
	moves = V3Moves.new()
	add_child(moves)
	moves.setup(m, self)
	black_box = V3BlackBox.new()
	black_box.play = self
	add_child(black_box)
	var bo = m.get("opts")
	black_box.setup(m, bo if bo is Dictionary else {})
	for n in off:
		_sleep(get(n))
	save.register("people", people.save_state, people.load_state)
	save.register("jobs", jobs.save_state, jobs.load_state)
	save.register("factions", factions.save_state, factions.load_state)
	save.register("crew", crew.save_state, crew.load_state)
	save.register("kit", kit.save_state, kit.load_state)
	save.register("body", body.save_state, body.load_state)
	save.register("wear", wear.save_state, wear.load_state)
	save.register("care", care.save_state, care.load_state)
	save.register("ground", ground.save_state, ground.load_state)
	save.register("world", world.save_state, world.load_state)
	save.register("scan", scan.save_state, scan.load_state)
	save.register("combat", combat.save_state, combat.load_state)
	save.register("cave", cave.save_state, cave.load_state)
	save.register("props", props.save_state, props.load_state)
	save.register("cargo", cargo.save_state, cargo.load_state)
	save.register("ore", ore.save_state, ore.load_state)
	save.register("surface", surface.save_state, surface.load_state)
	save.register("roles", roles.save_state, roles.load_state)
	save.register("story", story.save_state, story.load_state)
	save.register("ideas", ideas.save_state, ideas.load_state)
	save.register("asks", asks.save_state, asks.load_state)
	save.register("camp", camp.save_state, camp.load_state)
	save.register("rides", rides.save_state, rides.load_state)
	save.register("encounters", encounters.save_state, encounters.load_state)
	save.register("breaks", breaks.save_state, breaks.load_state)
	if main.land != null and main.land.use != null:
		save.register("ways", main.land.use.save_state, main.land.use.load_state)
	save.register("flags", func(): return flags, func(d): if typeof(d) == TYPE_DICTIONARY: flags = d)
	_pending = save.loaded.duplicate(true)
	day = int(_pending.get("day", 1))
	sound.muted = bool(_pending.get("muted", false)) or off.has("sound")
	_last_hour = float(main.hour)
	if save.on and OS.has_feature("web"):
		_vis_cb = JavaScriptBridge.create_callback(_on_page_hidden)
		var w = JavaScriptBridge.get_interface("window")
		if w != null:
			w.hcV3Hidden = _vis_cb
			JavaScriptBridge.eval("document.addEventListener('visibilitychange',function(){if(document.hidden&&window.hcV3Hidden)window.hcV3Hidden()});window.addEventListener('pagehide',function(){if(window.hcV3Hidden)window.hcV3Hidden()});", true)
	call_deferred("_apply_pending")


## the parts of the save the valley's link options can't carry (the parked ship, a flight in progress)
func _apply_pending() -> void:
	# saved in or flying a ship whose pictures are still on the way (outfit_ship_brask): the start screen gives them time,
	# and nothing is saved over his game until it stands
	_holding = true
	while main._sk_wait != null and main.get("welcome") != null and main.welcome.phase == "title" and OutfitPack.state(main._sk_wait.pack) != "fail":
		await get_tree().process_frame
	while main.fleet.coming() and main.get("welcome") != null and main.welcome.phase == "title":
		await get_tree().process_frame
	main.fleet.ready_for_save()
	_holding = false
	var c: Dictionary = _pending.get("captain", {})
	if c.has("fx"):
		var f := Vector2(float(c["fx"]), float(c["fz"]))
		if f.length() > 0.1:
			main.captain.facing = f.normalized()
			main.cs.facing = f.normalized()
	var sh: Dictionary = _pending.get("ship", {})
	if sh.is_empty():
		return
	if bool(sh.get("parked", true)) and sh.has("kind") and sh["kind"] != main.sk.id and main.fleet.on:
		return                               # (her pictures never came: he is by another of his ships)
	if bool(sh.get("parked", true)):
		var at := Vector3(float(sh.get("x", 0.0)), float(sh.get("y", 0.0)), float(sh.get("z", 0.0)))
		if Vector2(at.x, at.z).length() > 1.0:
			main._ship_at = Vector3(at.x, main.ground.height_at(at.x, at.z), at.z)
			main._set_parked_picture_at(main._ship_at)
		if main.sk.decks != null and c.has("deck"):
			main.sk.decks.main = main                    # (its first frame has not run yet)
			main.sk.decks.wake(String(c["deck"]), Vector2(float(c["x"]), float(c["z"])))
	else:
		main._ship_at = Vector3(float(sh.get("x", 0.0)), float(sh.get("y", 0.0)), float(sh.get("z", 0.0)))
		if sh.has("rover") and main.rover != null:      # it rides in her hold
			var ro: Array = sh["rover"]
			main._rover_hold = [Vector3(float(ro[0]), float(ro[1]), float(ro[2])), float(ro[3])]
			main.rover.visible = false
			main.rover.process_mode = Node.PROCESS_MODE_DISABLED
			main.rover.position = Vector3(0, -500, 0)
		main._take_off(true)
		if main.core != null:
			main.core.pos = Vector2(float(sh.get("x", 0.0)), float(sh.get("z", 0.0)))
			main.core.y = float(sh.get("fy", main.core.y))
			main.core.h = float(sh.get("h", 0.0))
			if c.has("aloft") and main.sk.decks != null and main.steps:      # he was on his feet in her, Ines flying
				main.sk.decks.main = main
				main.aloft.wake(String(c["aloft"][0]), Vector2(float(c["aloft"][1]), float(c["aloft"][2])))


var _holding := false            # a loaded game still being put in place


# ------------------------------------------------------------------ the save
func state() -> Dictionary:
	var cap: Node3D = main.captain
	var d := {"hour": main.hour, "day": day, "muted": sound.muted}
	var cp := cap.position
	if not cap.visible:
		# aboard the ship or the rover: he comes back standing beside it
		var t: Node3D = main.rig.target if main.rig.target != null else cap
		cp = t.global_position + Vector3(-6, 0, 4)
		if main.landed() and kit != null:
			cp = kit.ramp() + Vector3(-1.5, 0, 1.5)      # never inside the hull (interface thread 12-20: it trapped him)
		if rides.aboard():
			var o: Vector2 = rides.out_spot()
			cp = Vector3(o.x, 0, o.y)
	d["captain"] = {"x": cp.x, "z": cp.z, "fx": cap.facing.x, "fz": cap.facing.y}
	if main.aloft.on:
		var w: Vector3 = main.where()
		var lc: Vector3 = cap.position - main._ship_at
		d["captain"].merge({"x": w.x, "z": w.z, "aloft": [main.sk.decks.level if cap.visible else "up", lc.x, lc.z]}, true)
	elif cap.visible and main.sk.decks != null and main.sk.decks.level != "":
		d["captain"]["deck"] = main.sk.decks.level        # in a ship with storeys: he wakes up on the same one
	if main.ground.planet != null:            # which stretch of the planet these numbers lie in (Planet.origin)
		d["planet"] = [main.ground.planet.origin.x, main.ground.planet.origin.y]
	if main.landed():
		d["ship"] = {"parked": true, "x": main._ship_at.x, "y": main._ship_at.y, "z": main._ship_at.z}
	elif main.core != null:
		d["ship"] = {"parked": false, "x": main.core.pos.x, "z": main.core.pos.y, "fy": main.core.y, "h": main.core.h, "y": main._ship_at.y}
		var hd = main._rover_hold
		if hd == null and main.aloft.on and main.rover_zone() == "hold":
			hd = [main.rover.position - main._ship_at, main.rover.heading]
		if hd != null:
			d["ship"]["rover"] = [hd[0].x, hd[0].y, hd[0].z, hd[1]]
	if main.fleet.on:
		d["ships"] = main.fleet.state()
	if d.has("ship"):
		d["ship"]["kind"] = (main._sk_wait if main._sk_wait != null else main.sk).id
	var rv = main.get("rover")
	if rv != null:
		var rp: Vector3 = rv.position
		if d.get("ship", {}).has("rover"):          # riding in the flying Brask's hold: on the land it counts as where she is
			rp = Vector3(main.core.pos.x + rp.x - main._ship_at.x, 0.0, main.core.pos.y + rp.z - main._ship_at.z) if main._rover_hold == null else Vector3(main.core.pos.x, 0.0, main.core.pos.y) + main._rover_hold[0]
		d["rover"] = {"x": rp.x, "z": rp.z, "h": rv.heading}
		if rv is OutriderRover:
			d["rover"].merge({"paint": rv.paint, "paints": rv.paints})
	return d


func save_now() -> bool:
	return false if _holding else save.write(state())


func _on_page_hidden(_args = null) -> void:
	save_now()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if main != null:
			save_now()


# ------------------------------------------------------------------ the frame
var _was_parked := true
func _process(delta: float) -> void:
	if main == null:
		return
	# the day count: the clock passing midnight
	var h: float = main.hour
	if _last_hour >= 0.0 and h < _last_hour - 12.0:
		day += 1
	_last_hour = h
	if save.on:
		_auto += delta
		var parked: bool = main.landed()
		if _auto >= PlaySave.AUTO_S or parked != _was_parked:
			_auto = 0.0
			save_now()
		_was_parked = parked
	_keys()
	_warm(delta)


# ------------------------------------------------------------------ move pictures ready before they are needed
# (stability round 12-21) A character's move pictures load the first time anyone uses that move: 20-40 ms in one frame
# (the colour sheet is the slow part). That landed on the first shot of a fight (raiders crouch, crew kneel) and on the
# first crouch in the cave. Close to the Scour camp (inside the raiders' sight and a little more) and the cave, the
# moves they need are loaded ahead, one picture at a time, the slow ones while he stands still (or after 4 s of
# waiting), never in a fight. Video memory is the phone's hard limit, so only there (not at the wreck 150 m off),
# only the torch-lit set when his torch is on, and they are let go again once he walks away.
const WARM_FIGHT := ["crouch", "kneel", "kneelin", "flinch"]      # (moves not in the build are skipped)
const WARM_CAVE := ["crouch", "kneel", "kneelin"]
const WARM_FIGHT_R := 120.0
const WARM_CAVE_R := 90.0
var _warm_q: Array = []          ## picture paths still to load
var _warm_done := {}             ## path -> the texture (held so it stays loaded)
var _warm_t := 0.0
var _warm_lit := false
var _warm_wait := 0.0


func _warm(delta: float) -> void:
	_warm_t -= delta
	if _warm_t <= 0.0:
		_warm_t = 0.5
		var cp: Vector3 = main.captain.global_position
		var c2 := Vector2(cp.x, cp.z)
		var want: Array = []
		var dc := c2.distance_to(V3Combat.CAMP)
		var dv := c2.distance_to(CaveSite.mouth())
		if on("combat") and dc < WARM_FIGHT_R:
			want.append_array(WARM_FIGHT)
		if on("cave") and dv < WARM_CAVE_R:
			want.append_array(WARM_CAVE)
		if dc > WARM_FIGHT_R * 1.6 and dv > WARM_CAVE_R * 1.6 and not (_warm_done.is_empty() and _warm_q.is_empty()):
			_warm_done.clear()          # walked away: what no sprite has used goes again
			_warm_q.clear()
		var lit: bool = combat.torch_on() if combat != null else false
		var sheets := CaptainSprite._packed_sheets()
		# the torch went on or off: the other set goes (both were kept, 6.6 MB, 12-30)
		if lit != _warm_lit:
			_warm_lit = lit
			for path: String in _warm_done.keys():
				if want.any(func(mv): return sheets.has(mv + "_t") and path.begins_with(CaptainSprite.DIR + (mv if lit else mv + "_t") + "_8_")):
					_warm_done.erase(path)
		for mv in want:
			var m2: String = mv + "_t" if lit and sheets.has(mv + "_t") else mv
			if not sheets.has(m2):
				continue
			for k in ["n", "p", "c"]:
				var path := CaptainSprite.DIR + "%s_8_%s.png" % [m2, k]
				if not _warm_done.has(path) and not _warm_q.has(path) and ResourceLoader.exists(path):
					_warm_q.append(path)
	if _warm_q.is_empty() or (on("combat") and combat.in_fight()):
		return
	var path: String = _warm_q[0]
	if path.ends_with("_c.png"):
		var st = main.get("_stick")
		var still: bool = not (st is Vector2 and (st as Vector2).length() > 0.08)
		_warm_wait += delta
		if not still and _warm_wait < 4.0:
			return
	_warm_wait = 0.0
	_warm_q.pop_front()
	_warm_done[path] = load(path)


## how many move pictures were loaded ahead (tests)
func warmed() -> int:
	return _warm_done.size()


var _kp := {}
func _keys() -> void:
	for k in [KEY_P, KEY_O, KEY_M, KEY_T, KEY_Y, KEY_J, KEY_C, KEY_B]:
		var down := Input.is_physical_key_pressed(k)
		if down and not _kp.get(k, false):
			match k:
				KEY_P: press("photo")
				KEY_O: press("photo_shot")
				KEY_M: press("unmute" if sound.muted else "mute")
				KEY_C: note(press("chalk"))
				KEY_B: note(press("beacon"))
				KEY_T, KEY_Y:
					var n: Array = people.near(4.0)
					if not n.is_empty():
						press(("talk:" if k == KEY_T else "ask:") + n[0]["id"])
				KEY_J:
					var mk := markers()
					if not mk.is_empty() and not (mk[0]["items"] as Array).is_empty():
						note(press(mk[0]["items"][0][1]))
		_kp[k] = down


func note(t: String) -> void:
	if t == "":
		return
	notes.append(t)
	if notes.size() > 20:
		notes.pop_front()
	noted.emit(t)


## another ship took the first one's place (her pictures came late): her own care and repair
## own: how she was left, when he goes over to another of his ships ({} = as she was built)
func new_ship(own = null) -> void:
	kit.name_stores()
	if own == null and main.sk.systems.is_empty() == not (wear is V3ShipSys):
		return
	var was: Dictionary = wear.save_state() if own == null else own
	remove_child(wear)
	wear.queue_free()
	var st: ShipState = kit.brask
	var shelf := st.supplies.items.duplicate()
	if own != null:                         # nothing of the other ship's condition clings to her
		var fresh := ShipState.new()
		for k in ["parts", "fuel", "power", "air", "lights_on"]:
			st.set(k, fresh.get(k))
	wear = V3Wear.new() if main.sk.systems.is_empty() else V3ShipSys.new()
	add_child(wear)
	wear.setup(main, self)
	if own == null or not was.is_empty():
		wear.load_state(was)
		if own != null and (was.has("sys") or main.sk.systems.is_empty()):
			st.supplies.items = shelf           # (a new ship comes with spares: once, not at every visit)
	save.loaded.erase("wear")               # (register hands what was read at start to a new section: that was then)
	save.register("wear", wear.save_state, wear.load_state)


## is this system running? (play_off= switches)
func on(n: String) -> bool:
	return not off.has(n)


func _sleep(nd: Node) -> void:
	if nd == null:
		return
	nd.set_process(false)
	nd.set_physics_process(false)
	for c in nd.get_children():
		_sleep(c)


## floating icons near the captain, nearest first (people, jobs, crew)
func markers() -> Array:
	var out: Array = []
	if on("jobs"):
		out.append_array(jobs.markers())
	if on("cargo"):
		out.append_array(cargo.markers())
	out.append_array(scan.markers())
	if on("ore"):
		out.append_array(ore.markers())
	if on("crew"):
		out.append_array(crew.markers())
	if on("wear") and wear.has_method("markers"):
		out.append_array(wear.markers())           # her systems, each on its own spot
	if main.sk.decks != null and main.sk.decks.main != null:
		out.append_array(main.sk.decks.markers())  # her lift, ladders and the pilot's seat
	if main.city != null:
		out.append_array(main.city.markers())      # the house in the street: stairs, the bar, the clinic, a bed
	if on("kit"):
		for km in kit.markers():
			if km["key"] == "kit_brask":
				km["items"] = km["items"] + (body.ship_items() if on("body") else []) + (wear.ship_items() if on("wear") else []) + (ore.ship_items() if on("ore") else [])
			out.append(km)
	if on("body"):
		out.append_array(body.markers())
	if on("camp"):
		out.append_array(camp.markers())
	if on("ground"):
		out.append_array(ground.markers())
	if on("cave"):
		out.append_array(cave.markers())
	if on("combat"):
		out.append_array(combat.markers())
	if on("breaks"):
		out.append_array(breaks.markers())
	if on("ideas"):
		out.append_array(ideas.markers())
	if on("asks"):
		out.append_array(asks.markers())
	for pr in (people.near(6.0) if on("people") else []):
		out.append({"key": "person_" + pr["id"], "pos": people.pos_of(pr) + Vector3(0, 2.0, 0), "icon": "talk",
			"r": V3People.TALK_R, "items": people.items_for(pr) + (body.trade_items(pr) if on("body") else []), "name": pr["name"], "role": pr["role"], "node": people.node_of(pr)})
	var cp: Vector3 = main.captain.global_position
	out.sort_custom(func(a, b): return (a["pos"] as Vector3).distance_to(cp) < (b["pos"] as Vector3).distance_to(cp))
	return out


## hold-ring items for one person (townsperson, crew member or Kesh), found by their node; [] if none in reach
func person_items(node: Node) -> Array:
	for m in markers():
		if m.get("node") == node:
			return m["items"]
	return []


func self_items() -> Array:
	var out: Array = []
	for n in ["cargo", "ore", "ground", "cave", "combat", "body", "kit", "world", "crew", "roles", "asks"]:
		if on(n):
			out.append_array(get(n).self_items())
	return out


## hooks the valley asks every frame: walking pace from the load, no running when overloaded, kneel while working
const _PACE := ["kit", "cargo", "ore", "body", "ground", "combat", "cave", "surface"]


func speed_factor() -> float:
	var k := 1.0
	for n in _PACE:
		if on(n):
			k *= get(n).speed_factor()
	return k


func can_run() -> bool:
	for n in _PACE:
		if on(n) and not get(n).can_run():
			return false
	return true


## every step on foot: where he may go (steep ground stops him, ropes let him climb)
func step(from: Vector3, to: Vector3) -> Vector3:
	var p := ground.step(from, to) if on("ground") else to
	return cave.step(from, p) if on("cave") else p


## may the valley slide him along a wall to here? The same limits as step(), without its notes or falls: no steep
## ground, no drops, not into the pit, the squeeze or the crawl he could not walk into (valley_main._slide)
func slide_ok(from: Vector3, to: Vector3) -> bool:
	var mv := Vector2(to.x - from.x, to.z - from.z)
	if on("ground") and main.ground.kinds_at(from.x, from.z).g <= 0.06 and ground.rope_near(to).is_empty():
		var s := ground.slope_at(from, mv)
		if s > V3Ground.UP_MAX or s < -V3Ground.DOWN_MAX:
			return false
	if on("cave"):
		return cave.slide_ok(from, to)
	return true


## ------------------------------------------------------------------ where the Brask may set down
## Slice polish 12-21 (flying play-through): LAND set her down anywhere: on Halden's roofs, in the rocks, across the
## creek, half into the butte, and the parked picture (drawn on flat ground) clipped through it all and the captain
## walked down her ramp into rock. The quality bar: the 58 m Brask must fit where she lands. land_check(at) tests her
## whole top-down outline (she always lands nose east) for buildings, rock, rocks and trees, water, the rover and
## uneven ground; land_near(at) finds the nearest open ground for Ines to point him at.
const LAND_STEP := 2.5
var _land_pts: Array = []          ## her outline every LAND_STEP m: [local offset (x east, y = world z), clearance m]

func _land_outline() -> Array:
	if not _land_pts.is_empty():
		return _land_pts
	var top: Dictionary = main.pieces.piece(main.sk.pic).get("top", {})
	if top.is_empty():
		for x in range(-24, 27, 3):
			for z in range(-8, 11, 3):
				_land_pts.append([Vector2(x, z), 0.0])
		return _land_pts
	var img: Image = MetalLook.picture(top["img"])
	if img.is_compressed():
		img.decompress()
	var sz := Vector2(top["size"][0], top["size"][1])
	var x := -sz.x * 0.5
	while x <= sz.x * 0.5:
		var z := -sz.y * 0.5
		while z <= sz.y * 0.5:
			var u := clampi(int((x / sz.x + 0.5) * img.get_width()), 0, img.get_width() - 1)
			var v := clampi(int((z / sz.y + 0.5) * img.get_height()), 0, img.get_height() - 1)
			var c := img.get_pixel(u, v)
			if c.a > 0.5:
				_land_pts.append([Vector2(x, z), c.g * 24.0])     # g = the underside's height (as valley _solid reads it)
			z += LAND_STEP
		x += LAND_STEP
	return _land_pts


## {ok, why}: may she set down with her middle here? The rule is the valley's land_blocked() (rocks big enough to
## matter, buildings, the butte and mesa, steep ground; the pad always); this adds water and the rover under her
func land_check(at: Vector2) -> Dictionary:
	if main.has_method("land_blocked"):
		var bad: String = main.land_blocked(at)
		if bad != "":
			return {"ok": false, "why": bad}
	var rv = main.get("rover")
	var pts := _land_outline().duplicate()
	pts.append([Vector2(main.sk.foot.x, main.sk.foot.z), 0.0])          # the ramp's foot: where he walks down
	for e in pts:
		var p: Vector2 = at + (e[0] as Vector2)
		if main.ground.kinds_at(p.x, p.y).g > 0.08:
			return {"ok": false, "why": "water"}
		if main.ground.lava_near(p.x, p.y, 4.0):
			return {"ok": false, "why": "lava"}
		if rv != null and rv.visible and not rv._checking and rv.blocks(Vector3(p.x, 0.0, p.y)):
			return {"ok": false, "why": "rover"}
	return {"ok": true, "why": ""}


## the nearest place she fits, searched in rings out to `reach` m (null if none)
func land_near(at: Vector2, reach := 160.0):
	var r := 12.0
	while r <= reach:
		var n := maxi(8, int(TAU * r / 12.0))
		for i in n:
			var q := at + Vector2(r, 0).rotated(TAU * i / n)
			# a spot with room round it, so holding her within a few metres of it still fits
			if _roomy(q):
				return q
		r += 12.0
	return null


func _roomy(q: Vector2) -> bool:
	if not land_check(q)["ok"]:
		return false
	for i in 8:
		if not land_check(q + Vector2(6, 0).rotated(TAU * i / 8.0))["ok"]:
			return false
	return true


const LAND_WHY := {"rock": "the rock's too close", "buildings": "there are buildings under us", "rocks": "there are rocks under her belly", "trees": "there are trees under us",
	"water": "that's water under us", "lava": "that's lava under us", "rover": "the rover's under us", "uneven": "the ground's too uneven for the gear",
	"another ship": "your other ship stands there", "something in the way": "there's something in the way under us", "rocks under her": "there are big rocks under her",
	"rock under her": "that's the rock face under her", "too steep": "the ground's too steep for the gear"}

## the line Ines says when LAND is refused here
func land_refusal(at: Vector2, why: String) -> String:
	var t := "Not here, captain: %s." % LAND_WHY.get(why, why if why != "" else "she won't fit")
	var q = land_near(at)
	if q == null:
		return t + " Nowhere close fits her. Find open flat ground."
	var d: Vector2 = q - at
	return t + " There's open ground about %d m %s." % [roundi(d.length() / 5.0) * 5, screen_way(d)]


## a ground direction in words as he sees it on screen (camera-up is about north-east): "up and to the left"
func screen_way(d: Vector2) -> String:
	var cam: Basis = main.rig.camera.global_basis
	var r := Vector2(cam.x.x, cam.x.z).normalized()
	var u := Vector2(-cam.z.x, -cam.z.z).normalized()
	var sx := d.dot(r)
	var sy := d.dot(u)
	var way := ""
	if absf(sy) > absf(sx) * 0.5:
		way = "up" if sy > 0.0 else "down"
	if absf(sx) > absf(sy) * 0.5:
		way += ("_" if way != "" else "") + ("right" if sx > 0.0 else "left")
	var words := {"up": "up the screen", "down": "down the screen", "left": "to the left", "right": "to the right",
		"up_left": "up and to the left", "up_right": "up and to the right", "down_left": "down and to the left",
		"down_right": "down and to the right"}
	return words.get(way, "near")


## the crash monitor's account of how the last session ended ("" when there is nothing to tell)
func crash_report() -> String:
	if black_box == null or black_box.verdict.is_empty():
		return ""
	return black_box.report_text()


## the parked Brask's nav lights + ramp glow (valley_main._shared asks)
func ship_lights() -> bool:
	return wear.lights() if on("wear") else true


## deep water: may he swim into it? (a heavy pack keeps him out)
func can_swim() -> bool:
	if not on("ground") or ground.can_swim():
		return true
	ground.swim_block_note()
	return false


func stance() -> int:
	var st := 0
	for n in ["kit", "body", "combat", "cave", "camp"]:
		if on(n):
			st = maxi(st, get(n).stance())
	if main != null and main.get("stance_pick") != null and main.get("low_up") != true:
		st = maxi(st, int(main.stance_pick))         # his own crouch (Action's STANCE row, interface 12-21)
	return st


## extra small lights for the glow pass (beacons)
func lamps() -> Array:
	var out: Array = []
	for n in ["kit", "body", "combat", "cave", "camp", "encounters", "rides", "mine", "lava"]:
		if on(n):
			out.append_array(get(n).lamps())
	return out


## body numbers for the device (water, food, rest, health, canteen, temp, injury, effects [[name, warn]], camp)
func body_status() -> Dictionary:
	return body.status()


## the Brask's parts for the device: [{part, name, read, value, dirty, spare, tool}]
func ship_report() -> Array:
	return wear.report()


func inventory() -> Dictionary:
	return kit.inventory()


func journal() -> Dictionary:
	var cl := []
	for c in V3People.CLUES:
		if people.clues_known.has(c["id"]):
			cl.append({"place": c["place"], "text": c["text"], "from": people.told_by.get(c["id"], "")})
	return {"job": jobs.status_line(), "board": jobs.board_lines(), "clues": cl, "credits": jobs.credits,
		"standing": jobs.standing, "jobs_done": jobs.done_count, "crew": crew.roster(), "heard": people.log.slice(-8),
		"places": world.places().filter(func(p): return p["known"]), "field_guide": world.field_guide(),
		"waypoint": world.waypoint_line(), "factions": factions.rows(), "fight": combat.fight(),
		"cave": cave.journal()}


# ------------------------------------------------------------------ for the interface
func press(id: String) -> String:
	if cave != null and cave.walk_first(id):
		return ""                         # he goes to it, and does it there (Grigor 12-30)
	var t := _press(id)
	if moves != null and on("moves"):
		moves.pressed(id, t)              # his hands do it too
	return t


func _press(id: String) -> String:
	match id:
		"save":
			return "Saved." if save_now() else "Saving is off for this link."
		"new_game":
			save.wipe()
			save.on = false
			get_tree().reload_current_scene()
			return "New game."
		"photo":
			set_photo(not photo)
			return "Photo mode." if photo else ""
		"photo_shot":
			return take_shot()
		"mute":
			sound.muted = true
			save_now()
			return "Sound off."
		"unmute":
			sound.muted = false
			save_now()
			return "Sound on."
	if id.begins_with("talk:") and jobs.book.folk.has(id.substr(5)):
		jobs.book.talk(id.substr(5))
		return ""
	if id.begins_with("talk:") or id.begins_with("ask:") or id.begins_with("say:"):
		return people.press(id)
	if id.begins_with("job"):
		return jobs.press(id)
	if id.begins_with("crew"):
		return crew.press(id)
	if id.begins_with("cargo_"):
		return cargo.press(id)
	if id.begins_with("scan_dig:"):
		return scan.dig(id.substr(9))
	if id.begins_with("ore_"):
		return ore.press(id)
	if id.begins_with("asks"):
		return asks.press(id)
	if id.begins_with("idea"):
		return ideas.press(id)
	if id.begins_with("role_"):
		return roles.press(id)
	var head := id.split(":")[0]
	if head in ["drink", "eat", "rest", "heal", "camp", "camp_strike", "sleep", "fill", "murk", "forage", "scrap", "sample", "buy", "sell"]:
		return body.press(id)
	if head in ["camp_cook", "camp_charge", "camp_go"]:
		return camp.press(id)
	if head in ["scan", "scan_ship", "scan_life", "scan_focus", "guide", "guide_off"]:
		return world.press(id)
	if head in ["status", "fire_rule", "aim", "search", "let_go", "stash", "help_up", "cover_me", "tactic", "reload"]:
		return combat.press(id)
	if head.begins_with("cave_") or head in ["lamp_set", "lamp_take"]:
		return cave.press(id)
	if head == "city":
		return main.city.press(id) if main.city != null else ""
	if head == "deck":
		return main.sk.decks.press(id) if main.sk.decks != null else ""
	if id == "sys:sit":
		main.board_ship()
		return ""
	if head in ["rope_rig", "rope_take"]:
		return ground.press(id)
	if head == "ride":
		return rides.press(id)
	if head == "brk":
		return breaks.press(id)
	if head == "care":
		return care.press(id)
	if head in ["repair", "clean", "ship_lights", "sys"]:
		return wear.press(id)
	for k in ["kit_", "haz", "find:", "tool:", "tool_stop", "look:", "chalk", "beacon"]:
		if id.begins_with(k):
			return kit.press(id)
	return ""


func actions() -> Array:
	return []


func clock_text() -> String:
	var h: float = main.hour
	return "Day %d · %02d:%02d" % [day, int(h), int(fmod(h, 1.0) * 60.0)]


func status() -> Dictionary:
	return {"saved_at": save.last_saved, "continued": continued, "day": day, "muted": sound.muted, "photo": photo,
		"sound_ready": sound.progress(), "saving": save.on}


## photo mode: the HUD goes, the hour holds, the world keeps moving (grass, water, animals)
func set_photo(on: bool) -> void:
	if on == photo:
		return
	photo = on
	var hud = main.get("hud")
	if hud == null:
		hud = main.get("_hud")
	if hud is CanvasItem or hud is CanvasLayer:
		hud.visible = not on
	if on:
		_photo_time_run = main.time_run
		main.time_run = false
	else:
		main.time_run = _photo_time_run


## a still of the screen: saved to user://photos/ and, on the web, handed to the browser as a download
func take_shot() -> String:
	var img := get_viewport().get_texture().get_image()
	if img == null:
		return ""
	DirAccess.make_dir_recursive_absolute("user://photos")
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var path := "user://photos/v3-%s.png" % stamp
	img.save_png(path)
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(img.save_png_to_buffer(), "human-citizen-%s.png" % stamp, "image/png")
	return path
