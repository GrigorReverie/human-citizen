class_name PixelPlay
extends Node
## Version 3's gameplay, ported from Version 2 one round at a time (thread "Port all gameplay into Version 3",
## plan doc section "Gameplay port"). One node under the valley (main.play) holds every gameplay system, the same way
## Version 2's GameSystems did, so valley_main.gd only needs three hooks: PixelPlay.pre_load(opts) before the valley
## is built, PixelPlay.new() + setup(self) at the end of _ready, and nothing else (it reads the valley's own state).
##
## Screens and buttons belong to the interface track. They use:
##   press(id) -> String     "save", "new_game", "photo" (photo mode on/off), "photo_shot", "mute" / "unmute"
##   actions() -> Array      context buttons [[label, id, main], ...] (empty in round G1)
##   clock_text() -> String  "Day 2 · 19:12"
##   status() -> Dictionary  saved_at, continued, day, muted, photo, sound_ready
##
## Round G1 (2026-12-20): saving (PlaySave), sound (PixelSound), the day count and clock line, photo mode.
## Desktop keys while testing: P photo mode, O photo shot (in photo mode), M mute.

var main: Node3D
var save := PlaySave.new()
var sound: PixelSound
var day := 1
var continued := false           ## this run carried on from a save
var photo := false
var _auto := 0.0
var _last_hour := -1.0
var _photo_time_run := true
var _vis_cb                      ## the page-hidden callback (kept alive)
var _pending := {}               ## what the save says, applied once the valley stands


## called by valley_main right after reading its link options: may fill at= / t= / rover_at= from the save
static func pre_load(opts: Dictionary, tree: SceneTree) -> PlaySave:
	var s := PlaySave.new()
	var in_test: bool = tree != null and tree.get_script() != null
	s.pre_load(opts, in_test)
	return s


func setup(m: Node3D, pre: PlaySave = null) -> void:
	main = m
	name = "Play"
	if pre != null:
		save = pre
	continued = not save.loaded.is_empty()
	sound = PixelSound.new()
	add_child(sound)
	sound.setup(m, self)
	SoundMix.apply()
	_pending = save.loaded.duplicate(true)
	day = int(_pending.get("day", 1))
	sound.muted = bool(_pending.get("muted", false))
	_last_hour = float(main.hour)
	if save.on and OS.has_feature("web"):
		_vis_cb = JavaScriptBridge.create_callback(_on_page_hidden)
		var w = JavaScriptBridge.get_interface("window")
		if w != null:
			w.hcV3Hidden = _vis_cb
			JavaScriptBridge.eval("document.addEventListener('visibilitychange',function(){if(document.hidden&&window.hcV3Hidden)window.hcV3Hidden()});window.addEventListener('pagehide',function(){if(window.hcV3Hidden)window.hcV3Hidden()});", true)
	call_deferred("_apply_pending")


## the parts of the save the valley's link options can't carry (the parked ship, a flight in progress)
func _apply_pending() -> void:
	var c: Dictionary = _pending.get("captain", {})
	if c.has("fx"):
		var f := Vector2(float(c["fx"]), float(c["fz"]))
		if f.length() > 0.1:
			main.captain.facing = f.normalized()
			main.cs.facing = f.normalized()
	var sh: Dictionary = _pending.get("ship", {})
	if sh.is_empty():
		return
	if bool(sh.get("parked", true)):
		var at := Vector3(float(sh.get("x", 0.0)), float(sh.get("y", 0.0)), float(sh.get("z", 0.0)))
		if Vector2(at.x, at.z).length() > 1.0:
			main._ship_at = Vector3(at.x, main.ground.height_at(at.x, at.z), at.z)
			main._set_parked_picture_at(main._ship_at)
	else:
		main._ship_at = Vector3(float(sh.get("x", 0.0)), float(sh.get("y", 0.0)), float(sh.get("z", 0.0)))
		main._take_off(true)
		if main.core != null:
			main.core.pos = Vector2(float(sh.get("x", 0.0)), float(sh.get("z", 0.0)))
			main.core.y = float(sh.get("fy", main.core.y))
			main.core.h = float(sh.get("h", 0.0))


