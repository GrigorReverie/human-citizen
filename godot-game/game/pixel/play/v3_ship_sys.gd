class_name V3ShipSys
extends V3Wear
## Her systems, each in its own place (Grigor 12-29: "add functions to the ship. Think about the systems that we need to
## repair and all this kind of stuff that we had in version 1 ... I do want the buttons to be visible clearly where I'm
## supposed to tap"). Version 1's Mule list and rules (sk-b.js / sk-c.js) on V3Wear's care-and-repair:
##  - every system in ShipKind.systems has a spot in or on the hull, a mark on it, a condition, a spare and a tool
##  - SERVICE (tool only) brings a tired one back to SERVED; REPAIR (tool + spare) makes it nearly new
##  - a badly worn one can go wrong in the air or on a hard landing: a fault with a quick stop, and it wears faster
##    until that is done. In the air the crew can go and stop it (hold the ship).
##  - what a bad one does: pod drives = slower; cooler = she runs hot and eases off; power plant = trips, the batteries
##    carry her a while; fuel tank = leaks; flight computer = the path line drops out and nobody can fly for him; ramp
##    motor = slow ramp; landing legs = hard landings hurt more; hull and life support = the air
## Nothing here ever drops her out of the sky: the worst is a slow way home.
## In a ship with storeys (the Brask) the same, by rooms and floors; her crew see to them too (V3ShipCare).
## CHECK opens the machine itself (ShipBench): how it is, what he can do, and the repair under his own hands.
## A ship without `systems` in ShipKind keeps plain V3Wear.

const SERVED := 0.78
const REACH := 1.9
const CREW_FIX_S := 14.0
const BATTERY_S := 120.0           # full batteries carry her this long after a trip
const TANK_S := 2700.0             # s of flying at full push on a full tank
const REFUEL_CR := 40              # a whole tank
## fault: [what happened, button, tool job, what it is seen as]
const FAULTS := {
	"coils": ["Power tripped", "RESET", "fuse", "spark"],
	"battery": ["Battery lead burning", "CUT LEAD", "cut", "spark"],
	"cooler": ["Coolant leak", "STOP LEAK", "seal", "steam"],
	"engines": ["Pod sticking", "FREE IT", "bolt", "spark"],
	"airlock": ["Ramp motor jammed", "FREE IT", "pry", "spark"],
	"tank": ["Fuel leak", "STOP LEAK", "seal", "drip"],
	"filter": ["Air fan jammed", "FREE IT", "pry", "steam"],
	"computer": ["Flight computer down", "RESTART", "fuse", "spark"],
	"gear": ["Leg strut leaking", "STOP LEAK", "seal", "drip"],
	"hull": ["Hull cracked", "SEAL IT", "seal", ""],
}
## how a new Mule stands: borrowed, flown hard, not looked after
const FIRST := {"engines": 0.86, "hull": 0.80, "airlock": 0.62, "filter": 0.72, "coils": 0.76, "battery": 0.27, "cooler": 0.56,
	"tank": 0.84, "computer": 0.90, "gear": 0.74, "seals": 1.0}
const GRADES := ["rough", "good", "pure"]
const GRADE_WEAR := [1.0, 0.85, 0.7]       # a better made part wears slower till the next repair
const SPARES := {"battery": 1, "coolant": 2, "clamp": 2, "fuse": 3, "coil": 1}

var sys: Array = []                 # ShipKind.systems
var by := {}
var faults := {}                    # id -> seconds it has been going on
var heat := 0.2
var batt := 1.0                     # what is left in the batteries
var fitted := {}                    # id -> grade of the part in it: 1 good, 2 pure (none = as bought)
var limit := 1.0                    # what heat, power and fuel leave of her top speeds
var show_me := ""                   # a system picked from the list: its mark beats till he is there
var _show_t := 0.0
var _crew_on := ""
var _crew_t := 0.0
var _fx := {}
var _low_said := false
var _hot_said := false
var rng := RandomNumberGenerator.new()
var hand := {}                      # id -> true: his own clean work, wears slower till the next repair
var bench := ShipBench.new(self)     # the window on one of them, and his hands in it


