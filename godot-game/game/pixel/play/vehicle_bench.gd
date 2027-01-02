class_name VehicleBench
extends HandsBench
## A part of a vehicle opened up: the rover's own, or the truck of somebody who broke down on the road (V3Breakdowns owns
## it). What can be wrong and what it costs her: VehicleCare. The jobs: VehicleJobs. The window and the work: HandsBench.
## A `ride` is one vehicle: {who, care, name, paint, at: Callable(part) -> Vector3, mine: bool}. mine = the rover or
## what else he drives: his spares; Rook may do the rover; otherwise the driver has the part at hand and the thanks are theirs.

## what a part does to her: what it is called, given up, worn, sound
const DOES := {
	"tyre": ["Grip", "almost none", "slips a little", "good"],
	"radiator": ["Engine", "boils over", "runs warm", "runs cool"],
	"battery": ["She starts", "not at all", "at the second try", "at once"],
	"belt": ["Pull", "half", "it squeals", "full"],
	"fuel": ["Engine", "coughs and stutters", "coughs now and then", "runs smooth"],
	"brakes": ["Brakes", "hardly bite", "soft", "bite at once"],
	"spring": ["Ride", "knocks on every stone", "hard", "soft"],
	"body": ["Tyre", "rubs on the metal", "close to the metal", "runs free"],
}

const FIT := {"tyre": "Put the spare wheel on", "radiator": "Tape the hose, fresh coolant", "battery": "Put a new battery in", "fuel": "Fit a new filter", "body": "Pull it out, rivet a patch on"}

var w                                 # V3Breakdowns
var ride := {}


func _init(breaks) -> void:
	super()
	w = breaks


func care() -> VehicleCare:
	return ride["care"]


func info() -> Dictionary:
	return VehicleCare.info(id)


func open(r: Dictionary, part: String) -> bool:
	if not r["care"].parts.has(part):
		return false
	ride = r
	id = part
	tell = ""
	_from = w.cap2()
	if mode == "":
		sound("ui_open")
	_info()
	return true


func close() -> void:
	super()
	ride = {}


func new_job() -> ShipJob:
	var j := VehicleJobs.make(VehicleCare.sort_of(id))
	j.part = info()["spare"]
	j.paint = ride["paint"]
	return j


func hud():
	return w.main.hud


func title() -> String:
	return care().name_of(id)


func icon() -> String:
	return info()["icon"]


func sound(n: String, vol := 1.0) -> void:
	w.sound(n, vol)


func stays() -> bool:
	return w.main.captain.visible and w.cap2().distance_to(_from) <= 0.8 and not (w.play.combat != null and w.play.combat.in_fight()) and w.here(ride)


func cond() -> float:
	return care().eff(id)


func shown() -> float:
	return float(care().parts[id])


func hurt() -> bool:
	return care().faults.has(id)


func fault() -> String:
	return info()["fault"]


func word(v: float) -> String:
	return VehicleCare.word(v)


func fine_says() -> String:
	return "Nothing to fix here. She rolls well."


func changed() -> String:
	return "%s%s%s%d" % [hurt(), care().warns.has(id), _mate_on(), int(cond() * 20.0)]


func stock() -> int:
	return w.stock(info()["spare"]) if ride["mine"] else 1


func begins() -> void:
	if _crew():
		w.hand_back(id)


func finished() -> void:
	w.hands_done(ride, id, aim(), fit, score == 0)


func verdict() -> String:
	if score == 0 and not ride["mine"]:
		return "Not one slip. They'll talk about that."
	return super()


func _mate_on() -> bool:
	return _crew() and w.mate_at() == id


func _crew() -> bool:
	return ride["mine"] and not ride.has("lent")


func options() -> Array:
	var out := []
	if fine() and not care().warns.has(id):
		return out
	var n := stock()
	var spare := part_name()
	out.append({"id": "fit", "icon": "wrench", "label": FIT.get(VehicleCare.sort_of(id), "Fit a new %s" % spare), "gain": "to 100 %", "off": n <= 0,
		"sub": "They have one on board" if not ride["mine"] else "None with you. Traders in Halden sell them" if n <= 0 else "Uses 1 of %d" % n})
	if ride["mine"] and (hurt() or care().warns.has(id) or float(care().parts[id]) < SERVED - 0.03):
		out.append({"id": "serve", "icon": "settings", "label": {"tyre": "Plug the hole", "belt": "Tie a cord in its place"}.get(VehicleCare.sort_of(id), "Mend it as it is"), "sub": "No part needed", "gain": "to 78 %", "off": false})
	var mate: String = w.mate() if _crew() else ""
	if mate != "" or _mate_on():
		out.append({"id": "mate", "icon": "person", "label": "%s is on it" % w.mate_name() if _mate_on() else "Leave it to %s" % mate, "off": _mate_on(),
			"sub": "You can still do it yourself" if _mate_on() else "Takes a while, uses 1 of %d" % n if n > 0 else "No part, so it only holds for now", "gain": "" if _mate_on() else "to 95 %" if n > 0 else "to 78 %"})
	for o in out:
		if not o["off"] and o["id"] != "mate":
			o["main"] = true
			break
	return out


func extras() -> Array:
	return [["next", "Next part", "more"]] if ride["mine"] else []


func choose(o: String) -> void:
	match o:
		"fit": start(true)
		"serve": start(false)
		"mate":
			tell = w.leave_it(id)
			sound("ui_confirm")
		"next":
			var ids: Array = care().parts.keys()
			sound("ui_press")
			open(ride, ids[(ids.find(id) + 1) % ids.size()])
		_:
			super(o)


func effects() -> Array:
	var d: Array = DOES[VehicleCare.sort_of(id)]
	var now: String = d[1] if hurt() else d[2] if cond() < 0.55 or care().warns.has(id) else d[3]
	var out := [[d[0], now, d[3] if now != d[3] else ""]]
	var c := VehicleCare.new({"wheels": care().wheels, "parts": [id]})
	if hurt():
		c.faults[id] = 0.0
		c.heat = 1.0
	var q := c.drive()
	var top := int(round(100.0 * float(q["top"]))) if q["runs"] else 0
	out.append(["Top speed", "%d %%" % top, "100 %" if top < 100 else ""])
	return out
