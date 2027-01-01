extends SceneTree
## The start screen and the first minutes (12-29): real touches through title, sweep, walk, run, Rhea, the job, the wrist
## device, SQUAD, settings and help. shots=<dir> keeps pictures; mode=back|old plays a returning captain.
## move=stick plays the first step with the thumb stick (a saved stick setting from another test can't leak in).
## xvfb-run -a godot --rendering-driver opengl3 --resolution 1179x2556 --fixed-fps 30 --path . -s res://tests/v3_welcome_test.gd -- dpr=3
var main
var hud
var w
var f := 0
var fails := 0
var shots := ""
var mode := "new"
var seq := 0
var wait := 0
var shot := ""
var phase := 0
var guard := 0
var n0 := 0
var o_move := "tap"

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = root.get_final_transform() * p
	e.pressed = down
	Input.parse_input_event(e)

func tap(p: Vector2) -> void:
	touch(3, p, true)
	touch(3, p, false)

func sp(at: Vector3) -> Vector2:
	return main.rig.camera.unproject_position(at)

func hit(id: String) -> Vector2:
	for h in w._hits:
		if h[1] == id:
			return h[0].get_center()
	return Vector2(-1, -1)

func btn(id: String) -> bool:
	return hud._buttons.any(func(b): return b["id"] == id)

func snap(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	shot = n

func go(s: int, frames := 0) -> void:
	seq = s
	wait = frames
	guard = 0

func _initialize():
	var o := {"dpr": "3", "move": "tap", "welcome": "1", "save": "0", "wx": "0", "squad": "pick"}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv[0] == "shots":
			shots = kv[1]
		elif kv[0] == "mode":
			mode = kv[1]
		else:
			o[kv[0]] = kv[1]
	o_move = o["move"]
	V3Welcome.tips = true
	if mode != "new":
		var sv := {"v": 1, "day": 3, "hour": 22.5 if mode == "back" else 12.0, "captain": {"x": 60.0, "z": -20.0} if mode == "back" else {"x": 1700.0, "z": 120.0}}
		if mode == "back":
			sv["welcome"] = {"step": "squad", "have": ["device", "squad"]}
		var fa := FileAccess.open(PlaySave.PATH, FileAccess.WRITE)
		fa.store_string(JSON.stringify(sv))
		fa.close()
		o["save"] = "1"
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)