func setup(m: Node3D, p: Node) -> void:
	super(m, p)
	sys = m.sk.systems
	parts_t = {}
	for s in sys:
		by[s["id"]] = s
		parts_t[s["id"]] = [s["name"], s["spare"], s["tool"]]
		if not dirt.has(s["id"]):
			dirt[s["id"]] = 0.1
	for k in FIRST:
		state.parts[k] = m.sk.worn.get(k, FIRST[k])
	for k in SPARES:
		state.supplies.add(k, SPARES[k])
	rng.randomize()


func _exit_tree() -> void:
	bench.close()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and bench != null:
		bench.view.b = null


# ------------------------------------------------------------------ how it is
func aboard() -> bool:
	if main.sk.decks != null:
		return main.captain.visible and main.sk.decks.level != ""
	return main.captain.visible and main.in_ship(main.captain.global_position) in ["hold", "cabin"]


func eff(part: String) -> float:
	var e := super(part)
	return e * 0.4 if faults.has(part) else e


## "worn 58%": the word he can use, and the number while her flight computer works (or with the hand scanner)
func read(part: String) -> String:
	if faults.has(part):
		return String(FAULTS[part][0]).to_lower()
	var w := word(eff(part))
	if w == "worn" and tone(part) == "fine":       # a teal mark never says "worn"
		w = "fine"
	if (float(state.parts.get("computer", 1.0)) >= 0.35 and not faults.has("computer")) or play.kit.pack.count("scanner") > 0:
		w += " %d%%" % int(round(eff(part) * 100.0))
	return w


func tone(part: String) -> String:
	if faults.has(part) or eff(part) < 0.35:
		return "bad"
	return "worn" if eff(part) < 0.7 else "fine"


func all_tone() -> String:
	var t := "fine"
	for s in sys:
		var x := tone(s["id"])
		if x == "bad":
			return "bad"
		if x == "worn":
			t = "worn"
	return t


## is the path line in front of her to be trusted? A failing computer blinks, a dead one shows nothing
func sees_ahead() -> bool:
	if faults.has("computer"):
		return false
	var e := eff("computer")
	if e >= 0.35:
		return true
	return fmod(Time.get_ticks_msec() / 1000.0, 1.7) > 1.7 * (1.0 - e / 0.35)


## 0..1 on her inside lamps: a tired power plant flickers, a tripped one leaves the emergency glow
func lamp_k() -> float:
	if faults.has("coils"):
		return 0.45 if batt > 0.0 else 0.16
	if not state.lights_on:
		return 0.3
	if eff("coils") < 0.35:
		var t := Time.get_ticks_msec() / 1000.0
		return 0.5 if sin(t * 23.0) * sin(t * 7.1) > 0.55 else 1.0
	return 1.0


func lights() -> bool:
	return state.lights_on and not (faults.has("coils") and batt <= 0.0)


func ramp_slow() -> float:
	return 1.0 / clampf(0.45 + 0.55 * minf(eff("airlock") / 0.7, 1.0), 0.3, 1.0)


# ------------------------------------------------------------------ each frame
func _process(dt: float) -> void:
	if main == null or play.people == null:
		return
	play.kit.tools.aboard = main._parked and aboard()        # her tool box is at hand: no need to carry the wrench
	_care(dt)
	bench.tick(dt)
	_fx_tick()
	if _show_t > 0.0:
		_show_t -= dt
		if _show_t <= 0.0:
			show_me = ""


