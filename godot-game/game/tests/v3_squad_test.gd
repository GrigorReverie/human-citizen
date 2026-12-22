extends SceneTree
## V2's squad play on the V3 screen (12-21): faces, pick by tap, ALL, tap the land = send, hold + drag = staged order
## with the THEN chips, hold a face = their ring; in a fight: TAKE COVER + tactics on the thumb, lock ring, gun readout.
## Real touches through the HUD.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_squad_test.gd [-- shot]
var main
var hud
var f := 0
var fails := 0
var mark := {}
var cr
var cb

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func win(p: Vector2) -> Vector2:
	return root.get_final_transform() * p

func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = win(p)
	e.pressed = down
	Input.parse_input_event(e)

func drag(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = win(p)
	Input.parse_input_event(e)

func tap(i: int, p: Vector2) -> void:
	touch(i, p, true)
	touch(i, p, false)

func face(n: String) -> Vector2:
	for fc in hud.squad.faces:
		if fc["name"] == n:
			return fc["c"]
	return Vector2(-100, -100)

func grp(k: String) -> Vector2:
	for g in hud.squad.groups:
		if g[0] == k:
			return (g[2] as Rect2).get_center()
	return Vector2(-100, -100)

func row(k: String) -> Rect2:
	for t in hud.squad.team_row:
		if t[0] == k:
			return t[2]
	return Rect2()

func snap(n: String) -> void:
	if OS.get_cmdline_user_args().has("shot"):
		root.get_texture().get_image().save_png("/tmp/squad_%s.png" % n)

func _chip(id: String) -> Vector2:
	for ch in hud.squad.chips:
		if ch[0] == id:
			return (ch[3] as Rect2).get_center()
	return Vector2(-99, -99)


func cap_sp() -> Vector2:
	return main.rig.camera.unproject_position(main.captain.global_position + Vector3(0, 0.9, 0))

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "at": "-24,40", "move": "stick"})
	root.add_child(main)

