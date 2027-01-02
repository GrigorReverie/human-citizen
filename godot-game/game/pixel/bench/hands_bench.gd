class_name HandsBench
extends RefCounted
## A thing opened up in front of him and his hands in it: the ship's systems (ShipBench), a vehicle's parts (VehicleBench),
## whatever else has a ShipJob. It knows no ship and no car; who extends it says what the thing is and what may be done:
##   info  the thing as it is now (the job draws it), how good it is, what that does, and what he can do about it (options)
##   work  the job under his fingers; first the old part out and the new one in, where there is one
##   end   how well it went
## By hand and without a slip is the best there is: FULL, and it wears CARE slower till the next repair. Slips cost a
## little (LOSS), never the part. The part is used when the work is done, so walking away costs nothing.
## Drawn and touched through ShipBenchView; while it is open the screen is the thing's (V3Hud.hands()).
## A job alone, without the info page (a lock, a pair of wires): play(job, name).

const FULL := 1.0
const LOSS := [0.0, 0.05, 0.12]
const CARE := 0.85
const WORDS := ["Perfect work", "Good work", "It holds"]
const SWAP_AT := Vector2(86, 159)
const SWAP_R := 32.0
const SERVED := 0.78

var view: ShipBenchView
var id := ""                          # the open system
var mode := ""                        # "" closed | info | work | end
var job: ShipJob
var fit := false
var swap := {}                        # {st: 0 pull the old, 1 put the new, held, at, from}; {} = the job itself
var line := ""                        # what to do now
var warn := 0.0                       # s the line is a slip's words
var tell := ""                        # a word about what he just pressed (info)
var score := 0                        # index in WORDS
var t := 0.0
var _from := Vector2.ZERO
var _was := ""
var alone := false                   # a job by itself (play)
var job_name := ""


func _init() -> void:
	view = ShipBenchView.new(self)


func on() -> bool:
	return mode != ""


func working(part := "") -> bool:
	return mode == "work" and (part == "" or part == id)


# ------------------------------------------------------------------ what it is: for who extends this
func hud():                           # V3Hud
	return null


func title() -> String:
	return job_name


func icon() -> String:
	return "wrench"


func sound(_n: String, _vol := 1.0) -> void:
	pass


## may the window stay open (he walked off, a fight began, the thing is gone)?
func stays() -> bool:
	return true


func cond() -> float:                 # how good the thing is now
	return job.v if job != null else 1.0


func shown() -> float:                # the same without the fault on top, for the end
	return cond()


func hurt() -> bool:
	return false


func fault() -> String:               # what has given up, in a few words
	return ""


func word(v: float) -> String:
	return "fine" if v >= 0.7 else "worn" if v >= 0.35 else "bad"


func fine() -> bool:
	return not hurt() and cond() >= 0.9


func fine_says() -> String:
	return "Nothing to fix here. She thanks you."


func part_name() -> String:
	return Items.name_of(job.part).to_lower()


func stock() -> int:
	return 0


func after() -> float:                # the best he can do now
	return FULL if stock() > 0 else maxf(cond(), SERVED)


func options() -> Array:              # [{id, icon, label, sub, gain, off, main}]
	return []


func extras() -> Array:               # the small ones below: [id, words, icon]
	return []


func effects() -> Array:              # what it does: [what, now, then]
	return []


func choose(o: String) -> void:
	if o == "done":
		if alone:
			close()
		else:
			_info()


func new_job() -> ShipJob:
	return null


func changed() -> String:             # the info page is drawn anew when this changes
	return ""


func begins() -> void:                # he starts to work
	pass


func finished() -> void:              # he is done: score, aim(), fit
	pass


# ------------------------------------------------------------------ open and shut
func _info() -> void:
	mode = "info"
	alone = false
	swap = {}
	_was = ""
	_set_job(false, false)


func _set_job(live: bool, with_part: bool) -> void:
	job = new_job()
	job.v = cond()
	job.live = live
	job.fit = with_part
	job.begin()
	view.fresh()


## a job by itself, straight into his hands
func play(j: ShipJob, name: String) -> void:
	if mode == "":
		sound("ui_open")
	alone = true
	job_name = name
	mode = "work"
	fit = false
	swap = {}
	warn = 0.0
	job = j
	job.live = true
	job.begin()
	view.fresh()
	line = job.task()


