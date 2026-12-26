extends SceneTree
## Gameplay port stills: the away team following the captain, Kesh found by the cave mouth.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --path . -s res://tests/play_shots.gd -- out=/tmp/ps
var SHOTS := [
	#["team_follow", {"t": "18.4", "at": "-20,46", "zoom": "30", "hud": "0"}, "team"],
	#["trail_night", {"t": "20.9", "at": "-40,70", "zoom": "40", "hud": "0"}, "trail"],
	#["beacon_close", {"t": "20.9", "at": "-40,70", "zoom": "8", "hud": "0"}, "beacon"],
	#["pump_fix", {"t": "9.5", "at": "60,-5.4", "zoom": "16", "hud": "0"}, "pump"],
	#["camp_night", {"t": "21.6", "at": "-300,140", "zoom": "16", "hud": "0"}, "camp"],
	#["rope_climb", {"t": "16.2", "at": "534,325", "zoom": "26", "hud": "0"}, "rope"],
	#["kesh_close", {"t": "12", "at": "-20,46", "zoom": "9", "hud": "0"}, "kesh"],
	#["kesh_cave", {"t": "17.6", "at": "519,306", "zoom": "40", "hud": "0"}, "kesh"],
	#["scour_day", {"t": "10.5", "at": "1173,-138", "zoom": "30", "hud": "0"}, "scour"],
	#["scour_fight", {"t": "19.7", "at": "1177,-140", "zoom": "26", "hud": "0"}, "fight"],
	#["scour_night", {"t": "22.5", "at": "1180,-145", "zoom": "22", "hud": "0"}, "sneak"],
]
var out := "/tmp/ps"
const CAVE_SHOTS := [
	["deep_ledge", {"t": "14", "at": "451.5,-85.4", "zoom": "22", "hud": "0"}, "deep_ledge"],
	["deep_camp", {"t": "14", "at": "449,-91.6", "zoom": "22", "hud": "0"}, "deep_camp"],
	["deep_squeeze", {"t": "14", "at": "428.5,-88.6", "zoom": "20", "hud": "0"}, "deep_squeeze"],
	["props_flat", {"t": "10", "at": "-60,80", "zoom": "22", "hud": "0"}, "props_flat"],
	["props_cover", {"t": "16.5", "at": "-60,80", "zoom": "16", "hud": "0"}, "props_cover"],
	["cave_lamp", {"t": "14", "at": "429,-63.5", "zoom": "22", "hud": "0"}, "cave_lamp"],
	["cave_pit", {"t": "14", "at": "418.4,-79.8", "zoom": "20", "hud": "0"}, "cave_pit"],
	["cave_crawl", {"t": "14", "at": "437.4,-61.2", "zoom": "20", "hud": "0"}, "cave_crawl"],
	["fight_flank", {"t": "16.8", "at": "0,0", "zoom": "22", "hud": "0"}, "fight"],
	["squad_guard", {"t": "17.6", "at": "-30,44", "zoom": "18", "hud": "0"}, "squad"],
	["cargo_pad", {"t": "17.4", "at": "-37.2,22.4", "zoom": "16", "hud": "0"}, "cargo_pad"],
	["cargo_rover", {"t": "17.4", "at": "-13.6,36.6", "zoom": "18", "hud": "0"}, "cargo_rover"],
	["cargo_camp", {"t": "18.2", "at": "1900.5,158.5", "zoom": "16", "hud": "0"}, "cargo_camp"],
	["camp_night", {"t": "21.6", "at": "-300,140", "zoom": "16", "hud": "0"}, "camp"],
	["camp_dusk", {"t": "19.2", "at": "-300,140", "zoom": "18", "hud": "0"}, "camp"],
]
var i := 0
var f := 0
var main


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	SHOTS.append_array(CAVE_SHOTS)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			var keep: PackedStringArray = a.substr(5).split(",")
			SHOTS = SHOTS.filter(func(e): return keep.has(e[0]))
	_next()


