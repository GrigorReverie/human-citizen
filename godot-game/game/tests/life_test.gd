extends SceneTree
## Ship life aboard the T-20 (batch 1 of the old-game port): spots, buttons, eat, drink, sleep, lights, status,
## boxes + straps, use icons. Run: godot --headless --fixed-fps 30 -s res://tests/life_test.gd
var main
var f := 0
var fails := 0
var steps := []


func _initialize() -> void:
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func ok(c: bool, msg: String) -> void:
	print(("PASS " if c else "FAIL ") + msg)
	if not c:
		fails += 1


func at(bx: float, by: float) -> void:
	var t2: T20Ship = main.t20
	main.captain.place_world(t2.global_transform * Vector3(bx, T20Ship.FLOOR_H + 0.05, -by))


func ids() -> Array:
	var out := []
	for a in main.systems.actions():
		out.append(a[1])
	for a in main.systems.life.actions():          # the spot's options are floating icons now, not bottom buttons
		out.append(a[1])
	return out


func _process(_d: float) -> bool:
	f += 1
	var sy: GameSystems = main.systems
	var life: ShipLife = sy.life if sy else null
	if f == 5:
		ok(life != null, "systems + ship life exist")
		at(2.5, 1.0)
	if f == 15:
		ok(main.t20.inside, "captain inside the cabin")
		ok(life.spot_here() == "galley", "at the galley (%s)" % life.spot_here())
		ok(ids().has("life_eat") and ids().has("life_drink"), "EAT and DRINK offered")
		main.vitals.food = 0.3
		main.hud.press("life_eat")
		ok(life.state.supplies.count("meal") == 7, "a meal used (%d left)" % life.state.supplies.count("meal"))
		ok(main.vitals.food > 0.6, "food went up (%.2f)" % main.vitals.food)
		main.vitals.canteen = 0
		main.hud.press("life_drink")
		ok(main.vitals.canteen == 3, "canteen refilled")
		ok(life.markers().size() > 0, "a floating use icon shows near the spots")
		at(0.35, 0.0)
	if f == 25:
		ok(life.spot_here() == "bunk" and ids().has("life_sleep"), "SLEEP at the bunk")
		main.vitals.rest = 0.2
		main.hud.press("life_sleep")
		ok(main.vitals.rest >= 0.99 and life.sleeps == 1, "slept: rest full")
		at(5.9, 0.0)
	if f == 35:
		ok(ids().has("life_status"), "STATUS at the control panel")
		main.hud.press("life_status")
		ok(life.status_text().contains("T-20"), "status text names the ship")
		var before: bool = life.state.lights_on
		main.hud.press("life_lights")
		ok(life.state.lights_on != before, "lights toggled")
		at(-4.6, 0.9)
	if f == 45:
		ok(ids().has("life_boxes") and ids().has("life_straps"), "BOXES and STRAPS in the hold")
		main.hud.press("life_straps")
		ok(life.state.hold.strapped, "straps on")
		ok(Items.move(life.state.hold, life.state.locker, "crate", 1) == 0, "strapped boxes do not move")
		main.hud.press("life_straps")
		ok(Items.move(life.state.hold, life.state.supplies, "crate", 1) == 1, "unstrapped box moves")
		at(0.95, 0.75)
	if f == 55:
		ok(ids().has("life_locker"), "LOCKER spot")
		main.hud.press("life_kit")
		ok(life.state.locker.count("medkit") == 0, "kit taken from the locker")
		print("RESULT ", "ALL PASS" if fails == 0 else "%d FAIL" % fails)
		quit(fails)
	return false
