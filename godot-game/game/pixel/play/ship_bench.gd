class_name ShipBench
extends HandsBench
## One of her systems opened up (Grigor 2027-01-01: "When I check a system, I want a pop up box with the info displayed and
## the action that can be taken as options. I want to see more details visually too and have some sort of gameplay mechanic
## if I decide to fix it myself or maintain it that is related to each system"). V3ShipSys owns one and opens it at the
## machine he stands at:
##   info  the machine as it is now (ShipJob draws it), how good it is, what that does to her, and what he can do: stop a
##         fault, fit a new part with his own hands, service it without one, or give it to the engineer (V3ShipCare)
##   work  the machine's own job under his fingers; first the old part out and the new one in
##   end   how well it went
## The window, the work and its result are HandsBench's.

var w                                 # V3ShipSys


func _init(sys) -> void:
	super()
	w = sys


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


func new_job() -> ShipJob:
	var j := ShipJobs.make(s().get("bench", id))
	j.part = s()["spare"]
	return j


func hud():
	return w.main.hud


func title() -> String:
	return String(s()["name"])


func icon() -> String:
	return String(s()["icon"])


func sound(n: String, vol := 1.0) -> void:
	w._sound(n, vol)


func stays() -> bool:
	var m = w.main
	return m.captain.visible and m._parked and w._cap().distance_to(_from) <= 0.8 and not (w.play.combat != null and w.play.combat.in_fight()) and w.by.has(id)


func cond() -> float:
	return w.eff(id)


func shown() -> float:
	return float(w.state.parts[id])


func hurt() -> bool:
	return w.faults.has(id)


func fault() -> String:
	return String(V3ShipSys.FAULTS[id][0])


func word(v: float) -> String:
	return w.word(v)


func changed() -> String:
	return "%s%s%d" % [w.faults.has(id), _mate_on(), int(w.eff(id) * 20.0)]


func begins() -> void:
	if w.play.care != null:
		w.play.care.hand_back(id)               # the engineer steps aside


func finished() -> void:
	w.hands_done(id, aim(), fit, score == 0)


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
