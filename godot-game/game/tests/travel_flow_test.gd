extends SceneTree
## Travel goes through the empty scene and lands: godot --rendering-driver opengl3 --path . -s res://tests/travel_flow_test.gd --fixed-fps 30
var f := 0
var step := 0
var seen_wait := false
var ok := 0
var bad := 0
func check(name: String, cond: bool) -> void:
	if cond:
		ok += 1
	else:
		bad += 1
	print(("PASS  " if cond else "FAIL  ") + name)
func _initialize():
	change_scene_to_file("res://planet_game.tscn")
func _process(_d) -> bool:
	f += 1
	var cs = current_scene
	if cs != null and cs.name == "TravelWait":
		seen_wait = true
	if step == 0 and f == 40:
		var m = cs
		check("starts on the planet game", m is PlanetMain)
		m.travel_to(Vector2(150000, -90000))
		step = 1
		f = 0
	elif step == 1 and f == 90:
		check("went through the travelling scene", seen_wait)
		check("landed on the new ground", cs is PlanetMain and (cs as PlanetMain).place.anchor.distance_to(Vector2(150000, -90000)) < 20000.0)
		check("landed away from home: no Brask", cs is PlanetMain and not (cs as PlanetMain).ship.visible)
		print("travel_flow_test: %d ok, %d failed" % [ok, bad])
		quit(1 if bad > 0 else 0)
	return false
