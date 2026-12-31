extends "res://tests/play_cave_walk_test.gd"
## A generated cave (12-31) played on the stick like Lowhollow in play_cave_walk_test: from the land to its mouth, every
## room, the pit by rope, the squeeze to the hidden room, the finds, and out. -- cave=w_cave_root | w_cave_salt
var cid := "w_cave_root"

func _start() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("cave="):
			cid = a.substr(5)
	var c: Vector2 = WideMap.PLACES[cid]["at"]
	return "%f,%f" % [c.x - 10.0, c.y + 10.0]

func _steps() -> Array:
	var sp: Dictionary = main.play.cave.spec()
	ok(CaveSite.id == cid, "the rules are about this cave (%s)" % CaveSite.id)
	ok(main.scatter.cave["id"] == cid, "the land's too")
	# what he did in one cave waits there while he is at another, also through a save
	var cv = main.play.cave
	cv.rigged = true
	cv.go_site("cave")
	ok(CaveSite.id == "cave" and not cv.rigged, "Lowhollow's pit has no rope of the other cave's")
	var saved = JSON.parse_string(JSON.stringify(cv.save_state()))
	cv.go_site(cid)
	ok(cv.rigged, "back here it still hangs")
	cv.load_state(saved)
	ok(CaveSite.id == "cave", "a save knows which cave he was at")
	cv.go_site(cid)
	ok(cv.rigged, "and what hangs in the others")
	cv.rigged = false
	cv._draw_rope()
	main.play.kit.pack.add("rope", 2)
	var out := [["walk", "slot", W(-3.0, 3.0)]]
	if sp.has("pit"):
		var pl: Vector2 = main.play.cave.pit_lip()
		out.append_array([["walk", "pit lip", pl], ["look"], ["ring", "cave_pit"], ["wait", 9.0], ["look"], ["ring", "cave_pit"], ["wait", 16.0], ["look"], ["ring", "cave_pit", 1]])
	for r in sp["rooms"]:
		if r["kind"] in ["heart", "end"] or r.get("main", false) and r["kind"] != "pit":
			out.append(["walk", "room " + String(r["kind"]), W(r["c"][0], r["c"][1])])
	for q in sp["props"]:
		if q[0] == "heart":
			out.append(["walk", "the heart", W(q[1], q[2] - 0.9)])
			out.append(["ring", "find_" + cid + "_heart"])
	var sq: Array = sp["squeeze"][0]
	out.append_array([["walk", "squeeze", W(sq[1], sq[2])], ["look"], ["ring", "cave_squeeze"], ["wait", 1.0]])
	for q in sp["props"]:
		if q[0] == "hidden":
			out.append_array([["walk", "hidden", W(q[1], q[2] - 0.9)], ["look"], ["ring", "find_" + cid + "_hidden"], ["wait", 1.0]])
	out.append_array([["walk", "back", W(sq[1], sq[2])], ["look"], ["ring", "cave_pack"], ["walk", "out", W(-3.0, 3.0)], ["walk", "outside", CaveSite.mouth() + Vector2(-4, 10)], ["end"]])
	return out


## where no way leads on foot, the rope at the ledge does: tie it once, then down it or up it
var _roped := -1
func _process(d) -> bool:
	if si < steps.size() and steps[si][0] == "walk" and f == t_step and path.is_empty() and _roped != si:
		var from := Vector2(_cap().x, _cap().z)
		if _plan(from, steps[si][2]).is_empty():
			var dp = main.play.cave.deep
			var up: bool = not _plan(from, dp.top_spot()).is_empty()
			print("  (no way on foot to %s: by the ledge, from its %s)" % [steps[si][1], "top" if up else "foot"])
			var add := [["walk", "ledge", dp.top_spot() if up else dp.bottom_spot()]]
			if not dp.rope_drop:
				add.append_array([["ring", "cave_ledge"], ["wait", 6.0]])
			add.append_array([["look"], ["ring", "cave_ledge"], ["wait_auto", 14.0]])
			for i in add.size():
				steps.insert(si + i, add[i])
			_roped = si + add.size()
	return super(d)
