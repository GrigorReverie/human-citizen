class_name V3Kit
extends Node
## G3 of the gameplay port: what the captain carries and what the Brask holds (Version 2's Items / Pack / Gear /
## ShipState / ToolJobs / Marks, reused as they are), finds in the valley, tool jobs on things that break, and chalk
## marks + small beacons he leaves to find his way back. Draws nothing but the marks; the interface draws the
## inventory from inventory() and sends presses to press(id).
##
## Stores (keys for kit_move): pack, brask_supplies, brask_hold, brask_locker, rover_box.
## The Brask's stores are in reach at her ramp while she is parked, and all the time while he flies her.

const RAMP_REACH := 14.0            # m from the ramp foot to reach the lockers
const ROVER_REACH := 6.0
const FIND_R := 5.0                 # a find shows its icon this close
const WORK_SLIP := 0.6              # moving this far stops a tool job
const CHALK_USES := 8               # marks per stick of chalk
const MARKS_MAX := 60

## finds: where something sensible lies. needs = tool job to get at it ("" = just take it). Respawn in game hours
## (0 = once). All positions are hand-checked against the scatter (debris trail end, camp fire, cave mouth, pool).
var FINDS := {
	"wreck_hatch": {"pos": ValleyMap.WRECK + Vector2(-16, 9), "needs": "pry", "items": {"coil": 1, "patch": 1, "filter": 1},
		"title": "Wreck hatch", "text": "The hatch gives with a shriek. Behind it: a power coil, a hull patch, an air filter.", "again": 0.0},
	"debris_crate": {"pos": ValleyMap.WRECK - Vector2(46, 13), "needs": "", "items": {"sealant": 1, "seal": 1},
		"title": "Split crate", "text": "A split crate in the scrap. Someone's repair kit, still sealed.", "again": 0.0},
	"camp_cache": {"pos": ValleyScatter.camp_fire() + Vector2(-3.5, 2.0), "needs": "", "items": {"meal": 2, "water": 2},
		"title": "Camp tin", "text": "A tin under the log: rations and water, left for whoever comes next.", "again": 72.0},
	"cave_cache": {"pos": PixelPlay.cave_mouth() + Vector2(-6, 16), "needs": "", "items": {"rope": 1, "chalk": 2},
		"title": "Climber's cache", "text": "An old climber's cache under a flat stone: a coiled rope and two sticks of chalk.", "again": 0.0},
	"pool_sample": {"pos": ValleyMap.POOL + Vector2(14, -6), "needs": "", "items": {"sample": 1},
		"title": "Seep pool", "text": "You fill a sample case at the seep. Ivo at the office will want to see this.", "again": 48.0},
}
## town things that break and need a tool: job, pay, who is glad, game hours until it breaks again
var FIXES := {
	"town_pump": {"pos": Vector2(60, -9) + Vector2(0, 3.6), "job": "bolt", "pay": 40, "who": "petr", "again": 48.0,
		"title": "Fuel pump", "broken": "The fuel pump knocks and its gauge sticks. The mount bolts have shaken loose.", "done": "The fuel pump runs smooth again."},
	"water_tower": {"pos": Vector2(70, -50) + Vector2(0, 3.0), "job": "seal", "pay": 60, "who": "ama", "again": 60.0,
		"title": "Water tower", "broken": "Water weeps from a seam at the foot of the tower.", "done": "The seam is sealed. Not a drop."},
	"garage_panel": {"pos": Vector2(157, -38) + Vector2(2.0, 7.6), "job": "fuse", "pay": 50, "who": "kofi", "again": 40.0,
		"title": "Garage door panel", "broken": "The door panel is dead. A fuse, by the smell.", "done": "The panel lights up and the door hums."},
}

var main: Node3D
var play: Node
var pack: Pack
var brask: ShipState
var rover_box: Items.Store
var gear: Gear
var tools: ToolJobs
var marks: Marks
var taken := {}                     # find id -> game hour it was emptied
var remain := {}                    # find id -> items still there (his pack was full)
var opened := {}                    # find id -> true once its tool job is done (then it is just a search)
var fixed_at := {}                  # fix id -> game hour it was mended (broken again after "again" hours)
var chalk_left := 0                 # marks left on the stick in hand
var working := ""                   # fix or find id while a tool job runs
var _work_at := Vector2.ZERO
var _vis := {}                      # mark uid -> Node3D
var _blink := 0.0
var _start_sf := 1.0


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	pack = Pack.new("field")
	for e in [["water", 1], ["meal", 1], ["lamp", 1], ["chalk", 3], ["multitool", 1], ["sidearm", 1], ["ammo", 2], ["beacon", 1], ["cell", 1], ["hazpack", 1]]:
		pack.add(e[0], e[1])
	_start_sf = pack.speed_factor()
	brask = ShipState.new()
	brask.supplies.cap = 60
	brask.hold.cap = 200
	brask.locker.cap = 30
	name_stores()
	brask.locker.add("scanner", 1)
	brask.locker.add("beacon", 4)
	brask.locker.add("rope", 1)
	brask.supplies.add("chalk", 2)
	brask.supplies.add("cell", 3)
	brask.supplies.add("filter", 1)
	rover_box = Items.Store.new("Rover box", 16)
	rover_box.add("water", 2)
	rover_box.add("lamp", 1)
	gear = Gear.new()
	tools = ToolJobs.new(pack, [brask.supplies, brask.locker, brask.hold])
	marks = Marks.new()
	chalk_left = CHALK_USES


