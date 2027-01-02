class_name RideBench
extends RefCounted
## The window his hands work in at somebody else's truck: the door's lock, then the wires under the wheel (RideJobs), in the
## same frame as the ship's machines (ShipBenchView). V3Rides owns one. It has no page before or after the work: a word when
## it is done and it closes by itself.

var w                                 # V3Rides
var view: RideBenchView
var ride := {}                        # which vehicle (V3Rides.list entry)
var what := ""                        # lock | wires
var mode := ""                        # "" closed | work
var job: ShipJob
var swap := {}                        # (the ship's parts: never here)
var line := ""
var warn := 0.0
var t := 0.0
var noise := 0.0                      # 0..1 how much he is being heard just now
var _won := 0.0


func _init(rides) -> void:
	w = rides
	view = RideBenchView.new(self)


func on() -> bool:
	return mode != ""


func s() -> Dictionary:
	return {"icon": "lock" if what == "lock" else "bolt", "name": "Driver's door" if what == "lock" else "Under the wheel"}


func open(r: Dictionary, which: String) -> void:
	ride = r
	what = which
	job = RideJobs.make(which, r["kind"], r["node"].recipe if r["node"] != null else {})
	line = job.task()
	warn = 0.0
	noise = 0.0
	_won = 0.0
	mode = "work"
	w.sound("ui_open")
	view.fresh()


func close() -> void:
	if mode == "":
		return
	mode = ""
	job = null
	view.shut()


func back() -> void:
	w.sound("ui_close")
	close()
	w.left_it()


func tick(dt: float) -> void:
	if mode == "":
		return
	t += dt
	job.t += dt
	job.flash = maxf(0.0, job.flash - dt)
	noise = maxf(0.0, noise - dt * 0.05)
	if warn > 0.0:
		warn -= dt
		if warn <= 0.0:
			line = job.task()
	_hear(func(): job.tick(minf(dt, 0.05)))
	if mode != "" and job.done:
		_won += dt
		if _won > (1.1 if what == "wires" else 0.45):
			close()
			w.worked(ride, what)


## whatever he does may make a noise
func _hear(f: Callable) -> void:
	var n := job.slips
	f.call()
	for e in job.sounds:
		w.sound(e[0], e[1])
	job.sounds.clear()
	if job.says != "":
		line = job.says
		job.says = ""
	if job.slips > n:
		warn = 1.8
		Input.vibrate_handheld(30)
		noise = minf(1.0, noise + job.loud * 0.34)
		w.heard(ride, job.loud)


func down(p: Vector2, i := 0) -> void:
	if not job.done:
		_hear(func(): job.down(p, i))


func move(p: Vector2) -> void:
	if not job.done:
		_hear(func(): job.move(p))


func up() -> void:
	_hear(func(): job.up())


func steps() -> Array:
	return [job.step, job.of]


func verdict() -> String:
	return ""


class RideBenchView extends ShipBenchView:
	## below the picture: how loud he is being
	func _draw_goal(c, l: Dictionary, al: float, _bad: bool) -> void:
		var pt := V3Style.unit
		var x: float = l["tx"]
		var tw: float = l["tw"]
		var y: float = (l["art"] as Rect2).end.y + pt * 14
		if wide():
			y = l["ty"] + l["say"].size() * _fs(14) * 1.35 + pt * 22
		var n: float = b.noise
		c.draw_string(V3Style.font(400, 100.0, 0.0), Vector2(x, y + _fs(14)), "Noise", HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(12), V3Style.a(V3Style.DIM_TEXT, al))
		var ears: String = b.w.ears()
		c.draw_string(V3Style.font(400, 100.0, 0.0), Vector2(x, y + _fs(14)), ears, HORIZONTAL_ALIGNMENT_RIGHT, tw, _fs(12), V3Style.a(V3Style.DIM_TEXT, al))
		var bw := tw / 20.0
		for i in 20:
			var on := i < int(ceil(n * 20.0))
			c.draw_rect(Rect2(Vector2(x + i * bw, y + _fs(14) * 1.5), Vector2(bw - pt * 2, pt * 9)),
				V3Style.a((V3Style.DANGER_LINE if n > 0.66 else V3Style.AMBER) if on else V3Style.GLASS, al))
