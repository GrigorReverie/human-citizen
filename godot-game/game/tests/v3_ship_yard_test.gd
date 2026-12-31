extends SceneTree
## The crew he has not called live round his ships (Grigor 12-31: "around the spaceship, which is the small one, or inside
## the brass, just doing whatever they're doing" / "When I let them go ... they should go back" / "If it's only the mule
## that we're using, everybody should be visible. Nobody should be just spawning out of nothing."). All the way through: does
## anybody jump, appear or vanish where he can see it?
## godot --headless --fixed-fps 30 --path . -s tests/v3_ship_yard_test.gd [-- both=1] [part=ground|flight]
## both=1: the Brask stands there too; part= one half of it (they can run side by side)
var main
var f := 0
var t0 := 0
var stage := "start"
var fails := 0
var both := false
var last := {}
var odd := []
var acts := {}
var names := ["Rook", "Kaia", "Mira", "Odile", "Sefu", "Ines", "Tomas"]
var hp := Vector3.ZERO
var on_ramp := {}
var pressed := {}
var part := ""

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize() -> void:
	both = "both=1" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			part = a.trim_prefix("part=")
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	var o := {"save": "0", "time_run": "0", "folk": "0", "wx": "0", "squad": "pick", "steps": "1", "welcome": "0", "t": "10", "at": "0,14"}
	o.merge({"fleet": "1", "at": "-8,52"} if both else {"ship": "mule"}, true)
	main.set_meta("opts", o)
	root.add_child(main)

func go(s: String) -> void:
	stage = s
	t0 = f
	pressed.clear()

func late(s: int, what: String) -> bool:
	if f - t0 > 30 * s:
		ok(false, what)
		print("   he: ", main.captain.global_position - main._ship_at, " in use: ", main.sk.id)
		for n in names:
			var y: Dictionary = main.play.crew.yard.st.get(n, {})
			print("   ", n, " ", node(n).global_position - main._ship_at, " ", node(n).visible, " ", y.get("at", "-"), " ", y.get("legs", []), " ", main.play.crew.orders.get(n, ""), " flown ", main.play.crew.flown.has(n))
		end()
		return true
	return false

func end() -> void:
	ok(odd.is_empty(), "nobody jumped, appeared or vanished in sight %s" % str(odd.slice(0, 6)))
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)

func node(n: String) -> Node3D:
	var cr = main.play.crew
	return cr.home_node(n) if cr.home.has(n) else cr.node_of(n)

func once(k: String) -> bool:
	if pressed.has(k):
		return false
	pressed[k] = true
	return true

## under a ship's roof: there he sees nobody from outside
func roofed(p: Vector3) -> bool:
	for s in [[main._ship_at, main.sk]] + main.fleet.standing():
		var l: Vector3 = p - s[0]
		if l.x > s[1].ramp_x.y - 1.0 and s[1].half.has_point(Vector2(l.x, l.z)) and absf(l.z) < (6.0 if s[1].big else 2.2):
			return true
	return false

func watch() -> void:
	var y = main.play.crew.yard
	for n in names:
		var nd := node(n)
		if nd == null:
			continue
		var p: Vector3 = nd.global_position
		if last.has(n) and main._parked:
			var w: Array = last[n]
			if w[1] and nd.visible and p.distance_to(w[0]) > 0.75 and (y.seen(p) or y.seen(w[0])):
				odd.append("%s %s jumped %.1f m in %s" % [f, n, p.distance_to(w[0]), stage])
			if w[1] != nd.visible and y.seen(p) and y.seen(w[0]) and not roofed(p):
				odd.append("%s %s %s at %s in %s" % [f, n, "appeared" if nd.visible else "vanished", (p - main._ship_at).snapped(Vector3(0.1, 0.1, 0.1)), stage])
		last[n] = [p, nd.visible]

func outside() -> Array:
	return names.filter(func(n): return main.play.crew.home.has(n) and main.play.crew.yard.at(n) == "" and node(n).visible)

