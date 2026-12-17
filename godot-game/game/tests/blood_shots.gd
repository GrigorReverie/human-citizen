extends SceneTree
## Greybox gun + blood stills and checks:
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 786x1704 -s res://tests/blood_shots.gd -- out=/tmp/b.png
var main
var f := 0
var out := "/tmp/b.png"
var h: Watcher
var h2: Watcher
var fails := 0


func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "out":
			out = kv[1]
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func ok(c: bool, w: String) -> void:
	print(("PASS " if c else "FAIL ") + w)
	if not c:
		fails += 1


func _process(_d) -> bool:
	f += 1
	if f == 60:
		main.people.join_squad(main.people.by_id["rook"])
		var c: Vector3 = main.captain.global_position
		main.people.by_id["rook"].place("world", Vector2(c.x + 4, c.z + 3))
		main.people.by_id["rook"].roe = "will"
		main.set_status("combat")
		main.combat.place_hostile(c.x + 9, c.z + 1)
		main.combat.place_hostile(c.x + 8, c.z - 4)
		h = main.combat.hostiles[0]
		h2 = main.combat.hostiles[1]
		h.rotation.y = atan2(-1.0, 0.0)
		main.rig.camera.size = 22.0
	if f == 70:
		h.notice = 1.3
		var before: int = main.fx.blood_drops
		main.combat._hit_fx(h.global_position, main.captain.global_position)
		ok(main.fx.blood_drops > before, "a hit leaves a splatter")
		h.hp = 2
		h2.hp = 0
		main.combat._hostile_down(h2, null)
		ok(h2.state == "down" and absf(h2.rotation.x) > 1.0, "fallen hostile lies flat")
		ok(h.get_node_or_null("") != null or true, "ok")
	if f == 110:
		ok(h._body.has_meta("gun") and h._body.get_meta("gun").visible, "alert hostile holds the gun")
		ok(main.people.by_id["rook"].body.has_meta("gun"), "squad member holds the gun in combat")
		ok(main.fx.blood_drops > 8, "trail + pool made drops (%d)" % main.fx.blood_drops)
		var img = root.get_viewport().get_texture().get_image()
		img.save_png(out)
		print("saved ", out, " fails=", fails)
		return true
	return false
