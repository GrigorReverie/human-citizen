extends SceneTree
## Specialist jobs: medic heal order, revive, bleed-out, not-my-job, auto-heal, heal the captain.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/heal_test.gd
var main
var f := 0
var fails := 0
var sefu: Person
var rook: Person
var kaia: Person


func _initialize():
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func ok(c: bool, w: String) -> void:
	print(("PASS " if c else "FAIL ") + w)
	if not c:
		fails += 1


func _process(_d) -> bool:
	f += 1
	match f:
		20:
			Engine.time_scale = 3.0
			sefu = main.people.by_id["sefu"]
			rook = main.people.by_id["rook"]
			kaia = main.people.by_id["kaia"]
			for p in [sefu, rook, kaia]:
				main.people.join_squad(p)
			var c: Vector3 = main.captain.global_position
			sefu.place("world", Vector2(c.x + 6, c.z))
			rook.place("world", Vector2(c.x + 9, c.z + 3))
			kaia.place("world", Vector2(c.x - 6, c.z))
			rook.hp = 0.5
			ok(main.specialty.jobs_for(sefu) == ["heal"], "medic has the heal job")
			ok(main.specialty.jobs_for(kaia).is_empty(), "surveyor has no heal job")
			ok(not main.specialty.order(kaia, rook), "a surveyor told to heal says it's not their job")
			ok(main.specialty.order(sefu, rook), "medic takes the heal order")
			main.specialty._auto_t = 99.0
		250:
			ok(rook.hp >= 0.99, "medic walked over and healed him to full (hp %.2f)" % rook.hp)
			ok(not main.specialty.active.has(sefu), "job finished and cleared")
			rook.hp = 0.0
			main.combat._down(rook)
			ok(rook.act == "down", "rook is down")
			main.specialty.order(sefu, rook)
		500:
			ok(rook.hp > 0.2 and rook.act != "down", "healing a downed person gets them up (hp %.2f)" % rook.hp)
			kaia.hp = 0.0
			main.combat._down(kaia)
			main.specialty._bleed_out(130.0)
			ok(kaia.get_meta("dead", false), "nobody heals them: they bleed out")
			ok(not main.specialty.job_for(sefu, kaia) == "heal", "the dead can't be healed")
			main.vitals.wound = 0.4
			main.specialty._auto_t = 0.0
		520:
			ok(main.specialty.active.has(sefu) or main.vitals.wound < 0.4, "idle medic goes to heal the hurt captain by himself")
			# not safe: an alert hostile with a clear line stops the self-started heal
			main.specialty.cancel(sefu)
			main.vitals.wound = 0.4
			var c2: Vector3 = main.captain.global_position
			main.combat.place_hostile(c2.x + 9, c2.z)
			main.combat.hostiles[0].state = "alert"
			ok(not main.specialty._safe(sefu, main.captain), "an alert hostile in sight makes automatic healing unsafe")
			main.combat.clear_hostiles()
			sefu.shot_t = main.combat._clock
			ok(not main.specialty._safe(sefu, main.captain), "just shot at: not safe")
			print("HEAL TEST: %d failed" % fails)
			quit(1 if fails > 0 else 0)
	return false
