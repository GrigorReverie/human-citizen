class_name ShipBench
extends RefCounted
## One of her systems opened up (Grigor 2027-01-01: "When I check a system, I want a pop up box with the info displayed and
## the action that can be taken as options. I want to see more details visually too and have some sort of gameplay mechanic
## if I decide to fix it myself or maintain it that is related to each system"). V3ShipSys owns one and opens it at the
## machine he stands at:
##   info  the machine as it is now (ShipJob draws it), how good it is, what that does to her, and what he can do: stop a
##         fault, fit a new part with his own hands, service it without one, or give it to the engineer (V3ShipCare)
##   work  the machine's own job under his fingers; first the old part out and the new one in
##   end   how well it went
## By hand and without a slip is the best there is: FULL, and it wears CARE slower till the next repair. Slips cost a
## little (LOSS), never the part. The part is used when the work is done, so walking away costs nothing.
## Drawn and touched through ShipBenchView; while it is open the screen is the machine's (V3Hud.hands()).

const FULL := 1.0
const LOSS := [0.0, 0.05, 0.12]
const CARE := 0.85
const WORDS := ["Perfect work", "Good work", "It holds"]
const SWAP_AT := Vector2(86, 159)
const SWAP_R := 32.0

var w                                 # V3ShipSys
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


func _init(sys) -> void:
	w = sys
	view = ShipBenchView.new(self)


func on() -> bool:
	return mode != ""


func working(part := "") -> bool:
	return mode == "work" and (part == "" or part == id)


func s() -> Dictionary:
	return w.by[id]


# ------------------------------------------------------------------ open and shut
func open(part: String) -> bool:
	if not w.by.has(part) or ShipJobs.make(w.by[part].get("bench", part)) == null:
		return false
	id = part
	tell = ""
	_from = w._cap()
	if mode == "":
		w._sound("ui_open")
	_info()
	return true


func _info() -> void:
	mode = "info"
	swap = {}
	_was = ""
	_set_job(false, false)


func _set_job(live: bool, with_part: bool) -> void:
	job = ShipJobs.make(s().get("bench", id))
	job.v = w.eff(id)
	job.live = live
	job.fit = with_part
	job.part = s()["spare"]
	job.begin()
	view.fresh()


func close() -> void:
	if mode == "":
		return
	mode = ""
	job = null
	id = ""
	view.shut()


## the X, a tap beside it: one step back
func back() -> void:
	if mode == "work":
		_info()
	else:
		w._sound("ui_close")
		close()


func tick(dt: float) -> void:
	if mode == "":
		return
	var m = w.main
	if not m.captain.visible or not m._parked or w._cap().distance_to(_from) > 0.8 or w.play.combat != null and w.play.combat.in_fight() or not w.by.has(id):
		close()
		return
	t += dt
	job.t += dt
	job.flash = maxf(0.0, job.flash - dt)
	warn = maxf(0.0, warn - dt)
	if mode == "info":
		var now := "%s%s%d" % [w.faults.has(id), _mate_on(), int(w.eff(id) * 20.0)]
		if _was != "" and now != _was:            # a fault came or went, the engineer is done: show it as it is now
			_info()
		_was = now
		job.tick(dt) if id == "filter" else null
	elif mode == "work" and swap.is_empty():
		var n := job.slips
		job.tick(minf(dt, 0.05))
		_listen(n)
	for e in job.sounds if job != null else []:
		w._sound(e[0], e[1])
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


# ------------------------------------------------------------------ what he can do about it
func stock() -> int:
	return w.play.kit.pack.count(s()["spare"]) + w.state.supplies.count(s()["spare"])


func part_name() -> String:
	return Items.name_of(s()["spare"]).to_lower()


func fine() -> bool:
	return not w.faults.has(id) and float(w.state.parts[id]) >= 0.9 and float(w.dirt[id]) < 0.5


func _mate() -> String:
	return w.play.care.hand() if w.play.care != null else ""


