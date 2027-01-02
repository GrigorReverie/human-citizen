extends Node
class_name FeedbackHook
## Grigor 12-21 04:41Z: "put some text at the top that would help with when I take a screenshot ... a way to add
## comments directly there so I don't have to close the game each time ... I don't even know how I'd go about screen
## recording to show you visual glitches."
## The test page (index.html, test builds only) draws a small NOTE button over the game. Tapping it asks the game
## (window.hcFbCapture) for a picture of this very frame plus where he is and what he is doing; RECORD films until STOP
## (window.hcFbRecord / hcFbStop) as one film strip of up to 16 frames. The page then takes his note (typed or spoken with the
## phone keyboard's mic), stores picture + state + note for the team and sends the note to Claude.
## The live game has no such page hooks, so nothing here runs there (and the info line stays off).

const PLACES := [
	["the pad", Vector2(0, 0), 60.0], ["Halden", Vector2(110, -20), 90.0], ["the market", Vector2(44, -30), 20.0],
	["the farm", Vector2(100, 20), 30.0], ["the cave ledge", Vector2(430, -50), 60.0], ["the ruins", Vector2(575, -20), 50.0],
	["the wreck", Vector2(1080, -260), 120.0], ["the forest clearing", Vector2(1900, 140), 120.0],
	["the salt flats", Vector2(-340, -100), 120.0], ["the Chimneys", Vector2(300, -150), 50.0],
	["the creek pool", Vector2(250, 226), 80.0],
]
const REC_FRAMES := 16             # frames kept in the strip (4 x 4); a long recording keeps every other one and slows
const REC_EVERY := 0.5             # (12-23: a recording runs until he taps STOP, at most REC_MAX s)
const REC_MAX := 120.0

var main: Node
var on := false                    # the page offers notes (test builds only)
var build := "dev"
var _w: JavaScriptObject
var _cbs: Array = []               # keep the callbacks alive
var _rec: Array = []               # film strip frames while recording
var _rec_t := -1.0
var _rec_every := REC_EVERY
var _rec_len := 0.0
var _rec_stop := false


func _ready() -> void:
	_first_picture()
	if OS.get_cmdline_user_args().has("timing=1"):
		RenderingServer.frame_post_draw.connect(_timing)
	if FileAccess.file_exists("res://pixel/build.txt"):
		build = FileAccess.get_file_as_string("res://pixel/build.txt").strip_edges()
	if AppBuild.on():
		on = true                          # the app: no page, but every screenshot he sends carries the lines at the top
		_start_health()
		notes = AppNotes.new()
		notes.setup(self)
		add_child(notes)
		return
	if not OS.has_feature("web"):
		return
	if not bool(JavaScriptBridge.eval("!!window.hcFb", true)):
		return
	on = true
	_start_health()
	_w = JavaScriptBridge.get_interface("window")
	var a := JavaScriptBridge.create_callback(_on_capture)
	var b := JavaScriptBridge.create_callback(_on_record)
	var c := JavaScriptBridge.create_callback(_on_stop)
	_cbs = [a, b, c]
	_w.hcFbCapture = a
	_w.hcFbRecord = b
	_w.hcFbStop = c
	JavaScriptBridge.eval("window.hcFb.ready && window.hcFb.ready()", true)


## the page's NOTE button stood in the top right corner, where the dial is (12-31): it waits under the wrist
## device, and steps below the dial while that lies open across the top
var _note_at := -1
func _place_note() -> void:
	var hud = main.get("hud") if main else null
	if hud == null or hud.get("dial") == null:
		return
	var y := 60
	if hud.dial_open and not hud.dial.wide:
		y = roundi(hud.dial.panel.end.y / maxf(V3Style.unit, 0.01)) + 6
	if y == _note_at:
		return
	_note_at = y
	JavaScriptBridge.eval("(function(){var b=document.getElementById('hcfb-btn');if(b){b.style.right='auto';b.style.left='8px';b.style.top='calc(env(safe-area-inset-top) + %dpx)'}})()" % y, true)


## the one line above the fps readout in test builds: build and place, so a plain screenshot says where it was taken
func info_line() -> String:
	var s := "%s · %s" % [build, place()]
	if AppBuild.on():
		s += "\n" + minute_line()
	return s


## The app's notes are iPhone screenshots sent from TestFlight (1-1, Grigor: "How am I going to be able to give you
## feedback ... from within the app?"). Nothing but the picture and his words comes along, and he stands still while he
## takes it, so the picture itself has to say how the last minute ran.
var health: AppHealth              # the same by place, kept on the phone (pixel/play/app_health.gd)
var _min_t := 0.0
var _min_ms := 0.0
var _min: Array = []               # [fewest pictures a second, slowest picture in ms] for each of the last 60 s
var _peak_mb := 0
var _told := false
var _back := 15.0                 # s in which a long gap is no freeze: loading, or back from another app
var reports: BugReports
var notes: AppNotes                # the app's NOTE button and the list of notes (pixel/play/app_notes.gd)