## his stores go by the name of the ship in use (one set for all his ships: what he keeps aboard is at hand in each)
func name_stores() -> void:
	brask.name = main.sk.title
	brask.supplies.title = main.sk.title + " galley + parts shelf"
	brask.hold.title = main.sk.title + " hold"
	brask.locker.title = main.sk.title + " gear locker"


func hours() -> float:
	return play.people.game_hours()


func _cap2() -> Vector2:
	return Vector2(main.captain.global_position.x, main.captain.global_position.z)


## where the Brask's ramp foot is when she is parked (same spot the haul job loads at)
func ramp() -> Vector3:
	return main._ship_at + main.sk.store


func flying() -> bool:
	return not main._parked and not main.captain.visible and not _on_rover()


func _on_rover() -> bool:
	var r = main.get("rover")
	return r != null and r.aboard


func brask_near() -> bool:
	if flying():
		return true
	if not main._parked or not main.captain.visible:
		return false
	if main.in_ship(main.captain.global_position) != "":
		return true
	var rp := ramp()
	return _cap2().distance_to(Vector2(rp.x, rp.z)) < RAMP_REACH


func rover_near() -> bool:
	var r = main.get("rover")
	if r == null:
		return false
	if r.aboard:
		return true
	return main.captain.visible and _cap2().distance_to(Vector2(r.global_position.x, r.global_position.z)) < ROVER_REACH


func store(key: String) -> Items.Store:
	match key:
		"pack":
			return pack.store
		"brask_supplies":
			return brask.supplies
		"brask_hold":
			return brask.hold
		"brask_locker":
			return brask.locker
		"rover_box":
			return rover_box
		"odile":
			var rl = play.get("roles")
			return rl.odile_load if rl != null else null
	return null


func reachable() -> Array:
	var out := ["pack"]
	if brask_near():
		out.append_array(["brask_supplies", "brask_locker", "brask_hold"])
	if rover_near():
		out.append("rover_box")
	var rl = play.get("roles")
	if rl != null and play.on("roles") and rl._free("Odile") and rl._dist("Odile") < 8.0:
		out.append("odile")                   # she carries some of his load: her pack opens like any store
	return out


# ------------------------------------------------------------------ weight -> walking
## his walk/run speed scale: the starting kit walks at today's pace; extra load and heavy gear slow him (Pip)
func speed_factor() -> float:
	var sf := pack.speed_factor() / _start_sf
	sf -= clampf((gear.kg() - 3.0) * 0.008, 0.0, 0.2)
	return clampf(sf, 0.6, 1.0)


func carried_kg() -> float:
	return pack.kg() + maxf(gear.kg() - 2.9, 0.0)


func can_run() -> bool:
	return carried_kg() <= Pack.HEAVY_KG


# ------------------------------------------------------------------ finds + fixes
func find_ready(id: String) -> bool:
	if remain.has(id):
		return true
	if not taken.has(id):
		return true
	var again: float = FINDS[id]["again"]
	return again > 0.0 and hours() - float(taken[id]) >= again


func fix_broken(id: String) -> bool:
	return not fixed_at.has(id) or hours() - float(fixed_at[id]) >= float(FIXES[id]["again"])


func _take_find(id: String) -> String:
	var f: Dictionary = FINDS[id]
	var was_left := remain.has(id)
	var src: Dictionary = remain.get(id, f["items"])
	var got := []
	var left := {}
	opened[id] = true
	for it in src:
		var n: int = src[it]
		var k := pack.add(it, n)
		if it == "survey" and k < n:
			# a job hangs on this one: with a full pack (the pit's finds fill it) he slings the case over his shoulder,
			# the way his rope comes back with him (V3Cave.coil_rope)
			pack.store.items[it] = pack.count(it) + n - k
			k = n
		if k > 0:
			got.append("%d %s" % [k, Items.name_of(it)])
		if k < n:
			left[it] = n - k
	if left.is_empty():
		remain.erase(id)
		taken[id] = hours()
	else:
		remain[id] = left
	if got.is_empty():
		return "Your pack is full."
	var t: String = "You take the rest." if was_left else String(f["text"])
	if not left.is_empty():
		t += " Your pack is full: the rest stays here."
	play.note("Found: " + ", ".join(got))
	return t


func start_work(id: String) -> String:
	var job: String
	if FIXES.has(id):
		job = FIXES[id]["job"]
	elif FINDS.has(id):
		job = FINDS[id]["needs"]
	else:
		return ""
	var n := tools.need(job)
	if not n["ok"]:
		return n["says"]
	tools.begin(job)
	working = id
	_work_at = _cap2()
	return "%s..." % ToolJobs.JOBS[job][0]