func _care(dt: float) -> void:
	var hrs: float = play.people.game_hours()
	var dh := maxf(0.0, hrs - _hours_seen) if _hours_seen >= 0.0 else 0.0
	_hours_seen = hrs
	var flying: bool = main.in_air()
	var core = main.get("core")
	var load := 0.0
	if flying and core != null:
		load = clampf(core.speed() / 120.0, 0.15, 1.3)
		for k in ["engines", "cooler", "coils", "tank", "computer"]:
			bump(k, dt * load / 6000.0 * (2.5 if faults.has(k) else 1.0))
		bump("battery", dt / 14000.0)
		for k in ["engines", "hull", "cooler"]:
			dirt[k] = minf(1.0, float(dirt[k]) + dt / 9000.0)
		last_landing_vs = maxf(0.0, -float(core.vy))
		if core != _core_done:
			_base = {}
			_core_done = core
		_drive(core, load, dt)
		if flying:
			_go_wrong(dt * 0.0035)
		if core.pilot and faults.has("computer") and not main.aloft.on and not main.aloft.busy():      # (with nobody in his seat she flies her by hand)
			main.pilot_off(false)
			play.note("The flight computer is down, so nobody can fly her for you.")
		if _crew_on != "":
			_crew_t -= dt
			if _crew_t <= 0.0:
				_stopped(_crew_on, "crew")
	else:
		heat = lerpf(heat, 0.1, 1.0 - exp(-dt / 60.0))
	if not flying and not _was_parked:
		hard_landing(last_landing_vs)
	_was_parked = not flying
	for f in faults:
		faults[f] += dt
		bump(f, dt / 2400.0)
	if faults.has("coils"):
		batt = maxf(0.0, batt - dt / (BATTERY_S * maxf(eff("battery"), 0.05)))
	else:
		batt = minf(1.0, batt + dt / 90.0)
	if faults.has("tank") and flying:
		state.fuel = maxf(0.0, state.fuel - dt * 3.0 / TANK_S)
	for e in [["coils", 0.002], ["battery", 0.006], ["filter", 0.02], ["airlock", 0.004], ["cooler", 0.003], ["gear", 0.002]]:
		bump(e[0], dh * e[1])
	var leak := (1.0 - eff("hull")) * 0.6 + (1.0 - eff("airlock")) * 0.2
	state.air = clampf(state.air + dt * (eff("filter") * 0.004 - leak * 0.006 - 0.0005), 0.0, 1.0)


## what she has left to give: her pods' own state, then heat, power and fuel on top
func _drive(core, load: float, dt: float) -> void:
	var P = core.P
	if _base.is_empty():
		_base = {"hover_top": P.hover_top, "flight_top": P.flight_top, "hover_acc": P.hover_acc, "flight_acc": P.flight_acc}
	state.fuel = maxf(0.0, state.fuel - dt * load / TANK_S)
	heat = lerpf(heat, clampf(load * (1.25 - eff("cooler")), 0.05, 1.2), 1.0 - exp(-dt / 40.0))
	var to := 1.0
	if heat > 0.75:
		to = minf(to, 1.0 - (heat - 0.75) * 1.2)
	if faults.has("coils"):
		to = minf(to, 0.75 if batt > 0.0 else 0.45)
	if state.fuel <= 0.0:
		to = minf(to, 0.35)
	limit = move_toward(limit, to, dt * 0.12)
	var e := (0.35 + 0.65 * minf(eff("engines") / 0.85, 1.0))
	P.hover_top = _base["hover_top"] * e * limit
	P.flight_top = _base["flight_top"] * e * limit
	P.hover_acc = _base["hover_acc"] * (0.5 + 0.5 * e)
	P.flight_acc = _base["flight_acc"] * (0.5 + 0.5 * e) * (0.4 + 0.6 * limit)
	if heat > 0.8 and not _hot_said:
		_hot_said = true
		play.note("She's running hot and easing off. The cooler wants looking at.")
	elif heat < 0.6:
		_hot_said = false
	if state.fuel < 0.15 and not _low_said:
		_low_said = true
		play.note("Fuel is down to %d%%. Land on a pad to fill up." % int(state.fuel * 100.0))
	elif state.fuel > 0.3:
		_low_said = false


## a tired system may give: the more worn, the likelier
func _go_wrong(chance: float) -> void:
	if faults.size() >= 2:
		return
	for s in sys:
		var id: String = s["id"]
		var bad := maxf(0.0, 0.55 - super.eff(id))
		if bad > 0.0 and not faults.has(id) and rng.randf() < chance * bad:
			fault(id)
			return


func fault(id: String) -> void:
	if not FAULTS.has(id) or faults.has(id) or not by.has(id):
		return
	faults[id] = 0.0
	var air: bool = main.in_air()
	var mate: String = play.care.hand() if play.care != null else ""
	play.note("%s. %s" % [FAULTS[id][0], "%s is going to it." % mate if mate != "" else "Hold the ship to send someone, or land." if air else "It's %s." % by[id]["where"]])
	_sound("breakers_off")


func hard_landing(vs: float) -> void:
	bump("gear", 0.003)
	if vs <= 3.0:
		return
	var k := 1.0 + 1.5 * (1.0 - eff("gear"))
	bump("hull", 0.03 * (vs - 3.0) * k)
	bump("engines", 0.02 * (vs - 3.0) * k)
	bump("gear", 0.05 * (vs - 3.0))
	play.note("Hard landing (%.1f m/s). The hull and her legs took a knock." % vs)
	if vs > 4.5:
		_go_wrong(6.0)