var _tm := 0
var _tn := 0
## timing=1 (checks of the start): every picture that took long, and the time since the app's start
func _timing() -> void:
	var now := Time.get_ticks_msec()
	_tn += 1
	if _tn == 1 or now - _tm > 300 or _tn % 300 == 0:
		print("PICTURE %d at %.1f s, took %d ms" % [_tn, now / 1000.0, now - _tm])
	_tm = now


func _first_picture() -> void:
	# (the third: the ground is in the picture by then)
	for i in 3:
		await RenderingServer.frame_post_draw
	AppStart.shown()
	if AppStart.note != "":
		BugReports.tell("start", AppStart.note)
	if AppGraphics.note != "":
		BugReports.tell("start", AppGraphics.note)


func _start_health() -> void:
	reports = BugReports.new()
	reports.setup(report_facts)
	add_child(reports)
	health = AppHealth.new()
	health.setup(self)
	add_child(health)


## what every bug report carries beside its own text (pixel/play/bug_reports.gd)
func report_facts() -> Dictionary:
	var d := state()
	d.erase("link_options")
	d["device"] = "%s, %s %s" % [OS.get_model_name(), OS.get_name(), OS.get_version()]
	d["minute"] = minute_line()
	d["played_s"] = int(Time.get_ticks_msec() / 1000)
	d["cap"] = FrameCap.cap_fps
	d["held_at_30"] = FrameCap.held
	d["graphics"] = AppGraphics.way()
	if ChipPictures.looked > 0:
		d["pictures_on_chip"] = ChipPictures.says()
	d["code_ms"] = snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.1)      # (the worst of the last second)
	if main and main.get("_clock_b") != null:
		d["script_ms"] = snappedf(float(main._clock_b.ms), 0.1)      # (usual, the last 30 frames)
	d["physics_ms"] = snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.1)
	d["objects"] = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	d["nodes"] = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	d["at"] = str(_at().round())
	var play = main.get("play") if main else null
	if play != null:
		var box = play.get("black_box")
		if box != null:
			d["trail"] = box.trail()
		var ts = play.get("testing")
		if ts != null:
			d["testing"] = bool(ts.on)
	if main and main.get("storm") != null:
		d["weather"] = str(main.storm.now_name())
	if main and main.get("sk") != null:
		d["ship"] = str(main.sk.title)
	return d


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_back = 5.0                        # (the time spent elsewhere is no freeze)


func _minute(delta: float) -> void:
	_back = maxf(_back - minf(delta, 0.5), 0.0)
	var fc = main.get("frame_cap") if main else null
	if fc == null:
		return
	if not FrameCap.idle:
		_min_ms = maxf(_min_ms, fc.worst_ms())
	_min_t += delta
	if _min_t < 1.0:
		return
	_min_t = 0.0
	_peak_mb = maxi(_peak_mb, int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0))
	# (1-2: the first second after resting still counted the resting rate, so a good minute read "25 fps")
	var fps := FrameCap.picture_fps() if fc.settled() else INF
	_min.append([fps, _min_ms])
	var play = main.get("play")
	var box = play.get("black_box") if play != null else null
	if health != null and box != null:
		var d: String = box.doing()
		if not _told:
			_told = true
			if not box.prev.is_empty():
				health.ended(str(box.verdict.get("title", "Ended")), str(box.prev.get("doing", "")), float(box.prev.get("up", 0)))
				if box.verdict.get("unclean", false) and box.verdict.get("code", "") != "background":
					BugReports.tell("sudden end", box.report_text(), {"place": "", "doing": box.prev.get("doing", "")})
		if _min_ms > 1500.0 and _min_ms < 30000.0 and _back <= 0.0:
			BugReports.tell("freeze", "%s, %s" % [place().get_slice(" (", 0), d.get_slice(",", 0)], {"ms": roundi(_min_ms)})
		var how := "flying" if d.begins_with("flying") else "rover" if d.begins_with("driving") else "on foot"
		health.second("%s, %s" % [place().get_slice(" (", 0), how], "%s, %s" % [place().get_slice("(", 1).trim_suffix(")"), d], fps, _min_ms, int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0))
	_min_ms = 0.0
	if _min.size() > 60:
		_min.pop_front()


func minute_line() -> String:
	var low := INF
	var slow := 0.0
	for e in _min:
		low = minf(low, e[0])
		slow = maxf(slow, e[1])
	return "last minute: %s fps, slowest %d ms · top %d MB" % ["-" if low == INF else str(roundi(low)), roundi(slow), _peak_mb]


func place() -> String:
	var p := _at()
	var best := "the open valley"
	var bd := INF
	for e in PLACES:
		var d: float = Vector2(p.x, p.z).distance_to(e[1])
		if d < e[2] and d < bd:
			bd = d
			best = e[0]
	return "%s (%d, %d)" % [best, p.x, p.z]


func _at() -> Vector3:
	var rig = main.get("rig") if main else null
	if rig != null and rig.get("target") != null:
		return rig.target.global_position
	return Vector3.ZERO


