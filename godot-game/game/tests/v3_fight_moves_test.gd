extends SceneTree
## Combat round 2026-12-24 (Grigor: "they didn't try to move, flank ... they just stood still", "hard to tell when they were
## shooting", "when the phone is on vertical, it's hard to see to the side where the enemy is"; Sefu "always stays back").
## A real fight at the Scour camp, upright: who moves, who shoots, spacing, facing, call-outs, Sefu, the rounds, the view,
## then the plan map's hooks.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_fight_moves_test.gd
class Plan extends RefCounted:
	var go := {}
	var acts := {}
	var tgt := {}
	var fire := true
	func goal(n): return go.get(n)
	func act(n): return acts.get(n, "")
	func target(n): return tgt.get(n, "")
	func pace(n): return "low" if n == "Kaia" else "run"
	func may_fire(_n): return fire

var main
var cb
var f := 0
var fails := 0
var last := {}
var trav := {}
var shot := {}
var both := 0
var bad := 0
var face_n := 0
var close := 0
var pairs := 0
var sefu_near := 99.0
var off := 0
var on := 0
var falls := 0
var landed := 0
var seen := {}
var plan: Plan
var mark := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "new": "1", "time_run": "0", "t": "14", "at": "1172,-146", "hud": "0"})
	root.add_child(main)

func p2(n) -> Vector2:
	return Vector2(n.global_position.x, n.global_position.z)

func _place(nm: String, q: Vector2) -> void:
	var c: Dictionary = main.play.crew.members()[nm]
	c["node"].visible = true
	c["state"] = "order"
	c["node"].global_position = Vector3(q.x, main.ground.height_at(q.x, q.y), q.y)
	main.play.crew.orders[nm] = "follow"

func _process(_d) -> bool:
	f += 1
	if f == 20:
		cb = main.play.combat
		cb._rng.seed = 5
	if f < 40:
		return false
	if f == 40:
		var k := 0
		for nm in ["Rook", "Kaia", "Mira", "Odile", "Sefu"]:
			_place(nm, p2(main.captain) + Vector2(-2.0 - k % 2, -4.0 + k * 1.9))
			k += 1
		main.play.press("status:combat")
		cb.fought = true
		for r in cb.raiders:
			r["state"] = "alert"
			r["last"] = main.captain.global_position
	if f < 40 + 30 * 30:
		_watch()
		return false
	if f == 40 + 30 * 30:
		_report()
		_plan_start()
		return false
	return _plan()

func _watch() -> void:
	main.play.body.hp = 1.0
	cb.crew_hits.clear()
	cb.crew_down.clear()
	cb._gave_up_said = true
	cb.mag = 12
	for r in cb.raiders:
		r["hp"] = 99
	var t: Dictionary = cb._raider_by(cb.moves.focus)
	if not t.is_empty() and f % 30 == 0:
		main.captain.facing = (p2(t["node"]) - p2(main.captain)).normalized()
		main.cs.facing = main.captain.facing
	var run := 0
	var pos := [p2(main.captain)]
	for nm in cb._crew_out():
		var p: Vector2 = p2(main.play.crew.node_of(nm))
		pos.append(p)
		var s: float = p.distance_to(last.get(nm, p))
		trav[nm] = float(trav.get(nm, 0.0)) + s
		last[nm] = p
		if s > 0.1:
			run += 1
		if s < 0.02 and cb.foe_of(nm) != "" and f > 160 and not main.play.roles.task.has(nm):
			face_n += 1
			if absf(rad_to_deg((main.play.crew.members()[nm]["cs"] as CaptainSprite).facing.angle_to(p2(cb._raider_by(cb.foe_of(nm))["node"]) - p))) > 30.0:
				bad += 1
		if nm == "Sefu":
			for r in cb.alive():
				if r["state"] == "alert" and f > 160:
					sefu_near = minf(sefu_near, p.distance_to(p2(r["node"])))
	for i in pos.size():
		for j in i:
			if f > 160:
				pairs += 1
				if pos[i].distance_to(pos[j]) < 0.8:
					close += 1
	if run >= 5 and f > 160:          # (the first dash to cover is everyone)
		both += 1
	var box := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	for r in cb.alive():
		var rp: Vector2 = p2(r["node"])
		trav[r["id"]] = float(trav.get(r["id"], 0.0)) + rp.distance_to(last.get(r["id"], rp))
		last[r["id"]] = rp
		if rp.distance_to(pos[0]) < 18.0 and f > 200:
			on += 1
			if not box.has_point(main.rig.camera.unproject_position(r["node"].position + Vector3(0, 1, 0))):
				off += 1
	for s in cb.shots:
		if not s.has("n"):
			s["n"] = true
			landed += 1
			if not s["hostile"]:
				shot[s["by"]] = int(shot.get(s["by"], 0)) + 1
			if float(s["fly"]) >= 0.08 and s["what"] in ["body", "ground", "wood", "rock", "metal"]:
				falls += 1

