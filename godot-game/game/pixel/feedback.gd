extends Node
class_name FeedbackHook
## Grigor 12-21 04:41Z: "put some text at the top that would help with when I take a screenshot ... a way to add
## comments directly there so I don't have to close the game each time ... I don't even know how I'd go about screen
## recording to show you visual glitches."
## The test page (index.html, test builds only) draws a small NOTE button over the game. Tapping it asks the game
## (window.hcFbCapture) for a picture of this very frame plus where he is and what he is doing; RECORD asks for 12
## frames over 6 s as one film strip (window.hcFbRecord). The page then takes his note (typed or spoken with the
## phone keyboard's mic), stores picture + state + note for the team and sends the note to Claude.
## The live game has no such page hooks, so nothing here runs there (and the info line stays off).

const PLACES := [
	["the pad", Vector2(0, 0), 60.0], ["Halden", Vector2(110, -20), 90.0], ["the market", Vector2(44, -30), 20.0],
	["the farm", Vector2(100, 20), 30.0], ["the cave butte", Vector2(430, -50), 60.0], ["the ruins", Vector2(575, -20), 50.0],
	["the wreck", Vector2(1080, -260), 120.0], ["the forest clearing", Vector2(1900, 140), 120.0],
	["the salt flats", Vector2(-340, -100), 120.0], ["the Chimneys", Vector2(300, -150), 50.0],
	["the creek pool", Vector2(250, 226), 80.0],
]
const REC_FRAMES := 12
const REC_EVERY := 0.5

var main: Node
var on := false                    # the page offers notes (test builds only)
var build := "dev"
var _w: JavaScriptObject
var _cbs: Array = []               # keep the callbacks alive
var _rec: Array = []               # film strip frames while recording
var _rec_t := -1.0


func _ready() -> void:
	if FileAccess.file_exists("res://pixel/build.txt"):
		build = FileAccess.get_file_as_string("res://pixel/build.txt").strip_edges()
	if not OS.has_feature("web"):
		return
	if not bool(JavaScriptBridge.eval("!!window.hcFb", true)):
		return
	on = true
	_w = JavaScriptBridge.get_interface("window")
	var a := JavaScriptBridge.create_callback(_on_capture)
	var b := JavaScriptBridge.create_callback(_on_record)
	_cbs = [a, b]
	_w.hcFbCapture = a
	_w.hcFbRecord = b
	JavaScriptBridge.eval("window.hcFb.ready && window.hcFb.ready()", true)


## the one line above the fps readout in test builds: build and place, so a plain screenshot says where it was taken
func info_line() -> String:
	return "%s · %s" % [build, place()]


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
	_w.hcFbShot(Marshalls.raw_to_base64(buf), JSON.stringify(state()), 1)


func _on_record(_args: Array) -> void:
	_rec = []
	_rec_t = 0.0


func _process(delta: float) -> void:
	if _rec_t < 0.0:
		return
	_rec_t -= delta
	if _rec_t > 0.0:
		return
	_rec_t = REC_EVERY
	_grab_frame()


func _grab_frame() -> void:
	await RenderingServer.frame_post_draw
	if _rec_t < 0.0:
		return
	var img := get_viewport().get_texture().get_image()
	# 12-21: his 6 s recording arrived with no picture: an empty grab (as the single shots had) spoilt the strip.
	# Skip an empty frame and take the next one instead.
	if img == null or img.is_empty():
		_rec_t = 0.0
		return
	img.convert(Image.FORMAT_RGB8)
	var s := img.get_size()
	var w := maxi(int(s.x / 3.0), 1)
	var h := maxi(int(s.y / 3.0), 1)
	img.resize(w, h, Image.INTERPOLATE_NEAREST)
	_rec.append(img)
	if _rec.size() < REC_FRAMES:
		return
	_rec_t = -1.0
	# one film strip: 4 across, 3 down, read left to right, top to bottom
	var strip := Image.create(w * 4, h * 3, false, Image.FORMAT_RGB8)
	for i in _rec.size():
		strip.blit_rect(_rec[i], Rect2i(0, 0, w, h), Vector2i((i % 4) * w, (i / 4) * h))
	_rec = []
	var buf := strip.save_jpg_to_buffer(0.85)
	if buf.size() < 1000:
		buf = strip.save_png_to_buffer()
	_w.hcFbShot(Marshalls.raw_to_base64(buf), JSON.stringify(state()), REC_FRAMES)
