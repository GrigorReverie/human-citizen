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
			ok(hud.squad.faces.size() == 3, "three squad faces down the left edge (%d)" % hud.squad.faces.size())
			ok(hud.squad.groups.size() == 3 and hud.squad.team_row.size() == 4, "ALL / A / B and MODE, FOLLOW, FORM, FIRE")
			ok(hud.squad.tac_cones().size() >= 2, "his and the squad's view cones (%d)" % hud.squad.tac_cones().size())
			snap("faces")
			tap(40, face("Rook"))
		222:
			ok(cr.sel.has("Rook") and cr.sel.size() == 1, "tap a face: picked")
			tap(41, grp("*all"))
		224:
			ok(cr.sel.size() == 3, "ALL picks the whole team")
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
			snap("staged")
			tap(48, _chip("op:act:guard"))
		261:
			ok(not hud.squad.staged.is_empty() and hud.squad.staged["act"] == "guard" and not cr._then.has("Rook"), "Guard lit, nothing moves until GO")
			tap(48, _chip("op:go"))
		264:
			ok(hud.squad.staged.is_empty() and String(cr._then.get("Rook", "")) == "guard" and String(cr._then.get("Mira", "")) == "guard", "Guard: both go and will guard there")
			ok(cr._face_to.has("Rook"), "facing the way he dragged")
			touch(49, face("Mira"), true)
		280:
			ok(not hud.squad.side.is_empty() and hud.squad.side["title"] == "Mira", "hold a face: her list beside the column (V2)")
			snap("side")
			var ids: Array = hud.squad.side["rows"].map(func(r): return r[0])
			ok(ids.has("sq:crew:follow:Mira") and ids.has("sq:crew_stance:Mira:sneak") and ids.has("sq:team:Mira:B"), "follow, hold, come, to the ship, stance, teams (%s)" % str(ids))
			touch(49, face("Mira"), false)
		282:
			var r0: Rect2 = Rect2()
			for r in hud.squad.side["rows"]:
				if String(r[0]).begins_with("sq:crew_stance:Mira"):
					r0 = r[2]
			tap(50, r0.get_center())
		284:
			ok(hud.squad.side.is_empty() and String(cr.stance_of.get("Mira", "")) != "relaxed", "a row of her list: done, the list closes")
			main.ui_press("sq:crew_stance:Mira:combat")
			ok(String(cr.stance_of.get("Mira", "")) == "combat", "stance from her list")
			main.ui_press("sq:team:Mira:A")
			ok(hud.squad.team("*A").has("Mira") and hud.squad.team("*A").size() == 3, "Mira into team A (A = %s)" % str(hud.squad.team("*A")))
			tap(50, grp("*B"))
		286:
			ok(cr.sel.is_empty(), "team B is empty now: nobody picked")
			tap(51, row("form").get_center())
		288:
			ok(String(cr.form) == "column", "FORM: line -> column, they re-form round him (%s)" % cr.form)
			tap(52, row("fire").get_center())
		290:
			ok(String(cb.crew_fire) == "will", "FIRE: return -> at will (%s)" % cb.crew_fire)
			ok(main.rig._goal >= float(mark["goal"]) - 0.01, "the view only ever pulls back in TAC (%.0f -> %.0f)" % [mark["goal"], main.rig._goal])
			snap("tac")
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
