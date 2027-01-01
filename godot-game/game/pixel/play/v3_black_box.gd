class_name V3BlackBox
extends BlackBox
## Version 2's crash monitor (scripts/black_box.gd, Grigor 12-17: "a crash monitor ingame that gives you the reason
## and the time it crashed") for Version 3 (gameplay port round G7). Same record, same judging of how the last session
## ended (killed / background / graphics lost), told in Version 3's words. The card is the interface track's: this
## gives the verdict as a game notice on start and the full text through play.crash_report().

## stability round 12-21 (Grigor: a hard phone memory budget that counts the peaks) adds three things to Version 2's:
##  - a record while the valley is still loading (early(), from PixelPlay.pre_load), so a crash during loading is
##    told as one instead of as the session before it
##  - the engine memory peak and the draw count in every record
##  - an extra record the moment memory jumps (12 MB or more since the last record), so a spike that kills the page
##    between two 2-second records is still caught, with what he was doing
const JUMP_MB := 12.0

var play: Node
var peak_stat := 0.0
var _last_stat := 0.0
var _last_vid := 0.0


## the first record, written while the valley loads (web only: the phone is what crashes)
static func early(opts: Dictionary) -> void:
	if not OS.has_feature("web") or str(opts.get("bb", "1")) == "0":
		return
	JavaScriptBridge.eval(JS_HOOKS, true)
	var rec := {"status": "running", "start": Time.get_unix_time_from_system() * 1000.0, "up": 0,
		"doing": "loading the valley", "events": [],
		"vid": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 1.0),
		"stat": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 1.0),
		"engine": Engine.get_version_info().get("string", "")}
	JavaScriptBridge.eval("window.hcBB.beat(%s)" % JSON.stringify(JSON.stringify(rec)), true)


func _mem() -> Dictionary:
	var d := super._mem()
	peak_stat = maxf(peak_stat, float(d["stat"]))
	d["peak_stat"] = snappedf(peak_stat, 1.0)
	d["draws"] = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	_last_stat = float(d["stat"])
	_last_vid = float(d["vid"])
	return d


## memory jumped since the last record: note it and write a record now
func _jump() -> bool:
	if _last_stat <= 0.0:
		return false
	var stat := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var vid := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	if stat - _last_stat < JUMP_MB and vid - _last_vid < JUMP_MB:
		return false
	_note("memory jump: engine +%d MB, graphics +%d MB" % [stat - _last_stat, vid - _last_vid])
	_beat()
	return true


func report_text(p: Dictionary = {}, v: Dictionary = {}) -> String:
	var t := super.report_text(p, v)
	var r: Dictionary = prev if p.is_empty() else p
	if r.has("peak_stat"):
		t += "\nEngine memory peak %d MB, %d draws" % [r.get("peak_stat", 0), r.get("draws", 0)]
	return t


func doing() -> String:
	var parts: Array = []
	var cap = main.get("captain")
	var rv = main.get("rover")
	if main.get("core") != null:
		var fl = main.get("flight")
		var alt: float = float(fl.alt) if fl != null and fl.get("alt") != null else 0.0
		parts.append("flying the %s, %d m up%s" % [main.sk.title, alt, ", on his feet inside" if main.aloft.on else ""])
	elif rv != null and bool(rv.get("aboard")):
		parts.append("driving the rover")
	elif cap != null:
		parts.append("on foot at %d, %d" % [cap.global_position.x, cap.global_position.z])
	var wi = main.get("walk_in")
	if wi != null and wi.get("cur") != null and str(wi.cur) != "" and str(wi.cur) != "-1":   # (-1 = outside)
		parts.append("inside %s" % str(wi.cur))
	var rig = main.get("rig")
	if rig != null and rig.camera != null:
		parts.append("view %d m" % rig.camera.size)
	if play != null and not (play.get("off") as Dictionary).is_empty():
		parts.append("switched off: " + ",".join(play.off.keys()))
	return ", ".join(parts)


func _look() -> void:
	if _jump():
		return
	var now := {}
	now["ship"] = "parked" if main.get("core") == null else "walking aboard" if main.aloft.on else "flying"
	var rv = main.get("rover")
	now["rover"] = "aboard" if rv != null and bool(rv.get("aboard")) else "-"
	var wi = main.get("walk_in")
	var fb = main.get("feedback")
	if fb != null and fb.on:
		now["place"] = fb.place().get_slice(" (", 0)
	var hud = main.get("hud")
	if hud != null:
		now["menu"] = "open" if hud.device.is_open() else "shut"
	if main.get("storm") != null:
		now["weather"] = str(main.storm.now_name())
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
