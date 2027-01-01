class_name PlaySave
extends RefCounted
## Version 3 saving (gameplay port round G1, 2026-12-20). One save file holds where everything stands, so closing the
## page on the phone and coming back carries on where he left off: the captain's spot and facing, the hour and the day,
## where the Brask is parked (or that she is flying, and where), the rover, and a section for every gameplay system
## that registers one (jobs, items, health, discovery ... as they are ported, round by round).
##
## On the web user:// is the browser's own storage (IndexedDB); Godot copies it there whenever a file closes, so a
## save survives closing the tab. Written every AUTO_S seconds, when the page is hidden or loses focus, after take-off
## and landing, and on request (PixelPlay.press("save")).
##
## Kept out of tests and photo links: no load and no save while a test script runs, or when the link already says
## where to start (at=, t=, fly=, drive=, rover_at=), unless the link has save=1. save=0 turns it off, new=1 starts
## a fresh game (the old save is deleted).

const PATH := "user://v3_save.json"
const TMP := PATH + ".tmp"
const BEFORE := "user://v3_save_before.json"      ## the save before this one: what he gets back if the newest is torn
const VERSION := 1
const AUTO_S := 15.0
## link options that place things themselves: a link with any of these is a test or a photo, not a game to continue
const PLACING := ["at", "t", "fly", "drive", "rover_at", "rover_h", "go"]

var on := true
var loaded := {}             ## what was read at start (empty = a new game)
var sections := {}           ## key -> [getter Callable() -> Variant, setter Callable(Variant)]
var last_saved := 0.0        ## unix time of the last write
var writes := 0
var rescued := ""            ## the file the game was read from, when the save itself was missing or torn
var refused := ""            ## why the last write was not made ("" = it was)
var _last := {}              ## section -> what it held in the last good write


## Decide whether this run saves, and read the old save into the link options before the valley is built.
## Returns true when a save was loaded.
func pre_load(opts: Dictionary, in_test: bool) -> bool:
	var forced := str(opts.get("save", "")) == "1"
	on = forced or (not in_test and str(opts.get("save", "1")) != "0")
	for k in PLACING:
		if opts.has(k) and not forced:
			on = false
	if not on:
		return false
	if str(opts.get("new", "0")) == "1":
		wipe()
		return false
	var d := read()
	if d.is_empty():
		return false
	loaded = d
	for k in d:
		_last[k] = d[k]
	var c: Dictionary = d.get("captain", {})
	if c.get("x") != null and c.get("z") != null:
		opts["at"] = "%f,%f" % [float(c["x"]), float(c["z"])]
	if d.has("hour"):
		opts["t"] = str(float(d["hour"]))
	var sh: Dictionary = d.get("ship", {})
	if sh.has("kind") and not opts.has("ship"):      # the ship he flies (12-31: the Mule or the Brask, YOU, Test switches)
		opts["ship"] = str(sh["kind"])
	var r: Dictionary = d.get("rover", {})
	if r.has("x"):
		opts["rover_at"] = "%f,%f" % [float(r["x"]), float(r["z"])]
		opts["rover_h"] = str(float(r.get("h", PI)))
	if not opts.has("rover_paint"):
		opts["rover_paint"] = str(r.get("paint", "factory"))
		opts["rover_paints"] = ",".join(PackedStringArray(r.get("paints", [])))
	return true


## his game: the save, or if the phone died while it was being written, what stands next to it
func read() -> Dictionary:
	rescued = ""
	for p in [PATH, TMP, BEFORE]:
		var d := _read_one(p)
		if not d.is_empty():
			if p != PATH:
				rescued = p
				push_warning("save: %s is missing or torn, read %s" % [PATH, p])
			return d
	return {}


