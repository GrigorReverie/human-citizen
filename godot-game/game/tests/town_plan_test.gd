extends SceneTree
## Pip: the town plan (towns round 1): godot --headless --path . -s res://tests/town_plan_test.gd
var ok := 0
var bad := 0


func check(name: String, cond: bool, note := "") -> void:
	if cond:
		ok += 1
	else:
		bad += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("  " + note if note != "" else ""))


func _initialize() -> void:
	var sizes := ["camp", "hamlet", "outpost", "village"]
	var locs := ["desert", "ridge", "ice", "rain"]
	var overlaps := 0
	var big_pad := 0
	var out_of_site := 0
	var plans := 0
	var cantinas := 0
	for sz in sizes:
		for n in 40:
			var plan := TownPlan.make(sz, n + 1, locs[n % 4])
			plans += 1
			var parts: Array = plan["parts"]
			var pad: Dictionary = plan["pad"]
			if pad["w"] * TownPlan.CELL >= 48.0:
				big_pad += 1
			for i in parts.size():
				var a: Dictionary = parts[i]
				if a["k"] != "pad" and (a["x"] < 0 or a["y"] < 0 or a["x"] + a["w"] > plan["W"] or a["y"] + a["h"] > plan["H"]):
					out_of_site += 1
				for j in range(i + 1, parts.size()):
					var b: Dictionary = parts[j]
					# buildings must not overlap each other (flat ground, poles and small things may share space)
					if TownPlan._is_b(a["k"]) and TownPlan._is_b(b["k"]) and a["x"] < b["x"] + b["w"] and a["x"] + a["w"] > b["x"] and a["y"] < b["y"] + b["h"] and a["y"] + a["h"] > b["y"]:
						overlaps += 1
			for b in TownPlan.buildings(plan):
				if b["k"] == "cantina":
					cantinas += 1
				# a room must be big enough for its furniture (TownKit hangs it by room type)
				var need := {"cantina": Vector2(14, 10), "depot": Vector2(14, 9), "habitat": Vector2(12, 8), "hangar": Vector2(16, 12)}[b["type"]] as Vector2
				if b["w"] + 0.01 < need.x or b["d"] + 0.01 < need.y:
					bad += 1
					print("FAIL  room too small ", b["k"], " ", b["w"], "x", b["d"])
	check("%d plans made" % plans, plans == 160)
	check("buildings never overlap", overlaps == 0, "%d" % overlaps)
	check("every pad fits at least a 48 m ship", big_pad == plans, "%d of %d" % [big_pad, plans])
	check("all parts inside the site", out_of_site == 0, "%d" % out_of_site)
	check("towns and outposts have cantinas", cantinas > 20, "%d" % cantinas)
	var a1 := TownPlan.make("village", 7, "desert")
	var a2 := TownPlan.make("village", 7, "desert")
	check("same number, same plan", JSON.stringify(a1["parts"]) == JSON.stringify(a2["parts"]))
	var v := TownPlan.make("village", 3, "desert")
	check("a village has many buildings", TownPlan.buildings(v).size() >= 6, "%d" % TownPlan.buildings(v).size())
	var c := TownPlan.make("camp", 3, "desert")
	check("a camp is small", c["parts"].size() < 20 and (c["W"] as int) * 3 <= 60)
	check("village fits a chunk with its pad", (v["W"] * 3 + 0) < 255 and (v["pad"]["y"] + v["pad"]["h"]) * 3 < 255)
	print("town_plan_test: %d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
