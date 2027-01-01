class_name AppGraphics
extends RefCounted
## The iPhone app is drawn with Apple's Metal (Godot's Mobile renderer); the browser and the offline copy stay with OpenGL,
## the only thing they have. Both are the same game: app/metal/make.py readies the app's copy before it is built, and what
## differs in the scripts asks MetalLook.on(). (01-01, Grigor: "Just start the transition.")
## The way back, without a new build: Settings, Phone, "Graphics", or by itself after two starts that never showed a picture.
## Which way is drawn is read by the engine before any script runs, from CFG, so a change needs the app closed and opened.
## gfxcheck=1 on the command line = the same on a computer (tests).

const CFG := "user://graphics.cfg"     # (project.godot of the app's copy: application/config/project_settings_override)
const FILE := "user://app_graphics.json"
const TRIES := 2

static var note := ""                  # for the bug reports


static func here() -> bool:
	return OS.has_feature("ios") or OS.get_cmdline_user_args().has("gfxcheck=1")


static func way() -> String:
	return "metal" if MetalLook.on() else "before"


## as early as a script can: this start counts as failed until it has shown a picture
static func begin() -> void:
	if not here():
		return
	var d := _read()
	if MetalLook.on():
		d["fails"] = int(d["fails"]) + 1
		if int(d["fails"]) >= TRIES:
			_cfg("before")
			d["fell"] = true           # (taken back by shown(), if this start gets there)
	elif d["want"] == "metal":
		if d["fell"]:
			note = "Metal never showed a picture in %d starts, so the app is drawn the way it was before" % TRIES
		else:
			_cfg("metal")              # (a new version gets another try)
	_write(d)


static func shown() -> void:
	if not here():
		return
	var d := _read()
	d["fails"] = 0
	if MetalLook.on():
		d["fell"] = false
		if d["want"] == "metal":
			_cfg("metal")
	_write(d)


## what the next start will use
static func next() -> String:
	var d := _read()
	return "before" if d["fell"] else str(d["want"])


static func choose(w: String) -> void:
	var d := _read()
	d["want"] = w
	d["fell"] = false
	d["fails"] = 0
	_cfg(w)
	_write(d)


static func _read() -> Dictionary:
	var build := FileAccess.get_file_as_string("res://pixel/build.txt").strip_edges()
	var d = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
	if not d is Dictionary:
		d = {"want": "metal"}
	if d.get("build") != build:
		d = {"build": build, "want": d.get("want", "metal"), "fails": 0, "fell": false}
	return d


static func _write(d: Dictionary) -> void:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))


static func _cfg(w: String) -> void:
	var f := FileAccess.open(CFG, FileAccess.WRITE)
	if f != null:
		var m := "mobile" if w == "metal" else "gl_compatibility"
		f.store_string("[rendering]\n\nrenderer/rendering_method=\"%s\"\nrenderer/rendering_method.mobile=\"%s\"\n" % [m, m])
