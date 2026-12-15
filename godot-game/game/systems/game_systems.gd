class_name GameSystems
extends Node
## The logic ports from the old HTML game, gathered in one node so the new game's own scripts only need two hooks:
## the HUD asks actions() for context buttons and hands unknown button ids to press(). Each sub-system is a plain
## node under this one. UI pieces (menus, cards) are the interface thread's job; these only supply data and actions.

var main: Node3D
var life: ShipLife
var clock: DayCycle
var lifeline: Lifeline
var pack: Pack
var gear: Gear
var jobs: ToolJobs
var marks: Marks
var aimfire: AimFire
var collar: DockingCollar
var wear: ShipWear


func setup(m: Node3D) -> void:
	main = m
	name = "Systems"
	clock = DayCycle.new()
	clock.name = "DayCycle"
	add_child(clock)
	clock.setup(m)
	lifeline = Lifeline.new()
	lifeline.name = "Lifeline"
	add_child(lifeline)
	lifeline.setup(m)
	SoundMix.apply()
	pack = Pack.new("field")
	pack.add("water", 1)
	pack.add("meal", 1)
	pack.add("lamp", 1)
	pack.add("chalk", 3)
	pack.add("multitool", 1)
	pack.add("sidearm", 1)
	pack.add("ammo", 2)
	gear = Gear.new()
	marks = Marks.new()
	collar = DockingCollar.new()
	aimfire = AimFire.new()
	aimfire.name = "AimFire"
	add_child(aimfire)
	aimfire.setup(m, pack)
	aimfire.rounds = AimFire.MAG
	if m.get("t20") != null:
		life = ShipLife.new()
		life.name = "ShipLife"
		add_child(life)
		life.setup(m, m.t20)
	jobs = ToolJobs.new(pack, [life.state.supplies, life.state.locker, life.state.hold] if life else [])
	if life:
		wear = ShipWear.new()
		wear.name = "ShipWear"
		add_child(wear)
		wear.setup(m, m.t20, life.state)


## context buttons from every system: [[label, id, main], ...]
func actions() -> Array:
	var out := []
	if life:
		out.append_array(life.actions())
	if wear and wear.near_shop():
		out.append(["SUPPLIES", "shop_buy", false])
	if aimfire and aimfire.fire_visible():
		out.append(["FIRE", "aim_fire", true])
	return out


func press(id: String) -> bool:
	if id == "shop_buy":
		main.ui.toast(wear.buy(_next_buy()))
		return true
	if id == "aim_fire":
		var said := aimfire.fire()
		if said != "":
			main.ui.toast(said)
		return true
	if life and life.press(id):
		return true
	return false


## speed factor from the pack and what he wears (the captain multiplies his walk by it)
func speed_factor() -> float:
	var k := pack.speed_factor() if pack else 1.0
	if gear:
		k -= clampf((gear.kg() - 3.0) * 0.008, 0.0, 0.12)
	return maxf(0.5, k)


func now_hours() -> float:
	return clock.abs_hours() if clock else 0.0


## entries for the hold-on-the-captain ring: [label, Callable, main]
func self_items() -> Array:
	var out := []
	out.append(["PACK", func(): main.ui.toast(pack.line()), false])
	var fam := gear.set_of()
	out.append(["SUIT OFF" if fam != "" else "SUIT ON", func(): main.ui.toast(toggle_suit()), false])
	if pack.count("chalk") > 0:
		out.append(["CHALK", func(): main.ui.toast(drop_chalk()), false])
	return out


## entries for a tap on the ground ring: [label, Callable, main]
func ground_items(gp: Dictionary) -> Array:
	var out := []
	if aimfire and aimfire.has_gun() and gp.get("m", "") == "world":
		out.append(["AIM HERE", func(): main.ui.toast("Aiming. FIRE when you are ready." if aimfire.aim_at(gp["p"]) else aimfire.last_said), false])
	return out


func toggle_suit() -> String:
	if gear.sealed():
		for slot in ["top", "legs", "helmet", "gloves", "boots"]:
			gear.strip(slot)
		gear.wear_set("cl")
		return "Suit off. Clothes back on."
	var n := gear.wear_set("ps")
	return ("Suit on, sealed (%d%% air)." % int(gear.suit_air * 100.0)) if gear.sealed() else "No complete suit in the lockers (%d pieces on)." % n


func drop_chalk() -> String:
	if pack.take("chalk", 1) <= 0:
		return "No chalk."
	var c: Vector3 = main.captain.global_position
	marks.add("chalk", Vector2(c.x, c.z), now_hours())
	return "Chalk mark left here. It fades in a day unless you come back."


func _process(delta: float) -> void:
	if collar:
		collar.tick(delta)
	if marks and Engine.get_process_frames() % 60 == 0:
		var c: Vector3 = main.captain.global_position
		marks.visit(Vector2(c.x, c.z), 6.0, now_hours())
		marks.prune(now_hours())
	if gear and main.get("vitals") != null:
		var cap = main.captain
		var air_out: bool = not (main.env_key == "space" and cap.mode == "world")
		gear.breathe(delta, air_out)


var _buy_i := 0


## the shop button buys the thing the ship is shortest of (meals, water, then spares for the worst part)
func _next_buy() -> String:
	var st: ShipState = life.state
	if st.supplies.count("meal") < 6:
		return "meal"
	if st.supplies.count("water") < 4:
		return "water"
	var w := wear.worst()
	if w != "" and st.parts[w] < 0.8:
		return ShipWear.PARTS[w][1]
	_buy_i += 1
	return ["meal", "water", "ammo", "chalk"][_buy_i % 4]
