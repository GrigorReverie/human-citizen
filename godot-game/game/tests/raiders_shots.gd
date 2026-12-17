extends SceneTree
## Stills: xvfb-run ... --resolution 393x852 -s res://tests/raiders_shots.gd -- out=/tmp/rd
var main
var f := 0
var out := "/tmp/rd"
var camp := {}
var local := Vector2.ZERO
var _idle_at := -1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "out":
			out = kv[1]
	var map := PlanetMap.new(7)
	for p in map.minor_places():
		if p.get("hostile", false) and camp.is_empty():
			camp = p
	PlanetMain.next_anchor = map.landing_near(camp["pos"] + Vector2(-400, 0))
	main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)


func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, n])


func _process(_d: float) -> bool:
	f += 1
	var sy: GameSystems = main.systems
	var cap = main.captain
	if f == 40:
		local = camp["pos"] - main.place.anchor
		sy.world.scan("life", Vector2(cap.global_position.x, cap.global_position.z), Vector2.ZERO, 6.0)
		cap.global_position = Vector3(local.x + 4.0, main.place.height_at(local.x + 4.0, local.y + 34.0) + 0.3, local.y + 34.0)
		cap.facing = Vector2(0, -1)
	if f > 100 and _idle_at < 0 and main.place.idle():
		_idle_at = f
	if _idle_at > 0 and f == _idle_at + 120:
		_shot("camp")
		quit()
	if f > 3000:
		quit()
	if f == 99999:
		var app = main.mobiglas.apps["map"]
		app.set_range(1)
		app.show_radar = true
	if f == 99998:
		var app = main.mobiglas.apps["map"]
		if not app.hits.is_empty():
			for h in app.hits:
				if h[1].get("hostile", false):
					app.tap_spot(app.map.to_world(h[0]))
	if f == 99997:
		_shot("map")
		var app = main.mobiglas.apps["map"]
		app.set_range(2)
	if f == 99996:
		_shot("sector")
		quit()
	return false
