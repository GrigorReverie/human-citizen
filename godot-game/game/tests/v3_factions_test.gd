extends SceneTree
## Who thinks what of him (12-31, V3Factions): a job done in one town is known there at once, reaches its friends and enemies a
## day later, is told once in every other town, changes what the boards pay, and is still so after a save.
##   godot --headless --fixed-fps 30 --path . -s res://tests/v3_factions_test.gd
var main
var f := 0
var fails := 0

func ok(b: bool, what: String) -> void:
	if not b:
		fails += 1
	print(("PASS " if b else "FAIL ") + what)

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "10", "time_run": "0", "play_off": "ideas", "zoom": "22"})
	root.add_child(main)

func _process(_d) -> bool:
	f += 1
	if f == 60:
		_all()
		print("FAILS ", fails)
		quit()
	return false

func _all() -> void:
	var play = main.play
	var fa: V3Factions = play.factions
	for p in WideLand.BUILD:
		if WideLand.BUILD[p].has("gen"):
			ok(V3Factions.table().has(V3Factions.owner(p)), "%s belongs to %s" % [fa.name_of(p), V3Factions.table().get(V3Factions.owner(p), {}).get("name", "nobody")])
	ok(fa.rows().size() == 2, "at the start he knows the Watch and the Scour: %s" % [fa.rows().map(func(r): return [r["id"], r["view"]])])
	ok(is_equal_approx(fa.pay("w_mill"), 1.0) and fa.gossip("w_mill") == "", "a stranger is paid the going rate and nobody talks about him")
	# every recipe, every ending, told in whole sentences
	for r in JobBook.RECIPES:
		for how in ["good", "word", "half", "gave"]:
			fa.deeds.clear()
			fa.did("w_dunecamp", r, how, {"who": "Pim", "where": "the dead line", "thing": "a box of seeds"})
			var d: String = fa.deeds[0]["d"] if not fa.deeds.is_empty() else "?"
			ok(fa.deeds.size() == 1 and not "{" in d, "%s, %s: you %s" % [r, how, d])
	for x in [fa.liked, fa.town]:
		x.clear()
	fa.due.clear()
	fa.deeds.clear()
	for i in 3:
		fa.did("w_shoulder", "find", "good", {"who": "Pim"})
	ok(fa.standing("w_shoulder") > 20.0 and fa.rep("security") == 0.0, "Shoulder relay knows at once (%.0f), the Watch not yet" % fa.standing("w_shoulder"))
	ok(fa.pay("w_shoulder") > 1.05, "and pays better: x%.2f" % fa.pay("w_shoulder"))
	ok(fa.gossip("halden") == "", "no gossip on the same day")
	play.day += 1
	ok(fa.rep("security") > 2.0 and fa.rep("traders") > 2.0 and fa.rep("outlaws") < -60.0 and fa.rep("outlaws") > -70.0,
		"a day later: Watch %.1f, Guild %.1f, Scour %.1f" % [fa.rep("security"), fa.rep("traders"), fa.rep("outlaws")])
	var told := {}
	for p in ["halden", "w_mill", "w_dunecamp", "w_saltworks", "w_steps"]:
		var g := fa.gossip(p)
		ok(g != "" and not "{" in g, "%s: %s" % [p, g])
		told[g] = true
	ok(told.size() >= 3, "%d ways of saying it" % told.size())
	ok(fa.gossip("w_shoulder") == "", "not told where it happened")
	for i in 5:
		fa.did("w_steps", "haul", "gave", {"where": "Tarrow Mill"})
	ok(fa.offers("w_steps", 4) == 1 and fa.offers("w_shoulder", 4) == 4 and fa.pay("w_steps") < 0.95, "five times let down, Steps has one job left for him, at x%.2f" % fa.pay("w_steps"))
	ok(fa.first_tie("w_steps") < 0.0 and fa.first_tie("w_shoulder") > 0.0, "strangers there are cooler, at the relay warmer")
	play.day += 1
	print("   sour: ", fa.gossip("w_mill"))
	var tl := V3Tales.new(play.story)
	ok(tl.holds("rep>20", {"place": "w_shoulder"}) and not tl.holds("rep>0", {"place": "w_steps"}) and tl.holds("rep:pilots>5", {}), "talk scripts can ask")
	play.world.known["w_shoulder"] = 1.0
	play.world.known["w_steps"] = 1.0
	for r in fa.rows():
		print("   ", r["name"], " · ", r["view"], " · ", r["text"])
	ok(fa.rows().size() >= 4, "the device lists those he has had to do with")
	# the save
	var s = JSON.parse_string(JSON.stringify(fa.save_state()))
	var fb := V3Factions.new(play)
	fb.load_state(s)
	ok(is_equal_approx(fb.standing("w_steps"), fa.standing("w_steps")) and fb.gossip("w_steps") == fa.gossip("w_steps"), "a save keeps it all")
	# a real board
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	ok(play.jobs.book.offers_for("w_steps", 4, rng).size() == 1, "one job on the board at Steps")
	var near := fa.near_town(play.world.PLACES["w_tarn"]["at"], "halden")
	ok(near == "w_mill", "nearest town to Sennet Tarn: " + near)
