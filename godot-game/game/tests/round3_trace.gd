extends SceneTree
## Movement round 3 traces for the stills (headless): who walked where, frame by frame, as JSON.
##   godot --headless --fixed-fps 30 --path . -s res://tests/round3_trace.gd -- out=/tmp/r3/trace.json
var main
var f := 0
var phase := 0
var t0 := 0
var data := {}
var cur := {}
var opts := {}

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2:
			opts[kv[0]] = kv[1]
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)

func cp() -> Vector2:
	return Vector2(main.captain.global_position.x, main.captain.global_position.z)

func pin(p: Person) -> void:
	p.dwell = 999.0
	p.chat_with = null
	p.order = ""

func _physics_process(_d: float) -> bool:
	f += 1
	if f < 60:
		return false
	var juno: Person = main.people.by_id["juno"]
	var cap = main.captain
	match phase:
		0:   # a pad person round a rock
			var best = null
			for r in main.foliage.blockers:
				if r["r"] > 1.2 and (best == null or Vector2(best["pos"].x, best["pos"].z).length() > Vector2(r["pos"].x, r["pos"].z).length()):
					best = r
			var rc := Vector2(best["pos"].x, best["pos"].z)
			var off := Vector2(best["r"] + 6.0, 0.4)
			pin(juno)
			main.nav.world_path(rc, rc)
			var sa: Vector2 = WalkRoute.centre(main.nav.walk.nearest_free(rc - off, 8))
			var sb: Vector2 = WalkRoute.centre(main.nav.walk.nearest_free(rc + off, 8))
			juno.place("world", sa)
			juno.go_to("world", sb)
			cur = {"rock": [rc.x, rc.y, best["r"]], "a": [sa.x, sa.y], "b": [sb.x, sb.y], "p": [], "solid": _solid_near(rc, 12)}
			phase = 1
		1:
			pin(juno)
			cur["p"].append([juno.lp.x, juno.lp.y])
			if juno.arrived():
				data["rock"] = cur
				phase = 2
		2:   # someone in his way makes room
			var a := Vector2(-20.0, 52.0)
			cap.place_world(Vector3(a.x, main.ground_height(a.x, a.y) + 0.05, a.y))
			pin(juno)
			juno.set_meta("room_cd", 0.0)
			juno.place("world", a + Vector2(4.0, 0.0))
			cur = {"a": [a.x, a.y], "b": [a.x + 9.0, a.y], "cap": [], "p": []}
			t0 = f
			phase = 3
		3:
			pin(juno)
			if f == t0 + 10:
				cap.go_to("world", Vector2(cur["b"][0], cur["b"][1]))
			cur["cap"].append([cp().x, cp().y])
			cur["p"].append([juno.lp.x, juno.lp.y])
			if f > t0 + 20 and not cap.routing() and juno.arrived() and not juno.has_meta("room_back"):
				data["room"] = cur
				phase = 4
		4:   # he swings round someone who does not move
			var a2 := Vector2(-20.0, 46.0)
			cap.place_world(Vector3(a2.x, main.ground_height(a2.x, a2.y) + 0.05, a2.y))
			pin(juno)
			juno.set_meta("room_cd", 999.0)
			juno.place("world", a2 + Vector2(5.0, 0.0))
			cur = {"a": [a2.x, a2.y], "b": [a2.x + 10.0, a2.y], "cap": [], "p": [a2.x + 5.0, a2.y]}
			t0 = f
			phase = 5
		5:
			pin(juno)
			if f == t0 + 10:
				cap.go_to("world", Vector2(cur["b"][0], cur["b"][1]))
			cur["cap"].append([cp().x, cp().y])
			if f > t0 + 20 and not cap.routing():
				juno.set_meta("room_cd", 0.0)
				data["swing"] = cur
				phase = 6
		6:   # sneak vs walk
			var a3 := Vector2(-80.0, 90.0)
			var b3 := Vector2(-20.0, 92.0)
			var w := WalkRoute.new()
			w.space = main.get_world_3d().direct_space_state
			w.height_fn = main.ground_height
			w.exclude = [cap.get_rid()]
			w.shelter_fn = main.shelter_at
			var rw := [[a3.x, a3.y]]
			for q in w.find(a3, b3):
				rw.append([q.x, q.y])
			var rs := [[a3.x, a3.y]]
			for q in w.find(a3, b3, true, true):
				rs.append([q.x, q.y])
			var grid := []
			for z in range(78, 106):
				var row := []
				for x in range(-86, -14):
					row.append(snappedf(main.shelter_at(x + 0.5, z + 0.5), 0.01))
				grid.append(row)
			data["sneak"] = {"walk": rw, "sneak": rs, "x0": -86, "z0": 78, "grid": grid, "solid": _solid_near(Vector2(-50, 92), 36, w)}
			var fa := FileAccess.open(opts.get("out", "/tmp/r3/trace.json"), FileAccess.WRITE)
			fa.store_string(JSON.stringify(data))
			fa.close()
			print("wrote trace")
			quit(0)
			return true
	return false

func _solid_near(c: Vector2, r: int, w: WalkRoute = null) -> Array:
	if w == null:
		w = main.nav.walk
	var out := []
	for z in range(int(c.y) - r, int(c.y) + r):
		for x in range(int(c.x) - r, int(c.x) + r):
			if w.blocked(Vector2i(x, z)):
				out.append([x, z])
	return out
