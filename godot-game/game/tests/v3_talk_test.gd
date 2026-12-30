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

func shot(n: String) -> void:
	if OS.get_cmdline_user_args().has("shot"):
		root.get_texture().get_image().save_png("/tmp/w/%s.png" % n)

func fits() -> bool:
	var b: Rect2 = hud.talk.rect()
	if not Rect2(Vector2.ZERO, hud.vsize()).encloses(b):
		return false
	return hud.talk.row_rects().all(func(r): return b.encloses(r) and r.size.y >= V3Style.pt(43.9))

func speakers_clear() -> bool:
	for n in [main.captain, main.play.people.node_of(pr)]:
		for h in [0.0, 1.9]:
			var q := sp(n.global_position + Vector3(0, h, 0))
			if hud.talk.rect().has_point(q) or not Rect2(Vector2.ZERO, hud.vsize()).has_point(q):
				print("  at ", q, " sheet ", hud.talk.rect())
				return false
	return true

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
		132:
			ok(hud.talking(), "a tap on them opens the conversation window")
			ok(hud.talk.line != "", "they answer in it (%s)" % hud.talk.line)
			ok(hud.bubbles.filter(func(b): return typeof(b["who"]) == TYPE_OBJECT and b["who"] == main.play.people.node_of(pr)).is_empty(), "no bubble says it twice")
			ok(hud._find("photo").is_empty() and hud.holds.btns.is_empty(), "the other buttons step aside")
			stand_by()
		134:
			tap(54, Vector2(hud.vsize().x * 0.5, hud.safe_top + V3Style.pt(200)))
			mark["was_typing"] = hud.talk.typing()
		136:
			ok(hud.talking(), "a tap while they speak shows the rest of the line, it doesn't leave (typing %s)" % mark["was_typing"])
			hud.talk.t = 1000.0
		156:
			shot("talk_1")
			var labels: Array = hud.talk.rows.map(func(r): return r[1])
			ok(labels.size() >= 2 and hud.talk.leave_row() == labels.size() - 1, "his next words, leaving last: %s" % str(labels))
			ok(fits(), "every word is inside the sheet, the sheet inside the screen %s" % hud.talk.rect())
			ok(speakers_clear(), "the two of them stand clear above it")
			ok(hud.footprints().any(func(fp): return fp[0] == "talk"), "the window claims its space")
			mark["ask"] = -1
			for k in hud.talk.rows.size():
				if String(hud.talk.rows[k][0]).begins_with("say:") or String(hud.talk.rows[k][0]).begins_with("ask:") or String(hud.talk.rows[k][0]).begins_with("tale:"):
					mark["ask"] = k
					mark["line"] = String(hud.talk.rows[k][1])
					break
			mark["n"] = main.play.people.log.size()
			stand_by()
		160:
			if int(mark["ask"]) >= 0:
				tap(52, (hud.talk.row_rects()[int(mark["ask"])] as Rect2).get_center())
		166:
			ok(hud.talk.opts.get("you", ["", ""])[1] == mark.get("line", ""), "tapping a reply: he says it (%s)" % mark.get("line", ""))
			ok(main.play.people.log.size() > int(mark["n"]), "and they answer that (%s)" % str(main.play.people.log[-1]))
			hud.talk.t = 1000.0
			stand_by()
		190:
			shot("talk_2")
			ok(hud.talking(), "the talk goes on")
			tap(53, Vector2(hud.vsize().x * 0.5, hud.safe_top + V3Style.pt(200)))
		194:
			ok(not hud.talking(), "a tap outside takes his leave")
		198:
			stand_by()
			hud.open_convo(main.play.people.node_of(pr), main.convo_replies(pr), "Hm?", pr)
			main.captain.position += Vector3(12, 0, 0)
		202:
			ok(not hud.talking(), "walking away ends it")
			ok(hud.convo.is_empty() and main.rig.look == Vector3.ZERO, "and the view goes back to him")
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
