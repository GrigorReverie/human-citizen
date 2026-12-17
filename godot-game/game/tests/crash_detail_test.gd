extends SceneTree
## Pip (2026-12-17, Grigor "the game refreshes / crashes once in a while" + "ground detail only switched when I landed"):
##   godot --headless --fixed-fps 30 --path . -s res://tests/crash_detail_test.gd -- q=0 start=air alt=40 speed=40 mode=flight
## 1 the Brask's deck pictures (~130 MB of graphics memory) are not held while flying from the chair, come back on STAND UP,
##   go again a few seconds after sitting back down
## 2 the pixel size in the chair view: 3 px flying low and fast, 4 px only once she is high up
var main
var ok := 0
var bad := 0
func check(name: String, cond: bool, note := "") -> void:
	if cond: ok += 1
	else: bad += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("  " + note if note != "" else ""))
func secs(s: float) -> void:
	var n := int(s * 30.0)
	for i in n:
		main.flight.stick = Vector2(0.1, -1.0) if main.captain.mode == "seat" else Vector2.ZERO
		await process_frame
func _initialize() -> void:
	main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
	run()
func run() -> void:
	for i in 10:
		await process_frame
	await secs(6.0)
	var it = main.interior
	check("flying from the chair: deck pictures not held", not it._lazy_done, str(it._lazy.size()) + " waiting")
	check("low fast flight keeps 3 px", main.pixel.pix == 3, "pix %d, view %.0f m, tier %.0f m" % [main.pixel.pix, main.rig.camera.size, main.rig.tier_size()])
	main.captain.stand()
	await secs(3.0)
	check("STAND UP brings the deck pictures back", it._lazy_done)
	main.captain.sit()
	await secs(1.0)
	check("a quick sit keeps them a moment (no churn)", it._lazy_done)
	await secs(6.0)
	check("seated again: let go after a few seconds", not it._lazy_done and it.pictures_unloads >= 1, "unloads %d" % it.pictures_unloads)
	main.flight.core.y += 230.0       # lift her straight up (climbing takes minutes at test speed)
	await secs(4.0)
	check("high up: 4 px", main.pixel.pix == 4, "alt %.0f m, pix %d, tier %.0f m" % [main.flight.alt, main.pixel.pix, main.rig.tier_size()])
	print("crash_detail_test: %d ok, %d failed" % [ok, bad])
	quit(1 if bad else 0)