func _process(_d):
	f += 1
	if shot != "" and shots != "":
		var im := root.get_texture().get_image()
		im.save_png("%s/%s.png" % [shots, shot])
	shot = ""
	if main.get_script() == null or not "welcome" in main or f > 9000:
		ok(false, "the valley didn't load")
		quit(1)
		return true
	if main.get("welcome") == null or main.play == null:
		return false
	# no GPU here: draw only near a picture (needs --fixed-fps)
	RenderingServer.render_loop_enabled = seq == 6 or wait <= 4 and not seq in [9, 11, 12, 15]
	hud = main.hud
	w = main.welcome
	if wait > 0:
		wait -= 1
		return false
	guard += 1
	if guard > 1500:
		ok(false, "step %d (story %s) never finished" % [seq, w.step])
		return finish()
	match seq:
		0:
			if mini(root.size.x, root.size.y) < 1000:
				ok(false, "this window is too small for the touches: run it at 1179x2556 (or 2556x1179) with dpr=3")
				return finish()
			snap("title"); go(1, 100)
		1:
			ok(w.phase == "title" and not hud.visible, "the start screen is up and the buttons are away")
			ok(root.disable_3d, "nothing 3D is drawn under it")
			var h0: float = main.hour
			ok(absf(h0 - {"new": 8.2, "back": 22.5, "old": 12.0}[mode]) < 0.01, "the clock stands still at %.2f" % h0)
			ok(hit("new").x > 0 and hit("roam").x > 0 if mode == "new" else hit("go").x > 0, "the way in is there")
			tap(hit("settings")); go(2, 12)
		2:
			ok(w.sheet == "settings", "settings opens from the start screen")
			snap("settings"); tap(hit("close")); go(3, 12)
		3:
			ok(w.sheet == "", "and closes")
			tap(hit("help") if mode == "new" else hit("sure")); go(4, 40)
		4:
			ok(w.sheet == ("help" if mode == "new" else "sure"), "the second button opens its sheet")
			snap("help" if mode == "new" else "sure")
			tap(Vector2(w._vs().x * (0.04 if w._is_wide() else 0.5), V3Style.pt(30))); go(5, 12)      # sideways the sheet fills the height
		5:
			ok(w.sheet == "", "a tap outside closes it")
			tap(hit("new" if mode == "new" else "go")); go(6)
		6:
			if guard in [20, 45, 62, 74, 88]:
				snap("sweep%d" % guard)
			if w.phase == "off":
				ok(guard < 140, "down on the ground in %.1f s" % (guard / 30.0))
				ok(absf(main.rig.zoom_max - 50.0) < 0.01 and not root.disable_3d and w._tex == null, "the game's own view, the picture let go")
				go(7 if mode == "new" else 30, 45)
		7:
			ok(hud.visible and not btn("device") and hud.squad.btn_r == 0.0 and hud.holds.btns.is_empty() and (hud.foot.sw_r == 0.0 or o_move == "stick"), "the screen starts empty")
			snap("walk0")
			ok(w.step == "walk" and hud.bubbles.size() + hud._toasts.size() > 0, "someone speaks")
			go(8, 30)
		8:
			snap("walk")
			if o_move == "stick":
				ok(hud.foot.bar.is_empty() and w._tip != "", "with the stick: a hint, and no bar yet")
				ok(not w.tip_box.grow(-1).intersects(Rect2(hud.foot.sw_c, Vector2.ZERO).grow(hud.foot.sw_r)), "the hint is off the switch")
				touch(5, Vector2(w._vs().x * 0.28, w._vs().y * 0.8), true)
				var e5 := InputEventScreenDrag.new()
				e5.index = 5
				e5.position = root.get_final_transform() * Vector2(w._vs().x * 0.28, w._vs().y * 0.8 - V3Style.pt(50))
				Input.parse_input_event(e5)
				go(50); return false
			tap(sp(main.captain.global_position + Vector3(4.5, 0, -8))); go(9)
		9:
			if w.step == "run":
				ok(true, "walking brings the next thing"); go(10, 30)
		50:
			if w.step == "run":
				ok(true, "the left thumb walks him on to the next thing"); snap("stick")
				touch(5, Vector2(w._vs().x * 0.28, w._vs().y * 0.8), false)
				go(51, 5)
		51:
			w._give_all(); go(52, 10)
		52:
			ok(not hud.foot.bar.is_empty() and not hud.foot.bar.any(func(b): return b[3].intersects(w.tip_box.grow(-1))), "later the bar is there, and hints sit above it")
			snap("stickbar"); go(53, 5)
		53:
			return finish()
		10:
			snap("run")
			var to := sp(main.captain.global_position + Vector3(3, 0, -9))
			tap(to); tap(to); go(11)
		11:
			var rh: Node3D = w._rhea()
			if w.step in ["reach", "meet"]:
				ok(w._ran > 2.0, "ran %.1f m" % w._ran)
				go(12)
			elif guard > 60 and guard % 30 == 0:
				var t2 := sp(main.captain.global_position + (rh.global_position - main.captain.global_position).limit_length(12))
				tap(t2); tap(t2)
		12:
			var rh2: Node3D = w._rhea()
			var d: Vector3 = rh2.global_position - main.captain.global_position
			d.y = 0
			if w.step == "meet" and n0 == 0:
				n0 = 1
				snap("meet")
			if n0 == 1 and d.length() > V3People.TALK_R + 3.0:
				n0 = 2
				tap(sp(rh2.global_position + Vector3(0, 0.9, 0)))      # from afar: he walks over by himself
				ok(true, "tapped Rhea from %.0f m" % d.length())
			elif hud.talking():
				ok(w.step == "meet", "he walked over and talks to her, %.1f m (%s)" % [d.length(), w.step])
				go(14, 60)
			elif d.length() < 5.0 and n0 == 1:
				ok(w.step == "meet", "Rhea found by walking (%s)" % w.step)
				main.ctl.goto = null
				go(13, 20)
			elif guard % 40 == 1 and n0 == 0:
				tap(sp(main.captain.global_position + d.limit_length(maxf(2.0, minf(10.0, d.length() - 2.0)))))
		13:
			if not hud.talking():
				tap(sp(w._rhea().global_position + Vector3(0, 0.9, 0)))
			go(14, 60)
		14:
			ok(hud.talking(), "Rhea talks"); snap("talk")
			go(15, 5)
		15:
			var pick := -1
			var said: Array = hud.talk.rows.map(func(e): return String(e[1]))
			for i in said.size():
				if ["We'll go", "I'll take it", "work"].any(func(k): return said[i].contains(k)):
					pick = i
					break
			if main.play.jobs.active.is_empty():
				hud.talk.t = 1000.0               # the whole line is up
				if pick >= 0 and guard % 60 == 5:
					print("says ", said[pick])
					tap(hud.talk.row_rects()[pick].get_center())
			else:
				ok(main.play.jobs.active["kind"] == "find", "the Kesh job is his"); go(16, 60)
		16:
			ok(w.step == "wrist" and btn("device") and hud.squad.btn_r == 0.0, "the wrist device comes with it"); snap("wrist")
			for b in hud._buttons:
				if b["id"] == "device":
					tap(b["c"])
			go(17, 30)
		17:
			ok(hud.device.is_open() and hud.device.tab == "jobs", "it opens on the job"); snap("jobs")
			go(18, 6)
		18:
			hud.device.tab = "you"
			hud.device._scroll["you"] = 9999.0
			go(19, 4)
		19:
			snap("you")
			ok(hud.device._rows.any(func(r): return r[1] == "w_settings"), "YOU has Settings")
			ok(not hud.device._rows.any(func(r): return r[1] == "t_storm"), "no test switches among the settings")
			ok(hud.device._rows.any(func(r): return r[1] == "w_test") and not main.play.testing.on, "one Testing switch, off"); go(20, 4)
		20:
			hud.device._scroll["you"] = 9999.0; go(21, 4)
		21:
			snap("tests"); hud.device.close(); go(22, 45)
		22:
			ok(w.step == "squad" and hud.squad.btn_r > 0.0, "then SQUAD"); snap("squad")
			ok(main.play.crew.members().is_empty() and w._tip.contains("who comes"), "nobody is out yet: pick who comes (%s)" % w._tip)
			tap(hud.squad.btn_c); go(60, 20)
		60:
			ok(hud.stack_open and w._tip == "" and w.step == "squad", "a tap opens the list, the hint steps aside"); snap("who"); go(64, 3)
		64:
			hud.close_stack(); go(61, 12)
		61:
			ok(w.step == "squad" and w._tip.contains("who comes"), "closed without a pick: the hint is back")
			tap(hud.squad.btn_c); go(62, 20)
		62:
			main.ui_press("p:crew_join:team"); hud.close_stack(); go(63, 40)
		63:
			ok(main.play.crew.members().size() == 5 and w.step == "squad" and w._tip.contains("Hold SQUAD"), "the away team comes, then the orders (%s)" % w._tip); snap("orders")
			touch(4, hud.squad.btn_c, true); go(23, 24)
		23:
			ok(hud.squad.shout, "held: the orders fan out"); snap("fan")
			for i in hud.squad.SHOUTS.size():
				if hud.squad.SHOUTS[i][0] == "onme":
					var at: Vector2 = hud.squad._shout_spots()[i]
					var e := InputEventScreenDrag.new()
					e.index = 4
					e.position = root.get_final_transform() * at
					Input.parse_input_event(e)
					touch(4, at, false)
			go(24, 20)
		24:
			ok(w.step == "free" and btn("photo"), "the rest is his (%s)" % w.step); snap("free")
			w._free_t = 44.5; go(25, 45)
		25:
			ok(hud.holds.btns.size() == 2, "SCAN and ITEMS when it is time"); snap("items")
			w._free_t = 99.5; go(26, 45)
		26:
			ok(hud.holds.btns.size() == 3, "MODE after it")
			w._free_t = 111.0; go(27, 5)
		27:
			ok(w.step == "done", "the first minutes are over")
			main.ui_device_press("w_settings"); go(28, 12)
		28:
			snap("settings2")
			var big: Vector2 = hit("set:text:1")
			if big.x < 0.0 and guard < 60:              # sideways it is further down the list
				w._scroll += V3Style.pt(40)
				wait = 3
				return false
			tap(big); go(29, 6)
		29:
			ok(main.ctl.big_text, "Bigger text answers a tap"); snap("settings_big"); go(39, 5)
		39:
			main.ctl.toggle_option("big_text")
			w.open("help"); go(40, 40)
		30:
			snap("back"); go(31, 3)
		31:
			if mode == "old":
				ok(w.step == "done" and btn("device") and hud.holds.btns.size() == 3, "an older save has every button")
			else:
				ok(w.step == "squad" and btn("device") and hud.squad.btn_r > 0.0, "a saved first evening goes on where it was (%s)" % w.step)
			return finish()
		40:
			w._scroll = 9999.0; go(41, 4)
		41:
			snap("help2")
			var c0: Vector3 = main.captain.position
			tap(hit("stuck")); go(42, 10)
			set_meta("c0", c0)
		42:
			ok(main.captain.position.distance_to(get_meta("c0")) > 10.0 and w.sheet == "", "stuck: back by the ship"); snap("stuck")
			go(43, 3)
		43:
			return finish()
	return false

func finish() -> bool:
	if w.phase == "off" and seq in [31, 43]:
		hud.visible = false
		w._process(0.03)
		ok(not hud.visible, "whoever else hides the buttons keeps them hidden (plan map, link hud=0)")
	print("RESULT %d failed, video %d MB, static %d MB" % [fails, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, OS.get_static_memory_peak_usage() / 1048576])
	quit(1 if fails else 0)
	return true