# ------------------------------------------------------------------ the save
func state() -> Dictionary:
	var cap: Node3D = main.captain
	var d := {"hour": main.hour, "day": day, "muted": sound.muted}
	var cp := cap.position
	if not cap.visible:
		# aboard the ship or the rover: he comes back standing beside it
		var t: Node3D = main.rig.target if main.rig.target != null else cap
		cp = t.global_position + Vector3(-6, 0, 4)
	d["captain"] = {"x": cp.x, "z": cp.z, "fx": cap.facing.x, "fz": cap.facing.y}
	if main._parked:
		d["ship"] = {"parked": true, "x": main._ship_at.x, "y": main._ship_at.y, "z": main._ship_at.z}
	elif main.core != null:
		d["ship"] = {"parked": false, "x": main.core.pos.x, "z": main.core.pos.y, "fy": main.core.y, "h": main.core.h, "y": main._ship_at.y}
	var rv = main.get("rover")
	if rv != null:
		d["rover"] = {"x": rv.position.x, "z": rv.position.z, "h": rv.heading}
	return d


func save_now() -> bool:
	return save.write(state())


func _on_page_hidden(_args = null) -> void:
	save_now()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if main != null:
			save_now()


# ------------------------------------------------------------------ the frame
var _was_parked := true
func _process(delta: float) -> void:
	if main == null:
		return
	# the day count: the clock passing midnight
	var h: float = main.hour
	if _last_hour >= 0.0 and h < _last_hour - 12.0:
		day += 1
	_last_hour = h
	if save.on:
		_auto += delta
		var parked: bool = main._parked
		if _auto >= PlaySave.AUTO_S or parked != _was_parked:
			_auto = 0.0
			save_now()
		_was_parked = parked
	_keys()


var _kp := {}
func _keys() -> void:
	for k in [KEY_P, KEY_O, KEY_M]:
		var down := Input.is_physical_key_pressed(k)
		if down and not _kp.get(k, false):
			match k:
				KEY_P: press("photo")
				KEY_O: press("photo_shot")
				KEY_M: press("unmute" if sound.muted else "mute")
		_kp[k] = down


# ------------------------------------------------------------------ for the interface
func press(id: String) -> String:
	match id:
		"save":
			return "Saved." if save_now() else "Saving is off for this link."
		"new_game":
			save.wipe()
			save.on = false
			get_tree().reload_current_scene()
			return "New game."
		"photo":
			set_photo(not photo)
			return "Photo mode." if photo else ""
		"photo_shot":
			return take_shot()
		"mute":
			sound.muted = true
			save_now()
			return "Sound off."
		"unmute":
			sound.muted = false
			save_now()
			return "Sound on."
	return ""


func actions() -> Array:
	return []


func clock_text() -> String:
	var h: float = main.hour
	return "Day %d · %02d:%02d" % [day, int(h), int(fmod(h, 1.0) * 60.0)]


func status() -> Dictionary:
	return {"saved_at": save.last_saved, "continued": continued, "day": day, "muted": sound.muted, "photo": photo,
		"sound_ready": sound.progress(), "saving": save.on}


## photo mode: the HUD goes, the hour holds, the world keeps moving (grass, water, animals)
func set_photo(on: bool) -> void:
	if on == photo:
		return
	photo = on
	var hud = main.get("hud") if main.get("hud") != null else main.get("_hud")
	if hud != null:
		hud.visible = not on
	if on:
		_photo_time_run = main.time_run
		main.time_run = false
	else:
		main.time_run = _photo_time_run


## a still of the screen: saved to user://photos/ and, on the web, handed to the browser as a download
func take_shot() -> String:
	var img := get_viewport().get_texture().get_image()
	if img == null:
		return ""
	DirAccess.make_dir_recursive_absolute("user://photos")
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var path := "user://photos/v3-%s.png" % stamp
	img.save_png(path)
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(img.save_png_to_buffer(), "human-citizen-%s.png" % stamp, "image/png")
	return path
