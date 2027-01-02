class_name V3Testing
extends RefCounted
## TESTING (Grigor 12-31: "on my watch ... it says test, maybe we can turn on test, which will give me at the top a button for
## a menu for different things such as teleporting, going to places, changing weather, adding credits, changing reputation,
## spawning an enemy camp nearby"). Switched on YOU; the wrench at the top of the screen opens pixel/ui/v3_test_menu.gd,
## which draws what rows() says and hands every tap to press().
##
## His real game is safe: switching it on puts a copy of the save aside (PlaySave.COPY). "Back to my game" reads that copy
## back; it stays until he goes back to it or keeps the test game in its place. A game that doesn't save has nothing to copy.
##
## A new thing to try out = one entry in rows() and one line in press(). A row: {k: sec | row | chip | step | flip | note,
## id, label, value, icon, on, sub}. chip: two to a line. step: - and + (id:-1, id:1). flip: On / Off.

const FLAGS := "user://v3_testing.json"
const TABS := [["go", "globe", "Go to"], ["world", "weather", "World"], ["you", "you", "You"], ["rep", "crew", "Rep"], ["make", "danger", "Events"], ["ships", "ship", "Ships"]]
const WEATHER := [["off", "Clear"], ["rain", "Rain"], ["pour", "Downpour"], ["fog", "Fog"], ["0", "Light sandstorm"], ["1", "Heavy sandstorm"], ["2", "Blackout"]]
const HOURS := [["Dawn", 5.6], ["Morning", 8.0], ["Noon", 12.5], ["Afternoon", 17.0], ["Dusk", 19.2], ["Night", 22.0]]
const CLOCKS := [["Stopped", 0.0], ["Normal", 1.0], ["Fast", 20.0]]
const REP_STEP := 20.0
const NOT_ITEMS := ["cell_flat"]
const SURE_S := 5.0                  # s a second tap counts as "yes, I'm sure"
const CAMP_AT := Vector2(100, 170)   # m from him: out of their sight, in his

var main
var play
var on := false
var safe := false                    # nothing hurts him, he needs no water, food or rest
var clock := 1.0                     # how fast the day goes by
var _sure := ""
var _sure_ms := 0
var _job_n := 0


func _init(m, p) -> void:
	main = m
	play = p
	if _remembers() and FileAccess.file_exists(FLAGS):
		var d = JSON.parse_string(FileAccess.get_file_as_string(FLAGS))
		if d is Dictionary:
			on = bool(d.get("on", false))
			safe = on and bool(d.get("safe", false))


## (a scripted test starts with testing off, unless it saves)
func _remembers() -> bool:
	return main.get_tree().get_script() == null or play.save.on


func _write() -> void:
	if not _remembers():
		return
	var f := FileAccess.open(FLAGS, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"on": on, "safe": safe}))
		f.close()


# ------------------------------------------------------------------ on and off, his real game
func flip() -> String:
	if on:
		on = false
		safe = false
		clock = 1.0
		_write()
		return "Testing is off." + (" Your real game is still kept: Back to my game, on this page." if play.save.has_copy() else "")
	var kept: bool = play.save.has_copy()
	if play.save.on and not kept:
		if not play.save_now() or not play.save.keep_copy():
			return "Couldn't keep a copy of your game just now. Try again in a moment."
	on = true
	_write()
	if play.save.on:
		return "Testing is on: the wrench at the top. Your real game is kept safe."
	return "Testing is on: the wrench at the top. This game isn't being saved."


## when the kept game was left: "Day 3 · 14:20"
func kept_line() -> String:
	var d: Dictionary = play.save.copy_head()
	if d.is_empty():
		return ""
	var h := float(d.get("hour", 0.0))
	return "Day %d · %02d:%02d" % [int(d.get("day", 1)), int(h), int(fmod(h, 1.0) * 60.0)]


func _again(id: String) -> bool:
	var now := Time.get_ticks_msec()
	var yes := _sure == id and now - _sure_ms < SURE_S * 1000.0
	_sure = "" if yes else id
	_sure_ms = now
	return yes


func asks(id: String) -> bool:
	return _sure == id and Time.get_ticks_msec() - _sure_ms < SURE_S * 1000.0


