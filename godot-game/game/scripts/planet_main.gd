class_name PlanetMain
extends "res://scripts/halden_main.gd"
## The generated 1,000 km planet map, playable (planet round 2, greybox). The same game scene as the Halden demo
## (Brask on its pad, captain, crew, camera, weather, cover, watchers, effects) on a 640 m window of the map
## (world/planet/planet_window.gd). MAP opens the chart: tap to mark a spot, TRAVEL lands you at the nearest
## dry, gentle ground by it (the window is rebuilt there and the scene restarts on the same map).
## Link options on top of halden_main's: seed=<n> (the map), mx=<km>,mz=<km> (start there, from the map centre).

static var map_seed := 7
static var next_anchor := Vector2.INF
static var waypoint := Vector2.INF       # a course set on the world map (map metres): the HUD arrow points at it; survives a travel reload
static var cleared_camps := {}           # raider camps (PlanetMap.place_key) whose raiders are all down; they do not come back
static var visited: Array = []           # map points landed at this session (revealed on the chart)

var map: PlanetMap
var far_land: FarLand
var folk: TownFolk
var chart_layer: CanvasLayer
var chart_view: Control
var _cave_off := true
var cave_at := Vector3.INF
var _cave_t := 0.0


func _remote() -> bool:
	return place != null and place.anchor.length() >= 50.0


func _build_ground() -> void:
	map = PlanetMap.new(int(_opts.get("seed", str(map_seed))))
	var a := next_anchor
	if a == Vector2.INF:
		a = Vector2.ZERO
		if _opts.has("mx"):
			a = map.landing_near(Vector2(float(_opts["mx"]), float(_opts.get("mz", "0"))) * 1000.0)
	next_anchor = Vector2.INF
	place = PlanetStream.new()
	place.name = "PlanetStream"
	place.main = self
	place.setup(map, a)
	add_child(place)
	place.build_ground()
	hf.min_top = place.top + 20.0
	visited.append(a)


func _build_props() -> void:
	place.build_props()
	foliage = place.foliage


func _add_cave() -> void:
	pass                                   # the cave is made when the first cave rock of the map is built (_tend_cave)


## one CavePlace serves the nearest built cave rock of the map (its baked seed laid behind that rock's mouth)
func _tend_cave() -> void:
	if captain.mode == "cave" or place.cave_lips.is_empty():
		return
	var c := captain.global_position
	var best: Dictionary = {}
	var bd := 1.0e9
	for e in place.cave_lips:
		var d := Vector2(c.x - e["lip"].x, c.z - e["lip"].z).length()
		if d < bd:
			bd = d
			best = e
	if best.is_empty() or bd > 250.0 or (cave and cave_at == best["lip"]):
		return
	if cave == null:
		cave = CavePlace.new()
		cave.name = "Cave"
		cave.main = self
		add_child(cave)
		cave.load_seed(best["id"], best["lip"])
		if fx:
			cave.hook_fx(fx)
	else:
		cave.forget()
		cave.load_seed(best["id"], best["lip"])
	cave_at = best["lip"]


func set_water_look(_k: int) -> void:
	pass


func go_to_pond() -> void:
	pass


func _ready() -> void:
	super._ready()
	place.focus = captain
	# weather that fits the land under him: no dust devils or sandstorms on snow, no blowing dust in forest
	weather.biome_fn = func() -> StringName: return place.biome_at(rig._focus.x, rig._focus.z)
	far_land = FarLand.new()
	far_land.name = "FarLand"
	add_child(far_land)
	far_land.setup(self, place)
	folk = TownFolk.new()
	folk.name = "TownFolk"
	folk.main = self
	folk.place = place
	add_child(folk)
	if fx:
		place.register_all_ground(fx)
	_build_chart_ui()


func _process(delta: float) -> void:
	super._process(delta)
	# far from the landing spot the numbers thin out: land fresh where he stands (the Brask follows him)
	_cave_t += delta
	if _cave_t > 1.0:
		_cave_t = 0.0
		_tend_cave()
	_alt_factors()
	_check_arrival()
	var c := captain.global_position
	if Vector2(c.x, c.z).length() > PlanetStream.HOP_M and next_anchor == Vector2.INF and not (sky != null and sky.flying):
		travel_to(place.anchor + Vector2(c.x, c.z))