# ------------------------------------------------------------------ hands on
func _can_reach(id: String) -> bool:
	return main._parked and main.captain.visible and _cap().distance_to(_spot2(by[id])) < REACH + 0.4


func _cap() -> Vector2:
	return Vector2(main.captain.global_position.x, main.captain.global_position.z)


func _spot2(s: Dictionary) -> Vector2:
	var p: Vector3 = s["pos"]
	return Vector2(main._ship_at.x + p.x, main._ship_at.z + p.z)


func _spot3(s: Dictionary) -> Vector3:
	var p: Vector3 = s["pos"]
	var fl: float = 0.0 if s.get("out", false) else main.sk.floor_y
	if main.sk.decks != null and not s.get("out", false):
		fl = main.sk.decks.y_at(s.get("lv", "main"), s["stand"].x, s["stand"].z)
	return main._ship_at + p + Vector3(0, fl, 0)


func _start(id: String, job: String, tag: String, done: Callable, says: String) -> String:
	var r: String = play.kit.start_job(job, tag, done)
	return says if r.ends_with("...") else r


func repair(part := "") -> String:
	if part == "":
		part = worst()
	if not by.has(part):
		return ""
	if not play.kit.brask_near():
		return "Repairs are done at the ship."
	if faults.has(part):
		return stop_fault(part)
	if float(state.parts[part]) >= 0.9 and float(dirt[part]) < 0.5:
		return "%s is %s. Nothing to fix." % [by[part]["name"], word(eff(part))]
	var spare: String = by[part]["spare"]
	if play.kit.pack.count(spare) <= 0 and state.supplies.count(spare) <= 0:
		return "No %s in your pack or on her shelf. The traders in Halden sell them." % Items.name_of(spare).to_lower()
	fixing = part
	var r := _start(part, by[part]["tool"], "repair_" + part, _repaired, "Fitting the %s. Stay by it." % Items.name_of(spare).to_lower())
	if not r.ends_with("Stay by it."):
		fixing = ""
	return r


func service(part: String) -> String:
	if not by.has(part) or not play.kit.brask_near():
		return ""
	return _start(part, by[part]["tool"], "repair_" + part, func():
		_sound("breakers_on")
		state.parts[part] = maxf(float(state.parts[part]), SERVED)
		dirt[part] = 0.0
		play.note("%s serviced: now %s." % [by[part]["name"], read(part)]), "Working on the %s. Stay by it." % String(by[part]["name"]).to_lower())


func stop_fault(part: String) -> String:
	if not faults.has(part):
		return ""
	return _start(part, FAULTS[part][2], "repair_" + part, func(): _stopped(part), "Hold on. Stay by it.")


func _stopped(part: String, who := "") -> void:
	faults.erase(part)
	if _crew_on == part:
		_crew_on = ""
	state.parts[part] = maxf(float(state.parts[part]), 0.42)
	_sound("breakers_on")
	play.note("%s: %s. It still needs a proper repair." % [by[part]["name"], "stopped" if who == "" else "%s has stopped it" % ("the crew" if who == "crew" else who)])


# ------------------------------------------------------------------ better and worse spares
## puts spares on her shelf: grade 0 rough or bought, 1 good, 2 pure. Returns how many fitted.
func stock(id: String, n := 1, grade := 0) -> int:
	_shelf_fine(id)
	var k := state.supplies.add(id, n)
	if k > 0 and grade > 0:
		var f: Array = state.fine.get(id, [0, 0])
		f[mini(grade, 2) - 1] += k
		state.fine[id] = f
	return k


## how many of them on the shelf are [good, pure]. What he carried off in his pack counts as the rough ones first.
func _shelf_fine(id: String) -> Array:
	if not state.fine.has(id):
		return [0, 0]
	var f: Array = state.fine[id]
	var have := state.supplies.count(id)
	f[1] = mini(int(f[1]), have)
	f[0] = mini(int(f[0]), have - int(f[1]))
	if f[0] + f[1] <= 0:
		state.fine.erase(id)
	return f