## a tool job for another system (repairs, rock samples): done is called when it finishes
var _done_cb: Callable
func start_job(job: String, tag: String, done: Callable) -> String:
	var n := tools.need(job)
	if not n["ok"]:
		return n["says"]
	tools.begin(job)
	working = tag
	_done_cb = done
	_work_at = _cap2()
	return "%s..." % ToolJobs.JOBS[job][0]


func stop_work(why := "Stopped.") -> String:
	if working == "":
		return ""
	tools.cancel()
	working = ""
	_done_cb = Callable()
	return why


func _finish_work() -> void:
	var id := working
	working = ""
	if _done_cb.is_valid():
		var cb := _done_cb
		_done_cb = Callable()
		cb.call()
		return
	complete(id)


## a fix or a find is done (by him, or by a crew member he handed it to)
func complete(id: String, by := "") -> void:
	if FIXES.has(id):
		var f: Dictionary = FIXES[id]
		fixed_at[id] = hours()
		play.jobs.credits += int(f["pay"])
		play.people.town_deed(f["who"], 6.0)
		play.note("%s +%d cr" % [f["done"], int(f["pay"])])
		var pr = play.people.by_id.get(f["who"])
		if pr != null and play.people.shown(pr) and play.people.pos_of(pr).distance_to(main.captain.global_position) < 30.0:
			play.people.say(pr, "Thank you, Captain. That has been bothering me for days." if by == "" else "Thank you. Tell %s it runs fine now." % by)
	elif FINDS.has(id):
		play.note(_take_find(id))


## 1 = he kneels at the work (the valley asks this for the captain's pose)
func stance() -> int:
	return 1 if working != "" else 0


func work_ring() -> float:
	return tools.ring()


# ------------------------------------------------------------------ chalk + beacons
func chalk() -> String:
	if not main.captain.visible:
		return ""
	if pack.count("chalk") <= 0:
		return "No chalk in your pack."
	var f: Vector2 = main.captain.facing
	var m := marks.add("chalk", _cap2() + f * 0.9, hours(), "captain", "", "world")
	m["dir"] = f
	chalk_left -= 1
	if chalk_left <= 0:
		pack.take("chalk", 1)
		chalk_left = CHALK_USES
	_show(m)
	_trim()
	return "Chalk mark."


func drop_beacon() -> String:
	if not main.captain.visible:
		return ""
	if pack.take("beacon", 1) <= 0:
		return "No beacon in your pack. There are more in the ship's gear locker."
	var m := marks.add("beacon_s", _cap2() + main.captain.facing * 0.8, hours(), "captain", "", "world")
	_show(m)
	return "Beacon down. It blinks every two seconds."


func take_beacon(uid: int) -> String:
	for m in marks.marks:
		if int(m["uid"]) == uid and m["kind"] == "beacon_s":
			if pack.add("beacon", 1) <= 0:
				return "Your pack is full."
			marks.remove(m)
			_hide(uid)
			return "Beacon picked up."
	return ""


func _trim() -> void:
	var gone := marks.prune(hours())
	var chalks := marks.marks.filter(func(m): return m["kind"] == "chalk")
	while chalks.size() > MARKS_MAX:
		marks.remove(chalks.pop_front())
		gone += 1
	if gone > 0:
		var live := {}
		for m in marks.marks:
			live[int(m["uid"])] = true
		for uid in _vis.keys():
			if not live.has(uid):
				_hide(uid)


func _show(m: Dictionary) -> void:
	var p: Vector2 = m["pos"]
	var n := Node3D.new()
	add_child(n)
	n.position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)
	if m["kind"] == "chalk":
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.9, 0.9)
		q.orientation = PlaneMesh.FACE_Y
		mi.mesh = q
		mi.position.y = 0.04
		mi.material_override = _chalk_material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var d: Vector2 = m.get("dir", Vector2(0, -1))
		mi.rotation.y = atan2(-d.x, -d.y)
		n.add_child(mi)
	else:
		var body := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.07
		cy.bottom_radius = 0.12
		cy.height = 0.42
		body.mesh = cy
		body.position.y = 0.21
		var bm := StandardMaterial3D.new()
		bm.albedo_color = Color(0.22, 0.23, 0.24)
		bm.roughness = 0.8
		body.material_override = bm
		n.add_child(body)
		var tip := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.06
		sp.height = 0.12
		tip.mesh = sp
		tip.position.y = 0.46
		var tm := StandardMaterial3D.new()
		tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tm.albedo_color = Color(1.0, 0.25, 0.12)
		tip.material_override = tm
		tip.name = "Tip"
		n.add_child(tip)
	_vis[int(m["uid"])] = n


func _hide(uid: int) -> void:
	if _vis.has(uid):
		(_vis[uid] as Node).queue_free()
		_vis.erase(uid)


