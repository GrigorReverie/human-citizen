extends SceneTree
## Chill and Action modes (Grigor 2026-12-18): squad tags only with TAC, the team buttons, the footprints switch, the two
## sticks and the bottom bar.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/modes_test.gd -- shot=/tmp/mt
var main
var f := 0
var fails := 0
var shot := ""


func ok(c: bool, n: String) -> void:
	if not c:
		fails += 1
	print(("ok   " if c else "FAIL ") + n)


func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shot="):
			shot = a.substr(5)
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func _touch(idx: int, pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = pos
	e.pressed = down
	if down:
		main.touch._unhandled_input(e)
	main.touch._input(e)


func _drag(idx: int, pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = idx
	e.position = pos
	main.touch._input(e)


func _snap(n: String) -> void:
	if shot != "":
		root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [shot, n])


func _process(_d) -> bool:
	f += 1
	var hud = main.hud
	if f == 30:
		for id in ["rook", "kaia", "mira"]:
			main.people.join_squad(main.people.by_id[id])
		var c: Vector3 = main.captain.global_position
		main.people.by_id["rook"].place("world", Vector2(c.x + 2, c.z + 3))
		main.people.by_id["kaia"].place("world", Vector2(c.x - 2, c.z + 3))
		main.people.by_id["mira"].place("world", Vector2(c.x, c.z + 4))
	if f == 45:
		ok(not hud._squad.visible, "TAC off: the squad tags are hidden")
		ok(hud._tac_btn.visible, "TAC off: the TAC button still shows")
		ok(not hud.action_bar._team.visible, "TAC off: no team buttons")
		for p in main.people.squad:
			ok(not p.ring.visible, "TAC off: no selection ring on " + p.first)
		main.tactics.set_on(true)
	if f == 60:
		ok(hud._squad.visible, "TAC on: the squad tags show")
		ok(hud.action_bar._team.visible and hud.action_bar._team.get_child_count() == 4, "TAC on: four team buttons beside TAC")
		_snap("tac")
		var st0: String = main.status
		hud.action_bar._team_mode()
		ok(main.status != st0 and main.people.squad[0].status == main.status, "MODE changes the captain and the squad (%s > %s)" % [st0, main.status])
		hud.action_bar._team_hold()
		ok(main.people.squad.all(func(p): return p.order == "hold"), "HOLD / FOLLOW: everyone holds")
		hud.action_bar._team_hold()
		ok(main.people.squad.all(func(p): return p.order == "follow"), "HOLD / FOLLOW: toggles back to follow")
		var r0: String = main.people.squad[0].roe
		hud.action_bar._team_fire()
		ok(main.people.squad[0].roe != r0, "FIRE rule cycles for the squad")
		var f0: String = OrderPanel.form
		hud.action_bar._team_form()
		ok(OrderPanel.form != f0, "FORM cycles (%s > %s)" % [f0, OrderPanel.form])
		main.tactics.set_on(false)
	if f == 75:
		ok(not hud._squad.visible and not hud.action_bar._team.visible, "TAC off again: tags and team buttons are hidden")
		hud._switch.tapped.emit()
	if f == 90:
		ok(main.touch.scheme == "action" and hud.action_bar.is_bar_shown(), "the footprints button turns Action on: the bar shows")
		ok(main.cones_on(), "Action: view cones are on")
		_snap("action")
		hud.action_bar._tap("stance")
	if f == 100:
		ok(hud.action_bar.cat == "stance" and hud.action_bar._row.get_child_count() == 6, "STANCE opens a row of six")
		hud.action_bar._tap("orders")
	if f == 105:
		ok(hud.action_bar._row.get_child_count() == 4, "ORDERS opens FOLLOW HOLD ATTACK RETREAT")
		hud.action_bar._order("hold")
		ok(main.people.squad.all(func(p): return p.order == "hold"), "ORDERS > HOLD holds everyone")
		hud.action_bar._tap("items")
	if f == 110:
		ok(hud.action_bar.cat == "items" and hud.action_bar._row.get_child_count() > 0, "ITEMS lists the pack")
		_snap("items")
		hud.action_bar.close_row()
		# the sticks: left walks, right turns him
		var vs := root.get_visible_rect().size
		main.touch.stick = Vector2.ZERO
		_touch(0, Vector2(vs.x * 0.22, vs.y * 0.6), true)
		_drag(0, Vector2(vs.x * 0.22 + 50.0, vs.y * 0.6))
		_touch(1, Vector2(vs.x * 0.78, vs.y * 0.6), true)
		_drag(1, Vector2(vs.x * 0.78, vs.y * 0.6 - 50.0))
	if f == 125:
		ok(main.touch.stick.length() > 0.5, "the left stick is held (%.2f)" % main.touch.stick.length())
		ok(main.touch.look_active(), "the right stick is held: look active")
		var lk := Vector3(main.touch.stick_r.x, 0, main.touch.stick_r.y).rotated(Vector3.UP, main.rig.yaw)
		var want := Vector2(lk.x, lk.z).normalized()
		ok(main.captain.facing.dot(want) > 0.9, "he faces where the right stick points (dot %.2f)" % main.captain.facing.dot(want))
		_snap("sticks")
		_touch(0, Vector2.ZERO, false)
		_touch(1, Vector2.ZERO, false)
	if f == 135:
		ok(main.touch.stick == Vector2.ZERO and not main.touch.r_held, "let go: both sticks release")
		# a tap high on the screen does nothing in Action
		_touch(2, Vector2(200, 100), true)
		_touch(2, Vector2(200, 100), false)
	if f == 145:
		ok(not main.captain.routing(), "Action: a tap on the world does nothing")
		hud._switch.tapped.emit()
	if f == 160:
		ok(main.touch.scheme == "tap" and not hud.action_bar.is_bar_shown(), "the footprints button back: Chill, no bar")
		# fire teams: the automatic halves, then assigned by hand
		var live: Array = hud._team("ALL")
		ok(hud._team("A").size() + hud._team("B").size() == live.size(), "fire teams start as halves covering the squad")
		var rook = main.people.by_id["rook"]
		var mira = main.people.by_id["mira"]
		hud.set_fteam(rook, "B")
		hud.set_fteam(mira, "")
		ok(hud._team("B").has(rook) and not hud._team("A").has(rook), "Rook put in team B")
		ok(not hud._team("A").has(mira) and not hud._team("B").has(mira), "Mira in no team")
		ok(hud._team("ALL").has(mira), "ALL still has Mira")
		# call the away team: Kaia sent far away comes back to follow
		var kaia = main.people.by_id["kaia"]
		var c: Vector3 = main.captain.global_position
		kaia.place("world", Vector2(c.x + 40.0, c.z))
		kaia.order = "hold"
		hud.call_away_team()
		ok(kaia.order == "follow", "away team: the far squad member follows again")
	if f == 170:
		print("MODES TEST: %d failed" % fails)
		quit()
	return false
