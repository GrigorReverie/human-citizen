extends SceneTree
## His game survives what a phone does to it (health round 1, 2026-12-31): the phone dies while the save is being
## written, a file is torn, a system breaks and gives nothing, a place is no number, the save goes missing.
## godot --headless --path . -s res://tests/v3_save_safe_test.gd       (needs no valley: the save alone)
var fails := 0


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _put(path: String, t: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(t)
	f.close()


func _game(x: float) -> Dictionary:
	return {"hour": 9.0, "day": 2, "captain": {"x": x, "z": 5.0, "fx": 0.0, "fz": 1.0}}


func _x() -> float:
	var d := PlaySave.new().read()
	return float(d["captain"]["x"]) if d.has("captain") else -1.0


func _initialize():
	var s := PlaySave.new()
	s.wipe()
	var bag := {"is": ["rope", "lamp"]}
	s.register("kit", func(): return bag.get("is"), func(_d): pass)
	ok(s.write(_game(1.0)) and _x() == 1.0, "a game is saved and read")
	ok(s.write(_game(2.0)) and _x() == 2.0, "the next one takes its place")
	ok(FileAccess.file_exists(PlaySave.BEFORE) and not FileAccess.file_exists(PlaySave.TMP), "the one before is kept, nothing half done lies about")
	# the newest torn in the middle
	var whole := FileAccess.get_file_as_string(PlaySave.PATH)
	_put(PlaySave.PATH, whole.substr(0, whole.length() / 2))
	ok(_x() == 1.0, "newest save torn: he gets the one before")
	_put(PlaySave.PATH, "")
	ok(_x() == 1.0, "newest save empty: he gets the one before")
	var r := PlaySave.new()
	r.pre_load({"save": "1"}, false)
	ok(r.rescued == PlaySave.BEFORE and r.write(_game(3.0)) and _x() == 3.0, "and plays and saves on from there")
	ok(float(JSON.parse_string(FileAccess.get_file_as_string(PlaySave.BEFORE))["captain"]["x"]) == 1.0, "the torn one never became the one before")
	# died between the two renames: the new one still has its working name
	DirAccess.rename_absolute(PlaySave.PATH, PlaySave.TMP)
	ok(_x() == 3.0, "died before the new save had its name: it is found")
	DirAccess.rename_absolute(PlaySave.TMP, PlaySave.PATH)
	# a system that broke
	ok(s.write(_game(4.0)), "saved with his bag")
	bag.erase("is")
	ok(s.write(_game(5.0)) and s.read().get("kit") == ["rope", "lamp"], "a system that gives nothing does not empty his bag")
	# a place that is no number
	ok(not s.write(_game(NAN)) and _x() == 5.0 and s.refused != "", "a place that is no number is not saved (%s)" % s.refused)
	ok(s.write(_game(6.0)) and s.refused == "" and _x() == 6.0, "and the next good one is")
	# the testing menu puts his game aside
	ok(s.keep_copy() and s.write(_game(7.0)) and s.write(_game(8.0)) and s.restore_copy() and _x() == 6.0, "his real game comes back after testing")
	_put(PlaySave.PATH, "torn")
	ok(_x() == -1.0, "and no test game can ever come back in its place")
	s.write(_game(9.0))
	s.write(_game(10.0))
	s.wipe()
	ok(_x() == -1.0, "a new game leaves nothing of the old one")
	print("v3_save_safe_test: %d failed" % fails)
	quit(1 if fails else 0)