func _next() -> void:
	if main != null:
		main.queue_free()
	if i >= SHOTS.size():
		quit()
		return
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	var o: Dictionary = SHOTS[i][1].duplicate()
	o["time_run"] = "0"
	main.set_meta("opts", o)
	root.add_child(main)
	f = 0


func _process(_d) -> bool:
	f += 1
	if main == null:
		return false
	var what: String = SHOTS[i][2]
	if f == 15:
		if what == "team":
			main.play.crew.order_all("follow")
			main._stick_id = 99
			main._stick = Vector2(0.55, 0.15)
		elif what == "kesh":
			main.play.jobs.offers.append({"id": "s", "kind": "find", "sub": "", "title": "Find Kesh", "pay": 500, "giver": "rhea", "text": ""})
			main.play.jobs.accept(main.play.jobs.offers.size() - 1)
			main.captain.facing = Vector2(0.5, 1).normalized()
			main.cs.facing = main.captain.facing
			if SHOTS[i][0] == "kesh_close":
				main.play.jobs.kesh["node"].position = main.captain.position + Vector3(2.0, 0, 0.5)
	if what == "trail":
		if f == 15:
			main.play.press("beacon")
			main._stick_id = 99
			main._stick = Vector2(0.5, 0.45)
		if f > 15 and f < 120 and f % 16 == 0:
			main.play.press("chalk")
		if f == 120:
			main._stick = Vector2.ZERO
	if what == "beacon" and f == 15:
		main.captain.facing = Vector2(1, 0.3).normalized()
		main.play.press("beacon")
		main.play.press("chalk")
	if (what == "beacon" or what == "trail") and f == 255:
		main.play.kit._blink = 0.0
	if what == "camp" and f == 15:
		main.captain.facing = Vector2(1, -0.4).normalized()
		main.play.press("camp")
		main.play.body.rest = 0.4
		main.play.press("rest")
	if what == "rope" and f == 15:
		main.captain.facing = Vector2(0, 1)
		main.play.kit.pack.add("rope", 1)
		main.play.press("rope_rig")
		var cb: Basis = main.rig.camera.global_basis
		var r := Vector2(cb.x.x, cb.x.z).normalized()
		var u := Vector2(-cb.z.x, -cb.z.z).normalized()
		main._stick_id = 99
		main._stick = Vector2(Vector2(0, 1).dot(r), Vector2(0, 1).dot(u)).normalized() * 0.7
	if what in ["scour", "fight", "sneak"]:
		var cb = main.play.combat
		if f == 15:
			main.play.press("status:sneak" if what != "fight" else "status:combat")
			if what == "sneak":
				main.torch_off = true
			main.captain.facing = (V3Combat.CAMP - Vector2(main.captain.position.x, main.captain.position.z)).normalized()
			main.cs.facing = main.captain.facing
		if what != "fight" and f > 15:
			for r in cb.raiders:
				r["notice"] = 0.0
		if what == "fight" and f == 40:
			cb.fought = true
			for r in cb.raiders:
				r["state"] = "alert"
				r["notice"] = 1.2
				r["last"] = main.captain.position
		if what == "fight" and f > 40:
			main.play.body.hp = 1.0
			main.play.body.dead = false
		if what == "fight" and f == 257:
			var t: Node3D = cb.raiders[1]["node"]
			cb._shot(main.captain.position + Vector3(0, 1.3, 0), t.position + Vector3(0, 1.0, 0), true, false)
			var h: Node3D = cb.raiders[0]["node"]
			cb._shot(h.position + Vector3(0, 1.5, 0), main.captain.position + Vector3(0, 1.0, 0), false, true)
	if what == "props_flat" and f == 40:
		# stand him in the thickest dry brush near by
		var pr0 = main.play.props
		var cnt := {}
		var hc := Vector2(main.captain.position.x, main.captain.position.z)
		for cc in pr0.grid:
			for e in pr0.grid[cc]:
				if e["cls"] == "brush" and (e["pos"] as Vector2).distance_to(hc) < 220.0 and main.ground.kinds_at(e["pos"].x, e["pos"].y).g < 0.01:
					cnt[cc] = int(cnt.get(cc, 0)) + 1
		var bc: Vector2i = cnt.keys()[0]
		for cc in cnt:
			if cnt[cc] > cnt[bc]:
				bc = cc
		var to := (Vector2(bc) + Vector2(0.5, 0.5)) * V3Props.CELL
		print("brush cell ", bc, " n=", cnt[bc])
		main.captain.position = Vector3(to.x, main.ground.height_at(to.x, to.y), to.y)
	if what == "props_flat" and f == 120:
		# the rover's way through the brush: driven past him left to right on screen, flattening as it goes
		var c: Vector3 = main.captain.position
		var rgt := Vector3(0.70711, 0, -0.70711)
		var cam := Vector3(-0.70711, 0, 0.70711)
		var rv = main.rover
		rv.rotation = Vector3(0, deg_to_rad(45.0), 0)
		for i in 90:
			var q: Vector3 = c + cam * 5.0 + rgt * (-24.0 + i * 0.6)
			rv.position = Vector3(q.x, main.ground.height_at(q.x, q.z), q.z)
			main.play.props.flatten_under(rv.global_transform, 3.2, 1.2)
	if what == "props_cover" and f == 60:
		var pr = main.play.props
		var here := Vector2(main.captain.position.x, main.captain.position.z)
		var best: Dictionary = {}
		for cc in pr.grid:
			for e in pr.grid[cc]:
				if e["cls"] == "rock" and float(e["h"]) >= 1.4 and (best.is_empty() or (e["pos"] as Vector2).distance_to(here) < (best["pos"] as Vector2).distance_to(here)):
					best = e
		var spot: Vector2 = best["pos"] + Vector2(-1, 1).normalized() * (float(best["r"]) + 0.5)
		main.captain.position = Vector3(spot.x, main.ground.height_at(spot.x, spot.y), spot.y)
		print("status ", main.play.press("status:combat"))
		main.captain.facing = (best["pos"] - spot).normalized()
		main.cs.facing = main.captain.facing
		print("cover rock ", best["id"], " at ", best["pos"])
	if what == "props_cover" and f == 255:
		print("stance ", main.play.stance(), " combat ", main.play.combat.stance(), " v ", main.play.combat._cap_v)
	if what.begins_with("deep_") and f == 15:
		var dp = main.play.cave.deep
		if what == "deep_ledge":
			var tp: Vector2 = dp.top_spot()
			main.captain.position = Vector3(tp.x, main.play.cave._floor(tp.x, tp.y), tp.y)
			main.play.kit.pack.add("rope", 1)
			main.play.press("cave_tie")
			var dn: Vector2 = -dp.drop_info()["up"]
			main.captain.facing = dn
			main.cs.facing = dn
		elif what == "deep_camp":
			main.captain.facing = Vector2(0.2, -1).normalized()
			main.cs.facing = main.captain.facing
			dp.cell = 1.0
		else:
			var sq: Array = main.play.cave.spec()["squeeze"][0]
			var mouth := V3Cave.pt(sq[1], sq[2])
			var inn := V3Cave.pt(sq[3], sq[4])
			main.captain.position = Vector3(mouth.x, main.play.cave._floor(mouth.x, mouth.y), mouth.y)
			main.play.press("cave_pack_off")
			var q := mouth.lerp(inn, 0.3)
			main.captain.position = Vector3(q.x, main.play.cave._floor(q.x, q.y), q.y)
			main.captain.facing = (inn - mouth).normalized()
			main.cs.facing = main.captain.facing
	if what == "cave_lamp" and f == 15:
		main.captain.facing = Vector2(-0.3, 1).normalized()
		main.cs.facing = main.captain.facing
		main.play.press("lamp_set")
		main.captain.facing = Vector2(0.6, -1).normalized()
		main.play.press("chalk")
	if what == "cave_pit" and f == 15:
		main.captain.facing = (V3Cave.pt(-13, 31.6) - Vector2(main.captain.position.x, main.captain.position.z)).normalized()
		main.cs.facing = main.captain.facing
		main.play.kit.pack.add("rope", 1)
		main.play.press("cave_rig")
	if what == "fight" and f == 12:
		var cbt = main.play.combat
		var vn: Node3D = cbt.raiders[0]["node"]
		var at := Vector2(vn.position.x, vn.position.z) + Vector2(-9, 4)
		main.captain.position = Vector3(at.x, main.ground.height_at(at.x, at.y), at.y)
		var cr = main.play.crew
		cr.order_all("follow")
		var j := 0
		for n in ["Rook", "Kaia", "Mira"]:
			var q := at + Vector2(-3, -2 + j * 2)
			cr.node_of(n).global_position = Vector3(q.x, main.ground.height_at(q.x, q.y), q.y)
			j += 1
		cbt.raiders[0]["last"] = main.captain.position
		cbt._alert(cbt.raiders[0])
	if what == "fight" and f == 120:
		main.play.press("tactic:flank")
	if what == "squad" and f == 15:
		var cr2 = main.play.crew
		cr2.order_all("follow")
		var c2 := Vector2(main.captain.position.x, main.captain.position.z)
		var j2 := 0
		for n in ["Rook", "Kaia", "Mira"]:
			var q2 := c2 + Vector2(5 + j2 * 0.4, -3 + j2 * 1.3)
			cr2.node_of(n).global_position = Vector3(q2.x, main.ground.height_at(q2.x, q2.y), q2.y)
			j2 += 1
		main.play.press("crew_form:wedge")
		main.play.press("crew_send:%f:%f:0.7:-0.7:guard" % [c2.x + 7.0, c2.y - 3.0])
		main.captain.facing = Vector2(0.7, -0.7)
		main.cs.facing = main.captain.facing
	if what.begins_with("cargo_") and f == 15:
		var jb = main.play.jobs
		jb.offers.append({"id": "s", "kind": "haul", "sub": "std", "title": "Crates to the forest camp", "pay": 420, "giver": "senna", "text": ""})
		jb.accept(jb.offers.size() - 1)
		var cg = main.play.cargo
		main.captain.facing = Vector2(0.8, -0.6).normalized() if what != "cargo_camp" else Vector2(-0.9, -0.4).normalized()
		main.cs.facing = main.captain.facing
		if what == "cargo_rover":
			cg.crates[0]["s"] = "rover"
			cg.crates[1]["s"] = "rover"
		if what == "cargo_camp":
			for j in 3:
				cg._deliver(j, true)
		cg.crates[3]["s"] = "hand"
		cg._redraw()
	if what == "cave_crawl" and f == 15:
		main.captain.facing = Vector2(1, 1).normalized()
		main.cs.facing = main.captain.facing
	if what == "pump" and f == 200:
		main.captain.facing = Vector2(0, -1)
		main.cs.facing = main.captain.facing
		main.play.press("tool:town_pump")
	if what == "team" and f == 200:
		main._stick = Vector2.ZERO
	if f == 259 and what in ["sneak", "fight", "scour"]:
		var cam: Camera3D = main.rig.camera
		var c3 := Vector3(V3Combat.CAMP.x, main.ground.height_at(V3Combat.CAMP.x, V3Combat.CAMP.y), V3Combat.CAMP.y)
		print("camp on screen ", cam.unproject_position(c3), " captain ", cam.unproject_position(main.captain.position), " lamps ", main.play.combat.lamps().size(), " night ", main.night)
		for r in main.play.combat.raiders:
			print(r["name"], " ", r["state"], " ", cam.unproject_position(r["node"].position))
	if f == 260:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s/%s.png" % [out, SHOTS[i][0]])
		print("shot ", SHOTS[i][0])
		i += 1
		_next()
	return false
