class_name ShipLife
extends Node
## Life aboard the T-20 (ported from the old game's LIFE spots: mess, bed, locker, panel, lights, boxes, storage,
## status checks, use icons). Greybox logic only: no new art. The captain walks the cabin in "world" mode, so
## everything here reads his position in the ship's local frame (Blender x forward, y left; z = -y), the same
## frame as the SLOTS in t20.gd. Spots follow the cabin layout in blender/t20/t22_int.py (frames FR k at x = 5.5 - 1.5 k).
## The HUD asks actions() each frame and calls press(id); the buttons themselves belong to the interface thread.

const REACH := 1.3                     # m: how close he must stand for a spot's own button (icons work from SHOW)
const SHOW := 3.4                      # m: the floating use icon shows inside this
const EAT_T := 5.0
const SLEEP_HOURS := 8.0

## id -> {p: Vector2 (Blender x, y), what: label, acts: [[label, action id, main]]}
const SPOTS := {
	"booth":  {"p": Vector2(2.5, -0.95), "what": "Galley booth", "acts": [["SIT", "life_sit", true]]},
	"galley": {"p": Vector2(2.5, 1.05), "what": "Galley", "acts": [["EAT", "life_eat", true], ["DRINK", "life_drink", false]]},
	"bunk":   {"p": Vector2(0.35, 0.0), "what": "Bunk", "acts": [["SLEEP", "life_sleep", true]]},
	"locker": {"p": Vector2(0.95, 0.75), "what": "Locker", "acts": [["LOCKER", "life_locker", true], ["TAKE KIT", "life_kit", false]]},
	"switch": {"p": Vector2(4.5, -1.2), "what": "Light switch", "acts": [["LIGHTS", "life_lights", true]]},
	"panel":  {"p": Vector2(5.9, 0.0), "what": "Control panel", "acts": [["STATUS", "life_status", true], ["LIGHTS", "life_lights", false]]},
	"boxes":  {"p": Vector2(-4.6, 0.9), "what": "Boxes", "acts": [["BOXES", "life_boxes", true], ["STRAPS", "life_straps", false]]},
	"shelf":  {"p": Vector2(-4.25, 1.05), "what": "Parts shelf", "acts": [["SUPPLIES", "life_supplies", true]]},
	"suits":  {"p": Vector2(-2.05, 0.7), "what": "Suit rack", "acts": [["SUIT", "life_suit", true]]},
	"bay":    {"p": Vector2(-1.4, -0.8), "what": "Machinery bay", "acts": [["REPAIR", "life_repair", true], ["CLEAN", "life_clean", false]]},
	"fire":   {"p": Vector2(-6.4, 0.7), "what": "Fire point", "acts": [["FIRE POINT", "life_fire", true]]},
}
const LAMPS := [Vector3(5.0, 3.1, 0.0), Vector3(1.8, 3.1, 0.0), Vector3(-1.5, 3.1, 0.0), Vector3(-4.5, 3.1, 0.0)]   # local x, y, z

var main: Node3D
var t20: T20Ship
var state: ShipState
var store_open := ""                   # which store the last open call showed (the interface reads it)
var busy := 0.0                        # eating / sitting seconds left (he can walk off any time)
var sitting := ""                      # "booth" while seated
var _lamps: Array[OmniLight3D] = []
var _t := 0.0
var _fade: ColorRect
var last_said := ""
var sleeps := 0


func setup(m: Node3D, ship: T20Ship) -> void:
	main = m
	t20 = ship
	state = ShipState.new()
	for i in LAMPS.size():
		var l := OmniLight3D.new()
		l.position = LAMPS[i]
		l.omni_range = 4.6
		l.light_energy = 0.9
		l.light_color = Color(1.0, 0.82, 0.58)
		l.shadow_enabled = false
		l.visible = false
		t20.add_child(l)
		_lamps.append(l)
	# the use icons are the HUD's floating line icons now (ui/use_markers.gd), no more yellow spheres in the cabin


## the captain's place in ship-local Blender x, y, or INF when he is not in the cabin
func cabin_pos() -> Vector2:
	if t20 == null or not t20.inside:
		return Vector2(INF, INF)
	var l := t20.to_local(main.captain.global_position)
	return Vector2(l.x, -l.z)


func spot_here() -> String:
	var c := cabin_pos()
	if c.x == INF:
		return ""
	var best := ""
	var bd := REACH
	for k in SPOTS:
		var d := c.distance_to(SPOTS[k]["p"] as Vector2)
		if d < bd:
			bd = d
			best = k
	return best


func spot_pos(k: String) -> Vector2:
	return SPOTS[k]["p"]


## HUD buttons for the spot he stands at: [[label, id, main], ...]
func actions() -> Array:
	return acts_for(spot_here())


## the options of one spot (its floating icon's menu)
func acts_for(k: String) -> Array:
	if k == "":
		return []
	var out: Array = []
	for a in SPOTS[k]["acts"]:
		out.append([a[0], a[1], a[2]])
	if k == "booth" and sitting != "":
		out = [["STAND", "life_stand", true]]
	if k == "galley" and state.supplies.count("meal") == 0:
		out[0] = ["NO MEALS", "life_eat", false]
	return out


const ICON := {"booth": "seat", "galley": "cup", "bunk": "bed", "locker": "locker", "switch": "light", "panel": "screen",
	"boxes": "crate", "shelf": "crate", "suits": "suit", "bay": "wrench", "fire": "flame"}