func back() -> String:
	if not play.save.has_copy():
		return "There's no other game to go back to."
	if not _again("back"):
		return "Everything since you turned Testing on goes. Tap again to go back."
	if not play.save.restore_copy():
		return "Couldn't read your game back. It is still kept."
	on = false
	safe = false
	_write()
	play.save.on = false                     # (nothing of the test game is written over it on the way out)
	CityStreet.visit = 0
	main.get_tree().reload_current_scene.call_deferred()
	return ""


func keep() -> String:
	if not _again("keep"):
		return "Your old game goes and this one takes its place. Tap again to keep this one."
	play.save.drop_copy()
	play.save_now()
	if play.save.on:
		play.save.keep_copy()                # (testing goes on: from here)
	return "This is your game now."


# ------------------------------------------------------------------ what the menu shows
func rows(tab: String) -> Array:
	match tab:
		"go": return _go_rows()
		"world": return _world_rows()
		"you": return _you_rows()
		"rep": return _rep_rows()
		"make": return _make_rows()
		"ships": return _ship_rows()
	return []


static func _sec(t: String) -> Dictionary:
	return {"k": "sec", "label": t}


## (asked for again each time the menu opens: the planet's numbers move along with him)
func opened() -> void:
	_places = main.jump_spots() if main.city == null and main.has_method("jump_spots") else []

var _places := []


func _spots() -> Array:
	return _places


func _go_rows() -> Array:
	if main.city != null:
		return [{"k": "row", "id": "street", "label": "Back to your game", "icon": "back"}, {"k": "note", "label": "You're in the city street. The other places open when you're back."}]
	var out := []
	if play.world.waypoint != null:
		out.append({"k": "row", "id": "jump:way", "label": "To my waypoint", "sub": "%s, %s" % [play.world.waypoint_name, play.world.waypoint_line()] if play.world.waypoint_name != "" else play.world.waypoint_line(), "icon": "waypoint"})
	for i in _places.size():
		if _places[i]["id"] == "halden":
			out.append({"k": "row", "id": "jump:%d" % i, "label": "Home to Halden", "icon": "home"})
	out.append({"k": "note", "label": "Or tap any spot on the map or globe, then Jump here."})
	var group := ""
	var s := _spots()
	for i in s.size():
		if String(s[i]["group"]) != group:
			group = String(s[i]["group"])
			out.append(_sec(group))
		out.append({"k": "chip", "id": "jump:%d" % i, "label": s[i]["name"]})
	out.append(_sec("City"))
	out.append({"k": "row", "id": "street", "label": "The first city street", "icon": "city"})
	return out


func _world_rows() -> Array:
	var out := []
	out.append({"k": "row", "id": "speed", "label": "Speed check", "sub": "Stand where it lags. The picture flickers for 15 s", "icon": "bolt"})
	if main.storm != null:
		out.append(_sec("Weather: " + main.storm.now_name()))
		for w in WEATHER:
			out.append({"k": "chip", "id": "sky:" + w[0], "label": w[1], "on": _sky() == w[0]})
	out.append(_sec("Time of day: %02d:%02d" % [int(main.hour), int(fmod(main.hour, 1.0) * 60.0)]))
	for h in HOURS:
		out.append({"k": "chip", "id": "hour:%s" % h[1], "label": h[0]})
	out.append(_sec("How fast time goes"))
	for c in CLOCKS:
		out.append({"k": "chip", "id": "clock:%s" % c[1], "label": c[0], "on": is_equal_approx(clock, c[1])})
	out.append(_sec("Map"))
	out.append({"k": "row", "id": "reveal", "label": "Show the whole map", "icon": "map"})
	out.append(_sec("Screen"))
	out.append({"k": "flip", "id": "readout", "label": "Speed readout", "icon": "bolt", "on": main.show_readout})
	out.append(_sec("This game"))
	if play.save.on:
		out.append({"k": "row", "id": "save", "label": "Save now", "icon": "cargo"})
	if play.save.has_copy():
		out.append({"k": "row", "id": "back", "label": "Tap again to go back" if asks("back") else "Back to my game", "sub": kept_line(), "icon": "back", "on": asks("back")})
		out.append({"k": "row", "id": "keep", "label": "Tap again to keep it" if asks("keep") else "Keep this one instead", "sub": "Your old game goes", "icon": "lock", "on": asks("keep")})
	else:
		out.append({"k": "note", "label": "This game isn't being saved."})
	return out


