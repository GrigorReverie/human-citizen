class_name ShipState
extends RefCounted
## The numbers of a ship the captain can check and care for (ported from the old game's ship status + supplies).
## One per ship. The T-20 has one; the Brask gets the same when it comes back. Wear and repair live in
## ship_wear.gd and write the parts' condition here. Everything is 0..1 unless noted.

var name := "T-20"
var fuel := 0.8
var power := 1.0                   # battery
var air := 1.0                     # cabin air quality
var lights_on := true
var parts := {                     # condition 0..1 (1 = like new)
	"engines": 1.0, "hull": 1.0, "airlock": 1.0, "filter": 1.0, "coils": 1.0, "seals": 1.0,
}
var supplies: Items.Store          # galley + parts shelf: meals, water, spares
var fine := {}                     # of the spares on the shelf, the better made: id -> [good, pure] (the rest are rough or bought)
var hold: Items.Store              # boxes and loose cargo in the hold
var locker: Items.Store            # emergency + gear locker
var credits := 120


func _init() -> void:
	supplies = Items.Store.new("Supplies", 30)
	hold = Items.Store.new("Hold", 36)
	locker = Items.Store.new("Locker", 12)
	supplies.add("meal", 8)
	supplies.add("water", 6)
	supplies.add("patch", 2)
	supplies.add("seal", 1)
	for t in ["sealant", "wrench", "pry", "driver", "cutter"]:
		supplies.add(t, 1)
	locker.add("medkit", 1)
	locker.add("o2can", 2)
	locker.add("lamp", 1)
	hold.add("crate", 2)


func condition() -> float:
	var s := 0.0
	for k in parts:
		s += float(parts[k])
	return s / float(parts.size())


func worst() -> String:
	var w := ""
	var v := 2.0
	for k in parts:
		if float(parts[k]) < v:
			v = float(parts[k])
			w = k
	return w


func pct(v: float) -> String:
	return "%d%%" % int(round(v * 100.0))


## the lines the control panel shows: one per number, plain words
func status_lines(t20: Node = null) -> Array:
	var out := []
	out.append("%s  power %s  fuel %s  air %s" % [name, pct(power), pct(fuel), pct(air)])
	var w := worst()
	out.append("Condition %s%s" % [pct(condition()), "  worst: %s %s" % [w, pct(float(parts[w]))] if float(parts[w]) < 0.9 else ""])
	out.append("Lights %s" % ("on" if lights_on else "off"))
	if t20:
		out.append("Ramp %s  Door %s" % ["down" if t20.ramp > 0.5 else "up", "open" if t20.door > 0.5 else "shut"])
		out.append("Crew aboard: %d" % t20.aboard_count())
	out.append(supplies.line())
	return out
