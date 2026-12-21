extends SceneTree
## interface round 4: conversations by reply chips (Grigor 12-20 16:42Z) + the main button while boarding.
## Real touches through the HUD.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_talk_test.gd
var main
var hud
var f := 0
var fails := 0
var mark := {}
var pr := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func win(p: Vector2) -> Vector2:
	return root.get_final_transform() * p

func tap(i: int, p: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = i
		e.position = win(p)
		e.pressed = down
		Input.parse_input_event(e)

func sp(at: Vector3) -> Vector2:
	return main.rig.camera.unproject_position(at)

func person_screen() -> Vector2:
	return sp(main.play.people.node_of(pr).global_position + Vector3(0, 0.9, 0))

func stand_by() -> void:
	# keep the captain beside them (folk walk their rounds)
	var n: Node3D = main.play.people.node_of(pr)
	main.captain.position = n.global_position + Vector3(1.6, 0, 1.2)

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "12", "time_run": "0", "save": "0", "at": "70,-30"})
	root.add_child(main)

func _process(_d):
	f += 1
	if hud == null and main.get("hud"):
		hud = main.hud
	if hud == null or main.play == null:
		return false
	match f:
		60:
			for p in main.play.people.people:
				if main.play.people.shown(p) and main.play.people.node_of(p) != null and main.play.people.node_of(p).visible:
					pr = p
					break
			ok(not pr.is_empty(), "someone in Halden to talk to (%s)" % pr.get("name", "-"))
			stand_by()
		124:
			stand_by()
			tap(51, person_screen())
		126:
			var yours: Array = hud.bubbles.filter(func(b): return b["name"] == "You")
			ok(not yours.is_empty(), "a tap on them: the captain speaks first (%s)" % (yours[0]["text"] if not yours.is_empty() else "-"))
		156:
			if OS.get_cmdline_user_args().has("shot"):
				root.get_texture().get_image().save_png("/tmp/talk_1.png")
			ok(not hud.convo.is_empty(), "they answer, and reply chips show beside them")
			var labels: Array = hud.convo.get("items", []).map(func(it): return it[0])
			# (12-21: the gameplay thread's own replies, play.people.replies(pr): "Bye." last, say:<step>:<id> chips)
			ok((labels.has("Bye") or labels.has("Bye.")) and labels.size() >= 2, "his next words: %s" % str(labels))
			var items: Array = hud.convo.get("items", [])
			mark["ask"] = -1
			for k in items.size():
				if String(items[k][1]).begins_with("say:") or String(items[k][1]).begins_with("ask:"):
					mark["ask"] = k
					mark["line"] = String(items[k][2])
					break
			mark["n"] = main.play.people.log.size()
		158:
			stand_by()
		160:
			if int(mark["ask"]) >= 0 and hud._chip_rects.size() > int(mark["ask"]):
				tap(52, (hud._chip_rects[int(mark["ask"])] as Rect2).get_center())
		164:
			var yours2: Array = hud.bubbles.filter(func(b): return b["name"] == "You")
			ok(yours2.any(func(b): return String(b["text"]) == String(mark.get("line", "")) or String(b["text"]) in main._HIS["ask"]), "tapping a chip: he says it (%s)" % mark.get("line", ""))
		194:
			if OS.get_cmdline_user_args().has("shot"):
				root.get_texture().get_image().save_png("/tmp/talk_2.png")
			ok(main.play.people.log.size() > int(mark["n"]), "and they answer that (%s)" % str(main.play.people.log[-1]))
			ok(not hud.convo.is_empty(), "the talk goes on: new chips")
			stand_by()
		196:
			var k: int = hud.convo["items"].map(func(it): return it[0]).find("Bye")
			tap(53, (hud._chip_rects[k] as Rect2).get_center())
		200:
			ok(hud.convo.is_empty(), "Bye ends it")
			# chips go when he walks off
			stand_by()
			hud.open_convo(main.play.people.node_of(pr), main.convo_replies(pr))
			main.captain.position += Vector3(12, 0, 0)
		204:
			ok(hud.convo.is_empty(), "walking away ends it")
			# boarding: the main button says what is happening, a tap stops it
			main.captain.position = main.rover.position + Vector3(9, 0, 3)
			main.board_rover(true)
		210:
			if OS.get_cmdline_user_args().has("shot"):
				root.get_texture().get_image().save_png("/tmp/talk_3.png")
			var acts: Array = main.ui_actions()
			ok(main.auto_busy() and acts.size() == 1 and acts[0]["id"] == "auto_stop" and acts[0].get("busy", false), "climbing in shows on the main button (%s)" % (acts[0]["label"] if acts.size() > 0 else "-"))
			main.ui_press("auto_stop")
		212:
			ok(not main.auto_busy() and not main.rover.aboard, "a tap stops it")
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