func _sky() -> String:
	var s = main.storm
	return str(s.level) if s.on else String(s.rain_node.kind) if s.rain_node.on else "off"


func _you_rows() -> Array:
	var out := [_sec("Credits: %d" % play.jobs.credits)]
	for e in [["1000", "+1,000"], ["10000", "+10,000"], ["-1000", "-1,000"], ["none", "Empty pockets"]]:
		out.append({"k": "chip", "id": "cr:" + e[0], "label": e[1]})
	out.append(_sec("Body"))
	out.append({"k": "flip", "id": "safe", "label": "Nothing hurts me", "icon": "health", "on": safe})
	out.append({"k": "row", "id": "well", "label": "Fit and fed", "sub": "Health, water, food and rest full", "icon": "medkit"})
	out.append(_sec("Traits and skills"))
	for k in V3Story.START:
		out.append({"k": "step", "id": "skill:" + k, "label": play.story.label_of(k), "value": "%d of %d" % [play.story.lvl[k], V3Story.LEVEL_MAX]})
	out.append(_sec("Put in my pack"))
	for id in Items.TABLE:
		if not id in NOT_ITEMS:
			var n: int = play.kit.pack.count(id)
			out.append({"k": "chip", "id": "item:" + id, "label": Items.name_of(id), "value": str(n) if n > 0 else ""})
	return out


func _rep_rows() -> Array:
	var out := [_sec("Towns"), {"k": "step", "id": "town:halden", "label": "Halden Flats", "value": "%d" % roundi(play.jobs.standing)}]
	for p in play.factions.town:
		out.append({"k": "step", "id": "town:" + p, "label": play.factions.name_of(p), "value": "%d" % roundi(play.factions.town[p])})
	out.append(_sec("Factions"))
	for f in V3Factions.table():
		var v: float = play.factions.rep(f)
		out.append({"k": "step", "id": "rep:" + f, "label": V3Factions.table()[f]["name"], "value": "%d" % roundi(v), "sub": V3Factions.view(v)})
	out.append({"k": "note", "label": "Only the one you change moves. Their friends and enemies don't hear of it."})
	return out


func _make_rows() -> Array:
	var out := [_sec("Near you"),
		{"k": "row", "id": "raiders", "label": "Scour camp", "sub": "Four armed raiders, about 130 m off", "icon": "danger"},
		{"k": "row", "id": "meet:ride", "label": "Broken-down pickup", "sub": "On the nearest road", "icon": "drive"},
		{"k": "row", "id": "meet:open", "label": "Stranger out in the open", "icon": "person"}]
	if V3Combat.CAMP != V3Combat.HOME or play.combat.cleared:
		out.append({"k": "row", "id": "raiders_home", "label": "Scour back at the wreck", "icon": "wreck"})
	out.append(_sec("Jobs"))
	out.append({"k": "row", "id": "job", "label": "Give me a job", "sub": "A different one each time", "icon": "journal"})
	if not play.jobs.active.is_empty():
		out.append({"k": "row", "id": "drop", "label": "Drop my job", "sub": String(play.jobs.active["title"]), "icon": "close"})
	out.append({"k": "row", "id": "board", "label": "New jobs on the board", "icon": "board"})
	out.append(_sec("In Halden"))
	if play.on("ideas"):
		out.append({"k": "chip", "id": "idea:door", "label": "Depot door jams"})
		out.append({"k": "chip", "id": "idea:pump", "label": "Water pump fails"})
	out.append({"k": "row", "id": "talks", "label": "Try the talks", "sub": "The recorder is in your hand", "icon": "talk"})
	if play.on("asks"):
		out.append({"k": "row", "id": "asks", "label": "Squad requests start over", "icon": "crew"})
	return out


