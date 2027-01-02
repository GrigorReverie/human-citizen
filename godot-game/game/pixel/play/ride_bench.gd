class_name RideBench
extends HandsBench
## The window his hands work in at somebody else's truck: the door's lock, then the wires under the wheel (RideJobs). A job by
## itself (HandsBench.play) with no page before or after it: a word when it is done and it closes. What is its own is the noise:
## every slip is heard, and V3Rides knows by whom. V3Rides owns one.

var w                                 # V3Rides
var ride := {}                        # which vehicle (V3Rides.list entry)
var what := ""                        # lock | wires
var noise := 0.0                      # 0..1 how much he is being heard just now
var _won := 0.0


func _init(rides) -> void:
	w = rides
	view = RideBenchView.new(self)


func hud():
	return w.main.hud


func icon() -> String:
	return "lock" if what == "lock" else "bolt"


func sound(n: String, vol := 1.0) -> void:
	w.sound(n, vol)


func open(r: Dictionary, which: String) -> void:
	ride = r
	what = which
	noise = 0.0
	_won = 0.0
	play(RideJobs.make(which, r["kind"], r["node"].recipe if r["node"] != null else {}), "Driver's door" if which == "lock" else "Under the wheel")


func back() -> void:
	super()
	w.left_it()


func tick(dt: float) -> void:
	noise = maxf(0.0, noise - dt * 0.05)
	var said := warn > 0.0
	super(dt)
	if mode == "":
		return
	if said and warn <= 0.0:
		line = job.task()
	if job.done:
		_won += dt
		if _won > (1.1 if what == "wires" else 0.45):
			close()
			w.worked(ride, what)


func down(p: Vector2, i := 0) -> void:
	if mode == "work" and not job.done:
		super(p, i)


func move(p: Vector2) -> void:
	if mode == "work" and not job.done:
		super(p)


## whatever he does may make a noise
func _listen(before: int) -> void:
	super(before)
	if job != null and job.slips > before:
		noise = minf(1.0, noise + job.loud * 0.34)
		w.heard(ride, job.loud)


## (no page with a mark for it: she opens, or she runs)
func _finish() -> void:
	pass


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