var _chalk_mat: StandardMaterial3D
func _chalk_material() -> StandardMaterial3D:
	if _chalk_mat == null:
		_chalk_mat = StandardMaterial3D.new()
		_chalk_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_chalk_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_chalk_mat.albedo_texture = _arrow_tex()
		_chalk_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_chalk_mat.albedo_color = CHALK
	return _chalk_mat


const CHALK := Color(0.93, 0.92, 0.86, 0.85)
var _arrow: ImageTexture
func _arrow_tex() -> ImageTexture:
	if _arrow:
		return _arrow
	# a rough chalk arrow, 16 px (hand-drawn look at game pixel size), pointing up the texture = his facing
	var rows := [
		"0000000110000000",
		"0000001111000000",
		"0000011111100000",
		"0000111111110000",
		"0001110110111000",
		"0011000110001100",
		"0000000110000000",
		"0000000110000000",
		"0000000110000000",
		"0000000110000000",
		"0000000110000000",
		"0000001111000000",
		"0000000000000000",
		"0000000000000000",
		"0000000000000000",
		"0000000000000000"]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var on: bool = rows[y][x] == "1"
			var rough := 0.75 + 0.25 * float((x * 7 + y * 13) % 5) / 4.0
			img.set_pixel(x, y, Color(1, 1, 1, rough if on else 0.0))
	_arrow = ImageTexture.create_from_image(img)
	return _arrow


## small world lights for the halo pass: the beacons' blink (same format as the valley's glow lamps)
func lamps() -> Array:
	var on := fmod(_blink, 2.0) < 0.5
	var out := []
	for m in marks.marks:
		if m["kind"] == "beacon_s" and _vis.has(int(m["uid"])):
			var n: Node3D = _vis[int(m["uid"])]
			out.append([n.position + Vector3(0, 0.5, 0), Color(1.0, 0.22, 0.1) * (1.8 if on else 0.25), 7.0, 0.0])
	return out


# ------------------------------------------------------------------ per frame
## the sprite set his torso calls for: spacesuit, armour (the grey combat suit), hazmat, or "" (clothes)
## the captain's look from what he wears (Grigor 12-22 22:10Z: three steps per suit): torso and legs of one suit =
## the whole suit; a suit torso (or the plate cuirass) without its legs = "<suit>_top" (its helmet comes with it);
## only a suit helmet = "<suit>_helm" over his clothes. Gloves go with the torso, boots with the legs.
const LOOK_OF := {"ps": "suit", "ar": "armour", "em": "hazmat"}


func sprite_outfit() -> String:
	if gear == null:
		return ""
	return look_of(gear.worn)


static func look_of(worn: Dictionary) -> String:
	var fam := func(slot: String) -> String:
		return Gear.family(worn[slot]) if worn.has(slot) and worn[slot] != null and String(worn[slot]) != "" else ""
	var t: String = fam.call("top")
	if not LOOK_OF.has(t) and fam.call("armour") == "ar":
		t = "ar"
	var l: String = fam.call("legs")
	var h: String = fam.call("helmet")
	if LOOK_OF.has(t):
		return LOOK_OF[t] if l == t else LOOK_OF[t] + "_top"
	if LOOK_OF.has(h):
		return LOOK_OF[h] + "_helm"
	return ""


func _process(delta: float) -> void:
	if main == null or play.people == null:
		return
	_blink += delta
	# Grigor 12-21: what he puts on shows on him (the outfit sheets people/captain/<outfit>/, picked by the torso)
	if main.cs:
		var o := sprite_outfit()
		if main.cs.outfit != o:
			main.cs.outfit = o
	if _chalk_mat:
		# chalk is not a light: at night it reads faintly blue-grey, as the ground does
		var nt: float = clampf(float(main.get("night")), 0.0, 1.0)
		_chalk_mat.albedo_color = Color(CHALK.r * lerpf(1.0, 0.36, nt), CHALK.g * lerpf(1.0, 0.38, nt), CHALK.b * lerpf(1.0, 0.48, nt), CHALK.a)
	var on := fmod(_blink, 2.0) < 0.5
	for m in marks.marks:
		if m["kind"] == "beacon_s" and _vis.has(int(m["uid"])):
			var tip := (_vis[int(m["uid"])] as Node3D).get_node_or_null("Tip")
			if tip:
				tip.visible = on
	if working != "":
		var st = main.get("_stick")
		if not main.captain.visible or _cap2().distance_to(_work_at) > WORK_SLIP or (st is Vector2 and st.length() > 0.2):
			play.note(stop_work())
		elif tools.work(delta):
			_finish_work()
	# walking past his own chalk keeps it fresh; a sweep of old ones now and then
	if main.captain.visible and Engine.get_process_frames() % 30 == 0:
		marks.visit(_cap2(), 4.0, hours())
		if Engine.get_process_frames() % 600 == 0:
			_trim()


