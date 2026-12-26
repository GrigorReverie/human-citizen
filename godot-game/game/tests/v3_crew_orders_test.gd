extends SceneTree
## Crew orders (Grigor 12-22 20:57Z): orders from the device's crew page (tap a crewmate: plain orders + their skills),
## skill orders on their ring in the live view; suits in three steps (22:10Z: helmet, torso + gloves, legs + boots).
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_crew_orders_test.gd [-- shot]
var main
var pl
var hud
var f := 0
var t0 := 0
var stage := ""
var fails := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func snap(n: String) -> void:
	if OS.get_cmdline_user_args().has("shot"):
		root.get_texture().get_image().save_png("/tmp/crew_%s.png" % n)

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "10", "time_run": "0", "at": "-60,60", "move": "tap"})
	root.add_child(main)

func _put(n: String, p: Vector2) -> void:
	var nd: Node3D = pl.crew.node_of(n)
	nd.global_position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)

func _cap2() -> Vector2:
	return Vector2(main.captain.global_position.x, main.captain.global_position.z)

func _rows(prefix: String) -> Array:
	return hud.device._rows.filter(func(r): return String(r[1]).begins_with(prefix))

func _said(n: String) -> Array:
	return pl.people.log.filter(func(e): return e[0] == n).map(func(e): return String(e[1]))

func _process(_d) -> bool:
	f += 1
	if f == 30:
		pl = main.play
		hud = main.hud
		var rv = main.rover
		rv.position = Vector3(-52, rv.position.y, 66)
		rv.dismount()
		pl.press("crew_all:follow")
		var i := 0
		for n in V3Roles.AWAY:
			_put(n, _cap2() + Vector2(-2.5, -3.0 + 1.5 * i))
			i += 1
		hud.device.open("crew")
	if f == 40:
		hud.device._row("crewrow:Kaia")
	if f == 43:
		ok(hud.device.crew_open == "Kaia", "tap Kaia's row: her orders open")
		ok(not _rows("p:crew:hold:Kaia").is_empty(), "plain orders as chips (HOLD)")
		ok(not _rows("p:role_scout").is_empty() and not _rows("p:role_survey").is_empty(), "her own: SCOUT AHEAD, SURVEY THAT WAY")
		snap("page")
		hud.device._row("p:crew:hold:Kaia")
	if f == 45:
		ok(pl.crew.orders.get("Kaia", "") == "hold", "HOLD from the crew page")
		ok(hud._toast.begins_with("Kaia:"), "her answer comes over the radio: %s" % hud._toast)
		# the live-view ring carries the same skill orders
		var mk: Array = pl.crew.markers().filter(func(m): return m.get("name", "") == "Mira")
		var ids: Array = mk[0]["items"].map(func(it): return String(it[1])) if not mk.is_empty() else []
		ok(ids.has("role_air"), "Mira's ring in the live view: CHECK THE AIR (%s)" % str(ids))
		hud.device._row("p:role_air")
	if f == 47:
		ok(hud._toast.begins_with("Mira: Air's clean"), "Mira reads the air: %s" % hud._toast)
		# Kaia scouts ahead the way he faces
		main.captain.facing = Vector2(1, 0)
		hud.device._row("p:role_scout")
		ok(pl.roles.task.get("Kaia", {}).get("kind", "") == "scout", "Kaia goes ahead")
		t0 = f
		stage = "scout"
	if stage == "scout":
		if pl.roles.task.get("Kaia", {}).is_empty():
			var said := _said("Kaia")
			ok(said.size() > 0 and String(said[-1]).begins_with("Clear ahead") or String(said[-1]).begins_with("Scour"), "she reports: %s" % said[-1])
			ok(pl.crew.orders.get("Kaia", "") == "follow", "and comes back to him")
			stage = "odile"
			t0 = f
		elif f - t0 > 30 * 60:
			ok(false, "Kaia scouted (task %s)" % str(pl.roles.task))
			stage = "odile"
			t0 = f
	if stage == "odile" and f == t0 + 2:
		_put("Odile", _cap2() + Vector2(2, 0))
		pl.press("crew:follow:Odile")
		var u0: int = pl.kit.pack.store.used()
		var its: Array = pl.roles.items_for("Odile").map(func(it): return String(it[1]))
		ok(its.has("role_load"), "Odile: TAKE SOME WEIGHT")
		pl.press("role_load")
		ok(pl.kit.pack.store.used() < u0 and pl.roles.odile_load.used() > 0, "she takes the heavy things (%d -> %d)" % [u0, pl.kit.pack.store.used()])
		ok(pl.kit.reachable().has("odile"), "her pack opens in KIT while she's near")
		pl.press("role_unload")
		ok(pl.roles.odile_load.used() == 0, "GIVE IT BACK")
		# Sefu, on his order
		pl.body.damage(0.2, "test", &"leg")
		pl.roles.task.clear()
		var sf: Array = pl.roles.items_for("Sefu").map(func(it): return String(it[1]))
		ok(sf.has("role_treat:Sefu"), "hurt: Sefu offers PATCH ME UP")
		pl.press("role_treat:Sefu")
		ok(pl.roles.task.get("Sefu", {}).get("kind", "") == "treat", "Sefu comes to treat him")
		# suits in three steps, at her lockers
		var rp: Vector3 = pl.kit.ramp()
		main.captain.global_position = rp
	if stage == "odile" and f == t0 + 6:
		var g = pl.kit.gear
		ok(pl.kit.brask_near(), "at the ramp")
		pl.press("kit_wear:ps_helmet")
		ok(g.worn.get("helmet", "") == "ps_helmet" and g.worn.get("top", "") == "cl_top", "step 1: helmet over his clothes")
		pl.press("kit_wear:ps_top")
		ok(g.worn.get("top", "") == "ps_top" and g.worn.get("gloves", "") == "ps_gloves" and g.worn.get("legs", "") == "cl_legs", "step 2: torso + gloves, cargo pants still on")
		pl.press("kit_wear:ps_legs")
		ok(g.worn.get("legs", "") == "ps_legs" and g.worn.get("boots", "") == "ps_boots" and g.sealed(), "step 3: legs + boots, sealed")
		pl.press("kit_strip:top")
		ok(g.worn.get("top", "") == "cl_top" and not g.worn.has("gloves"), "torso off: gloves off too, his jacket back on")
		hud.device.open("kit")
		hud.device.kit_focus = "me"
	if stage == "odile" and f == t0 + 9:
		ok(hud.device._rows.filter(func(r): return String(r[1]).begins_with("kitworn:")).size() == 4, "KIT shows helmet / torso / legs / armour")
		snap("kit")
		hud.device.close()
		main.captain.global_position = Vector3(-60, main.ground.height_at(-60, 60), 60)
		_put("Kaia", Vector2(-57, 58))
		pl.press("crew:follow:Kaia")
	if stage == "odile" and f == t0 + 40:
		hud.open_ring("m:crew_Kaia")
	if stage == "odile" and f == t0 + 52:
		snap("ring")
		print("DONE fails=%d" % fails)
		quit(1 if fails > 0 else 0)
	return false
