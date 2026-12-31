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
const VERSION := 1
const AUTO_S := 15.0
## link options that place things themselves: a link with any of these is a test or a photo, not a game to continue
const PLACING := ["at", "t", "fly", "drive", "rover_at", "rover_h", "go"]

var on := true
var loaded := {}             ## what was read at start (empty = a new game)
var sections := {}           ## key -> [getter Callable() -> Variant, setter Callable(Variant)]
var last_saved := 0.0        ## unix time of the last write
var writes := 0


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
	var c: Dictionary = d.get("captain", {})
	if c.has("x"):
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


func read() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return {}
	var v = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(v) != TYPE_DICTIONARY or int(v.get("v", 0)) < 1:
		return {}
	return v


func write(d: Dictionary) -> bool:
	if not on:
		return false
	d["v"] = VERSION
	d["at"] = Time.get_unix_time_from_system()
	for k in sections:
		var g: Callable = sections[k][0]
		if g.is_valid():
			d[k] = g.call()
	var tmp := PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d))
	f.close()
	# replace in one step so a phone that dies mid-write keeps the previous save
	var dir := DirAccess.open("user://")
	if dir == null:
		return false
	if dir.file_exists(PATH.get_file()):
		dir.remove(PATH.get_file())
	dir.rename(tmp.get_file(), PATH.get_file())
	last_saved = d["at"]
	writes += 1
	return true


# ------------------------------------------------------------------ his real game, put aside while he tests (V3Testing)
const COPY := "user://v3_real_game.json"


func has_copy() -> bool:
	return FileAccess.file_exists(COPY)


## the save as it was last written, put aside; read back once to be sure that it is whole
func keep_copy() -> bool:
	if read().is_empty() or DirAccess.copy_absolute(PATH, COPY) != OK:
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
	if copy_head().is_empty() or DirAccess.copy_absolute(COPY, PATH) != OK or read().is_empty():
		return false
	drop_copy()
	return true


func drop_copy() -> void:
	_head = {}
	if has_copy():
		DirAccess.remove_absolute(COPY)


func wipe() -> void:
	var dir := DirAccess.open("user://")
	if dir != null and dir.file_exists(PATH.get_file()):
		dir.remove(PATH.get_file())
	loaded = {}


## A gameplay system adds its own part of the save: getter returns plain data (dictionaries, arrays, numbers, strings),
## setter gets it back at start. The setter is called at once if the loaded save has that part.
func register(key: String, getter: Callable, setter: Callable) -> void:
	sections[key] = [getter, setter]
	if loaded.has(key) and setter.is_valid():
		setter.call(loaded[key])
