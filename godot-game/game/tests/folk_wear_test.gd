extends SceneTree
## Townsfolk clothing: a world's clothes are worn by that world's people only (Grigor 12-21 23:20Z), and Halden's people
## really have them on. xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --path . -s res://tests/folk_wear_test.gd --fixed-fps 30
var ok := 0
var bad := 0


func check(name: String, cond: bool, note := "") -> void:
	if cond:
		ok += 1
	else:
		bad += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("  " + note if note != "" else ""))


func _initialize() -> void:
	run()


func run() -> void:
	# --- the rule
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var worn := {}
	for i in 240:
		var w := FolkLooks.pick("tessaly", rng, worn)
		worn[w] = int(worn.get(w, 0)) + 1
	check("a crowd uses the whole wardrobe evenly", worn.size() == 12 and worn.values().min() == 20 and worn.values().max() == 20, str(worn))
	check("another world never gets these clothes", FolkLooks.of_home("pell").is_empty() and FolkLooks.pick("pell", rng) == "")
	var homes := {}
	for i in 1000:
		var h := FolkLooks.home_for("pell", ["tessaly"], rng)
		homes[h] = int(homes.get(h, 0)) + 1
	check("a few travellers from here do show up there", homes.has("tessaly") and homes["tessaly"] < 150 and homes["pell"] > 850, str(homes))
	var alone := true
	for i in 200:
		alone = alone and FolkLooks.home_for("pell", [], rng) == "pell"
	check("no travellers named, no travellers seen", alone)
	check("unknown looks are refused", FolkLooks.pack_of("folk_pell/a1") == "" and FolkLooks.pack_of("folk_tessaly/zz") == "" and FolkLooks.pack_of("crew_rook") == "")
	# --- in the town
	var main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "15", "at": "104,-19", "zoom": "40", "time_run": "0"})
	root.add_child(main)
	for i in 90:
		await process_frame
	var tf = main.folk
	var dressed := 0
	var moving_ok := true
	var clash := 0
	var tall := []
	for f in tf.folk:
		var cs: CaptainSprite = f["cs"]
		if cs._outfit_now().begins_with("folk_tessaly/"):
			dressed += 1
		for mv in ["idle", "walk", "run", "wade", "swim", "cold_idle", "flinch", "crouch"]:
			moving_ok = moving_ok and cs._name_of(mv).begins_with("folk_tessaly/")
		var s: Dictionary = CaptainSprite._packed.get(cs._outfit_now() + "/idle", {})
		if not s.is_empty():
			tall.append(float(s["ch"]) / float(s["pxm"]))
		for g in tf.folk:
			if g != f and cs._outfit_now() != "" and f["node"].visible and g["node"].visible and g["cs"]._outfit_now() == cs._outfit_now() and f["node"].position.distance_to(g["node"].position) < 8.0:
				clash += 1
	check("everyone in Halden is dressed", dressed == tf.folk.size(), "%d of %d" % [dressed, tf.folk.size()])
	check("no move flips anyone back to the captain's clothes", moving_ok)
	var right := 0
	for f in tf.folk:
		var pid := ""
		for q in main.play.people.people:
			if q["folk"] == f:
				pid = String(q["id"]).rstrip("0123456789")
		if pid != "" and String(f["cs"].get_meta("folk")) == "folk_tessaly/" + String(tf.WEAR[pid]):
			right += 1
	check("everyone wears what goes with their name", right == tf.folk.size(), "%d of %d" % [right, tf.folk.size()])
	check("nobody stands beside their twin", clash == 0, str(clash))
	check("they are people-sized", not tall.is_empty() and tall.min() > 1.4 and tall.max() < 2.3, "%s" % [tall])
	# --- what happens to him happens to them (Grigor 12-29)
	var one: CaptainSprite = tf.folk[5]["cs"]
	CaptainSprite.water_near = true
	one.ground = &"wade"
	var own := []
	for i in 3:
		await process_frame
	for w in FolkLooks.of_home("tessaly"):
		CaptainSprite._folk_here(w)
		CaptainSprite._folk_moves(w)
		for mv in ["run", "wade", "swim", "tread", "mud", "cold_walk", "cold_idle", "dust_walk", "wind_idle", "rain_walk"]:
			if not CaptainSprite._packed.has(w + "/" + mv):
				own.append(w.get_file() + " " + mv)
	check("they wade, swim, sink in mud, shiver and lean into dust and rain in their own clothes", own.is_empty(), str(own))
	var old := []
	for w in FolkLooks.of_home("tessaly"):
		for mv in ["talk", "wave", "point", "pickup", "work", "carry", "carry_idle", "drink", "rest", "limp", "slope_up", "slope_down", "faint", "down", "getup", "pant_idle", "heat_idle"]:
			if not CaptainSprite._packed.has(w + "/" + mv):
				old.append(w.get_file() + " " + mv)
	check("they talk, wave, carry, rest, limp and faint in their own clothes", old.is_empty(), str(old))
	check("the captain keeps his own clothes", main.cs._outfit_now() == "")
	print("folk wear: %d passed, %d failed; video %.1f MB" % [ok, bad, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	quit(1 if bad else 0)
