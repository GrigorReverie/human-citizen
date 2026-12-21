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
var crew: V3Crew
var kit: V3Kit
var body: V3Body
var wear: V3Wear
var ground: V3Ground
var world: V3World
var combat: V3Combat
var cave: V3Cave
var props: V3Props
var cargo: V3Cargo
var black_box: V3BlackBox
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


## called by valley_main right after reading its link options: may fill at= / t= / rover_at= from the save
## Where the cave is entered: round 7, the open end of the slot canyon in the butte north of the valley floor (the
## slot runs north-east from here to the dark mouth; the valley floor is south of this point).
static func cave_mouth() -> Vector2:
	return Vector2(ValleyMap.CAVE.x - 6.0, ValleyMap.CAVE.y + 1.0)


## the foot of the south cliff band (the old cave's place): the steep ground for the climbing rope
static func cliff_foot() -> Vector2:
	return Vector2(ValleyMap.CAVE_OLD.x, ValleyMap.creek_z(ValleyMap.CAVE_OLD.x) * 0.35 + 236.0)


static func pre_load(opts: Dictionary, tree: SceneTree) -> PlaySave:
	var s := PlaySave.new()
	var in_test: bool = tree != null and tree.get_script() != null
	s.pre_load(opts, in_test)
	return s


func setup(m: Node3D, pre: PlaySave = null) -> void:
	main = m
	name = "Play"
	if pre != null:
		save = pre
	continued = not save.loaded.is_empty()
	sound = PixelSound.new()
	add_child(sound)
	sound.setup(m, self)
	SoundMix.apply()
	people = V3People.new()
	add_child(people)
	people.setup(m, self)
	people.said.connect(func(w, n, t): said.emit(w, n, t))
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
	body = V3Body.new()
	add_child(body)
	body.setup(m, self)
	wear = V3Wear.new()
	add_child(wear)
	wear.setup(m, self)
	ground = V3Ground.new()
	add_child(ground)
	ground.setup(m, self)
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
	black_box = V3BlackBox.new()
	black_box.play = self
	add_child(black_box)
	var bo = m.get("opts")
	black_box.setup(m, bo if bo is Dictionary else {})
	save.register("people", people.save_state, people.load_state)
	save.register("jobs", jobs.save_state, jobs.load_state)
	save.register("crew", crew.save_state, crew.load_state)
	save.register("kit", kit.save_state, kit.load_state)
	save.register("body", body.save_state, body.load_state)
	save.register("wear", wear.save_state, wear.load_state)
	save.register("ground", ground.save_state, ground.load_state)
	save.register("world", world.save_state, world.load_state)
	save.register("combat", combat.save_state, combat.load_state)
	save.register("cave", cave.save_state, cave.load_state)
	save.register("props", props.save_state, props.load_state)
	save.register("cargo", cargo.save_state, cargo.load_state)
	save.register("flags", func(): return flags, func(d): if typeof(d) == TYPE_DICTIONARY: flags = d)
	_pending = save.loaded.duplicate(true)
	day = int(_pending.get("day", 1))
	sound.muted = bool(_pending.get("muted", false))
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
	var c: Dictionary = _pending.get("captain", {})
	if c.has("fx"):
		var f := Vector2(float(c["fx"]), float(c["fz"]))
		if f.length() > 0.1:
			main.captain.facing = f.normalized()
			main.cs.facing = f.normalized()
	var sh: Dictionary = _pending.get("ship", {})
	if sh.is_empty():
		return
	if bool(sh.get("parked", true)):
		var at := Vector3(float(sh.get("x", 0.0)), float(sh.get("y", 0.0)), float(sh.get("z", 0.0)))
		if Vector2(at.x, at.z).length() > 1.0:
			main._ship_at = Vector3(at.x, main.ground.height_at(at.x, at.z), at.z)
			main._set_parked_picture_at(main._ship_at)
	else:
		main._ship_at = Vector3(float(sh.get("x", 0.0)), float(sh.get("y", 0.0)), float(sh.get("z", 0.0)))
		main._take_off(true)
		if main.core != null:
			main.core.pos = Vector2(float(sh.get("x", 0.0)), float(sh.get("z", 0.0)))
			main.core.y = float(sh.get("fy", main.core.y))
			main.core.h = float(sh.get("h", 0.0))