## fits one from the shelf, the best first. false = none there
func fit_from_shelf(part: String) -> bool:
	var id: String = by[part]["spare"]
	var f := _shelf_fine(id)
	if state.supplies.take(id, 1) <= 0:
		return false
	var g := 2 if f[1] > 0 else (1 if f[0] > 0 else 0)
	if g > 0:
		f[g - 1] -= 1
	_fitted(part, g)
	return true


func _fitted(part: String, g: int) -> void:
	hand.erase(part)
	if g > 0:
		fitted[part] = g
	else:
		fitted.erase(part)


func _use_spare(part: String, spare: String) -> void:
	var f := _shelf_fine(spare)
	if f[0] + f[1] > 0 or play.kit.pack.take(spare, 1) <= 0:
		fit_from_shelf(part)
	else:
		_fitted(part, 0)


func bump(part: String, amount: float) -> void:
	super(part, amount * float(GRADE_WEAR[int(fitted.get(part, 0))]) * (ShipBench.CARE if hand.has(part) else 1.0))


## his own hands did it (ShipBench): this good, with a new part or without
func hands_done(part: String, to: float, with_part: bool, clean_work: bool) -> void:
	if with_part:
		_use_spare(part, by[part]["spare"])
		if clean_work:
			hand[part] = true
	state.parts[part] = maxf(float(state.parts[part]), to)
	dirt[part] = 0.0
	faults.erase(part)
	if _crew_on == part:
		_crew_on = ""
	if play.care != null:
		play.care.done_by_him(part)
	_sound("breakers_on")


## opens the machine in front of him
func check(part: String) -> String:
	if not by.has(part):
		return ""
	if not _can_reach(part):
		return go(part)
	if play.kit.working != "":
		play.kit.stop_work()
	return "" if bench.open(part) else look(part)


func _repaired() -> void:
	var part := fixing
	super()
	if part != "":
		_sound("breakers_on")


func clean() -> String:
	for k in dirt:
		if by.has(k):
			dirt[k] = 0.0
	return "You wipe her down, stem to stern."


func refuel() -> String:
	if ValleyMap.pad_under(Vector2(main._ship_at.x, main._ship_at.z)) == null:
		return "There's no fuel line here. Land on a pad to fill up."
	var need: float = 1.0 - state.fuel
	if need < 0.03:
		return "The tank is full."
	var cost := int(ceil(need * REFUEL_CR))
	var pay := mini(cost, int(play.jobs.credits))
	var got := maxf(need * float(pay) / float(cost), minf(need, maxf(0.0, 0.3 - state.fuel)))     # the pad never leaves a pilot dry
	if got < 0.01:
		return "Not enough credits for fuel."
	play.jobs.credits -= pay
	state.fuel = minf(1.0, state.fuel + got)
	_sound("fill")
	return "Fuel at %d%%, for %d cr." % [int(round(state.fuel * 100.0)), pay]


func look(id: String) -> String:
	var s: Dictionary = by[id]
	var t := "%s, %s. %s" % [s["name"], read(id), s["does"]]
	match id:
		"tank": t = "Fuel %d%%. " % int(round(state.fuel * 100.0)) + t
		"battery": t = "Charge %d%%. " % int(round(batt * 100.0)) + t
	if eff(id) < 0.9:
		var n: int = play.kit.pack.count(s["spare"]) + state.supplies.count(s["spare"])
		var f := _shelf_fine(s["spare"])
		var best := ", %d pure" % f[1] if f[1] > 0 else (", %d good" % f[0] if f[0] > 0 else "")
		t += " A repair takes a %s (you have %d%s)." % [Items.name_of(s["spare"]).to_lower(), n, best]
	if fitted.has(id):
		t += " The %s part in it wears slower." % GRADES[fitted[id]]
	return t


# ------------------------------------------------------------------ the marks: one on each system, and on what else he can use in her
func items_for(id: String) -> Array:
	var out := []
	if play.kit.working == "repair_" + id:
		return [["STOP", "tool_stop", true]]
	if faults.has(id):
		out.append([FAULTS[id][1], "sys:stop:" + id, true])
	out.append(["CHECK", "sys:check:" + id, out.is_empty()])
	return out


