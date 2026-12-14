extends SceneTree
## Stills of UI round 2, phone sized:
## xvfb-run godot --rendering-driver opengl3 --resolution 786x1704 -s res://tests/ui2_shots.gd -- out=/tmp/a.png \
##     dpr=2 safe=59,0,34,0 shot=thought|ring|talk|look|tests
var main
var f := 0
var out := "/tmp/shot.png"
var opts := {}
var shot := "thought"


func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2:
			opts[kv[0]] = kv[1]
	out = opts.get("out", out)
	shot = opts.get("shot", shot)
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func _process(_d) -> bool:
	f += 1
	var hud = main.hud
	var cap = main.captain
	var sp: Vector2 = main.rig.camera.unproject_position(cap.global_position + Vector3(0, 0.9, 0)) if f > 3 else Vector2.ZERO
	if f == 40 and shot in ["talk", "look"]:
		main.test_go("wenna")
	if f == 100:
		match shot:
			"thought":
				hud.think()
			"ring":
				hud.open_ring(sp)
			"look":
				var w = main.people.by_id["wenna"]
				hud.open_ring(main.rig.camera.unproject_position(w.world_pos() + Vector3(0, 0.9, 0)))
			"talk":
				var w2 = main.people.by_id["wenna"]
				hud.speak_to(w2, "greet")
			"tests":
				main.ui.tab = "TESTS"
				main.ui.show_panel(true)
	if f == 104 and shot == "tests":
		main.ui.tests._answer(0, "ok")
		main.ui.tests._answer(1, "problem")
		main.ui.tests._answer(2, "skip")
	if f == (150 if shot == "tests" else 112):
		var img = root.get_viewport().get_texture().get_image()
		img.save_png(out)
		print("saved ", out)
		return true
	return false