func _ship_rows() -> Array:
	var out := [_sec("Bring here")]
	for k in _kinds():
		out.append({"k": "chip", "id": "ship:" + k.id, "label": k.title})
	if main.rover != null:
		out.append({"k": "chip", "id": "rover", "label": "Rover"})
	if main.fleet.on:
		out.append({"k": "row", "id": "ships_home", "label": "Ships back to Halden", "icon": "pad"})
	if main.rover is OutriderRover:
		out.append(_sec("Rover drawn as"))
		for l in OutriderRover.LOOKS:
			out.append({"k": "chip", "id": "rlook:" + l[0], "label": l[1], "on": main.rover.look == l[0]})
	if main.rover != null and play.on("breaks"):
		out.append(_sec("Break the rover"))
		for l in [["tyre", "Tyre"], ["radiator", "Radiator"], ["battery", "Battery"], ["belt", "Belt"], ["fuel", "Fuel line"], ["brakes", "Brakes"], ["spring", "Spring"], ["body", "Wheel arch"], ["none", "Mend it all"]]:
			out.append({"k": "chip", "id": "brk:" + l[0], "label": l[1], "on": l[0] != "none" and play.breaks.care.faults.keys().any(func(f): return VehicleCare.sort_of(f) == l[0])})
	out.append(_sec("%s: fuel %d%%" % [main.sk.title, roundi(play.kit.brask.fuel * 100.0)]))
	out.append({"k": "chip", "id": "fuel", "label": "Fill the tank"})
	out.append({"k": "chip", "id": "fix", "label": "Good as new"})
	out.append({"k": "chip", "id": "low", "label": "Nearly empty"})
	out.append({"k": "chip", "id": "worn", "label": "Worn out"})
	out.append(_sec("Squad"))
	out.append({"k": "row", "id": "squad", "label": "Away team to me", "sub": "They're beside you at once", "icon": "crew"})
	out.append({"k": "row", "id": "squad_up", "label": "Everyone back on their feet", "icon": "health"})
	return out


## every ship he has, the one in use first
func _kinds() -> Array:
	return [main.sk] + main.fleet.others.map(func(e): return e["kind"])


# ------------------------------------------------------------------ what a tap does
## returns what to say; closes(id) says whether the menu makes way for it
func press(id: String) -> String:
	var a := id.get_slice(":", 0)
	var b := id.get_slice(":", 1) if id.contains(":") else ""
	var by := int(id.get_slice(":", 2)) if id.get_slice_count(":") > 2 else 0
	match a:
		"street": return CityStreet.travel(main, main.city == null)
		"jump":
			if b == "way":
				return jump_to_waypoint()
			var s := _spots()
			return jump(s[int(b)]["ll"], String(s[int(b)]["name"])) if int(b) < s.size() else ""
		"sky":
			main.storm.ask(b)
			return "The sky is clearing." if b == "off" else ""
		"hour":
			main.hour = float(b)
		"clock":
			clock = float(b)
		"reveal": return reveal()
		"readout":
			main.show_readout = not main.show_readout
		"speed":
			SpeedCheck.start(main, func(t): main.hud.toast(t, 8.0))
			return "Stand still for 15 seconds."
		"save": return play.press("save")
		"back": return back()
		"keep": return keep()
		"cr":
			play.jobs.credits = 0 if b == "none" else maxi(0, play.jobs.credits + int(b))
		"safe":
			safe = not safe
			_write()
			if safe:
				well()
		"well":
			well()
			return "Fit and fed."
		"skill":
			play.story.lvl[b] = clampi(int(play.story.lvl[b]) + by, 0, V3Story.LEVEL_MAX)
		"item":
			if play.kit.pack.add(b, 1) <= 0:
				return "No room in your pack for that."
		"town":
			if b == "halden":
				play.jobs.standing = clampf(play.jobs.standing + by * REP_STEP, 0.0, 100.0)
			else:
				play.factions.town[b] = clampf(float(play.factions.town[b]) + by * REP_STEP, -100.0, 100.0)
		"rep":
			play.factions._add(b, by * REP_STEP)
		"raiders": return raiders()
		"raiders_home":
			if not _camp_free():
				return "Your job is at their camp. Drop it first."
			play.combat.cleared = false
			V3Combat.CAMP = Vector2.INF              # (put up again even where it stood)
			play.combat.pitch(V3Combat.HOME)
			return "The Scour are back by the wreck."
		"meet": return meet(b)
		"job": return give_job()
		"drop":
			play.jobs.abandon()
		"board":
			play.jobs._refresh(true)
			play.jobs._add_book()
			return "New jobs on the board in Halden."
		"idea": return play.press("idea_test:" + b)
		"talks": return play.story.try_out()
		"asks":
			play.asks.load_state({})
			return "Every errand, walk and favour is new again."
		"ship": return bring_ship(b)
		"rover": return bring_rover()
		"rlook": main.rover.set_look(b)
		"ships_home": return main.fleet.home_again()
		"fuel":
			play.kit.brask.fuel = 1.0
			if play.wear.get("batt") != null:
				play.wear.batt = 1.0
		"low":
			play.kit.brask.fuel = 0.06
		"fix", "worn":
			var st: ShipState = play.kit.brask
			for k in play.wear.dirt:
				play.wear.dirt[k] = 0.0 if a == "fix" else 0.8
			for k in st.parts:
				st.parts[k] = 1.0 if a == "fix" else 0.3
			if a == "fix" and play.wear.get("faults") != null:
				play.wear.faults.clear()
			return "She's as good as new." if a == "fix" else "Everything aboard is worn out."
		"brk": return play.breaks.break_now(b)
		"squad": return squad_here()
		"squad_up":
			play.combat.crew_down.clear()
			play.combat.crew_hits.clear()
			play.care.hurt.clear()
			for n in play.care.tired:
				play.care.tired[n] = 0.0
			return "Everyone is back on their feet."
	return ""