func markers() -> Array:
	var out := []
	if not main._parked or not main.captain.visible:
		return out
	var inside := aboard()
	var cp := _cap()
	var here = _here()
	for s in sys:
		var id: String = s["id"]
		var o: bool = s.get("out", false)
		if o == inside or (o and (cp.distance_to(_spot2(s)) > 7.0 or main.aloft.on)) or not o and not _in_sight(s, cp):
			continue
		out.append({"key": "sys_" + id, "title": s["name"], "label": s["name"], "tag": s["tag"], "icon": s["icon"], "pos": _spot3(s),
			"r": REACH, "sys": true, "tone": tone(id), "value": read(id), "beat": show_me == id, "items": items_for(id),
			"small": not o and _room(s) != here and show_me != id,
			"ring": play.kit.work_ring() if play.kit.working == "repair_" + id else play.care.ring(id) if play.care != null else 0.0})
	if inside:
		for s in main.sk.spots:
			if not _in_sight(s, cp) or s["id"] == "exam" and play.care != null and not play.care.visit.is_empty():       # (somebody sits there)
				continue
			var its := []
			match String(s["id"]):
				"exam": its = play.care.med_items() if play.care != null else []
				"spares": its = [["SPARE PARTS", "kit_open:brask", true]]
				"seat": its = [["SIT DOWN", "sys:sit", true]]
				"bunk": its = [["SLEEP", "sleep", true]]
				"locker": its = [["LOCKERS", "kit_open:brask", true], ["SUITS", "kit_open:gear", false]]
				"galley":
					its = [["EAT", "sys:eat", true], ["DRINK", "sys:drink", false], ["STORES", "kit_open:brask", false]]
			out.append({"key": "sys_" + s["id"], "title": s["name"], "label": s["name"], "tag": s["tag"], "icon": s["icon"], "pos": _spot3(s),
				"r": REACH, "sys": true, "tone": "use", "value": "", "items": its, "small": _room(s) != here and show_me != String(s["id"])})
	return out


## which of her rooms: the marks of the one he is in are full size with their names, the others only small dots, so the
## picture stays clear (14 names at once hid her and him)
func _room_of(lx: float) -> int:
	return 0 if lx < -1.62 else (1 if lx < 1.72 else 2)


func _room(s: Dictionary):
	if main.sk.decks == null:
		return _room_of(s["pos"].x)
	return main.sk.decks.room(s.get("lv", "main"), s["stand"].x, s["stand"].z)


func _here():
	var p: Vector3 = main.captain.global_position - main._ship_at
	return _room_of(p.x) if main.sk.decks == null else main.sk.decks.room(main.sk.decks.level, p.x, p.z) if main.sk.decks.level != "" else 0


## a ship with storeys: only what is on his floor and not at her far end
func _in_sight(s: Dictionary, cp: Vector2) -> bool:
	if main.sk.decks == null:
		return true
	return s.get("lv", "main") == main.sk.decks.level and (cp.distance_to(_spot2(s)) < 13.0 or show_me == String(s["id"]))


## the whole list, for the centred menu: worst first. An entry walks him there.
func entries() -> Array:
	var out := []
	for s in sys:
		out.append({"key": "sys_" + s["id"], "id": "p:sys:go:" + s["id"], "label": s["name"], "icon": s["icon"], "tone": tone(s["id"]),
			"value": read(s["id"]), "v": 0.0 if faults.has(s["id"]) else eff(s["id"])})
	out.sort_custom(func(a, b): return a["v"] < b["v"])
	return out


func ship_items() -> Array:
	var out := [["SYSTEMS", "sys:list", all_tone() == "bad"]]
	if state.fuel < 0.9 and ValleyMap.pad_under(Vector2(main._ship_at.x, main._ship_at.z)) != null and main.landed():
		out.append(["REFUEL", "sys:refuel", false])
	out.append(["WASH", "clean", false])
	out.append(["LIGHTS OFF" if state.lights_on else "LIGHTS ON", "ship_lights", false])
	return out


## in the air (hold the ship): what has gone wrong, and someone to stop it
func air_items() -> Array:
	var out := []
	for f in faults:
		var on_it: bool = _crew_on == f or play.care != null and play.care.busy_with(f)
		out.append({"id": "p:sys:crew:" + f, "label": "On it" if on_it else String(FAULTS[f][1]).capitalize(), "icon": by[f]["icon"], "off": on_it or _crew_on != ""})
	return out


func spot(id: String) -> Dictionary:
	if by.has(id):
		return by[id]
	for s in main.sk.spots:
		if s["id"] == id:
			return s
	return {}