# ------------------------------------------------------------------ the save
func state() -> Dictionary:
	var cap: Node3D = main.captain
	var d := {"hour": main.hour, "day": day, "muted": sound.muted}
	var cp := cap.position
	if not cap.visible:
		# aboard the ship or the rover: he comes back standing beside it
		var t: Node3D = main.rig.target if main.rig.target != null else cap
		cp = t.global_position + Vector3(-6, 0, 4)
		if main._parked and kit != null:
			cp = kit.ramp() + Vector3(-1.5, 0, 1.5)      # never inside the hull (interface thread 12-20: it trapped him)
	d["captain"] = {"x": cp.x, "z": cp.z, "fx": cap.facing.x, "fz": cap.facing.y}
	if main._parked:
		d["ship"] = {"parked": true, "x": main._ship_at.x, "y": main._ship_at.y, "z": main._ship_at.z}
	elif main.core != null:
		d["ship"] = {"parked": false, "x": main.core.pos.x, "z": main.core.pos.y, "fy": main.core.y, "h": main.core.h, "y": main._ship_at.y}
	var rv = main.get("rover")
	if rv != null:
		var rp: Vector3 = rv.position
		if main.get("_rover_hold") != null:         # riding in the flying Brask's hold: saved where she took off
			rp = main._ship_at + main._rover_hold[0]
		d["rover"] = {"x": rp.x, "z": rp.z, "h": rv.heading}
	return d


func save_now() -> bool:
	return save.write(state())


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
		var parked: bool = main._parked
		if _auto >= PlaySave.AUTO_S or parked != _was_parked:
			_auto = 0.0
			save_now()
		_was_parked = parked
	_keys()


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


## floating icons near the captain, nearest first (people, jobs, crew)
func markers() -> Array:
	var out: Array = []
	out.append_array(jobs.markers())
	out.append_array(cargo.markers())
	out.append_array(crew.markers())
	for km in kit.markers():
		if km["key"] == "kit_brask":
			km["items"] = km["items"] + body.ship_items() + wear.ship_items()
		out.append(km)
	out.append_array(body.markers())
	out.append_array(ground.markers())
	out.append_array(cave.markers())
	out.append_array(combat.markers())
	for pr in people.near(6.0):
		out.append({"key": "person_" + pr["id"], "pos": people.pos_of(pr) + Vector3(0, 2.0, 0), "icon": "talk",
			"r": V3People.TALK_R, "items": people.items_for(pr) + body.trade_items(pr), "name": pr["name"], "role": pr["role"], "node": people.node_of(pr)})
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
	return cargo.self_items() + ground.self_items() + cave.self_items() + combat.self_items() + body.self_items() + kit.self_items() + world.self_items() + crew.self_items()


## hooks the valley asks every frame: walking pace from the load, no running when overloaded, kneel while working
func speed_factor() -> float:
	return kit.speed_factor() * cargo.speed_factor() * body.speed_factor() * ground.speed_factor() * combat.speed_factor() * cave.speed_factor()


func can_run() -> bool:
	return kit.can_run() and cargo.can_run() and body.can_run() and ground.can_run() and combat.can_run() and cave.can_run()


## every step on foot: where he may go (steep ground stops him, ropes let him climb)
func step(from: Vector3, to: Vector3) -> Vector3:
	return cave.step(from, ground.step(from, to))


## the crash monitor's account of how the last session ended ("" when there is nothing to tell)
func crash_report() -> String:
	if black_box == null or black_box.verdict.is_empty():
		return ""
	return black_box.report_text()


## the parked Brask's nav lights + ramp glow (valley_main._shared asks)
func ship_lights() -> bool:
	return wear.lights()


## deep water: may he swim into it? (a heavy pack keeps him out)
func can_swim() -> bool:
	if ground.can_swim():
		return true
	ground.swim_block_note()
	return false


func stance() -> int:
	return maxi(maxi(maxi(kit.stance(), body.stance()), combat.stance()), cave.stance())


## extra small lights for the glow pass (beacons)
func lamps() -> Array:
	return kit.lamps() + body.lamps() + combat.lamps() + cave.lamps()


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
		"waypoint": world.waypoint_line(), "factions": combat.factions(), "fight": combat.fight(),
		"cave": cave.journal()}


# ------------------------------------------------------------------ for the interface
func press(id: String) -> String:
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
	if id.begins_with("talk:") or id.begins_with("ask:") or id.begins_with("say:"):
		return people.press(id)
	if id.begins_with("job"):
		return jobs.press(id)
	if id.begins_with("crew"):
		return crew.press(id)
	if id.begins_with("cargo_"):
		return cargo.press(id)
	var head := id.split(":")[0]
	if head in ["drink", "eat", "rest", "heal", "camp", "camp_strike", "sleep", "fill", "forage", "scrap", "sample", "buy", "sell"]:
		return body.press(id)
	if head in ["scan", "scan_life", "scan_focus", "guide", "guide_off"]:
		return world.press(id)
	if head in ["status", "fire_rule", "aim", "search", "let_go", "stash", "help_up", "cover_me", "tactic"]:
		return combat.press(id)
	if head.begins_with("cave_") or head in ["lamp_set", "lamp_take"]:
		return cave.press(id)
	if head in ["rope_rig", "rope_take"]:
		return ground.press(id)
	if head in ["repair", "clean", "ship_lights"]:
		return wear.press(id)
	for k in ["kit_", "find:", "tool:", "tool_stop", "look:", "chalk", "beacon"]:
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
