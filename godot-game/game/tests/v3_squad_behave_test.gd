extends SceneTree
## Squad behaviour (Grigor 12-23 06:25-06:33 notes): group moves keep their shape, a scan order sends the best
## scanner while the rest cover her, idle crew wander within comms, tool jobs handed to the one who knows them.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_squad_behave_test.gd [-- shot]
var main
var f := 0
var fails := 0
var cr
var mark := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func snap(n: String) -> void:
	if OS.get_cmdline_user_args().has("shot"):
		root.get_texture().get_image().save_png("/tmp/behave_%s.png" % n)

func p2(n: String) -> Vector2:
	var nd: Node3D = cr.node_of(n)
	return Vector2(nd.global_position.x, nd.global_position.z)

func cap2() -> Vector2:
	return Vector2(main.captain.global_position.x, main.captain.global_position.z)

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "10", "time_run": "0", "at": "40,10"})
	root.add_child(main)

func _process(_d):
	f += 1
	if main.get("play") == null:
		return false
	cr = main.play.crew
	match f:
		30:
			main.play.press("crew_all:come")
		260:
			# 1. a group move: all to a spot 22 m off, facing east, keeping the line
			var t := cap2() + Vector2(0, 22)
			mark["t"] = t
			cr.press("crew_pick:all")
			cr.press("crew_send:%f:%f:1:0:hold:1.6" % [t.x, t.y])
			mark["names"] = cr._grp.keys()
			ok(cr._grp.size() >= 3 and cr._own.size() >= 3, "a group move: one block, his own order (%d)" % cr._grp.size())
		300:
			var ds := []
			for n in mark["names"]:
				var g: Vector3 = cr._hold_at[n]
				ds.append(p2(n).distance_to(Vector2(g.x, g.z)))
			ds.sort()
			ok(float(ds[-1]) - float(ds[0]) < 6.0, "on the way they keep together (left %.1f .. %.1f m)" % [ds[0], ds[-1]])
		520:
			var at := 0
			for n in mark["names"]:
				if cr.orders.get(n, "") == "station":
					at += 1
			ok(at >= mark["names"].size() - 1, "they arrive and hold their slots (%d of %d)" % [at, mark["names"].size()])
			snap("block")
			# 2. scan order with everyone picked
			var t2: Vector2 = mark["t"] + Vector2(14, 0)
			mark["t2"] = t2
			cr.press("crew_pick:all")
			cr.press("crew_send:%f:%f:0:0:scan:1.2" % [t2.x, t2.y])
			ok(String(cr._then.get("Kaia", "")) == "scan", "scan: Kaia, the surveyor, does it")
			var cov := 0
			for n in cr._then:
				if n != "Kaia" and String(cr._then[n]) == "guard":
					cov += 1
			ok(cov >= 2, "... the rest cover her (%d)" % cov)
		800:
			var t3: Vector2 = mark["t2"]
			print("  kaia ", p2("Kaia"), " goal ", cr._hold_at["Kaia"], " ord ", cr.orders.get("Kaia"), " act ", cr.act.get("Kaia"), " solid ", main._solid(Vector3(t3.x, main.ground.height_at(t3.x, t3.y) + 0.5, t3.y)), " rel ", cr.rel_now("Kaia"), " cap ", cap2())
			ok(p2("Kaia").distance_to(mark["t2"]) < 2.5, "Kaia at the spot (%.1f m)" % p2("Kaia").distance_to(mark["t2"]))
			var outw := 0
			for n in cr._face_to:
				if n == "Kaia":
					continue
				var away: Vector2 = (p2(n) - mark["t2"]).normalized()
				if (cr._face_to[n] as Vector2).dot(away) > 0.7 and p2(n).distance_to(mark["t2"]) > 3.0:
					outw += 1
			ok(outw >= 2, "the others round her, facing out (%d)" % outw)
			snap("scan")
			# 3. idle: all follow, he stands still
			main.play.press("crew_all:follow")
			mark["p0"] = {}
		1000:
			for n in mark["names"]:
				mark["p0"][n] = p2(n)
		1500:
			var moved := 0
			var inside := true
			for n in mark["names"]:
				if p2(n).distance_to(mark["p0"][n]) > 1.0:
					moved += 1
				if p2(n).distance_to(cap2()) > 60.0:
					inside = false
			ok(moved >= 2, "he stands about: they wander on their own (%d moved)" % moved)
			ok(inside, "... all within comms of him")
			snap("wander")
			# 4. hand a tool job: the fuel pump at Halden
			var pp: Vector2 = main.play.kit.FIXES["town_pump"]["pos"]
			main.captain.position = Vector3(pp.x - 2, main.ground.height_at(pp.x - 2, pp.y + 2), pp.y + 2)
			for n in mark["names"]:
				var nd: Node3D = cr.node_of(n)
				nd.global_position = main.captain.position + Vector3(randf_range(-3, 3), 0, 3)
		1530:
			var items := []
			for m in main.play.kit.markers():
				if m["key"] == "fix_town_pump":
					items = m["items"]
			var ids := items.map(func(it): return String(it[1]))
			ok(ids.has("role_do:Rook:town_pump"), "the pump's ring offers ROOK: DO IT (%s)" % str(ids))
			main.play.press("role_do:Rook:town_pump")
			ok(main.play.roles.doing("town_pump"), "Rook takes the job")
		1800:
			ok(main.play.kit.fixed_at.has("town_pump"), "Rook fixed the pump (task %s, Rook at %s, goal %s)" % [main.play.roles.task.get("Rook", {}), cr.node_of("Rook").global_position, main.play.roles.goal("Rook")])
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