## does the menu shut itself for this one, so that he sees what it did?
func closes(id: String) -> bool:
	return id.get_slice(":", 0) in ["street", "jump", "raiders", "meet", "ship", "rover", "brk", "ships_home", "squad", "idea", "talks", "speed"]


# ------------------------------------------------------------------ places
func jump(ll: Vector2, name := "") -> String:
	if not main.has_method("jump_to"):
		return "The jump isn't in this build yet."
	if main.city != null:
		return "Go back to your game first."
	var t: String = main.jump_to(ll)
	return t if t != "" else name + "." if name != "" else ""


func jump_to_waypoint() -> String:
	var wp = play.world.waypoint
	if wp == null:
		return "Tap a spot on the map first."
	var pl: Planet = main.ground.planet
	if pl == null:
		return "This world has no globe to jump on."
	return jump(pl.lat_lon(wp.x, wp.y), play.world.waypoint_name if play.world.waypoint_name != "Waypoint" else "")


func reveal() -> String:
	var w: V3World = play.world
	w.seen.fill(255)
	w.seen_wide.fill(255)
	for id in w.PLACES:
		if not w.known.has(id):
			w.known[id] = w.hours()
	w.rough.clear()
	return "Every place round Halden is on your map."


func well() -> void:
	var b: V3Body = play.body
	b.hp = 1.0
	b.wound = 0.0
	b.injury = &""
	b.bad = 0.0
	b.water = 1.0
	b.food = 1.0
	b.rest = 1.0
	b.canteen = b.canteen_max()


# ------------------------------------------------------------------ people and trouble near him
func _him() -> Vector2:
	if main.aloft.on:
		return Vector2(main.where().x, main.where().z)
	var t: Node3D = main.captain if main.captain.visible else main.rig.target
	return Vector2(t.global_position.x, t.global_position.z)


## on the ground, out in the open: what is asked for can stand near him
func _outside() -> String:
	if main.city != null:
		return "Go back to your game first."
	if not main.landed() and main.rig.target != main.rover:
		return "Land first."
	if play.cave != null and play.cave.inside:
		return "Come out of the cave first."
	return ""


func _point_to(at: Vector2, what: String) -> String:
	play.world.waypoint = at
	play.world.waypoint_name = what
	var d := at - _him()
	return "%s, %d m %s. Your waypoint is on it." % [what, roundi(d.length() / 10.0) * 10, V3World.dir_word(d)]


func _camp_free() -> bool:
	return play.jobs.active.get("recipe", "") != "clear"


func raiders() -> String:
	var no := _outside()
	if no != "":
		return no
	if not play.on("combat"):
		return "Fights are switched off in this link."
	if not _camp_free():
		return "Your job is at their camp. Drop it first."
	var at = _ground_for(CAMP_AT, 8.0)
	if at == null:
		return "No flat, open ground near enough. Move on a little."
	V3Combat.CAMP = Vector2.INF
	play.combat.pitch(at)
	play.story.f.erase("scour_until")        # (no truce with these)
	return _point_to(at, "Scour camp")


## flat, dry, open ground between so many metres of him, r m round (null = none)
func _ground_for(far: Vector2, r: float):
	var h := _him()
	var from := randf() * TAU
	for ring in 5:
		var d := lerpf(far.x, far.y, ring / 4.0)
		for i in 20:
			var q := h + Vector2.from_angle(from + TAU * i / 20.0) * d
			if V3Encounters.town_near(q, 90.0) == "" and play.encounters._flat(q, r) and _clear(q, r):
				return q
	return null