func state() -> Dictionary:
	var d := {"build": build, "place": place(), "engine": Engine.get_version_info().get("string", "")}
	d["fps"] = Engine.get_frames_per_second()
	d["resting"] = FrameCap.idle            # 12-29: true = he stands still and the picture is held at 20 a second on purpose
	var fc = main.get("frame_cap") if main else null
	if fc != null:
		d["slowest_ms"] = roundi(fc.worst_ms())
		d["late_pct"] = roundi(fc.late_share() * 100.0)
	d["draws"] = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	d["video_mb"] = int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
	d["engine_mb"] = int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)
	d["engine_peak_mb"] = int(Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / 1048576.0)
	if main:
		var h: float = float(main.get("hour"))
		d["time"] = "%02d:%02d" % [int(h), int(fmod(h, 1.0) * 60.0)]
		var play = main.get("play")
		if play != null and play.get("black_box") != null:
			d["doing"] = play.black_box.doing()
		var rig = main.get("rig")
		if rig != null and rig.camera != null:
			d["view_m"] = int(rig.camera.size)
		var opts = main.get("opts")
		if opts is Dictionary and not opts.is_empty():
			d["link_options"] = opts
	d["screen"] = [get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y]
	return d


func _on_capture(_args: Array) -> void:
	_capture.call_deferred()


func _capture() -> void:
	# 12-21: most of his phone notes came without a picture (an empty grab). Read it as plain RGB, and try again on
	# the next frames if the grab or the JPEG comes back empty.
	var buf := PackedByteArray()
	for attempt in 4:
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img == null or img.is_empty():
			continue
		img.convert(Image.FORMAT_RGB8)
		buf = img.save_jpg_to_buffer(0.9)
		if buf.size() > 1000:
			break
		buf = img.save_png_to_buffer() if attempt == 3 else PackedByteArray()
	var st := state()
	st["memory"] = MemTally.take(get_tree().root)      # (the grab is done: the short halt of counting isn't in the picture)
	_w.hcFbShot(Marshalls.raw_to_base64(buf), JSON.stringify(st), 1)


## Grigor 12-23 ("it stops only when I stop it recording"): a recording runs until the page's STOP (hcFbStop), not
## 6 s. The strip keeps 16 frames spread evenly over the whole take: when it is full every other frame goes and the
## gap doubles (memory stays ~7 MB however long he talks).
func _on_record(_args: Array) -> void:
	_rec = []
	_rec_t = 0.0
	_rec_every = REC_EVERY
	_rec_len = 0.0
	_rec_stop = false


func _on_stop(_args: Array) -> void:
	if _rec_t >= 0.0:
		_rec_stop = true
		_rec_t = 0.0


func _process(delta: float) -> void:
	if on:
		_minute(delta)
	if AppBuild.on():
		return
	if on:
		_place_note()
	if _rec_t < 0.0:
		return
	_rec_len += delta
	if _rec_len > REC_MAX:
		_rec_stop = true
	_rec_t -= delta
	if _rec_t > 0.0:
		return
	_rec_t = _rec_every
	_grab_frame()


func _grab_frame() -> void:
	await RenderingServer.frame_post_draw
	if _rec_t < 0.0:
		return
	var img := get_viewport().get_texture().get_image()
	# 12-21: his 6 s recording arrived with no picture: an empty grab (as the single shots had) spoilt the strip.
	# Skip an empty frame and take the next one instead.
	if img == null or img.is_empty():
		if not _rec_stop or _rec.is_empty():
			_rec_t = 0.0
			return
	else:
		img.convert(Image.FORMAT_RGB8)
		var s0 := img.get_size()
		img.resize(maxi(int(s0.x / 3.0), 1), maxi(int(s0.y / 3.0), 1), Image.INTERPOLATE_NEAREST)
		if _rec.size() >= REC_FRAMES:
			var kept: Array = []
			for i in range(0, _rec.size(), 2):
				kept.append(_rec[i])
			_rec = kept
			_rec_every *= 2.0
			_rec_t = _rec_every
		_rec.append(img)
	if not _rec_stop:
		return
	_rec_t = -1.0
	_rec_stop = false
	var n := _rec.size()
	var w: int = _rec[0].get_width()
	var h: int = _rec[0].get_height()
	var cols := 4
	var rows := int(ceil(n / 4.0))
	# one film strip: 4 across, read left to right, top to bottom
	var strip := Image.create(w * cols, h * rows, false, Image.FORMAT_RGB8)
	for i in n:
		strip.blit_rect(_rec[i], Rect2i(0, 0, w, h), Vector2i((i % cols) * w, (i / cols) * h))
	_rec = []
	var buf := strip.save_jpg_to_buffer(0.85)
	if buf.size() < 1000:
		buf = strip.save_png_to_buffer()
	var st := state()
	st["rec_s"] = snappedf(_rec_len, 0.1)
	_w.hcFbShot(Marshalls.raw_to_base64(buf), JSON.stringify(st), n)
