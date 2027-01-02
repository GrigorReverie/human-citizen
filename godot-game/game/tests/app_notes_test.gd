extends SceneTree
## Notes in the iPhone app (pixel/play/app_notes.gd): the button, writing, the list, one PDF for all, the share sheet's answers.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/app_notes_test.gd -- app=1 safe=0,59,0,34 [shot]
## (sideways: --resolution 852x393, safe=59,0,59,21)
var main
var n: AppNotes
var fails := 0
var shot := false


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func frames(k: int) -> void:
	for i in k:
		await process_frame


func tap(p: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 3
		e.position = root.get_final_transform() * p
		e.pressed = down
		Input.parse_input_event(e)
		await frames(3)


func press(what: String) -> bool:
	for b in n._page.find_children("*", "Button", true, false):
		if b.text.begins_with(what.to_upper()):
			await tap(b.get_global_rect().get_center())
			return true
	return false


func snap(s: String) -> void:
	await frames(2)
	await RenderingServer.frame_post_draw
	if shot:
		root.get_texture().get_image().save_png("/tmp/notes_%s_%s.png" % ["w" if root.size.x > root.size.y else "u", s])


func inside() -> bool:
	var vs := root.get_visible_rect().grow(0.5)
	var e := AppBuild.edges(Vector2(root.size))
	for c in n._page.find_children("*", "", true, false):
		if c is Button or c is TextEdit:
			var r: Rect2 = c.get_global_rect()
			if not vs.encloses(r) or r.position.y * V3Style.phys < e.y - 1 or r.position.x * V3Style.phys < e.x - 1:
				return false
	return true


func _initialize() -> void:
	shot = OS.get_cmdline_user_args().has("shot")
	for d in [AppNotes.DIR, AppNotes.OUT]:
		for f in DirAccess.get_files_at(d):
			DirAccess.remove_absolute(d.path_join(f))
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "11", "time_run": "0", "at": "100,-10", "dpr": "3" if mini(root.size.x, root.size.y) > 1000 else "1"})
	root.add_child(main)
	run()


func run() -> void:
	await frames(40)
	n = main.feedback.notes
	ok(n != null and n._pill.visible, "the button is there in the app")
	for b in main.hud._buttons:
		ok(not n._pill_r.grow(-1).intersects(Rect2(b["c"] - Vector2.ONE * b["r"], Vector2.ONE * b["r"] * 2)), "not on %s" % b["id"])
	await snap("game")
	var at: Vector3 = main.feedback._at()
	await tap(n._pill_r.get_center())
	await frames(8)
	ok(n._mode == "write" and paused, "one tap: the picture is taken, the game stands still, the page is open")
	ok(n._box != null and n._box.has_focus(), "ready to type at once")
	ok(inside(), "everything inside the screen")
	n._box.text = "The roof over the market is “floating” a little \u2014 and it\u2019s too dark under it.\nSecond line."
	await snap("write")
	ok(await press("save"), "save")
	ok(n._mode == "" and not paused and n.waiting() == 1, "back in the game with one note kept")
	ok(main.feedback._at().distance_to(at) < 0.5, "the tap walked nobody anywhere")
	await frames(20)
	await tap(n._pill_r.get_center())
	await frames(8)
	n._box.text = "Long words. ".repeat(160)
	await press("save")
	await frames(20)
	await tap(n._pill_r.get_center())
	await frames(8)
	await press("cancel")
	ok(n.notes.size() == 2 and DirAccess.get_files_at(AppNotes.DIR).size() == 4, "cancel keeps nothing")
	await frames(10)
	n.open_list()
	await frames(3)
	ok(inside(), "the list inside the screen")
	await snap("list")
	var g := AppNotes.new()
	g.fb = main.feedback
	g.setup(main.feedback)
	ok(g.notes.size() == 2 and g.notes[0]["text"].contains("floating"), "read back after a restart")
	g.free()
	ok(await press("send"), "send")
	await frames(3)
	var ask := FileAccess.get_file_as_string("user://outbox/ask.txt")
	ok(ask.ends_with(".pdf") and FileAccess.file_exists(ask), "one file for the share sheet: " + ask.get_file())
	DirAccess.copy_absolute(ask, "/tmp/notes_%s.pdf" % ("w" if root.size.x > root.size.y else "u"))
	for s in ["open", "closed"]:
		FileAccess.open("user://outbox/answer.txt", FileAccess.WRITE).store_string(s)
		await frames(5)
	ok(n.waiting() == 2 and n._sending == 0.0, "the share sheet closed without sending: still to send")
	await press("send")
	FileAccess.open("user://outbox/answer.txt", FileAccess.WRITE).store_string("sent")
	await frames(5)
	ok(n.waiting() == 0 and n.notes.size() == 2, "sent ones are marked and stay")
	await snap("sent")
	await press("close")
	ok(n._mode == "" and not paused, "closed: the game goes on")
	print("DONE fails=%d" % fails)
	quit(fails)