# ------------------------------------------------------------------ the packed hazmat suit
## Grigor 12-24 05:31Z: "Maybe that could be a small packable item to carry at all times, so that it can be quickly
## pulled up in case of an emergency, in the same way the squad mates were able to pull up theirs." One space in the
## pack (1.6 kg). Putting it on takes a short moment and goes on in steps like the crew's (hood, torso, legs), never
## a snap; his clothes stay under it and come back when he packs it away again.
const HAZ_STEP := 0.9
var haz_under := {}              ## worn top / legs / helmet under the packed suit (empty = not wearing it)


func haz_wearing() -> bool:
	return not haz_under.is_empty()


func haz_toggle() -> String:
	if main.auto_busy():
		return ""
	if haz_wearing():
		main._auto_what = "Packing the hazmat suit"
		main._auto = [{"k": "wait", "dur": HAZ_STEP}, {"k": "call", "fn": func(): _haz_piece("legs", false)},
			{"k": "wait", "dur": HAZ_STEP}, {"k": "call", "fn": func(): _haz_piece("top", false)},
			{"k": "wait", "dur": HAZ_STEP}, {"k": "call", "fn": func(): _haz_piece("helmet", false); _haz_done(false)}]
		return "Packing the suit away."
	if Gear.family(String(gear.worn.get("top", "cl_top"))) == "em" and gear.worn.get("top", "") != "":
		return "Already in a hazmat suit."
	if pack.count("hazpack") <= 0:
		return "No packed suit on you. There are spares in the ship's suit locker."
	pack.take("hazpack", 1)
	haz_under = {"top": gear.worn.get("top", ""), "legs": gear.worn.get("legs", ""), "helmet": gear.worn.get("helmet", "")}
	main._auto_what = "Pulling on the hazmat suit"
	main._auto = [{"k": "wait", "dur": HAZ_STEP * 0.6}, {"k": "call", "fn": func(): _haz_piece("helmet", true)},
		{"k": "wait", "dur": HAZ_STEP}, {"k": "call", "fn": func(): _haz_piece("top", true)},
		{"k": "wait", "dur": HAZ_STEP}, {"k": "call", "fn": func(): _haz_piece("legs", true); _haz_done(true)}]
	return "Pulling the hazmat suit on."


func _haz_piece(slot: String, on: bool) -> void:
	if on:
		gear.worn[slot] = "em_" + slot
	else:
		var was: String = String(haz_under.get(slot, ""))
		if was == "":
			gear.worn.erase(slot)
		else:
			gear.worn[slot] = was


func _haz_done(on: bool) -> void:
	if on:
		gear.suit_air = maxf(gear.suit_air, 1.0)
		main.hud_say("Hazmat suit sealed.")
	else:
		haz_under = {}
		pack.add("hazpack", 1)
		main.hud_say("Suit packed away.")


# ------------------------------------------------------------------ for the interface
func markers() -> Array:
	var out := []
	if not main.captain.visible:
		return out
	var cp := _cap2()
	var y := func(p: Vector2, h: float) -> Vector3:      # on the floor he stands on: the sunken hall lies under the ground's height
		return play.cave._y(p, h) if play.get("cave") != null and play.cave.inside else Vector3(p.x, main.ground.height_at(p.x, p.y) + h, p.y)
	if brask_near() and not (main.sk.spots.any(func(s): return s["id"] == "locker") and main.in_ship(main.captain.global_position) in ["hold", "cabin"]):
		var rp := ramp()
		out.append({"title": main.sk.title + " stores", "key": "kit_brask", "pos": rp + Vector3(0, 1.6, 0), "icon": "crate", "r": RAMP_REACH,
			"items": [["LOCKERS", "kit_open:brask", true], ["SUITS + ARMOUR", "kit_open:gear", false]]})
	if rover_near() and not _on_rover():
		var r: Node3D = main.rover
		out.append({"title": "Rover box", "key": "kit_rover", "pos": r.global_position + Vector3(0, 2.4, 0), "icon": "crate", "r": ROVER_REACH,
			"items": [["ROVER BOX", "kit_open:rover", true]]})
	for id in FINDS:
		var f: Dictionary = FINDS[id]
		if f.get("hidden", false):
			continue                        # reached another way (the pit bottom: by the cave's rope)
		if f.has("under") and (play.get("cave") == null or not play.cave.inside or CaveSite.id != f["under"]):
			continue                        # (in a cave: not through its roof)
		if cp.distance_to(f["pos"]) < FIND_R and find_ready(id):
			var plain: bool = f["needs"] == "" or opened.has(id) or remain.has(id)
			var label: String = "SEARCH" if plain else ToolJobs.JOBS[f["needs"]][0].to_upper()
			var press_id: String = ("find:" + id) if plain else ("tool:" + id)
			var fitems := [[label, press_id, true]]
			if not plain:
				fitems.append_array(_hand_off(String(f["needs"]), id))
			out.append({"key": "find_" + id, "pos": y.call(f["pos"], 1.2), "icon": "search", "r": FIND_R,
				"items": fitems, "title": f["title"]})
	for id in FIXES:
		var f: Dictionary = FIXES[id]
		if cp.distance_to(f["pos"]) < FIND_R and fix_broken(id):
			var j: String = f["job"]
			var items := [[ToolJobs.JOBS[j][0].to_upper(), "tool:" + id, true]]
			items.append_array(_hand_off(j, id))
			items.append(["LOOK", "look:" + id, false])
			if working == id:
				items = [["STOP", "tool_stop", true]]
			out.append({"key": "fix_" + id, "pos": y.call(f["pos"], 1.6), "icon": "wrench", "r": FIND_R, "items": items,
				"title": f["title"], "ring": work_ring() if working == id else 0.0})
	for m in marks.marks:
		if m["kind"] == "beacon_s" and cp.distance_to(m["pos"]) < 3.0:
			out.append({"title": "Beacon", "key": "beacon_%d" % int(m["uid"]), "pos": y.call(m["pos"], 0.9), "icon": "beacon", "r": 3.0,
				"items": [["TAKE THE BEACON", "beacon_take:%d" % int(m["uid"]), true]]})
	return out