func _read_one(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var txt := f.get_as_text()
	f.close()
	var js := JSON.new()                  # (parse_string would print an error for a torn file)
	if js.parse(txt) != OK or typeof(js.data) != TYPE_DICTIONARY or int(js.data.get("v", 0)) < 1:
		return {}
	return js.data


func write(d: Dictionary) -> bool:
	if not on:
		return false
	# a place that is no number would load as a broken game for good: better the save from a moment ago
	var c: Dictionary = d.get("captain", {})
	for k in ["x", "z"]:
		if c.has(k) and not is_finite(float(c[k])):
			return _no("the captain's place is no number")
	d["v"] = VERSION
	d["at"] = Time.get_unix_time_from_system()
	for k in sections:
		var g: Callable = sections[k][0]
		if g.is_valid():
			d[k] = g.call()
			# a system that broke gives nothing: what it held last stays, so one fault never empties his bag or his jobs
			if d[k] == null and _last.get(k) != null:
				d[k] = _last[k]
				push_warning("save: '%s' gave nothing, kept what it held" % k)
	var f := FileAccess.open(TMP, FileAccess.WRITE)
	if f == null:
		return _no("cannot open %s" % TMP)
	var whole := f.store_string(JSON.stringify(d))
	f.flush()
	whole = whole and f.get_error() == OK
	f.close()
	var dir := DirAccess.open("user://")
	if not whole or dir == null:          # the phone is full: the save he has stays as it is
		if dir != null:
			dir.remove(TMP.get_file())
		return _no("the phone took only part of it")
	# the old save steps aside, the new one takes its name: at every moment one whole save is there, and read() finds it
	if dir.file_exists(PATH.get_file()) and rescued == "":
		dir.rename(PATH.get_file(), BEFORE.get_file())
	if dir.rename(TMP.get_file(), PATH.get_file()) != OK:
		return _no("cannot name the new save")
	refused = ""
	rescued = ""                          # (a torn one is written over, never kept as the one before)
	for k in sections:
		_last[k] = d[k]
	last_saved = d["at"]
	writes += 1
	return true


func _no(why: String) -> bool:
	if why != refused:
		push_warning("save not written: " + why)
	refused = why
	return false


# ------------------------------------------------------------------ his real game, put aside while he tests (V3Testing)
const COPY := "user://v3_real_game.json"


func has_copy() -> bool:
	return FileAccess.file_exists(COPY)


## the save as it was last written, put aside; read back once to be sure that it is whole
func keep_copy() -> bool:
	if _read_one(PATH).is_empty() or DirAccess.copy_absolute(PATH, COPY) != OK:
		return false
	if copy_head().is_empty():
		drop_copy()
		return false
	return true


func copy_head() -> Dictionary:
	if not has_copy():
		return {}
	var m := FileAccess.get_modified_time(COPY)
	if m != _head_t or _head.is_empty():
		var v = JSON.parse_string(FileAccess.get_file_as_string(COPY))
		_head = {"day": v.get("day", 1), "hour": v.get("hour", 0.0)} if v is Dictionary and int(v.get("v", 0)) >= 1 else {}
		_head_t = m
	return _head

var _head := {}
var _head_t := 0


## the copy is the save again; it only goes once that has worked
func restore_copy() -> bool:
	if copy_head().is_empty() or DirAccess.copy_absolute(COPY, PATH) != OK or _read_one(PATH).is_empty():
		return false
	_forget([TMP, BEFORE])               # (those are the test game's)
	drop_copy()
	return true


func drop_copy() -> void:
	_head = {}
	if has_copy():
		DirAccess.remove_absolute(COPY)


func wipe() -> void:
	_forget([PATH, TMP, BEFORE])
	loaded = {}
	_last = {}
	rescued = ""


func _forget(paths: Array) -> void:
	for p in paths:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


## A gameplay system adds its own part of the save: getter returns plain data (dictionaries, arrays, numbers, strings),
## setter gets it back at start. The setter is called at once if the loaded save has that part.
func register(key: String, getter: Callable, setter: Callable) -> void:
	sections[key] = [getter, setter]
	if loaded.has(key) and setter.is_valid():
		setter.call(loaded[key])