## a tap on a mark he is not standing at: he walks over (up the ramp first if need be) and its menu opens there
func go(id: String) -> String:
	var s := spot(id)
	if s.is_empty():
		return ""
	if not main._parked or main.aboard_parked or main.auto_busy():
		show_me = id
		_show_t = 12.0
		return "%s: %s." % [s["name"], s["where"]]
	var steps: Array = way_to(s)
	if steps.is_empty():
		if s.get("out", false) and main.in_air():
			return "%s: %s. That waits till she's down." % [s["name"], s["where"]]
		return "%s: %s." % [s["name"], s["where"]]
	show_me = id
	_show_t = 20.0
	steps.append({"k": "call", "fn": func():
		show_me = ""
		var to := _spot2(s) - _cap()
		if to.length() > 0.1:
			main.captain.facing = to.normalized()
			main.cs.facing = to.normalized()
		if by.has(id):
			check(id)
		else:
			main.hud.open_ring("m:sys_" + id)})
	main.walk_steps(steps, "Walking over")
	return ""


## the steps to it. In a ship with storeys through her rooms, up or down where it must be, and from outside by the ramp
func way_to(s: Dictionary) -> Array:
	var out: bool = s.get("out", false)
	var dk: ShipDecks = main.sk.decks
	if dk == null:
		return main.walk_to_spot(s["stand"], out)
	var at: Vector3 = s["stand"]
	var c: Vector3 = main.captain.position - main._ship_at
	var st := []
	if out:
		if main.in_air() or dk.level != "" and not main.ramp_open:
			return []
		var from: Vector3 = main.captain.position
		if dk.level != "":
			st = main._deck_way_out()
			from = main._ship_at + main.sk.foot
		for w in main.walk_route(from, main._ship_at + at):
			st.append({"k": "walk", "to": w, "spd": 2.6, "max": 14.0})
		return st
	var lv: String = s.get("lv", "main")
	if dk.level != "":
		return dk.route(dk.level, Vector2(c.x, c.z), lv, Vector2(at.x, at.z), 2.6)
	if not main.ramp_open or main._ramp_move > 0.0 or not main._near_ship():
		return []
	if main.in_ship(main.captain.position) != "ramp":
		st = main._round_ship(main._ship_at + main.sk.foot)
	st.append({"k": "walk", "to": main._ship_at + main.sk.ramp_top, "spd": 2.6})
	st.append_array(dk.route("main", Vector2(main.sk.ramp_top.x, main.sk.ramp_top.z), lv, Vector2(at.x, at.z), 2.6))
	return st


func near(id: String) -> bool:
	var s := spot(id)
	if s.is_empty() or main.sk.decks != null and main.sk.decks.level != ("" if s.get("out", false) else s.get("lv", "main")):
		return false
	return minf(_cap().distance_to(_spot2(s)), _cap().distance_to(Vector2(main._ship_at.x + s["stand"].x, main._ship_at.z + s["stand"].z))) <= REACH


func press(id: String) -> String:
	var a := id.split(":")
	if a[0] != "sys":
		return super(id)
	var k := a[2] if a.size() > 2 else ""
	match a[1]:
		"stop": return stop_fault(k)
		"serv": return service(k)
		"look": return look(k)
		"check": return check(k)
		"go": return go(k)
		"refuel": return refuel()
		"sit":
			main.board_ship()
			return ""
		"ramp":
			main.ramp_toggle()
			return ""
		"eat", "drink":
			return _galley(a[1])
		"crew":
			if play.care != null and play.care.hand() != "":
				return play.care.first(k)
			if faults.has(k) and _crew_on == "":
				_crew_on = k
				_crew_t = CREW_FIX_S
				return "Someone is on their way to the %s." % String(by[k]["name"]).to_lower()
		"list":
			if main.hud.has_method("open_stack"):
				main.hud.open_stack(main.sk.title + " systems", entries())
			else:
				main.hud.device.open("crew")
	return ""


## at her galley: from her shelf first, so his own pack stays packed
func _galley(what: String) -> String:
	var it := "meal" if what == "eat" else "water"
	var b = play.body
	if state.supplies.take(it, 1) <= 0:
		return b.press(what)
	if what == "eat":
		b.food = minf(1.0, b.food + 0.6)
		return "A warm ration, sitting down for once. %d left aboard." % state.supplies.count("meal")
	b.water = 1.0
	b.canteen = b.canteen_max()
	_sound("drink")
	return "You drink your fill and top up the canteen."


