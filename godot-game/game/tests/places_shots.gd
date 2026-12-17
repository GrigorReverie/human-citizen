extends SceneTree
## Stills: xvfb-run -s "-screen 0 393x852x24" godot --rendering-driver opengl3 --resolution 393x852 -s res://tests/places_shots.gd -- out=/tmp/pm
var main
var f := 0
var out := "/tmp/pm"
var camp := {}
var local := Vector2.ZERO


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "out":
			out = kv[1]
	var map := PlanetMap.new(7)
	for p in map.minor_places():
		if p["kind"] == "outpost" and p["size"] == "outpost" and camp.is_empty():
			camp = p
	PlanetMain.next_anchor = map.landing_near(camp["pos"] + Vector2(300, 0))
	main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)


func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, n])


func _process(_d: float) -> bool:
	f += 1
	var sy: GameSystems = main.systems
	var cap = main.captain
	if f == 60:
		local = camp["pos"] - main.place.anchor
		cap.global_position = Vector3(local.x + 70.0, main.place.height_at(local.x + 70.0, local.y) + 0.3, local.y)
	if f == 200:
		sy.scan_here()
	if f == 215 or f == 230:
		_shot("ripple%d" % f)
	if f == 260:
		sy.pack.add("chalk", 2)
		sy.drop_chalk()
		cap.global_position += Vector3(2.0, 0, 1.0)
	if f == 330:
		_shot("chalk")
	if f == 340:
		main.mobiglas.open("map")
	if f == 360:
		var app = main.mobiglas.apps["map"]
		app.set_range(1)
		app._toggle("radar")
		app._scan()
	if f == 420:
		_shot("map")
		var app = main.mobiglas.apps["map"]
		if not app.hits.is_empty():
			app.tap_spot(app.map.to_world(app.hits[0][0]))
	if f == 440:
		var app2 = main.mobiglas.apps["map"]
		app2.scan_note_t = -99.0
		app2._toggle("terr")
		_shot("map_terr")
	if f == 450:
		_shot("map_card")
		quit()
	return false