func _process(_d):
	f += 1
	if hud == null and main.get("hud"):
		hud = main.hud
	if hud == null or main.get("play") == null:
		return false
	cr = main.play.crew
	cb = main.play.combat
	match f:
		30:
			ok(hud.squad != null, "squad faces ready")
			main.play.press("crew_all:come")
		200:
			ok(hud.squad.tac_r > 0.0 and hud.squad.faces.is_empty(), "team out: the TAC button shows, no faces until TAC is on")
			mark["goal"] = main.rig._goal
			tap(39, hud.squad.tac_c)
		202:
			ok(hud.squad.tac, "tap TAC: tactical view on")
		220:
			ok(hud.squad.faces.size() == 5, "five squad faces down the left edge (%d)" % hud.squad.faces.size())
			ok(hud.squad.groups.size() == 3 and hud.squad.team_row.size() == 4, "ALL / A / B and MODE, FOLLOW, FORM, FIRE")
			ok(hud.squad.tac_cones().size() >= 2, "his and the squad's view cones (%d)" % hud.squad.tac_cones().size())
			snap("faces")
			tap(40, face("Rook"))
		222:
			ok(cr.sel.has("Rook") and cr.sel.size() == 1, "tap a face: picked")
			tap(41, grp("*all"))
		224:
			ok(cr.sel.size() == 5, "ALL picks the whole team")
			tap(42, grp("*all"))
		226:
			ok(cr.sel.is_empty(), "ALL again lets them go")
			tap(43, face("Kaia"))
		228:
			# a tap on the land with Kaia picked: she goes there
			mark["sp"] = cap_sp() + Vector2(V3Style.pt(-70), V3Style.pt(90))
			tap(44, mark["sp"])
		230:
			ok(String(cr.orders.get("Kaia", "")) == "goto" and cr.sel.is_empty(), "tap the land: she is sent (%s)" % cr.orders.get("Kaia", ""))
			tap(45, face("Rook"))
			tap(46, face("Mira"))
		232:
			ok(cr.sel.size() == 2, "Rook and Mira picked")
			mark["sp2"] = cap_sp() + Vector2(V3Style.pt(80), V3Style.pt(60))
			touch(47, mark["sp2"], true)
		252:
			ok(not hud.squad.staged.is_empty(), "hold on the land: an order is staged there")
			drag(47, mark["sp2"] + Vector2(V3Style.pt(60), 0))
		256:
			ok((hud.squad.staged.get("face", Vector2.ZERO) as Vector2).length() > 0.5, "drag: the way they will face")
			touch(47, mark["sp2"] + Vector2(V3Style.pt(60), 0), false)
		258:
			var ids0: Array = hud.squad.chips.map(func(ch): return ch[0])
			ok(ids0.has("op:act:guard") and ids0.has("op:pg:then2") and ids0.has("op:go") and ids0.has("op:pg:form"), "V2's ORDER panel: THEN chips, More, SETTINGS, GO (%d)" % ids0.size())
			ok(hud.squad.panel.position.y < hud.vsize().y * 0.35, "the ORDER panel sits at the TOP (y %.0f of %.0f)" % [hud.squad.panel.position.y, hud.vsize().y])
			mark["spread"] = float(hud.squad.staged.get("spread", 1.0))
			ok(mark["spread"] >= 0.6 and mark["spread"] <= 3.0, "two picked: the drag sets the spread too (x%.2f)" % mark["spread"])
			snap("staged")
			mark["at0"] = hud.squad.staged["at"]
			mark["sp3"] = cap_sp() + Vector2(V3Style.pt(-60), V3Style.pt(150))
			tap(54, mark["sp3"])
		261:
			ok(not hud.squad.staged.is_empty(), "a tap on the land with the panel up: the order stays")
			var g = main.ctl.ground_hit(mark["sp3"])
			ok(g != null and (hud.squad.staged["at"] as Vector3).distance_to(g) < 0.5, "... and the spot moves there")
			ok((hud.squad.staged.get("face", Vector2.ZERO) as Vector2).length() > 0.5, "... keeping the facing")
			mark["sp4"] = main.rig.camera.unproject_position(hud.squad.staged["at"])
			touch(55, mark["sp4"], true)
		263:
			drag(55, mark["sp4"] + Vector2(V3Style.pt(-20), V3Style.pt(170)))
		265:
			var sp2 := float(hud.squad.staged.get("spread", 1.0))
			ok(sp2 > float(mark["spread"]) + 0.2, "drag from the spot, further: they spread wider (x%.2f -> x%.2f)" % [mark["spread"], sp2])
			ok((hud.squad.staged["at"] as Vector3).distance_to(main.ctl.ground_hit(mark["sp3"])) < 0.5, "... the spot stays where it was")
			var fc: Vector2 = hud.squad.staged.get("face", Vector2.ZERO)
			ok(fc.length() > 0.5, "... and they face the new way (%s)" % str(fc))
			touch(55, mark["sp4"] + Vector2(V3Style.pt(-20), V3Style.pt(170)), false)
			snap("spread")
		267:
			ok(not hud.squad.staged.is_empty(), "the drag ends: the panel stays up")
			mark["gap"] = hud.squad.spacing()
			tap(48, _chip("op:act:guard"))
		270:
			ok(not hud.squad.staged.is_empty() and hud.squad.staged["act"] == "guard" and not cr._then.has("Rook"), "Guard lit, nothing moves until GO")
			tap(48, _chip("op:go"))
		273:
			ok(hud.squad.staged.is_empty() and String(cr._then.get("Rook", "")) == "guard" and String(cr._then.get("Mira", "")) == "guard", "Guard: both go and will guard there")
			ok(cr._face_to.has("Rook"), "facing the way he dragged")
			var d := (cr._hold_at["Rook"] as Vector3).distance_to(cr._hold_at["Mira"])
			ok(absf(d - float(mark["gap"])) < 0.35, "they stand as far apart as the drag said (%.1f m, asked %.1f m)" % [d, mark["gap"]])
			touch(49, face("Mira"), true)
		290:
			ok(not hud.squad.side.is_empty() and hud.squad.side["title"] == "Mira", "hold a face: her list beside the column (V2)")
			snap("side")
			var ids: Array = hud.squad.side["rows"].map(func(r): return r[0])
			ok(ids.has("sq:crew:follow:Mira") and ids.has("sq:crew_stance:Mira:sneak") and ids.has("sq:team:Mira:B"), "follow, hold, come, to the ship, stance, teams (%s)" % str(ids))
			touch(49, face("Mira"), false)
		292:
			var r0: Rect2 = Rect2()
			for r in hud.squad.side["rows"]:
				if String(r[0]).begins_with("sq:crew_stance:Mira"):
					r0 = r[2]
			tap(50, r0.get_center())
		294:
			ok(hud.squad.side.is_empty() and String(cr.stance_of.get("Mira", "")) != "relaxed", "a row of her list: done, the list closes")
			main.ui_press("sq:crew_stance:Mira:combat")
			ok(String(cr.stance_of.get("Mira", "")) == "combat", "stance from her list")
			main.ui_press("sq:team:Odile:A")
			main.ui_press("sq:team:Sefu:A")
			ok(hud.squad.team("*A").has("Sefu") and hud.squad.team("*A").size() == 5, "Odile and Sefu into team A (A = %s)" % str(hud.squad.team("*A")))
			tap(50, grp("*B"))
		296:
			ok(cr.sel.is_empty(), "team B is empty now: nobody picked")
			tap(51, row("form").get_center())
		298:
			ok(String(cr.form) == "column", "FORM: line -> column, they re-form round him (%s)" % cr.form)
			tap(52, row("fire").get_center())
		300:
			ok(String(cb.crew_fire) == "will", "FIRE: return -> at will (%s)" % cb.crew_fire)
			ok(main.rig._goal >= float(mark["goal"]) - 0.01, "the view only ever pulls back in TAC (%.0f -> %.0f)" % [mark["goal"], main.rig._goal])
			snap("tac")
			# one person picked: the drag only turns her, no spread
			cr.press("crew_pick:none")
			cr.press("crew_pick:Kaia")
			var p0 := cap_sp() + Vector2(V3Style.pt(60), V3Style.pt(120))
			ok(hud.squad.stage(p0), "Kaia alone: an order staged")
			hud.squad.order_down(main.rig.camera.unproject_position(hud.squad.staged["at"]))
			hud.squad.stage_drag(p0 + Vector2(V3Style.pt(150), 0))
			ok((hud.squad.staged["face"] as Vector2).length() > 0.5 and is_equal_approx(float(hud.squad.staged["spread"]), 1.0), "one person: the drag sets where she faces, no spread")
			hud.squad.cancel()
			cr.press("crew_pick:none")
			main.play.press("crew_all:follow")
			# the fight
			var v: Dictionary = {}
			for r in cb.raiders:
				if r["id"] == "vess":
					v = r
			var vp: Vector3 = (v["node"] as Node3D).position
			var at := Vector2(vp.x, vp.z) + Vector2(-8, 3)
			main.captain.position = Vector3(at.x, main.ground.height_at(at.x, at.y), at.y)
			var i := 0
			for n in ["Rook", "Kaia", "Mira"]:
				var p := at + Vector2(-3, -2 + i * 2)
				cr.node_of(n).global_position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)
				i += 1
			v["last"] = main.captain.position
			cb._alert(v)
		520:
			ok(cb.in_fight(), "in a fight")
			var acts: Array = main.ui_actions()
			var ids2: Array = acts.map(func(a): return a["id"])
			ok(acts.size() > 0 and acts[0].get("main", false) and (ids2.has("p:cover_me") or String(acts[0]["id"]).begins_with("p:tactic")), "the thumb: TAKE COVER first (%s)" % str(ids2))
			ok(ids2.any(func(x): return String(x).begins_with("p:tactic:")), "and the squad's tactics round it")
			ok(not cb.target().is_empty(), "his aim is locked: the lock ring has a target (%s)" % cb.target().get("name", "-"))
			ok(bool(cb.gun().get("has", false)), "gun readout has a gun")
			snap("fight")
			tap(53, hud.squad.tac_c)
		522:
			ok(not hud.squad.tac and hud.squad.faces.is_empty(), "TAC off: the faces go, orders stay")
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