func _mate_on() -> bool:
	return w.play.care != null and (w.play.care.busy_with(id) or w.play.care.queue.has(id))


## what she is like after the best he can do now
func after() -> float:
	return FULL if stock() > 0 else maxf(w.eff(id), V3ShipSys.SERVED)


## [{id, icon, label, sub, gain, off, main}]
func options() -> Array:
	var out := []
	if fine():
		return out
	var n := stock()
	var hurt: bool = w.faults.has(id)
	if hurt:
		var j: Dictionary = w.play.kit.tools.need(V3ShipSys.FAULTS[id][2])
		out.append({"id": "stop", "icon": "hand", "label": String(V3ShipSys.FAULTS[id][1]).capitalize(), "sub": "A few seconds. It still wants a repair" if j["ok"] else String(j["says"]), "gain": "", "off": not j["ok"]})
	var can: Dictionary = w.play.kit.tools.need(s()["tool"])
	var f: Array = w._shelf_fine(s()["spare"])
	var grade := ", a pure one" if f[1] > 0 else (", a good one" if f[0] > 0 else "")
	out.append({"id": "fit", "icon": "wrench", "label": "Fit a new %s" % part_name(), "gain": "to 100 %", "off": n <= 0 or not can["ok"],
		"sub": "None aboard. Traders in Halden sell them" if n <= 0 else String(can["says"]) if not can["ok"] else "Uses 1 of %d%s" % [n, grade]})
	var low: bool = hurt or float(w.state.parts[id]) < V3ShipSys.SERVED - 0.03 or float(w.dirt[id]) > 0.5
	if low:
		out.append({"id": "serve", "icon": "settings", "label": "Service it yourself", "sub": "No part needed" if can["ok"] else String(can["says"]), "gain": "to 78 %", "off": not can["ok"]})
	var mate := _mate()
	if mate != "":
		var busy := _mate_on()
		var have: bool = w.state.supplies.count(s()["spare"]) > 0
		var wants: bool = w.play.care.wants(id)
		out.append({"id": "mate", "icon": "person", "label": "%s is on it" % mate if busy else "Leave it to %s" % mate, "off": busy or not wants,
			"sub": "You can still do it yourself" if busy else "Takes a while, uses 1 of %d" % w.state.supplies.count(s()["spare"]) if have else "No part, so only a service", "gain": "" if busy or not wants else "to 95 %" if have else "to 78 %"})
	for o in out:
		if not o["off"] and o["id"] != "mate":
			o["main"] = true
			break
	return out


## the small ones below: [id, words, icon]
func extras() -> Array:
	var out := []
	match id:
		"tank":
			if w.state.fuel < 0.97:
				out.append(["sys:refuel", "Refuel", "fuel"])
		"airlock":
			if w.main.landed():
				out.append(["sys:ramp", "Ramp up" if w.main.ramp_open else "Ramp down", "ramp"])
		"coils":
			out.append(["ship_lights", "Lights off" if w.state.lights_on else "Lights on", "sun"])
	out.append(["sys:list", "All systems", "wrench"])
	return out


func choose(o: String) -> void:
	match o:
		"stop":
			var k := id
			close()
			w.play.note(w.stop_fault(k))
		"fit": start(true)
		"serve": start(false)
		"mate":
			tell = w.play.care.first(id)
			w._sound("ui_confirm")
		"done":
			_info()
		"ship_lights", "sys:refuel":
			tell = w.press(o)
			w._sound("ui_press")
		_:
			close()
			w.main.ui_press("p:" + o)


# ------------------------------------------------------------------ what it does to her: [what, now, then]
func effects() -> Array:
	var now: float = w.eff(id)
	var then := after()
	var out := []
	for f in [_does, _fails]:
		var a: Array = f.call(now, w.faults.has(id))
		var b: Array = f.call(then, false)
		if not a.is_empty():
			out.append([a[0], a[1], "" if fine() or a[1] == b[1] else b[1]])
	return out


