class_name V3BlackBox
extends BlackBox
## Version 2's crash monitor (scripts/black_box.gd, Grigor 12-17: "a crash monitor ingame that gives you the reason
## and the time it crashed") for Version 3 (gameplay port round G7). Same record, same judging of how the last session
## ended (killed / background / graphics lost), told in Version 3's words. The card is the interface track's: this
## gives the verdict as a game notice on start and the full text through play.crash_report().

var play: Node


func doing() -> String:
	var parts: Array = []
	var cap = main.get("captain")
	var rv = main.get("rover")
	if bool(main.get("_parked")) == false and main.get("core") != null:
		var fl = main.get("flight")
		var alt: float = float(fl.alt) if fl != null and fl.get("alt") != null else 0.0
		parts.append("flying the Brask, %d m up" % alt)
	elif rv != null and bool(rv.get("aboard")):
		parts.append("driving the Burro")
	elif cap != null:
		parts.append("on foot at %d, %d" % [cap.global_position.x, cap.global_position.z])
	var wi = main.get("walk_in")
	if wi != null and wi.get("cur") != null and str(wi.cur) != "":
		parts.append("inside %s" % str(wi.cur))
	var rig = main.get("rig")
	if rig != null and rig.camera != null:
		parts.append("view %d m" % rig.camera.size)
	return ", ".join(parts)


func _look() -> void:
	var now := {}
	now["ship"] = "parked" if bool(main.get("_parked")) else "flying"
	var rv = main.get("rover")
	now["rover"] = "aboard" if rv != null and bool(rv.get("aboard")) else "-"
	var wi = main.get("walk_in")
	now["room"] = str(wi.cur) if wi != null and wi.get("cur") != null else ""
	var changed := false
	for k in now:
		if _watch.has(k) and _watch[k] != now[k]:
			_note("%s %s -> %s" % [k, str(_watch[k]), str(now[k])])
			changed = true
		_watch[k] = now[k]
	if changed:
		_beat()


func show_card(p: Dictionary = {}, v: Dictionary = {}) -> void:
	if v.is_empty():
		v = verdict
	if play != null and not v.is_empty():
		play.note("Last session: %s. (Details in the device.)" % str(v.get("title", "")).to_lower())
