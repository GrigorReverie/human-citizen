extends SceneTree
## The app's own record of speed and breakage (pixel/play/app_health.gd).
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/app_health_test.gd -- app=1 safe=0,59,0,34
var f := 0
var h: AppHealth
var fb: FeedbackHook
func ok(c: bool, w: String) -> void:
	print(("PASS " if c else "FAIL ") + w)
func _process(_d: float) -> bool:
	f += 1
	if f == 2:
		DirAccess.remove_absolute(AppHealth.FILE)
		DirAccess.remove_absolute(BugReports.FILE)
		V3Style.phys = root.size.x / root.get_visible_rect().size.x
		V3Style.unit = 1.0 / V3Style.phys
		fb = FeedbackHook.new()
		root.add_child(fb)
		h = fb.health
		h.ended("The app stopped without warning", "flying the Mule, 40 m up", 600)
		push_error("a test error")
		push_error("a test error")
		for i in 30:
			h.second("Halden, on foot", "98, -11, on foot", 29.0 - (12.0 if i == 9 else 0.0), 40.0, 210)
			h.second("the market, rover", "driving the rover", 22.0, 90.0, 300)
			h.second("the pad, on foot", "resting", INF, 40.0, 210)
		var t := h.text()
		ok(t.find("the market") > 0 and t.find("the market") < t.find("Halden"), "slowest place first")
		ok(t.contains("Halden, on foot: 29 / 17"), "usual and lowest speed")
		ok(not t.contains("the pad"), "resting isn't counted")
		ok(t.contains("a test error") and t.contains("x2"), "errors are kept and counted")
		var r: Array = fb.reports.waiting
		var e: Array = r.filter(func(x): return x["kind"] == "error" and x["text"].contains("a test error"))
		ok(e.size() == 1 and e[0]["times"] == 2 and String(e[0]["stack"]).contains("app_health_test"), "an error reports itself once, with its count and call stack")
		var sl: Array = r.filter(func(x): return x["kind"] == "slow place")
		ok(sl.is_empty(), "22 a second is no slow place")
		for i in 21:
			h.second("the wreck, on foot", "on foot", 12.0, 90.0, 300)
		ok(r.any(func(x): return x["kind"] == "slow place" and x["usual"] == 12), "a slow place reports itself")
		for i in 50:
			BugReports.tell("x", "n%d" % i)
		ok(r.size() <= BugReports.MOST, "no more than 20 a session")
		ok(JSON.parse_string(FileAccess.get_file_as_string(BugReports.FILE))["waiting"].size() == r.size(), "kept on the phone until sent")
		print(JSON.stringify(e[0]))
		h.write()
		var g := AppHealth.new()
		g.setup(fb)
		ok(g.text().contains("the market") and g.text().contains("stopped without warning"), "read back after a restart")
		BugReports.me.made = 0
		g.second("the pad, on foot", "on foot", 30.0, 30.0, 200)
		g.second("the pad, on foot", "on foot", 30.0, 30.0, 200)
		var hw: Array = fb.reports.waiting.filter(func(x): return x["kind"] == "how it runs")
		ok(hw.size() == 1 and hw[0]["text"].contains("the market, rover 22/22 90ms 300MB 30s"), "the earlier games' speed is told once at the next start")
		g.free()
		ok(BlackBox.judge({"status": "hidden"})["code"] == "clean" and BlackBox.judge({"status": "running"})["code"] == "killed", "closing it from the background is no crash")
		h.open()
	if f == 8:
		root.get_texture().get_image().save_png("/tmp/health.png")
		DirAccess.remove_absolute(AppHealth.FILE)
		DirAccess.remove_absolute(BugReports.FILE)
		return true
	return false