## Grigor 12-23: "some of these can be done by a crew member with the knowledge, skill and tool": the one who can
## (V3Roles.who_can) gets a "<name>: do it" entry beside his own
func _hand_off(job: String, id: String) -> Array:
	var rl = play.get("roles")
	if rl == null or not play.on("roles") or rl.doing(id):
		return []
	var n: String = rl.who_can(job)
	if n == "":
		return []
	return [["%s: DO IT" % n.to_upper(), "role_do:%s:%s" % [n, id], false]]


## where a fix or find is, and its job (for a crew member sent to it)
func job_spot(id: String) -> Dictionary:
	if FIXES.has(id):
		return {"pos": FIXES[id]["pos"], "job": FIXES[id]["job"], "title": FIXES[id]["title"]}
	if FINDS.has(id):
		return {"pos": FINDS[id]["pos"], "job": FINDS[id]["needs"], "title": FINDS[id]["title"]}
	return {}


## entries for the captain's own ring
func self_items() -> Array:
	var out := []
	if pack.count("chalk") > 0:
		out.append(["CHALK MARK", "chalk", false])
	if pack.count("beacon") > 0:
		out.append(["DROP BEACON", "beacon", false])
	out.append(["PACK", "kit_open:pack", false])
	return out


func _store_view(key: String) -> Dictionary:
	var s := store(key)
	var items := []
	var on := _equipped_counts() if key == "pack" else {}
	var used := s.used()
	for e in s.list():
		var n: int = int(e[1]) - int(on.get(e[0], 0))   # the pack shows what is IN it, not what hangs on him
		if n > 0:
			items.append({"id": e[0], "name": Items.name_of(e[0]), "n": n, "kind": Items.kind_of(e[0]), "kg": Items.kg_of(e[0])})
	var cap := s.cap
	if key == "pack":
		cap -= _equip_size()
		used -= _equip_size()
	return {"key": key, "title": s.title, "cap": cap, "used": used, "kg": s.kg(), "items": items}


# ------------------------------------------------------------------ on him (Grigor 12-22: "the character on one side with
# whatever is equipped ... I can equip whatever is on one side to the other and vice versa")
## Body slots for items: in his hand, two belt pouches, a sling across the back. An item on him stays in pack.store (so
## every count() / take() in the game still finds it: the sidearm, the lamp, the med kit) but takes none of the pack's
## spaces: the store's capacity grows by what hangs on him.
const BODY_SLOTS := {"hand": ["Hand", 1], "belt1": ["Belt", 1], "belt2": ["Belt", 1], "sling": ["Sling", 2]}
var equip := {}                     # slot -> item id


func _equipped_counts() -> Dictionary:
	var out := {}
	for sl in equip:
		out[equip[sl]] = int(out.get(equip[sl], 0)) + 1
	return out


func _equip_size() -> int:
	var n := 0
	for sl in equip:
		n += Items.size_of(String(equip[sl]))
	return n


func _recap() -> void:
	pack.store.cap = int(Pack.PACKS[pack.kind][1]) + _equip_size()


## used or moved away: whatever is no longer there comes off its slot
func check_equip() -> void:
	var have := {}
	for sl in equip.keys():
		var id := String(equip[sl])
		have[id] = int(have.get(id, 0)) + 1
		if have[id] > pack.store.count(id):
			equip.erase(sl)
	_recap()


func equip_item(id: String, slot := "") -> String:
	check_equip()
	if pack.store.count(id) <= int(_equipped_counts().get(id, 0)):
		return "Not in your pack."
	var sz := Items.size_of(id)
	if slot == "":
		var order := ["hand", "belt1", "belt2", "sling"] if Items.kind_of(id) == "tool" else ["belt1", "belt2", "sling", "hand"]
		for sl in order:
			if not equip.has(sl) and int(BODY_SLOTS[sl][1]) >= sz:
				slot = sl
				break
	if slot == "" or not BODY_SLOTS.has(slot):
		return "No free slot on you for the %s." % Items.name_of(id).to_lower()
	if int(BODY_SLOTS[slot][1]) < sz:
		return "Too big for the %s." % String(BODY_SLOTS[slot][0]).to_lower()
	if equip.has(slot):
		var r := unequip(slot)
		if equip.has(slot):
			return r
	equip[slot] = id
	_recap()
	return "%s: %s." % [String(BODY_SLOTS[slot][0]), Items.name_of(id)]