func _report() -> void:
	for nm in ["Rook", "Kaia", "Mira", "Odile"]:
		ok(float(trav[nm]) > 12.0, "%s moves in the fight (%.0f m in 30 s)" % [nm, trav[nm]])
		ok(int(shot.get(nm, 0)) >= 4, "%s shoots (%d rounds)" % [nm, int(shot.get(nm, 0))])
	ok(cb.moves.bounds >= 3, "the pairs swap: %d bounds" % cb.moves.bounds)
	ok(both < 30, "never all five running at once for long (%d frames)" % both)
	ok(float(bad) / maxi(face_n, 1) < 0.08, "standing, they face the one they fight (%d of %d frames off)" % [bad, face_n])
	ok(float(close) / pairs < 0.004, "nobody on top of anybody (%d of %d)" % [close, pairs])
	ok(sefu_near > 6.0, "Sefu stays back (never nearer than %.1f m)" % sefu_near)
	ok(float(trav["vess"]) + float(trav["cobb"]) + float(trav["ruk"]) > 15.0, "the Scour shift about too")
	ok(float(off) / maxi(on, 1) < 0.08, "upright: the ones close enough to fight are on screen (%d of %d frames off)" % [off, on])
	ok(main.rig.fight_wide <= 1.3 and main.rig.fight_lean != Vector3.ZERO, "the view leans, and widens a little at most (%.2f)" % main.rig.fight_wide)
	ok(landed > 30 and falls == landed, "every round takes a moment and lands on something (%d)" % landed)
	ok(main.play.people.log.any(func(l): return " by the " in String(l[1])), "someone calls out where they are")
	# Sefu and a man down in a fight
	var b: int = main.play.roles.task.size()
	main.play.crew.node_of("Mira").global_position = main.play.crew.node_of("Sefu").global_position + Vector3(9, 0, 0)
	cb.crew_down["Mira"] = true
	main.play.roles.task.clear()
	main.play.roles.said.clear()
	main.play.roles._medic_look()
	ok(cb.in_fight() and not main.play.roles.task.has("Sefu"), "someone down in a fight: Sefu does not run in alone")
	ok(main.play.people.log.any(func(l): return l[0] == "Sefu" and "Say the word" in String(l[1])), "Sefu says so instead")
	main.play.roles.press("role_revive:Sefu:Mira")
	ok(main.play.roles.task.has("Sefu"), "told to, Sefu goes")
	cb.crew_down.clear()
	main.play.roles.task.clear()

## the plan map: the captain far back, two people sent in
func _plan_start() -> void:
	cb._spawn()
	cb.supp.clear()
	cb.shots.clear()
	cb.crew_shot_t.clear()
	for r in cb.raiders:
		r["hp"] = 99
	var far: Vector2 = cb.CAMP + Vector2(-95, 30)
	main.captain.position = Vector3(far.x, main.ground.height_at(far.x, far.y), far.y)
	for nm in ["Mira", "Odile", "Sefu"]:
		_place(nm, far + Vector2(-3, 2))
	_place("Rook", cb.CAMP + Vector2(-26, 0))
	_place("Kaia", cb.CAMP + Vector2(-24, 14))
	plan = Plan.new()
	plan.fire = false
	var a: Vector2 = cb.CAMP + Vector2(-11, 1)
	plan.go["Rook"] = Vector3(a.x, 0, a.y)
	plan.acts = {"Rook": "pin", "Kaia": "watch"}
	cb.plan = plan
	mark["a"] = a

func _plan() -> bool:
	var k := f - (40 + 900)
	if k < 260:
		for r in cb.raiders:          # not noticed yet: this part is about the walk and the signal
			r["notice"] = 0.0
			r["state"] = "calm"
	if k == 250:
		ok(p2(main.play.crew.node_of("Rook")).distance_to(mark["a"]) < 1.0, "plan: Rook walks to the drawn spot (%.1f m off)" % p2(main.play.crew.node_of("Rook")).distance_to(mark["a"]))
		plan.go.erase("Rook")
		mark["shots"] = 0
	if k > 250:
		for s in cb.shots:
			if not s["hostile"] and not s.has("n"):
				s["n"] = true
				mark["shots"] += 1
				mark["by"] = s["by"]
	if k == 259:
		ok(int(mark["shots"]) == 0 and not cb.in_fight(), "plan: nobody shoots before the signal")
		plan.fire = true
	if k == 420:
		ok(int(mark["shots"]) > 0 and mark["by"] == "Rook", "plan: on the signal the pinning one opens fire on a calm camp (%d rounds)" % int(mark["shots"]))
		ok(cb.in_fight(), "plan: and it is a fight, with the captain 95 m back")
		ok(cb.sees("vess") is Array and cb.foe_of("Rook") != "", "sees() and foe_of() answer")
		ok(p2(main.play.crew.node_of("Kaia")).distance_to(cb.CAMP + Vector2(-24, 14)) < 2.5, "plan: the watcher stays where they are")
		cb.plan = null
		print("v3_fight_moves_test: %d failed" % fails)
		quit(1 if fails > 0 else 0)
	return false