func _clear(q: Vector2, r: float) -> bool:
	if not play.jobs.book._open(q):
		return false
	for i in 8:
		if not play.jobs.book._open(q + Vector2.from_angle(TAU * i / 8.0) * r):
			return false
	return true


func meet(kind: String) -> String:
	var no := _outside()
	if no != "":
		return no
	var t: String = play.encounters.summon(kind)
	return t if t != "" else _point_to(play.encounters.cur["at"], "Pickup" if kind == "ride" else "Stranger")


## the next one on the board, wherever he is; when they are all gone, a new board
func give_job() -> String:
	var j: V3Jobs = play.jobs
	if not j.active.is_empty():
		return "Drop the job you hold first."
	if j.offers.is_empty():
		j._refresh(true)
		j._add_book()
	if j.offers.is_empty():
		return "Nobody has work right now."
	_job_n += 1
	j.accept(_job_n % j.offers.size())
	return ""                                # (the job says so itself)


# ------------------------------------------------------------------ ships, the rover, the squad
func bring_ship(id: String) -> String:
	var no := _outside()
	if no != "":
		return no
	var i: int = main.fleet.index(id)
	if not main.fleet.at_ease() or main.rover != null and main.rover.aboard:
		return "Step out and stand clear of the ship first."
	if i >= 0:
		if not main.fleet.others[i]["up"]:
			return "She's still on her way. A few seconds."
	var kd: ShipKind = main.sk if i < 0 else main.fleet.others[i]["kind"]
	if main._rover_hold != null:
		return "The rover is in her hold. Drive it out first."
	if i >= 0:
		main.fleet._trade(i)
	play._land_pts = []                      # (her outline, not the other one's)
	var at = _berth(kd)
	if at == null:
		return "She doesn't fit anywhere near you. Find flat, open ground."
	main._ship_at = Vector3(at.x, main.ground.height_at(at.x, at.y), at.y)
	main._set_parked_picture_at(main._ship_at)
	main._unstick()
	var d: Vector2 = at - _him()
	return "%s is %d m %s." % [kd.title, roundi(d.length()), V3World.dir_word(d)]


func _berth(kd: ShipKind):
	var h := _him()
	var half := maxf(kd.half.size.x, kd.half.size.y) * 0.5
	for ring in 14:
		var d := half + 6.0 + ring * 9.0
		for i in 20:
			var q := h + Vector2.from_angle(TAU * i / 20.0 + ring * 0.13) * d
			if Rect2(kd.half.position + q, kd.half.size).grow(3.0).has_point(h):
				continue
			if play.land_check(q)["ok"]:
				return q
	return null


func bring_rover() -> String:
	var no := _outside()
	if no != "":
		return no
	var r = main.rover
	if r.aboard:
		return "You're in it."
	if main._rover_hold != null:
		return "It's in her hold."
	if not main.captain.visible:
		return "Step out first."
	if main.jumper == null:
		main.jump_spots()                    # (it knows how to find room for things)
	var h := _him()
	var q: Vector2 = main.jumper._free(h + Vector2(-7, 8), 3.2)
	main.jumper._rover_to(q)
	r.auto_to = null
	main._unstick()
	main.hf.mark_dirty()
	return "The rover is %d m %s." % [roundi(q.distance_to(h)), V3World.dir_word(q - h)]


func squad_here() -> String:
	var no := _outside()
	if no != "":
		return no
	if not main.captain.visible or main.in_ship(main.captain.position) != "":
		return "Step out first."
	if main.rover != null and main.rover.crew_aboard() > 0:
		return "Some of them are in the rover. Let them out first."
	play.crew.join_team()
	var k := 0
	for n in play.crew.members():
		var nd: Node3D = play.crew.node_of(n)
		if nd == null or play.combat.crew_down.has(n):
			continue
		var h := _him()
		var q := h + Vector2.from_angle(TAU * k / 7.0) * 2.6
		for t in 24:
			if play.jobs.book._open(q):
				break
			q = h + Vector2.from_angle(TAU * k / 7.0 + t * 2.4) * (2.6 + t * 0.4)
		nd.global_position = Vector3(q.x, main.ground.height_at(q.x, q.y), q.y)
		nd.visible = true
		play.crew.order(n, "follow")
		k += 1
	return ""