## suits go on in three steps: helmet, torso (gloves with it), legs (boots with it). Grigor 12-22 22:10Z.
const WITH := {"top": "gloves", "legs": "boots"}


func _with_piece(id: String, on: bool) -> void:
	if not Gear.PIECES.has(id):
		return
	var slot: String = Gear.PIECES[id][1]
	if not WITH.has(slot):
		return
	var fam := id.split("_")[0]
	var mate := "%s_%s" % [fam, WITH[slot]]
	if on:
		if Gear.PIECES.has(mate):
			gear.wear(mate)
		elif gear.worn.has(WITH[slot]) and String(gear.worn[WITH[slot]]).split("_")[0] != "cl":
			gear.strip(WITH[slot])          # a suit's gloves/boots come off with a set that has none
	elif gear.worn.get(WITH[slot], "") == mate:
		gear.strip(WITH[slot])


## an empty top, legs or boots slot after taking a suit piece off: his own clothes go back on (never bare)
func _back_to_clothes() -> void:
	for slot in ["top", "legs", "boots"]:
		if not gear.worn.has(slot):
			gear.wear("cl_" + slot)


## change packs: what hangs on him is not part of the load that has to fit the new pack
func swap_pack(k: String) -> bool:
	var on := _equipped_counts()
	for id in on:
		pack.store.take(id, on[id])
	pack.store.cap = int(Pack.PACKS[pack.kind][1])
	var ok := pack.set_kind(k)
	_recap()
	for id in on:
		pack.store.add(id, on[id])
	return ok


func unequip(slot: String) -> String:
	if not equip.has(slot):
		return ""
	var id := String(equip[slot])
	var room := int(Pack.PACKS[pack.kind][1]) - (pack.store.used() - _equip_size())
	if room < Items.size_of(id):
		return "No room in the pack for the %s." % Items.name_of(id).to_lower()
	equip.erase(slot)
	_recap()
	return "%s into the pack." % Items.name_of(id)


## everything the inventory screen needs: the pack, the stores in reach, what he wears and what hangs in the lockers
func inventory() -> Dictionary:
	check_equip()
	var stores := {}
	for k in reachable():
		stores[k] = _store_view(k)
	var worn := {}
	for slot in gear.worn:
		worn[slot] = {"id": gear.worn[slot], "name": Gear.PIECES[gear.worn[slot]][0]}
	var lockers := {}
	if brask_near():
		for k in gear.lockers:
			var l := []
			for id in gear.lockers[k]:
				l.append({"id": id, "name": Gear.PIECES[id][0], "slot": Gear.PIECES[id][1]})
			lockers[k] = {"title": Gear.LOCKERS[k][0], "pieces": l}
	var on := {}
	for sl in BODY_SLOTS:
		on[sl] = {"title": BODY_SLOTS[sl][0], "size": BODY_SLOTS[sl][1], "id": String(equip.get(sl, "")),
			"name": Items.name_of(String(equip[sl])) if equip.has(sl) else ""}
	return {"pack": {"kind": pack.kind, "name": Pack.PACKS[pack.kind][0], "kg": pack.kg()}, "stores": stores, "on": on,
		"worn": worn, "lockers": lockers, "sealed": gear.sealed(), "outfit": gear.outfit_line(),
		"carried_kg": carried_kg(), "speed": speed_factor(), "can_run": can_run(), "chalk_left": chalk_left,
		"working": working, "ring": work_ring()}


func press(id: String) -> String:
	var a := id.split(":")
	match a[0]:
		"kit_move":
			# kit_move:<from>:<to>:<item>:<n>
			if a.size() < 5:
				return ""
			var r := reachable()
			if not r.has(a[1]) or not r.has(a[2]):
				return "Out of reach."
			var nm := int(a[4])
			if a[1] == "pack":                  # what hangs on him moves only once it is back in the pack
				nm = mini(nm, pack.store.count(a[3]) - int(_equipped_counts().get(a[3], 0)))
			var k := Items.move(store(a[1]), store(a[2]), a[3], nm) if nm > 0 else 0
			check_equip()
			return "Moved %d %s." % [k, Items.name_of(a[3])] if k > 0 else "No room."
		"kit_wear":
			if haz_wearing():
				return "Pack the hazmat suit away first."
			if not brask_near():
				return "Your suits hang in the ship."
			if not gear.wear(a[1]):
				return "Not in the lockers."
			_with_piece(a[1], true)
			return "Wearing: " + gear.outfit_line()
		"kit_strip":
			if haz_wearing():
				return "Pack the hazmat suit away first."
			if not brask_near():
				return "Take it off aboard."
			var was: String = gear.worn.get(a[1], "")
			if not gear.strip(a[1]):
				return ""
			_with_piece(was, false)
			_back_to_clothes()
			return "Stowed."
		"kit_set":
			if haz_wearing():
				return "Pack the hazmat suit away first."
			if not brask_near():
				return "Your suits hang in the ship."
			var n := gear.wear_set(a[1])
			return ("Suited up: " + gear.outfit_line()) if n > 0 else "Already on."
		"kit_pack":
			if not brask_near():
				return "Spare packs are aboard."
			var ok := swap_pack(a[1])
			return ("Now carrying the " + Pack.PACKS[a[1]][0]) if ok else "It will not all fit."
		"kit_equip":                            # kit_equip:<item>[:<slot>]
			return equip_item(a[1], a[2] if a.size() > 2 else "")
		"kit_unequip":                          # kit_unequip:<slot>
			return unequip(a[1])
		"kit_open":
			return ""                          # the interface opens its screen; nothing to change here
		"haz":
			return haz_toggle()
		"find":
			if FINDS.has(a[1]) and find_ready(a[1]):
				return _take_find(a[1])
		"tool":
			return start_work(a[1])
		"tool_stop":
			return stop_work()
		"look":
			if FIXES.has(a[1]):
				return FIXES[a[1]]["broken"]
		"chalk":
			return chalk()
		"beacon":
			return drop_beacon()
		"beacon_take":
			return take_beacon(int(a[1]))
	return ""