func _build_chart_ui() -> void:
	chart_layer = CanvasLayer.new()
	chart_layer.layer = 60
	add_child(chart_layer)
	# the map opens from MENU > PLAY > OPEN THE WORLD MAP (no loose button on the screen)


## the course in local metres (x, z) for the HUD arrow, or INF
func waypoint_local() -> Vector2:
	return waypoint - place.anchor if waypoint != Vector2.INF else Vector2.INF


func set_waypoint(p: Vector2) -> void:
	waypoint = p
	if p != Vector2.INF:
		ui.toast("Course set. An arrow shows the way.")


func _check_arrival() -> void:
	if waypoint == Vector2.INF:
		return
	var f: Vector3 = rig._focus
	if (waypoint - place.anchor).distance_to(Vector2(f.x, f.z)) < 120.0:
		waypoint = Vector2.INF
		ui.toast("You have arrived.")


## where the player is now, in map metres (walking or flying)
func map_you() -> Vector2:
	var f: Vector3 = rig._focus
	return place.anchor + Vector2(f.x, f.z)


func _toggle_chart() -> void:
	if chart_view:
		chart_view.queue_free()
		chart_view = null
		return
	var v := PlanetChartView.new()
	v.map = map
	v.you = map_you()
	v.you_cb = map_you
	v.travel_cb = travel_to
	v.way_cb = set_waypoint
	v.waypoint = waypoint
	if waypoint != Vector2.INF:
		v.marker = waypoint
	v.close_cb = _toggle_chart
	v.visited = visited
	chart_view = v
	chart_layer.add_child(v)


## nearest landable ground of a biome to the captain (map metres), searched outward in rings up to 300 km; INF if none
func nearest_biome(b: StringName) -> Vector2:
	var c: Vector2 = place.anchor + Vector2(captain.global_position.x, captain.global_position.z)
	for ring in range(1, 61):
		var r := ring * 5000.0
		var n := mini(8 + ring * 2, 40)
		for k in n:
			var a := TAU * k / float(n) + ring * 0.37
			var q: Vector2 = c + Vector2(cos(a), sin(a)) * r
			if absf(q.x) > PlanetMap.HALF - 3000.0 or absf(q.y) > PlanetMap.HALF - 3000.0:
				continue
			if map.biome(q.x, q.y) == b:
				var l := map.landing_near(q)
				if map.biome(l.x, l.y) == b:
					return l
	return Vector2.INF


## the `n` nearest map places of a kind ("town" or "cave"), nearest first: [{name, pos, km}]
func nearest_places(kind: String, n: int) -> Array:
	var c: Vector2 = place.anchor + Vector2(captain.global_position.x, captain.global_position.z)
	var out: Array = []
	for p in map.places_of(kind):
		if not PlanetMap.shown(p):
			continue
		out.append({"name": p["name"], "pos": p["pos"], "km": (p["pos"] as Vector2).distance_to(c) / 1000.0})
	out.sort_custom(func(a, b): return a["km"] < b["km"])
	return out.slice(0, n)


## land at the dry spot nearest `p` (map metres) on the same map: rebuild the window and restart the scene
func travel_to(p: Vector2) -> void:
	next_anchor = map.landing_near(p)
	map_seed = map.seed_value
	TravelWait.target = scene_file_path if scene_file_path != "" else "res://planet_game.tscn"
	get_tree().change_scene_to_file.call_deferred("res://travel_wait.tscn")


## altitude drives both the ground detail (the stream drops plants, then fine ground, then coarse ground as she climbs) and
## the ground speed (Grigor 12-15: faster high up, slower low; the same factor as the detail it no longer has to draw)
func _alt_factors() -> void:
	for c in [flight.core, t20.core]:
		if c != null:
			c.speed_k = 1.0
	var fc: FlightCore = sky._core() if sky != null else null
	var a := 0.0
	if fc != null:
		a = maxf(fc.y - ground_height(fc.pos.x, fc.pos.y), 0.0)
		var t := clampf(log(maxf(a, 150.0) / 150.0) / log(40000.0 / 150.0), 0.0, 1.0)
		fc.speed_k = pow(150.0, t)
	place.alt = a
