extends SceneTree
## Walkable decks (world round 9-10): the arched footbridge over the creek below the forest clearing, the jetty out
## over the seep pool and the stepping stones keep his feet dry over water (no wading, no swimming). Shots with out=DIR.
## Run with --fixed-fps 30.
var main
var f := 0
var fails := 0
var out := ""
var spots := []
var i := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "16.5", "time_run": "0", "at": "1833,209", "zoom": "30", "hud": "0"})
	root.add_child(main)

func shot(n: String) -> void:
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
		root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])

func _process(_d):
	f += 1
	if f == 5:
		var sc = main.scatter
		ok(sc.decks.size() >= 3, "three decks: bridge, jetty, stones (%d)" % sc.decks.size())
		for d in sc.decks:
			spots.append(d["c"])
		var b: Vector3 = sc.decks[0]["c"]
		var top: float = sc.deck_y(b.x, b.z)
		ok(not is_nan(top) and top > main.ground.height_at(b.x, b.z) + 0.8, "bridge middle stands up over the creek (%.2f over the bed)" % (top - main.ground.height_at(b.x, b.z)))
		ok(is_nan(sc.deck_y(b.x + 3.0, b.z)), "beside the bridge is water, not deck")
		ok(main.ground.kinds_at(b.x, b.z).g > 0.3, "there is deep water under the bridge (%.2f)" % main.ground.kinds_at(b.x, b.z).g)
	if f >= 10 and i < spots.size():
		var c: Vector3 = spots[i]
		var k := f - 10 - i * 100
		if k == 0:
			main.captain.position = Vector3(c.x, c.y + 1.0, c.z + 0.4)
			main._stick_id = 99
			main._stick = Vector2.ZERO
		if k == 90:
			var dy: float = main.scatter.deck_y(main.captain.position.x, main.captain.position.z)
			ok(not is_nan(dy) and absf(main.captain.position.y - dy) < 0.05, "deck %d: he stands on the planks (y %.2f deck %.2f)" % [i, main.captain.position.y, dy])
			ok(main.cs.sink < 0.01 and main.cs.ground != &"wade", "deck %d: dry feet" % i)
			if main.play != null:
				ok(not main.play.ground.swimming, "deck %d: not swimming" % i)
			shot("deck_%d" % i)
			i += 1
	if f > 10 + spots.size() * 100 + 5 and spots.size() > 0:
		print("DONE fails=%d" % fails)
		quit(1 if fails > 0 else 0)
	return false