func _process(_d: float) -> bool:
	f += 1
	if f < 30:
		return false
	var cr = main.play.crew
	var y = cr.yard
	watch()
	var want := 3 if both else 7
	match stage:
		"start":
			ok(cr.home.size() == 7 and cr.members().is_empty(), "nobody is in his squad")
			ok(outside().size() == want, "%d of them are out round the Mule (%d)" % [want, outside().size()])
			var w := {}
			for n in outside():
				w[y.doing(n)] = true
			ok(w.size() >= mini(want - 1, 4), "each at something of their own: %s" % str(w.keys()))
			go("sit" if part == "flight" else "life")
		"life":
			for n in outside():
				acts[n + y.doing(n)] = true
			var near := 9.0
			var o := outside()
			for i in o.size():
				for j in i:
					near = minf(near, node(o[i]).global_position.distance_to(node(o[j]).global_position))
					if near < 0.45:
						odd.append("%d %s (%s) and %s (%s) on one spot" % [f, o[i], y.doing(o[i]), o[j], y.doing(o[j])])
						near = 9.0
			for n in outside():             # nobody hangs about on the ramp (but the one who sits on its edge)
				on_ramp[n] = int(on_ramp.get(n, 0)) + 1 if not y._on_ramp_of(node(n).global_position).is_empty() and not "sitting" in y.doing(n) else 0
				if int(on_ramp[n]) == 90:
					odd.append("%d %s stuck on the ramp (%s)" % [f, n, y.doing(n)])
			if f - t0 > 30 * 60:
				ok(acts.size() >= want * 2, "they go from one thing to the next (%d in 60 s)" % acts.size())
				hp = node("Rook").global_position
				cr.press("crew:follow:Rook")
				ok(cr.members().has("Rook") and node("Rook").global_position.distance_to(hp) < 0.1 and node("Rook").visible, "called: Rook sets off from where he stands")
				cr.press("crew:follow:Tomas")
				go("called")
		"called":
			if node("Rook").global_position.distance_to(main.captain.position) < 6.0 and node("Tomas").visible and node("Tomas").global_position.distance_to(main.captain.position) < 7.0:
				ok(true, "Rook and Tomas walked to him (%.0f s)" % ((f - t0) / 30.0))
				cr.press("crew:ship:Rook")
				ok(cr.home.has("Rook") and not cr.members().has("Rook") and node("Rook").visible, "let go: out of the squad at once, still in sight")
				cr.press("crew:ship:Tomas")
				go("let")
			else:
				late(75, "they come to him")
		"let":
			var home: bool = y.at("Rook") == "" and not y.st["Rook"]["act"].is_empty() and y.st["Rook"]["there"]
			var tom: bool = (y.at("Tomas") == "brask") if both else y.at("Tomas") == "" and y.st["Tomas"]["there"]
			if home and tom:
				ok(true, "both are back at it: %s, %s (%.0f s)" % [y.doing("Rook"), y.doing("Tomas"), (f - t0) / 30.0])
				cr.press("crew_all:come")
				ok(cr.members().size() == 5, "CALL AWAY TEAM: five")
				go("team")
			else:
				late(80, "they go back to the others")
		"team":
			if V3Roles.AWAY.all(func(n): return node(n).visible and node(n).global_position.distance_to(main.captain.position) < 9.0):
				ok(true, "all five came on foot (%.0f s)" % ((f - t0) / 30.0))
				cr.press("crew_all:ship")
				ok(cr.members().is_empty(), "ALL TO THE SHIP: the squad is empty")
				if part == "ground":
					end()
				go("sit")
			else:
				late(80, "the team comes to him")
		"sit":
			if f - t0 > 30 * 15 and once("fly"):
				if both:
					ok(main.sk.id == "mule", "the Mule is in use")
				main.ui_press("fly")
			if main.aboard_parked and once("sat"):
				pressed["t"] = f
			if pressed.has("sat") and names.all(func(n): return y.at(n) == "mule"):
				ok(true, "he sits down: all seven are aboard after %.0f s" % ((f - int(pressed["t"])) / 30.0))
				if not both:
					ok(names.all(func(n): return node(n).visible), "and he sees them in her seats")
				main.ui_press("step_engines")
				go("lift")
			else:
				late(150, "everybody comes aboard")
		"lift":
			if main.engines_on and not main.auto_busy() and once("up"):
				main.lift_off()
			if main.flight.phase == "air" and main.flight.alt > 14.0:
				ok(names.all(func(n): return not node(n).visible), "in the air nobody is left on the ground")
				main.core.pos += Vector2(110, 60)
				go("land")
			else:
				late(60, "lifts")
		"land":
			if f - t0 == 30:
				main.ui_press("land")
			if main._parked and once("down"):
				last.clear()
				pressed["at"] = f
			if main._parked and f - int(pressed.get("at", f)) == 60:
				main.ui_press("step_out")
				go("out")
			late(90, "lands")
		"out":
			var o3 := outside().size()
			if not main.aboard_parked and main.captain.visible and o3 >= names.filter(func(n): return y.base(n) == ["mule", false]).size():
				ok(true, "after the landing %d came down the ramp and are out round her (%.0f s)" % [o3, (f - t0) / 30.0])
				go("far")
			else:
				late(100, "they come out after him")
		"far":
			if once("off"):
				main.captain.position += Vector3(-190, 0, 60)
				main.captain.position.y = main.ground.height_at(main.captain.position.x, main.captain.position.z)
				last.clear()
			if f - t0 == 60:
				ok(outside().is_empty(), "far from her nothing of them is drawn")
				cr.press("crew:follow:Kaia")
				ok(cr.members().has("Kaia"), "called from 200 m off")
			if f - t0 > 60 and node("Kaia").visible and node("Kaia").global_position.distance_to(main.captain.position) < 9.0:
				ok(true, "she came into sight and walked up to him (%.0f s)" % ((f - t0) / 30.0 - 2.0))
				cr.press("crew:ship:Kaia")
				go("gone")
			else:
				late(90, "Kaia comes from far off")
		"gone":
			if not node("Kaia").visible:
				ok(not y.seen(node("Kaia").global_position), "let go out there: she walks off till she is out of sight (%.0f s)" % ((f - t0) / 30.0))
				end()
			else:
				late(90, "Kaia walks out of sight")
	return false
