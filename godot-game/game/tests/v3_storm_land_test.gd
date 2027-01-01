extends SceneTree
## Sandstorms out on the planet (01-01, Grigor: "There is a square after which the dust storm is generated ... it should
## make sense"): both passes read the whole land, sand flies over bare dry land only, and the game's jumps take it along.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_storm_land_test.gd
const DRY := ["desert", "dunes", "salt", "canyon"]
var main
var f := 0
var fails := 0


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "13", "fly": "0", "welcome": "0", "at": "-26300,-34700", "storm": "1", "stormt": "90"})
	root.add_child(main)


func _process(_d) -> bool:
	f += 1
	RenderingServer.render_loop_enabled = f < 6
	if f < 40:
		return false
	var st: V3Storm = main.storm
	for n in [st._tint, st._dust]:
		for k in ["hmap", "kmap"]:
			ok((n.material_override as ShaderMaterial).get_shader_parameter(k) == main.ground.mat.get_shader_parameter(k), "%s reads the land's %s" % [n.name, k])
	ok(st.on and st.here() > 0.9, "a storm in the red canyon (%.2f)" % st.here())
	var pl: Planet = main.ground.planet
	for l in PlanetRecipe.LANDS:
		if l["id"] == "home":
			continue
		var at := pl.here_of(pl.heart(l["id"]))
		var k := st.sandy(at.x, at.y)
		ok(k > 0.9 if l["id"] in DRY else k < 0.1, "%s: sand %.2f" % [l["name"], k])
	ok(st.sandy(100, -10) == 1.0 and st.sandy(1500, 0) == 0.0, "the first map as it was: Halden yes, its forest no")
	var rel: float = st.front - main.captain.global_position.z
	st.shift(Vector2(0, 65536.0))
	ok(is_equal_approx(st.front - 65536.0 - main.captain.global_position.z, rel), "a jump of the game's numbers takes the wall along")
	st.shift(Vector2(0, -65536.0))
	st._state(1.0)
	ok(absf(st.front - main.captain.global_position.z - rel) < 20.0, "and it goes on from there")
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
	return true