# ------------------------------------------------------------------ what a fault looks and sounds like
func _sound(n: String, vol := 1.0) -> void:
	if play.on("sound") and play.sound.life != null:
		play.sound.life.one(n, null, vol)


## her inside was moved by d (ShipAloft)
func carry(d: Vector3) -> void:
	for id in _fx:
		(_fx[id] as Node3D).position += d


func _fx_tick() -> void:
	var show: bool = main._parked and main.walk_in != null and main.walk_in.is_inside("ship")
	for id in _fx.keys():
		if not faults.has(id) or main.flight.phase == "air":
			_fx[id].queue_free()
			_fx.erase(id)
	if main.flight.phase == "air":
		return
	for id in faults:
		var kind: String = FAULTS[id][3]
		if kind == "":
			continue
		if not _fx.has(id):
			_fx[id] = puffs(kind)
			main.add_child(_fx[id])
			_fx[id].global_position = _spot3(by[id]) + Vector3(0.12, -0.1, 0.12)
		_fx[id].visible = show or by[id].get("out", false) and not main.aloft.on


static func puffs(kind: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.render_priority = 6
	q.material = m
	p.mesh = q
	p.direction = Vector3(0.4, 1, 0.6)
	var ramp := Gradient.new()
	match kind:
		"spark":
			q.size = Vector2(0.07, 0.07)
			p.amount = 14
			p.lifetime = 0.55
			p.explosiveness = 0.75
			p.spread = 65.0
			p.initial_velocity_min = 1.2
			p.initial_velocity_max = 2.6
			p.gravity = Vector3(0, -7, 0)
			ramp.set_color(0, Color(1.0, 0.95, 0.7, 1.0))
			ramp.set_color(1, Color(1.0, 0.45, 0.12, 0.7))
		"steam":
			q.size = Vector2(0.22, 0.22)
			p.amount = 16
			p.lifetime = 1.3
			p.spread = 28.0
			p.initial_velocity_min = 0.5
			p.initial_velocity_max = 1.1
			p.gravity = Vector3(0, 0.5, 0)
			ramp.set_color(0, Color(0.90, 0.95, 1.0, 0.6))
			ramp.set_color(1, Color(0.90, 0.95, 1.0, 0.0))
		_:
			q.size = Vector2(0.08, 0.08)
			p.amount = 8
			p.lifetime = 0.7
			p.direction = Vector3.DOWN
			p.spread = 12.0
			p.initial_velocity_min = 0.2
			p.initial_velocity_max = 0.5
			p.gravity = Vector3(0, -5, 0)
			ramp.set_color(0, Color(0.95, 0.72, 0.25, 0.95))
			ramp.set_color(1, Color(0.75, 0.45, 0.12, 0.8))
	p.color_ramp = ramp
	return p


# ------------------------------------------------------------------ save
func save_state() -> Dictionary:
	var d := super()
	d["sys"] = 1
	d["fitted"] = fitted.duplicate()
	d["hand"] = hand.keys()
	d["faults"] = faults.keys()
	d["fuel"] = state.fuel
	d["batt"] = batt
	return d


func load_state(d) -> void:
	if not (d is Dictionary):
		return
	if not d.has("sys"):
		# saved before she had systems: his old numbers were the Brask's, she keeps her own and he gets her spares
		var keep := {"air": d.get("air", 1.0), "lights": d.get("lights", true)}
		super(keep)
		for k in SPARES:
			if state.supplies.count(k) < int(SPARES[k]):
				state.supplies.add(k, int(SPARES[k]) - state.supplies.count(k))
		return
	super(d)
	state.fuel = float(d.get("fuel", state.fuel))
	batt = float(d.get("batt", 1.0))
	fitted.clear()
	if d.get("fitted") is Dictionary:
		for k in d["fitted"]:
			if by.has(k):
				_fitted(k, clampi(int(d["fitted"][k]), 0, 2))
	hand.clear()
	for k in d.get("hand", []):
		if by.has(k):
			hand[String(k)] = true
	faults.clear()
	for f in d.get("faults", []):
		if FAULTS.has(f) and by.has(f):
			faults[f] = 0.0
