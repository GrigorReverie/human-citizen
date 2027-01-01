extends SceneTree
## The app's way back from Metal (pixel/app_graphics.gd): godot --headless --path . -s res://tests/app_graphics_test.gd -- gfxcheck=1
var fails := 0


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	fails += int(not c)


## a start as the phone does it: the engine reads the file, the scripts run, and a picture comes or doesn't
func start(picture: bool) -> String:
	var c := ConfigFile.new()
	MetalLook._on = int(c.load(AppGraphics.CFG) != OK or c.get_value("rendering", "renderer/rendering_method.mobile") == "mobile")
	AppGraphics.note = ""
	AppGraphics.begin()
	if picture:
		AppGraphics.shown()
	return AppGraphics.way()


func build(n: String) -> void:
	var d := AppGraphics._read()
	d["build"] = n
	AppGraphics._write(d)


func _initialize() -> void:
	for f in [AppGraphics.CFG, AppGraphics.FILE]:
		DirAccess.remove_absolute(f)
	ok(start(true) == "metal" and start(true) == "metal", "a fresh app is drawn with Metal")
	ok(start(false) == "metal" and start(true) == "metal" and start(true) == "metal", "one start cut short changes nothing")
	ok(start(false) == "metal" and start(false) == "metal", "two starts without a picture ...")
	ok(start(true) == "before" and AppGraphics.note != "" and AppGraphics.next() == "before", "... and the third is drawn as before, and says so")
	ok(start(true) == "before", "it stays that way")
	AppGraphics.choose("metal")
	ok(AppGraphics.next() == "metal" and start(true) == "metal", "until he picks Metal again")
	AppGraphics.choose("before")
	ok(AppGraphics.way() == "metal" and AppGraphics.next() == "before", "a pick waits for the next start")
	ok(start(true) == "before" and start(false) == "before" and start(true) == "before" and AppGraphics.note == "", "picked: drawn as before, without a complaint")
	build("an older version")
	ok(start(true) == "before" and start(true) == "before", "a new version keeps what he picked")
	AppGraphics.choose("metal")
	start(false)
	start(false)
	start(true)
	build("an older version")
	ok(start(true) == "before" and start(true) == "metal", "a new version tries Metal again after a fall-back")
	for f in [AppGraphics.CFG, AppGraphics.FILE]:
		DirAccess.remove_absolute(f)
	print("DONE ", fails, " failed")
	quit(fails)
