extends SceneTree
## Rocks, trunks, cacti and brush as things (Grigor 2026-12-20): rocks stop him and the rover and are cover in a
## fight; cacti stop him but go under the rover's wheels; brush lets him through, is flattened by the rover and
## stands back up over game hours; crouched in brush he is harder to see.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/play_props_test.gd
var main
var pr
var f := 0
var fails := 0
var stage := 0
var t0 := 0
var mark := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "1", "new": "1", "time_run": "0", "t": "11", "at": "-60,80", "zoom": "30"})
	root.add_child(main)

func _put(p: Vector2) -> void:
	main.captain.position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)

func _first(cls: String, from: Vector2, min_h := 0.0) -> Dictionary:
	var best := {}
	var bd := 1e9
	for c in pr.grid:
		for e in pr.grid[c]:
			if e["cls"] == cls and float(e["h"]) >= min_h and e["mmi"] != null:
				var d: float = (e["pos"] as Vector2).distance_to(from)
				if d < bd and main.ground.kinds_at(e["pos"].x, e["pos"].y).g < 0.03:
					bd = d
					best = e
	return best

func _next() -> void:
	stage += 1
	t0 = f

func _process(_d) -> bool:
	f += 1
	var k := f - t0
	match stage:
		0:
			if k == 40:
				pr = main.play.props
				ok(pr != null and not pr.grid.is_empty(), "the land's pieces are known (%d cells)" % pr.grid.size())
				ok(pr.solids_n > 0, "rocks and trunks are solid (%d)" % pr.solids_n)
				var here := Vector2(main.captain.position.x, main.captain.position.z)
				var rock := _first("rock", here, 1.4)
				ok(not rock.is_empty(), "a boulder nearby")
				if rock.is_empty():
					stage = 9
					return false
				mark["rock"] = rock
				var rp: Vector2 = rock["pos"]
				var y: float = main.ground.height_at(rp.x, rp.y)
				ok(main._solid(Vector3(rp.x, y, rp.y)), "you can't walk into a boulder")
				var side := rp + Vector2(float(rock["r"]) + 1.2, 0)
				ok(not pr.blocks(Vector3(side.x, y, side.y)) or _solid_rock_near(side + Vector2(0.5, 0)), "beside it is open")
				main.rover._checking = true
				ok(main._solid(Vector3(rp.x, y, rp.y)), "the rover can't drive through it either")
				main.rover._checking = false
				var cac := _first("cactus", here)
				if not cac.is_empty():
					var cp: Vector2 = cac["pos"]
					var cy: float = main.ground.height_at(cp.x, cp.y)
					ok(pr.blocks(Vector3(cp.x, cy, cp.y), "walk"), "you step round a cactus")
					ok(not pr.blocks(Vector3(cp.x, cy, cp.y), "drive") or _solid_rock_near(cp), "cactus under the wheels is no wall")
				var bush := _first("brush", here)
				ok(not bush.is_empty(), "brush nearby")
				mark["bush"] = bush
				var bp: Vector2 = bush["pos"]
				ok(not pr.blocks(Vector3(bp.x, main.ground.height_at(bp.x, bp.y), bp.y)), "you walk through brush")
				# cover: put him behind the rock from an observer on the far side
				var cb = main.play.combat
				var away := Vector2(1, 0)
				var me := rp - away * (float(rock["r"]) + 0.6)
				var them := rp + away * 25.0
				var me3 := Vector3(me.x, main.ground.height_at(me.x, me.y), me.y)
				var them3 := Vector3(them.x, main.ground.height_at(them.x, them.y) + 1.6, them.y)
				var ev: Dictionary = cb.evaluate(me3, 1, 0.0, them3)
				ok(float(ev["behind"]) > 0.3, "crouched behind the boulder: in cover (%.2f)" % ev["behind"])
				ok(cb.blocked(them3, me3, 1.0), "the boulder cuts their line of sight")
				ok(cb._near_cover(me), "in a fight he crouches by the rock")
				# brush hides a crouched man
				ok(pr.brush_hide(bp, 1) > pr.brush_hide(bp, 0), "crouched in brush: harder to see than standing")
				# the rover drives over the bush
				var mmi: MultiMeshInstance3D = bush["mmi"]
				mark["h0"] = mmi.multimesh.get_instance_transform(bush["idx"]).basis.y.length()
				var rv = main.rover
				rv.position = Vector3(bp.x, main.ground.height_at(bp.x, bp.y), bp.y)
				rv.speed = 3.0
				_next()
		1:
			if k == 3:
				main.rover.speed = 0.0
				var bush: Dictionary = mark["bush"]
				var mmi: MultiMeshInstance3D = bush["mmi"]
				var h1: float = mmi.multimesh.get_instance_transform(bush["idx"]).basis.y.length()
				ok(pr.flat.has(bush["fkey"]), "the rover flattened the bush")
				ok(h1 < mark["h0"] * 0.4, "flat: its picture lies low (%.2f -> %.2f)" % [mark["h0"], h1])
				ok(pr.brush_hide(bush["pos"], 1) == 0.0, "flattened brush hides nobody")
				var st: Dictionary = main.play.save.sections["props"][0].call()
				ok(st["flat"].has(bush["fkey"]), "the save remembers it")
				main.rover.position += Vector3(30, 0, 0)
				main.hour += 3.0
				_next()
		2:
			if k == 45:
				var bush: Dictionary = mark["bush"]
				var mmi: MultiMeshInstance3D = bush["mmi"]
				var h2: float = mmi.multimesh.get_instance_transform(bush["idx"]).basis.y.length()
				ok(h2 > mark["h0"] * 0.4 and h2 < mark["h0"] * 0.99, "3 hours later: half way back up (%.2f)" % h2)
				main.hour += 4.0
				_next()
		3:
			if k == 45:
				var bush: Dictionary = mark["bush"]
				var mmi: MultiMeshInstance3D = bush["mmi"]
				var h3: float = mmi.multimesh.get_instance_transform(bush["idx"]).basis.y.length()
				ok(not pr.flat.has(bush["fkey"]) and absf(h3 - mark["h0"]) < 0.001, "7 hours later: standing again")
				_next()
				stage = 9
		9:
			print("DONE fails=%d" % fails)
			print("play_props_test: %d failed" % fails)
			quit(1 if fails > 0 else 0)
	return false

func _solid_rock_near(p: Vector2) -> bool:
	for e in pr.near(p, 4.0):
		if e["cls"] != "brush" and e["cls"] != "cactus" and p.distance_to(e["pos"]) < float(e["r"]) + 1.0:
			return true
	return false