func close() -> void:
	if mode == "":
		return
	mode = ""
	job = null
	id = ""
	view.shut()


## the X, a tap beside it: one step back
func back() -> void:
	if mode == "work" and not alone:
		_info()
	else:
		sound("ui_close")
		close()


func tick(dt: float) -> void:
	if mode == "":
		return
	if not stays():
		close()
		return
	t += dt
	job.t += dt
	job.flash = maxf(0.0, job.flash - dt)
	warn = maxf(0.0, warn - dt)
	if mode == "info":
		var now := changed()
		if _was != "" and now != _was:            # a fault came or went, the engineer is done: show it as it is now
			_info()
		_was = now
		if job.moves():
			job.tick(dt)
	elif mode == "work" and swap.is_empty():
		var n := job.slips
		job.tick(minf(dt, 0.05))
		_listen(n)
	for e in job.sounds if job != null else []:
		sound(e[0], e[1])
	if job != null:
		job.sounds.clear()


## what the job has to say after a touch or a step of time
func _listen(before: int) -> void:
	if job.says != "":
		line = job.says
		job.says = ""
	if job.slips > before:
		warn = 1.8
		Input.vibrate_handheld(30)
	if job.done and mode == "work":
		_finish()


# ------------------------------------------------------------------ hands on
func start(with_part: bool) -> void:
	if with_part and stock() <= 0:
		return
	begins()
	fit = with_part
	mode = "work"
	warn = 0.0
	sound("ui_confirm")
	_set_job(true, fit)
	swap = {}
	if fit and job.swaps():
		var hull := job.slot_at() == Vector2.ZERO
		swap = {"st": 1 if hull else 0, "held": false, "at": Vector2.ZERO, "to": job.lay_at() if hull else job.slot_at(), "slot": not hull}
		line = job.swap_says() if hull else "Pull out the old %s" % part_name()
	else:
		line = job.task()


## [done, of]
func steps() -> Array:
	var n := 1 if fit and job.swaps() else 0
	return [0 if not swap.is_empty() else n + job.step, n + job.of]


func down(p: Vector2, i := 0) -> void:
	if mode != "work":
		return
	if swap.is_empty():
		var n := job.slips
		job.down(p, i)
		_listen(n)
	elif p.distance_to(SWAP_AT if swap["st"] == 1 else swap["to"]) < SWAP_R:
		swap["held"] = true
		swap["at"] = p
		sound("ui_tick")


func move(p: Vector2) -> void:
	if mode != "work":
		return
	if swap.is_empty():
		var n := job.slips
		job.move(p)
		_listen(n)
	else:
		swap["at"] = p


func up() -> void:
	if mode != "work":
		return
	if swap.is_empty():
		var n := job.slips
		job.up()
		_listen(n)
		return
	if not swap["held"]:
		return
	swap["held"] = false
	var at: Vector2 = swap["at"]
	var to: Vector2 = swap["to"]
	if swap["st"] == 0:
		if at.distance_to(to) > 28.0:
			swap["st"] = 1
			line = "Now slide the new %s in" % part_name()
			sound("ui_press")
	elif (at - Vector2(0, 8)).distance_to(to) < 24.0:
		swap = {}
		if "laid" in job:
			job.laid = true
		job.puff("spark", to.x, to.y)
		line = job.task()
		sound("ui_confirm")


func let_go(i: int) -> void:
	if mode == "work" and swap.is_empty():
		var n := job.slips
		job.let_go(i)
		_listen(n)
	else:
		up()


func _finish() -> void:
	mode = "end"
	score = _score()
	job.up()
	finished()
	line = ""
	Input.vibrate_handheld(40)


func _score() -> int:
	return 0 if job.slips == 0 else 1 if job.slips < 3 else 2


## what a clean job gives, and what this one gives after the slips so far
func best() -> float:
	return FULL if fit else SERVED


func aim() -> float:
	return best() - LOSS[_score()]


## the words under the result
func verdict() -> String:
	if score == 0:
		return "Not one slip, so it will wear slower." if fit else "Not one slip. A new %s would do even more." % part_name()
	return "%d slip%s on the way." % [job.slips, "" if job.slips == 1 else "s"]