# ------------------------------------------------------------------ save
func save_state() -> Dictionary:
	var ms := []
	for m in marks.marks:
		var p: Vector2 = m["pos"]
		var d: Vector2 = m.get("dir", Vector2(0, -1))
		ms.append({"kind": m["kind"], "x": p.x, "z": p.y, "t": m["t"], "seen": m["seen_t"], "dx": d.x, "dz": d.y})
	return {"pack_kind": pack.kind, "pack": pack.store.items.duplicate(), "supplies": brask.supplies.items.duplicate(), "fine": brask.fine.duplicate(true),
		"hold": brask.hold.items.duplicate(), "locker": brask.locker.items.duplicate(), "rover": rover_box.items.duplicate(),
		"worn": gear.worn.duplicate(), "lockers": gear.lockers.duplicate(true), "suit_air": gear.suit_air,
		"equip": equip.duplicate(), "taken": taken.duplicate(), "remain": remain.duplicate(true), "opened": opened.duplicate(), "fixed": fixed_at.duplicate(), "chalk_left": chalk_left, "marks": ms,
		"haz_v": 1, "haz_under": haz_under.duplicate()}


func load_state(d) -> void:
	if not (d is Dictionary):
		return
	if d.get("pack") is Dictionary:
		pack.store.items = {}                  # refilled below: the old load must not stop the pack kind loading
	pack.set_kind(String(d.get("pack_kind", pack.kind)))
	var fill := func(s: Items.Store, src) -> void:
		if src is Dictionary:
			s.items = {}
			for id in src:
				s.items[id] = int(src[id])
	fill.call(pack.store, d.get("pack"))
	fill.call(brask.supplies, d.get("supplies"))
	brask.fine = {}
	if d.get("fine") is Dictionary:
		for id in d["fine"]:
			brask.fine[id] = [int(d["fine"][id][0]), int(d["fine"][id][1])]
	fill.call(brask.hold, d.get("hold"))
	fill.call(brask.locker, d.get("locker"))
	fill.call(rover_box, d.get("rover"))
	equip = (d["equip"] as Dictionary).duplicate() if d.get("equip") is Dictionary else {}
	check_equip()
	if d.get("worn") is Dictionary:
		gear.worn = d["worn"].duplicate()
	if d.get("lockers") is Dictionary:
		for k in d["lockers"]:
			gear.lockers[k] = Array(d["lockers"][k])
	gear.suit_air = float(d.get("suit_air", 1.0))
	haz_under = (d["haz_under"] as Dictionary).duplicate() if d.get("haz_under") is Dictionary else {}
	if not d.has("haz_v") and pack.count("hazpack") == 0 and haz_under.is_empty():
		pack.add("hazpack", 1)               # saves from before the packed suit: everyone carries one now
	taken = (d.get("taken", {}) as Dictionary).duplicate()
	fixed_at = (d.get("fixed", {}) as Dictionary).duplicate()
	remain = {}
	var rm = d.get("remain", {})
	if rm is Dictionary:
		for id in rm:
			var its := {}
			for it in rm[id]:
				its[it] = int(rm[id][it])
			remain[id] = its
	opened = (d.get("opened", {}) as Dictionary).duplicate()
	chalk_left = int(d.get("chalk_left", CHALK_USES))
	for uid in _vis.keys():
		_hide(uid)
	marks.marks.clear()
	for e in d.get("marks", []):
		var m := marks.add(String(e["kind"]), Vector2(float(e["x"]), float(e["z"])), float(e["t"]), "captain", "", "world")
		m["seen_t"] = float(e.get("seen", e["t"]))
		m["dir"] = Vector2(float(e.get("dx", 0)), float(e.get("dz", -1)))
		_show(m)