func _fails(v: float, hurt: bool) -> Array:
	if hurt:
		return ["Now", String(V3ShipSys.FAULTS[id][0]).to_lower()]
	return ["Fails in flight", "likely" if v < 0.3 else "now and then" if v < 0.55 else "no"]


func _does(v: float, hurt: bool) -> Array:
	match id:
		"coils": return ["Lights aboard", "out" if hurt else "flicker" if v < 0.35 else "steady"]
		"battery": return ["Carry her after a trip", "%d seconds" % int(round(V3ShipSys.BATTERY_S * v))]
		"filter":
			var leak: float = (1.0 - w.eff("hull")) * 0.6 + (1.0 - w.eff("airlock")) * 0.2
			var net := v * 0.004 - leak * 0.006 - 0.0005
			return ["Air aboard", "goes stale" if net < 0.0 else "just fresh enough" if net < 0.0012 else "stays fresh"]
		"computer": return ["Your path ahead", "gone" if hurt else "blinks out" if v < 0.35 else "steady"]
		"cooler":
			var h := clampf(1.25 - v, 0.05, 1.2)
			return ["Top speed on a long run", "%d %%" % int(round(100.0 * (1.0 - maxf(0.0, h - 0.75) * 1.2)))]
		"engines": return ["Top speed", "%d %%" % int(round(100.0 * (0.35 + 0.65 * minf(v / 0.85, 1.0))))]
		"airlock": return ["Ramp speed", "%d %%" % int(round(100.0 * clampf(0.45 + 0.55 * minf(v / 0.7, 1.0), 0.3, 1.0)))]
		"tank": return ["Fuel", "%d %%, leaking" % int(round(w.state.fuel * 100.0)) if hurt else "%d %%" % int(round(w.state.fuel * 100.0))]
		"gear": return ["A hard landing costs the hull", "%d %%" % int(round(6.0 * (1.0 + 1.5 * (1.0 - v))))]
		"hull": return ["Air lost through it", "none" if v > 0.97 else "%d %% a minute" % int(ceil(21.6 * (1.0 - v)))]
	return []


# ------------------------------------------------------------------ hands on
func start(with_part: bool) -> void:
	if with_part and stock() <= 0:
		return
	if w.play.care != null:
		w.play.care.hand_back(id)               # the engineer steps aside
	fit = with_part
	mode = "work"
	warn = 0.0
	w._sound("ui_confirm")
	_set_job(true, fit)
	swap = {}
	if fit and job.swaps():
		var hull := job.slot_at() == Vector2.ZERO
		swap = {"st": 1 if hull else 0, "held": false, "at": Vector2.ZERO, "to": Vector2(86, 56) if hull else job.slot_at(), "slot": not hull}
		line = "Drag the new patch over the crack" if hull else "Pull out the old %s" % part_name()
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
		w._sound("ui_tick")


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
			w._sound("ui_press")
	elif (at - Vector2(0, 8)).distance_to(to) < 24.0:
		swap = {}
		if "laid" in job:
			job.laid = true
		job.puff("spark", to.x, to.y)
		line = job.task()
		w._sound("ui_confirm")


func _finish() -> void:
	mode = "end"
	score = _score()
	job.up()
	w.hands_done(id, aim(), fit, score == 0)
	line = ""
	Input.vibrate_handheld(40)


func _score() -> int:
	return 0 if job.slips == 0 else 1 if job.slips < 3 else 2


## what a clean job gives, and what this one gives after the slips so far
func best() -> float:
	return FULL if fit else V3ShipSys.SERVED


func aim() -> float:
	return best() - LOSS[_score()]


## the words under the result
func verdict() -> String:
	if score == 0:
		return "Not one slip, so it will wear slower." if fit else "Not one slip. A new %s would do even more." % part_name()
	return "%d slip%s on the way." % [job.slips, "" if job.slips == 1 else "s"]
