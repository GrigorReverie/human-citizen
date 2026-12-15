extends SceneTree
## Cave moves (round 9b): drop choice, body curves, sprites present with their timings.
## godot --headless --path . -s res://tests/cave_moves_test.gd
var ok := 0
var bad := 0


func check(name: String, cond: bool, note := "") -> void:
	if cond:
		ok += 1
	else:
		bad += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("  " + note if note != "" else ""))


func _initialize() -> void:
	check("0.3 m step needs no move", CaveMoves.drop_move(0.3) == "")
	check("0.9 m = hop_down", CaveMoves.drop_move(0.9) == "hop_down")
	check("1.3 m = hop_down", CaveMoves.drop_move(1.3) == "hop_down")
	check("1.8 m = ledge_down", CaveMoves.drop_move(1.8) == "ledge_down")
	check("2.6 m = too high", CaveMoves.drop_move(2.6) == "")
	for d: float in [0.5, 0.9, 1.3]:
		var e := CaveMoves.curve("hop_down", 1.0, d)
		check("hop lands %.1f m down" % d, absf(e.y - d) < 0.001 and e.x > 0.5, str(e))
	for d: float in [1.3, 1.75, 2.25]:
		var e := CaveMoves.curve("ledge_down", 1.0, d)
		check("ledge lands %.2f m down" % d, absf(e.y - d) < 0.001, str(e))
		var hang := CaveMoves.curve("ledge_down", 0.66, d)
		check("ledge %.2f: lowered on the arms first" % d, hang.y > 1.25 and hang.y < d + 0.01, str(hang))
	check("ladder_on ends at the climb spot", CaveMoves.curve("ladder_on", 1.0).is_equal_approx(Vector2(CaveMoves.LON_IN, 0)))
	check("ladder_top climbs 1.25 m, ends 0.78 m in", CaveMoves.curve("ladder_top", 1.0).is_equal_approx(Vector2(0.78, -1.25)))
	check("curves start at zero", CaveMoves.curve("ledge_down", 0.0, 2.0) == Vector2.ZERO and CaveMoves.curve("ladder_top", 0.0) == Vector2.ZERO)
	var o := CaveMoves.offset("hop_down", 1.0, Vector3(0, 0, 2), 1.0)
	check("offset follows the facing", absf(o.z - 0.62) < 0.001 and absf(o.y + 1.0) < 0.001, str(o))
	var js: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://people/captain/sprites.json"))
	var mv: Dictionary = js.get("moves", js)
	for k: String in CaveMoves.T:
		check(k + " sprite installed", mv.has(k) and ResourceLoader.exists("res://people/captain/%s_8_c.png" % k))
		if mv.has(k):
			var t: float = float(mv[k]["n"]) / float(mv[k]["fps"])
			check(k + " T matches the sprite", absf(t - CaveMoves.T[k]) < 0.01, "%.2f s" % t)
		check(k + " plays once", MoveBook.ONCE.has(k))
	print("cave_moves_test: %d passed, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
