extends "res://scripts/halden_main.gd"
## Tarrow Vale, the cold mountain forest (forest round 1, greybox, 2026-12-14): the same game scene as the Halden demo
## (Brask on its pad, captain, crew, camera, weather, cover, watchers, effects, the TEST panel), with the ground,
## the stand-in forest and the water of places/forest/forest.gd. Cold air: the temperature falls with height (about
## 6.5 C per 1000 m on Tessaly, made steeper here so the walk to the snow feels it), breath shows in the cold, snow
## lies above the snow line and deepens to the waist.
## Link options on top of halden_main's: go=ford|pool|lake|forest|treeline|snow (start there), thin=1 (canopy
## thin-out round the captain instead of the ghost only)

const ForestUI := preload("res://scripts/forest_ui.gd")
const FLOOR_TEMP := 7.0            # C at the river on a clear day
const LAPSE := 0.075               # C lost per metre of height (greybox: steep, so the snow line is near 0 C)

var thin_canopy := false


func _build_ground() -> void:
	place = ForestValley.new()
	place.name = "TarrowVale"
	place.main = self
	add_child(place)
	place.build_ground()
	hf.min_top = ForestValley.TOP


func _build_props() -> void:
	place.build_props()
	foliage = place.foliage
	# the ground height for the shadows (open ground reads them): the mesh heights themselves
	var img := Image.create(ForestValley.N, ForestValley.N, false, Image.FORMAT_RF)
	for j in ForestValley.N:
		for i in ForestValley.N:
			img.set_pixel(i, j, Color(place.hm[j * ForestValley.N + i], 0, 0))
	var st := ForestValley.STEP
	RenderingServer.global_shader_parameter_set("hf_ground", ImageTexture.create_from_image(img))
	RenderingServer.global_shader_parameter_set("hf_ground_rect", Vector4(ForestValley.X0 - st * 0.5, ForestValley.Z0 - st * 0.5, ForestValley.SIZE + st, 1.0))


func _ready() -> void:
	super._ready()
	ui.queue_free()
	ui = ForestUI.new()
	ui.main = self
	add_child(ui)
	if hud:
		hud.ui = ui
	# weather of a wet mountain valley: rain and fog often, no sandstorms or dust devils, no dust in a gale
	weather.live_weight = {"clear": 3.0, "breeze": 3.0, "gale": 1.0, "rain": 3.0, "storm": 1.0, "sandstorm": 0.0, "devils": 0.0, "fog": 3.0}
	weather.dust_k = 0.0
	if fx:
		fx.set_world(&"tessaly", {"temp": FLOOR_TEMP})     # the valley region of Tessaly's cold wet belt
		fx.snow_depth_fn = place.snow_depth
		fx.register_ground(place.terrain_mat)
	# the two watchers: a ranger walking the far bank, a trapper by the lake beach
	var beats := [[Vector2(-30, 128), Vector2(70, 132)], [Vector2(-215, 58), Vector2(-172, 60)]]
	var titles := ["Ranger", "Trapper"]
	for i in mini(watchers.size(), 2):
		var w: Watcher = watchers[i]
		w.title = titles[i]
		var b := []
		for q: Vector2 in beats[i]:
			var p := ForestValley.xz(q.y, q.x)
			b.append(Vector3(p.x, place.height_at(p.x, p.y), p.y))
		w.beat = b
		w.global_position = b[0]
	if not _opts.has("at"):
		go_to(_opts.get("go", "start"))
	if _opts.has("thin"):
		set_thin(_opts["thin"] != "0")
	rig.snap()
	_hf_follow()


## TEST buttons and link option go=: put the captain at a named spot facing up-screen
func go_to(name: String) -> void:
	var sp: Dictionary = place.spot(name)
	var p: Vector2 = sp["p"]
	captain.place_world(Vector3(p.x, place.height_at(p.x, p.y) + 0.05, p.y))
	captain.facing = sp["face"]
	rig.snap()


func go_to_pond() -> void:
	go_to("lake")


func set_water_look(k: int) -> void:
	water_look = k
	for b in place.waters.bodies:
		b.set_palette(k)


func set_thin(on: bool) -> void:
	thin_canopy = on
	place.tree_mat.set_shader_parameter("thin", 1.0 if on else 0.0)


## air temperature at a height (C): the valley floor, colder with height, colder in rain, wind and at night
func temp_at(y: float) -> float:
	var t := FLOOR_TEMP - LAPSE * maxf(y, 0.0)
	if weather:
		t -= 3.0 * weather.cur["rain"] + 0.12 * weather.wind_now
	return t - 6.0 * night


func _process(delta: float) -> void:
	super._process(delta)
	if fx and weather:
		# halden_main sets a desert 24 C; here the air cools with height (breath fog, frost holding prints)
		var tc := temp_at(captain.global_position.y)
		weather.rain_draw = move_toward(weather.rain_draw, 0.0 if tc < 0.5 else 1.0, delta * 0.5)
		var on_snow: bool = place.mask_at(captain.global_position.x, captain.global_position.z).b > 0.5
		fx.set_weather({"rain": weather.cur["rain"] * (0.0 if tc < 0.5 else 1.0), "snow": weather.cur["rain"] if tc < 0.5 or on_snow else 0.0,
			"wind": weather.wind_dir * weather.wind_now, "temp": tc})



## the shared TESTS panel: what Grigor should try in this round (key changes each round so old answers don't carry over)
func test_checks() -> Dictionary:
	return {"key": "forest-r1", "title": "Tarrow Vale · round 1", "items": [
		["Pad, ring and ranger hut sit right; the Brask fits", "start"],
		["River reads as a river; the ford is knee deep and you wade", "ford"],
		["Swimming in the pool below the log jam", "pool"],
		["Swimming in the lake; walking out up the shelf", "lake"],
		["Lake and river join with no seam", "outlet"],
		["Walking among firs: the ghost shows only when a tree hides you, and it is faint enough", "forest"],
		["Steep ground and granite ledges; the treeline thins out", "treeline"],
		["Deep snow: sinking, tracks, no ghost on open snow", "snow"],
		["Steep slopes: climb, slip, fall and slide (set Rain for wet)", "steep"],
		["Very steep rock: you lose your grip and slide", "cliff"],
		["Snow falls up high when it rains (set weather to Rain), rain below", "snow"],
		["Hiding: kneel or crawl in young firs and ferns; bushes shake", "forest"],
		["Ranger and Trapper notice you in the open, not in cover", "start"],
		["Weather: fog, gale, storm look right in a forest (no sandstorms)", ""],
		["No tall trees hide the water or you when wading", "ford"],
		["Colours: trees, rock, alpine grass, snow", "treeline"],
		["Frame rate feels OK on the phone", "start"],
	]}


func test_go(name: String) -> void:
	go_to(name)