## floating icons for the spots near him inside the cabin (the old game's use icons): [{key, pos, icon, r, items}]
func markers() -> Array:
	var out := []
	var c := cabin_pos()
	if c.x == INF or t20 == null:
		return out
	for k in SPOTS:
		var p: Vector2 = SPOTS[k]["p"]
		if c.distance_to(p) > SHOW:
			continue
		out.append({"key": "life_" + k, "pos": t20.global_transform * Vector3(p.x, T20Ship.FLOOR_H + 1.3, -p.y), "icon": ICON[k], "r": SHOW + 1.0, "items": acts_for(k)})
	return out


func owns(id: String) -> bool:
	return id.begins_with("life_")


func press(id: String) -> bool:
	if not owns(id):
		return false
	var said := ""
	match id:
		"life_sit":
			sitting = "booth"
			main.captain.stop_route()
			main.captain.stance = 1
			said = "You sit at the galley booth."
		"life_stand":
			sitting = ""
			main.captain.stance = 0
			said = "Back on your feet."
		"life_eat":
			said = eat()
		"life_drink":
			said = refill()
		"life_sleep":
			said = sleep()
		"life_locker":
			said = state.locker.line()
			store_open = "locker"
		"life_kit":
			said = take_kit()
		"life_lights":
			said = toggle_lights()
		"life_status":
			said = status_text()
			store_open = ""
		"life_boxes":
			said = state.hold.line()
			store_open = "hold"
		"life_straps":
			said = toggle_straps()
		"life_supplies":
			said = state.supplies.line()
			store_open = "supplies"
		"life_suit":
			said = main.systems.toggle_suit()
		"life_repair":
			said = main.systems.wear.repair()
		"life_clean":
			said = main.systems.wear.clean()
		"life_fire":
			said = "Fire point: extinguisher charged. Nothing is burning."
	last_said = said
	if said != "" and main.get("ui") != null:
		main.ui.toast(said)
	return true


func eat() -> String:
	var v = main.get("vitals")
	if state.supplies.count("meal") <= 0:
		return "No meals left in the galley. Buy supplies at the next outpost."
	if v and v.food > 0.92:
		return "Not hungry."
	state.supplies.take("meal", 1)
	busy = EAT_T
	if v:
		v.food = minf(1.0, v.food + 0.4)
	return "You eat a ration pack. %d left." % state.supplies.count("meal")


func refill() -> String:
	var v = main.get("vitals")
	if v == null:
		return ""
	var said := ""
	if v.canteen < v.CANTEEN_MAX:
		v.canteen = v.CANTEEN_MAX
		said = "Canteen filled at the galley tap."
	if v.water < 0.95 and state.supplies.take("water", 1) > 0:
		v.water = minf(1.0, v.water + 0.5)
		said += " You drink a bottle."
	return said if said != "" else "Canteen is full."


## SLEEP: rest back to full, the clock moves on (batch 2 adds the day clock), food and water drop a little
func sleep() -> String:
	var v = main.get("vitals")
	if v and v.rest > 0.85:
		return "Not tired."
	sleeps += 1
	if v:
		v.rest = 1.0
		v.food = maxf(0.05, v.food - 0.12)
		v.water = maxf(0.05, v.water - 0.12)
	var clk = main.systems.clock if main.get("systems") else null
	if clk:
		clk.advance_hours(SLEEP_HOURS)
	_black_flash()
	return "You sleep in the bunk and wake rested."


func take_kit() -> String:
	var got := []
	for id in ["medkit", "o2can"]:
		if state.locker.take(id, 1) > 0:
			got.append(Items.name_of(id))
			var inv = main.get("pack")
			if inv:
				inv.add(id, 1)
	return "Took " + ", ".join(got) + "." if not got.is_empty() else "The locker has no kit left."


func toggle_lights() -> String:
	state.lights_on = not state.lights_on
	return "Cabin lights " + ("on." if state.lights_on else "off.")


func toggle_straps() -> String:
	state.hold.strapped = not state.hold.strapped
	return "Cargo straps on: the boxes will not slide." if state.hold.strapped else "Cargo straps off."


func _black_flash() -> void:
	if main.get("ui") == null:
		return
	if _fade == null:
		_fade = ColorRect.new()
		_fade.color = Color(0, 0, 0, 0)
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
		main.ui.add_child(_fade)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.6)
	tw.tween_interval(0.5)
	tw.tween_property(_fade, "color:a", 0.0, 1.0)


func _process(delta: float) -> void:
	if t20 == null:
		return
	_t += delta
	busy = maxf(0.0, busy - delta)
	var inside := t20.inside
	var on := inside and state.lights_on and state.power > 0.02
	for l in _lamps:
		l.visible = on
	var here := spot_here()
	var c := cabin_pos()
	if sitting != "" and (here != "booth" or main.captain.stance == 0):
		sitting = ""
	state.power = clampf(state.power - delta * (0.0006 if state.lights_on and inside else 0.0002), 0.0, 1.0) if t20.phase != "parked" else state.power


func status_text() -> String:
	var lines: Array = state.status_lines(t20)
	var w = main.systems.wear if main.get("systems") else null
	if w:
		lines.append_array(w.report())
	return "\n".join(lines)
