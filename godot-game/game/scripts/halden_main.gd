extends "res://scripts/main.gd"
## Halden Flats demo: the same game scene as main.gd (Brask on its pad, captain, camera, test panel), with the
## ground and props replaced by the Halden place, plus weather, swaying plants, bush cover and two watchers.
## The playable slice plugs the same parts in: HaldenFlats (build_ground / build_props / height_at), Weather,
## Foliage.add_mover(captain), Cover.evaluate().
## Link options on top of main.gd's: wx=storm (clear, breeze, gale, rain, storm, sandstorm, devils, fog),
## wxlive=1, windfrom=deg, stance=0..2, at=x,z

const HaldenUI := preload("res://scripts/halden_ui.gd")
const HF_EXTENT := 144.0

var place                     # the place: HaldenFlats here, ForestValley in forest_main (same shape)
var weather: Weather
var foliage: Foliage
var cover: Cover
var watchers: Array = []
var combat: Combat
var specialty: Specialty
var cover_now := {}
var _hf_c := Vector2(1e9, 0)
var _stance_btn: Button
var _cover_bar: ColorRect
var _hud: CanvasLayer
var t20: T20Ship
var pixel: PixelLook          # pixel art look over the whole game (2026-12-17)
var black_box: BlackBox        # crash monitor: says what ended the last session and when (2026-12-17)
var still_lights: StillLights  # speed round 1: pad lamps, town lamps and camp fires light the ground at night (per art pixel)
var quality: QualityGovernor   # performance round B: steps detail down and up by itself to hold about 30 fps
var far_sleep: FarSleep       # performance round A: parked things too small to see are not drawn
var systems: GameSystems          # logic ported from the old game (systems/): ship life, day cycle, jobs, repair...
const T20_SPOT := Vector2(30.0, 22.0)
var t20_spot := T20_SPOT           # where the T-20 stands: Halden's spot, or the middle of the pad a landing came down on
var cave: CavePlace              # the generated cave behind the cave rock (places/cave); link cave=<seed>, start=cave


func _build_ground() -> void:
	place = HaldenFlats.new()
	place.name = "HaldenFlats"
	place.main = self
	add_child(place)
	place.build_ground()


func _build_props() -> void:
	place.build_props()
	foliage = place.foliage
	# the ground height for the still shadows (open ground is the surface that reads them)
	var img := Image.create(HaldenFlats.N, HaldenFlats.N, false, Image.FORMAT_RF)
	var step := HaldenFlats.SIZE / float(HaldenFlats.N - 1)
	for j in HaldenFlats.N:
		for i in HaldenFlats.N:
			img.set_pixel(i, j, Color(place.height_at(-HaldenFlats.SIZE * 0.5 + i * step, -HaldenFlats.SIZE * 0.5 + j * step), 0, 0))
	RenderingServer.global_shader_parameter_set("hf_ground", ImageTexture.create_from_image(img))
	RenderingServer.global_shader_parameter_set("hf_ground_rect", Vector4(-HaldenFlats.SIZE * 0.5 - step * 0.5, -HaldenFlats.SIZE * 0.5 - step * 0.5, HaldenFlats.SIZE + step, 1.0))


func ground_height(x: float, z: float) -> float:
	return place.height_at(x, z)


func _set_sun(el: float, theta: float) -> void:
	super._set_sun(el, theta)
	# the weather owns the final light colours: hand it the clear-day values (same numbers as main.gd)
	var low := 1.0 - smoothstep(15.0, 55.0, _sun_el)
	var b := [Color(1.0, 0.93, 0.8).lerp(Color(1.0, 0.72, 0.5), low * 0.8) * (0.8 - low * 0.1),
		Color(0.56, 0.6, 0.72).lerp(Color(0.48, 0.5, 0.68), low), Color(0.42, 0.38, 0.56), Color(0.5, 0.41, 0.33)]
	set_meta("base_light", b)
	if weather:
		weather.base_sun = b[0]
		weather.base_sky = b[1]
		weather.base_shade = b[2]
		weather.base_bounce = b[3]


func _ready() -> void:
	super._ready()
	# swap the test panel for the Halden one, then add the new systems
	ui.queue_free()
	ui = HaldenUI.new()
	ui.main = self
	add_child(ui)
	if hud:
		hud.ui = ui          # the slice's HUD lays the MENU button out: point it at the Halden panel
		hud.style_menu_button.call_deferred()
	weather = Weather.new()
	weather.name = "Weather"
	weather.main = self
	weather.foliage = foliage
	weather.height_at = place.height_at
	add_child(weather)
	weather.attach(rig.camera)
	var b: Array = get_meta("base_light")
	weather.base_sun = b[0]
	weather.base_sky = b[1]
	weather.base_shade = b[2]
	weather.base_bounce = b[3]
	# footprints and dust: Halden's own ground types and heights, and the live wind
	if fx:
		fx.surface_fn = place.surface_at
		fx.ground_fn = place.ground_y
		if place.has_method("ground_colour"):
			fx.ground_col_fn = place.ground_colour   # dust takes the colour of the ground it comes off
		if place.has_method("snow_depth"):
			fx.snow_depth_fn = place.snow_depth      # the planet's drifts (waist deep at most); Halden has no snow
		place.waters.hook_fx(fx)
	cover = Cover.new()
	cover.foliage = foliage
	cover.weather = weather
	cover.water_fn = place.waters.depth_over
	foliage.add_mover(captain)
	place.waters.add_mover(captain)
	foliage.camera = rig.camera
	foliage.focus = captain
	if not _remote():
		_add_watcher("Surveyor", [Vector3(-74, 0, 86), Vector3(-44, 0, 78)])
	combat = Combat.new()
	combat.main = self
	combat.name = "Combat"
	add_child(combat)
	specialty = Specialty.new()
	specialty.main = self
	specialty.name = "Specialty"
	add_child(specialty)
	if not _remote():
		_add_watcher("Pad hand", [Vector3(57, 0, -12), Vector3(57, 0, 22)])
	if not InputMap.has_action("stance"):
		InputMap.add_action("stance")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_C
		InputMap.action_add_event("stance", ev)
	_build_hud()
	_add_t20()
	_add_systems()
	sky = SkyClouds.new(); sky.name = "SkyClouds"; add_child(sky); sky.setup(self)   # the climb lab's clouds, far land, globe
	var cap := FrameCap.new()
	cap.name = "FrameCap"
	add_child(cap)
	cap.setup(str(_opts.get("fps", "")), phone, self, str(_opts.get("idle", "")))      # quick win 1: phones draw at most 30 frames a second
	quality = QualityGovernor.new()
	quality.name = "Quality"
	add_child(quality)
	quality.setup(self, _opts.get("q", "auto"))
	still_lights = StillLights.new()
	still_lights.name = "StillLights"
	add_child(still_lights)
	still_lights.setup(self, _opts)
	black_box = BlackBox.new()
	black_box.name = "BlackBox"
	add_child(black_box)
	black_box.setup(self, _opts)
	pixel = PixelLook.new()
	pixel.name = "Pixel"
	add_child(pixel)
	pixel.setup(self, _opts)
	far_sleep = FarSleep.new()
	far_sleep.name = "FarSleep"
	far_sleep.cam = rig.camera
	far_sleep.focus = captain
	add_child(far_sleep)
	far_sleep.watch(t20, 15.0)
	far_sleep.watch(ship, 58.0)
	for c in people.crew:
		far_sleep.watch(c, 3.0)
	for n in get_children():           # the pad's lamp posts and watchers: a few pixels from high up, so they sleep too (106 draws at 8 km)
		if n is MeshInstance3D and String(n.name).begins_with("@MeshInstance3D@"):
			var sz: Vector3 = (n as MeshInstance3D).get_aabb().size
			far_sleep.watch(n, maxf(maxf(sz.x, sz.y), sz.z))
		elif n is Node3D and n.get_script() != null and String(n.get_script().resource_path).ends_with("watcher.gd"):
			far_sleep.watch(n, 3.0)
	if _opts.get("park", "") == "1" or _remote():   # Brask shows by default again (Grigor 12-15 15:49Z); park=1 hides her
		_park_brask()
	if _remote():                       # travel takes only the captain, the T-20 and the crew (Grigor 12-16): no pad people
		people.drop_pad()
	if place.get("cave_lip") != null:
		_add_cave()
	if _remote() and not _opts.has("at"):
		captain.global_position = Vector3(t20_spot.x - 6.0, place.height_at(t20_spot.x - 6.0, t20_spot.y + 11.0) + 0.05, t20_spot.y + 11.0)
		captain.rotation.y = PI
	elif not _opts.has("at"):
		captain.global_position = Vector3(-24.0, 0.05, 50.0)
		captain.rotation.y = PI
	else:
		captain.global_position.y = place.height_at(captain.global_position.x, captain.global_position.z) + 0.05
	if _opts.has("wx"):
		weather.snap(_opts["wx"])
	set_grade(int(_opts.get("grade", "2")))
	set_fx_style(int(_opts.get("paint", "2")))
	set_water_look(int(_opts.get("water", "0")))
	if _opts.has("pond"):
		go_to_pond()
	if _opts.get("ship", "") == "t20":       # link option: start at the T-20's crew door
		go_to_t20()
	# the start cover: up until the ground round him is built (test scripts skip it unless settle=1)
	var in_test: bool = get_tree().get_script() != null
	if _opts.get("settle", "0" if in_test else "1") != "0":
		settle = SettleCover.new()
		settle.name = "SettleCover"
		add_child(settle)
		settle.setup(self, "LANDING" if place != null and place.get("anchor") != null and place.anchor.length() >= 50.0 else "GETTING READY")
	if _opts.has("wxfront"):
		weather.front = Vector2(rig._focus.x, rig._focus.z).dot(weather.wind_dir) + float(_opts["wxfront"])
	if _opts.has("devil"):          # stills: put a dust devil at x,z
		var dz: PackedStringArray = _opts["devil"].split(",")
		weather._devils[0]["pos"] = Vector3(float(dz[0]), 0, float(dz[1]))
		weather._devils[0]["born"] = true
		weather._devils[0]["node"].material_override.set_shader_parameter("strength", 1.0)
	if _opts.get("start", "") == "cave" or _opts.has("incave"):
		go_to_cave(true)
	# the weather changes by itself unless a still picks one (wx=) or wxlive=0 turns it off
	if _opts.get("wxlive", "1") != "0" and not _opts.has("wx"):
		weather.set_live(true)
	if _opts.has("windfrom"):
		weather.set_wind_from(float(_opts["windfrom"]))
	if _opts.has("stance"):
		captain.stance = clampi(int(_opts["stance"]), 0, 2)
	if _opts.has("tab"):
		ui.tab = _opts["tab"]
		ui._build_tabs()
		ui.show_panel(true)
	rig.snap()
	_hf_follow()


## colour grade (look test): 0 = as before (distance fog from the 400 m camera greys everything ~30%),
## 1 = no camera fog, 2 = no camera fog + more vibrance and contrast
var grade := 2
## effects look for the whole game (shader global fx_style): 0 old soft blobs, 1 brush strokes, 2 flat + thin line
var fx_style := 2


## pond water look (his call; team pick 0): 0 seep green, 1 clear teal, 2 silty brown-green
var water_look := 0


func set_water_look(k: int) -> void:
	water_look = k
	place.pond.set_palette(k)


## TEST button: the captain to the beach on the far bank of the pond, facing the water
func go_to_pond() -> void:
	var pd: HaldenPond = place.pond
	var b := pd.c + pd.u * 1.2 + pd.v * (-pd.B - 2.4)
	captain.place_world(Vector3(b.x, place.height_at(b.x, b.y) + 0.05, b.y))
	captain.facing = pd.v
	rig.snap()


func set_fx_style(k: int) -> void:
	fx_style = k
	RenderingServer.global_shader_parameter_set("fx_style", float(k))


func set_grade(g: int) -> void:
	grade = g
	var env: Environment = get_node("WorldEnvironment").environment if has_node("WorldEnvironment") else null
	if env == null:
		for c in get_children():
			if c is WorldEnvironment:
				env = c.environment
	env.fog_enabled = g == 0
	env.adjustment_enabled = g >= 2
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.04
	env.adjustment_brightness = 1.0


## hostiles only ever see the captain on foot: never from the air, never while he is aboard or in a chair (Grigor 12-17)
func hostile_can_see_captain() -> bool:
	if captain.mode != "world":
		return false
	return not (sky != null and sky.flying)


func _add_watcher(title: String, beat: Array, hostile := false) -> Watcher:
	var w := Watcher.new()
	w.hostile = hostile
	w.main = self
	w.cover = cover
	w.title = title
	for i in beat.size():
		beat[i].y = place.height_at(beat[i].x, beat[i].z)
	w.beat = beat
	add_child(w)
	foliage.add_mover(w)
	place.waters.add_mover(w)
	watchers.append(w)
	hands.append(w)
	return w


## one small stance button, bottom right; the bar under it fills as the captain gets harder to see
func _build_hud() -> void:
	_hud = CanvasLayer.new()
	add_child(_hud)
	_stance_btn = ui._button("STAND", false)
	_stance_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_stance_btn.custom_minimum_size = Vector2(104, 40)
	_stance_btn.position = Vector2(-120, -64)
	_stance_btn.pressed.connect(cycle_stance)
	_hud.add_child(_stance_btn)
	var back := ColorRect.new()
	back.visible = false
	back.color = Color(0.07, 0.07, 0.08, 0.7)
	back.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	back.position = Vector2(-120, -20)
	back.size = Vector2(104, 4)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(back)
	_cover_bar = ColorRect.new()
	_cover_bar.color = Color("e0a43a")
	_cover_bar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_cover_bar.position = Vector2(-120, -20)
	_cover_bar.size = Vector2(0, 4)
	_cover_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_cover_bar)


## the T-20 parked at the pad edge, clear of the Brask (5 m off her engine pod) and in front of her from the camera, door and window to the camera
func _add_t20() -> void:
	t20 = T20Ship.new()
	t20.name = "T20"
	t20.main = self
	add_child(t20)
	if _remote() and place.has_method("landing_pad"):
		t20_spot = place.landing_pad()          # teleport / travel: she stands in the middle of the pad
	t20.park_at(t20_spot, 0.0)
	if ship_shadow:
		ship_shadow.watch(t20)
	nav.block_rect(Rect2(t20_spot.x - T20Ship.HALF.x - 0.6, t20_spot.y - T20Ship.HALF.z - 0.6, T20Ship.HALF.x * 2.0 + 1.2, T20Ship.HALF.z * 2.0 + 1.2))


## true away from Halden (a planet landing): the pad, its people and the Brask stay behind
func _remote() -> bool:
	return false


## the Brask is parked for now (Grigor 12-15): out of the previews, the crew stand around the T-20 so they can be tasked or told to board
var _brask_home := Vector3.ZERO
var _crew_home := []
var brask_parked := false
var sky: SkyClouds


func _add_systems() -> void:
	systems = GameSystems.new()
	add_child(systems)
	systems.setup(self)


func _park_brask() -> void:
	brask_parked = true
	_brask_home = ship.global_position
	_crew_home.clear()
	for c in people.crew:
		_crew_home.append({"station": c.station, "spots": c.spots.duplicate(true)})
	ship.visible = false
	ship.global_position = Vector3(-600.0, -300.0, -600.0)
	var base := t20_spot
	var spots := [Vector2(-3.0, 6.5), Vector2(-1.0, 7.5), Vector2(1.5, 7.0), Vector2(3.5, 6.2), Vector2(-5.5, 6.0), Vector2(6.0, 5.5), Vector2(-7.5, 5.0)]
	var acts := ["checking the pod mounts", "reading the pad weather", "on a coffee break", "waiting by the crew door", "looking over the ramp", "stretching", "watching the horizon"]
	for i in people.crew.size():
		var c: Person = people.crew[i]
		var w: Vector2 = base + spots[i % spots.size()]
		c.station = {"m": "world", "p": w}
		c.spots.clear()
		c.spots.append({"m": "world", "p": w, "act": acts[i % acts.size()]})
		c.spots.append({"m": "world", "p": w + Vector2(1.5, 1.0), "act": acts[(i + 3) % acts.size()]})
		c.place("world", w)
		c.at_spot = 0
		c.act = acts[i % acts.size()]


## the generated cave: a baked seed laid behind the cave rock's mouth (default Emberseam: every kind of move)
func _add_cave() -> void:
	if not ("cave_lip" in place):          # places without a cave rock (Tarrow Vale) skip it
		return
	cave = CavePlace.new()
	cave.name = "Cave"
	cave.main = self
	add_child(cave)
	cave.load_seed(_opts.get("cave", "deep_3"), _cave_lip())
	if fx:
		cave.hook_fx(fx)


## MENU > PLAY: another baked cave behind the same mouth (he is put back outside it if he was in)
func set_cave_seed(id: String) -> void:
	if captain.mode == "cave":
		captain.leave_cave()
	cave.forget()
	cave.load_seed(id, _cave_lip())


## MENU > PLAY: the captain in front of the cave rock's mouth, facing in (inside = just past the rock face)
func go_to_cave(inside := false) -> void:
	if captain.mode == "cave":
		captain.leave_cave()
	if captain.mode != "world":
		captain.place_world(Vector3.ZERO)
	if inside:
		cave.start_inside(captain)
	else:
		var p: Vector3 = _cave_lip() - Vector3(HaldenFlats.UP.x, 0, HaldenFlats.UP.y) * 6.0
		captain.place_world(Vector3(p.x, place.height_at(p.x, p.z) + 0.05, p.z))
		captain.facing = HaldenFlats.UP
	rig.snap()




## test checklist "Go there" spots for the cave (all in Deepvault, the seed with every move):
## cave_mouth, cave_inside, cave_climb, cave_haul, cave_gap, cave_ladder, cave_pitch (rope), cave_squeeze, cave_crawl, cave_knee
func go_to_cave_spot(spot: String) -> bool:
	if spot == "cave_mouth":
		go_to_cave(false)
		return true
	# water spots live in Quietkeep (a swimming pool in its heart room, a flooded passage to swim); the rest in Deepvault
	var want := "small_14" if spot in ["cave_pool", "cave_wade", "cave_swim", "cave_flood"] else ("deep_15" if spot == "cave_wadeflood" else "deep_6")
	if spot == "cave_wadeflood":
		spot = "cave_flood"
	if cave.seed_id != want:
		set_cave_seed(want)
	if spot == "cave_inside":
		go_to_cave(true)
		return true
	if captain.mode == "cave":
		captain.leave_cave()
	if captain.mode != "world":
		captain.place_world(Vector3.ZERO)
	return cave.start_at(captain, spot.trim_prefix("cave_"))


## MENU > PLAY: the captain to the T-20's crew door
func go_to_t20() -> void:
	if t20.flying:
		return
	if captain.mode != "world":
		captain.place_world(Vector3.ZERO)
	captain.place_world(t20.door_world() + Vector3(0, 0, 0.6))
	captain.facing = Vector2(0, -1)
	rig.snap()


## the Brask comes back for whoever wants to play her: ship home, crew at their posts again (T-20 stays the default)
func show_brask() -> void:
	if not brask_parked:
		return
	brask_parked = false
	ship.global_position = _brask_home
	ship.visible = true
	for i in people.crew.size():
		var c: Person = people.crew[i]
		c.station = _crew_home[i]["station"]
		c.spots = _crew_home[i]["spots"]
		c.place("ship", Interior.spot(People.CREW[i]["post"]))
		c.at_spot = 0
		c.act = People.CREW[i]["acts"][0]


## MENU > PLAY: back to the Brask's ramp foot
func go_to_brask() -> void:
	if t20.flying:
		return
	show_brask()
	var w: Vector3 = ship.global_transform * Vector3(Interior.FOOT_X - 3.0, 0, 0)
	captain.place_world(Vector3(w.x, place.height_at(w.x, w.z) + 0.05, w.z))
	rig.snap()


## MENU > TESTS (shared panel, ui/test_checks.gd): what to try on this test link, with Go there spots
func test_checks() -> Dictionary:
	if _opts.get("checks", "") == "cave":
		return cave_checks()
	return _all_checks()


## the cave test link (index args checks=cave): Grigor's 14:13Z cave notes + water in caves (14:14Z), round 3
func cave_checks() -> Dictionary:
	return {"key": "cave-r3", "title": "Caves · light, rope ladder, water", "items": [
		["Light: only the cave and his flashlight; no glow round his body", "cave_inside"],
		["The rope ladder looks hand-made and always draws under him; he climbs it hand over hand", "cave_ladder"],
		["Rig the rope: rope and bolt hanger look real and don't glow", "cave_pitch"],
		["Walk into a wall: he stops (crawls only under a real low roof)", "cave_crawl"],
		["A pool in a low chamber: dark, clear, the rock shows through the shallows", "cave_pool"],
		["Walk in: he wades and slows; the water hides his legs and shows them faintly", "cave_wade"],
		["Deeper: he swims with his head out, a ring off each stroke, a wake behind", "cave_swim"],
		["Stop while swimming: he treads water", "cave_swim"],
		["Walk out up the shallow edge; his clothes stay wet and dry slowly", "cave_wade"],
		["A flooded passage you swim through to the far side", "cave_flood"],
		["A flooded passage you wade through (Echovault)", "cave_wadeflood"],
		["His lamp glints on the water; the pale wet line at the shore reads", "cave_pool"],
		["Overall: water in caves feels real and fits the look", "cave_pool"],
	]}


func _all_checks() -> Dictionary:
	# all updates together (merge thread 2026-12-15): interface round 3 checks, then the cave checks
	return {"key": "all-updates-11", "title": "All updates together", "items": [
		["MODES: tap the footprints button, bottom left: Action mode. A move stick on the left, a look stick on the right, view cones on, and a bar along the bottom (STANCE, ITEMS, ORDERS, PACK, MAP). Tap it again for Chill (tap to move)", ""],
		["ACTION: tap STANCE, ITEMS or ORDERS: a row opens above the bar. FOLLOW, HOLD, ATTACK, RETREAT order the whole squad. Taps on the world do nothing in Action", ""],
		["TAC: the squad tags (ALL, A, B and each face) show only while TAC is on; beside TAC four team buttons: MODE, HOLD or FOLLOW, FORM, FIRE (MODE includes you). Tap a tag again to let them go; hold one for its list", ""],
		["One mobiGlas icon, top left (a small device, no character head, no thin line at the bottom): tap it, the half sheet opens", "pad"],
		["COURSE ARROW: MENU > PLAY > OPEN THE WORLD MAP, tap a place, FLY THERE: an amber arrow with the distance slides round the screen edge; it turns into a ring when the spot is on screen", ""],
		["INVENTORY: hold the captain > BAG (or tap a locker, boxes or supplies icon in the T-20): the box on top, you below, tap an item twice to move it", ""],
		["INVENTORY: items that have a library picture (med kit, multitool, patch kit, water pouch, torch, scanner pad, filter, power cable, canister, beacon, crate) show it instead of a line icon; the rest keep line icons", ""],
		["The world map is no longer a loose button: MENU > PLAY > OPEN THE WORLD MAP", ""],
		["Every MENU tab fits the phone: nothing cut off on the right, buttons fold to two columns", ""],
		["MENU > WEATHER lists 17 kinds incl. Snow, Blizzard, Hot sun, Cold clear, Drizzle, Downpour, Mist, Overcast, Blowing dust", ""],
		["The mobiGlas half sheet opens as a half sheet; you still see the captain above it", ""],
		["Swipe up from the bottom also opens it; tap above it or drag the tabs down to close", ""],
		["5 tabs only (You, Comms, Map, Jobs, Ship), one screen each, no menus inside", ""],
		["YOU: bars, needs, stance, drink and rest all on one screen", ""],
		["COMMS: tap any crew face (squad or not): radio talk, report, COME TO ME", "far"],
		["MAP: pan and pinch, tap seen ground for a pin, WALK THERE walks him", ""],
		["SHIP: hull and crew; tapping a crew row opens Comms on them", ""],
		["Turn the phone sideways: the sheet takes the right half", ""],
		["With a squad: TAC (by the squad faces) switches the tactical view on and off; the controls stay exactly as in the normal view", "far"],
		["TAC on: thin view cones show for you, the squad, watchers and hostiles; the view pulls back a little only if the squad is far", "far"],
		["TAC on: each member you sent somewhere shows a small ring with their letter at their assigned place", "far"],
		["Send the squad to spots (select, tap or hold-drag a formation), then walk: they keep the same places round you and follow, with TAC on or off", "far"],
		["Their stance, fire rule and what they do on arrival (guard, scan) stay after you leave TAC; HOLD or COME BACK drops the place", "far"],
		["You can still walk yourself (stick or tap) with TAC on", "far"],
		["Footprints, dust, wading rings, drips and breath also come from the crew, the Surveyor and other people, like yours", "far"],
		["Status button (bottom right) pops out Relaxed, Sneak, Combat and two small arrows (stand taller / lower); the squad copies the mode", "far"],
		["Sneak or Combat: you kneel, and thin view outlines show for you, the squad and watchers, fading with distance", "pad"],
		["Kneel-walk and crawl are about 60% faster than before", "pad"],
		["Crew demo controls: tap a squad face (or ALL / A / B) to select, tap a spot to send them, the selection clears", "far"],
		["Select crew, hold a spot and drag: the spot, facing and line are drawn and the ORDER panel comes up; nothing moves until GO", "far"],
		["ORDER panel: Hold / Guard / Look / Scan / Hunt (More: Watch, Cover, Ship), plus Stance, Formation, Fire rule, Careful; they do it on arrival", "far"],
		["Tap anywhere else cancels a staged order; tap a selected face twice, or a team chip twice, for the order menu", "far"],
		["With crew selected: tap another person for orders between you two, tap a hostile to pin it", "far"],
		["Hold the ground: PLACE HOSTILE / CLEAR HOSTILES / HOSTILES FIRE (on or off); a hostile that notices shoots, your squad shoots back by its fire rule", "far"],
		["In Combat, hold a squad face: HOLD FIRE, RETURN FIRE, FIRE AT WILL, TAKE COVER, OVERWATCH", "far"],
		["The Surveyor gives up following after about half a minute", "pad"],
		["Walk up to the T-20: small icons float over her ramp and crew door; tap one for its menu (ramp, door, fly, crew)", "pad"],
		["Walk away and the icons fade out; aboard the Brask a chair icon floats over the pilot's chair (SIT / TO CHAIR / LEAVE)", "pad"],
		["Surveyor and hostiles point their arm toward you when they spot you (not backwards)", "pad"],
		["Combat status + a hostile in range: AIM (or tap the hostile) turns you onto it; you fire by yourself while it is inside the thin red 20 degree cone, no fire button", "far"],
		["Everything reads well and nothing covers the captain", ""],
	]}


## MENU > TESTS > GO THERE
func test_go(name: String) -> void:
	if name.begins_with("cave_"):
		go_to_cave_spot(name)
		return
	match name:
		"pond":
			go_to_pond()
		"wenna":
			go_to_brask()
			var p: Person = people.by_id.get("wenna")
			if p == null or p.mode != "world":
				return
			var w: Vector3 = p.world_pos()
			var at := w + Vector3(2.2, 0, 1.2)
			captain.place_world(Vector3(at.x, place.height_at(at.x, at.z) + 0.05, at.z))
			var d := w - at
			captain.facing = Vector2(d.x, d.z).normalized()
			rig.snap()
		"far":
			# Kaia joins the squad, holds 24 m off across the pad: too far to talk, so orders go by radio
			go_to_brask()
			var k: Person = people.by_id.get("kaia")
			if k == null:
				return
			var c: Vector3 = captain.global_position
			var at2 := Vector2(c.x + 20.0, c.z + 13.0)
			k.place("world", at2)
			people.join_squad(k)
			k.order = "hold"
			k.path.clear()
			k.act = "holding here"
			hud.refresh_squad()
		_:
			go_to_brask()


func cycle_stance() -> void:
	captain.stance = (captain.stance + 1) % 3


## STATUS (Grigor 2026-12-15): relaxed (as before), sneak (kneel-walk, view cones show), combat (gun ready, kneeling
## for now, cones show, combat orders). The squad copies it. The old crew demo had these (STSAY lines).
const STATUS_SAY := {"relaxed": "Easy now. We will look around.", "sneak": "Quiet now. Shadows and cover.",
		"combat": "Finding cover!"}
var status := "relaxed"


func set_status(s: String, speak := true) -> void:
	if not STATUS_SAY.has(s):
		return
	status = s
	if s == "relaxed":
		captain.stance = 0
	elif captain.stance == 0:
		captain.stance = 1                # crawl stays crawl; combat kneels until the hunched pose is drawn
	for p in people.squad:
		p.status = s
	if speak and not people.squad.is_empty():
		people.say(people.squad[0], STATUS_SAY[s])
	hud.refresh_squad()


func cones_on() -> bool:
	return status != "relaxed" or tactics.is_open or (touch != null and touch.scheme == "action")       # TAC and Action mode show every cone


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("stance"):
		cycle_stance()
	super._unhandled_input(event)


## the nearest watcher who could see the captain; cover is judged against them
## sneak routes (captain.gd round 3): how hidden a crouching body is at (x, z)
func shelter_at(x: float, z: float) -> float:
	return cover.shelter(Vector3(x, ground_height(x, z), z), Cover.STANCE_H[1]) if cover else 0.0


func nearest_watcher() -> Watcher:
	var best: Watcher = null
	var bd := 1e9
	for w in watchers:
		var d: float = w.global_position.distance_to(captain.global_position)
		if d < bd:
			bd = d
			best = w
	return best


func _process(delta: float) -> void:
	super._process(delta)
	_sync_focus()
	_hf_follow()
	if fx and weather:
		fx.set_weather({"rain": weather.cur["rain"], "snow": weather.cur["snow"], "wind": weather.wind_dir * weather.wind_now, "temp": 24.0 + weather.cur["tempd"]})
	if weather:
		air_wind = Vector3(weather.wind_dir.x, 0.0, weather.wind_dir.y) * weather.wind_now
		_flinch_cool -= delta
		_captain_weather()
	var w := nearest_watcher()
	var spd := Vector2(captain.velocity.x, captain.velocity.z).length()
	cover_now = cover.evaluate(captain.global_position, captain.stance, spd, w.global_position if w else null)
	_stance_btn.text = Cover.STANCE_NAME[captain.stance]
	_cover_bar.size.x = lerpf(_cover_bar.size.x, 104.0 * (1.0 - cover_now["seen"]), minf(1.0, delta * 6.0))
	# the HUD's round STANCE button (thumb slots, ring = how hidden) replaces the old bottom-right button + bar
	_stance_btn.visible = false
	_cover_bar.visible = false


## what the world builds itself round: the captain, or the T-20 while he flies it (he stays behind, hidden, at the spot he boarded).
## Grigor 12-18: landing the T-20 far off and stepping out, he fell through the map: the ground streamed in round the empty boarding
## spot, so the landing site had no fine chunk and no collision under the door. The stream, the plants and the far-sleep follow her now.
func focus_node() -> Node3D:
	if t20 != null and t20.flying:
		return t20
	return captain


func _sync_focus() -> void:
	var f := focus_node()
	if place != null and "focus" in place and place.focus != f:
		place.focus = f
	if foliage != null and foliage.focus != f:
		foliage.focus = f
	if far_sleep != null and far_sleep.focus != f:
		far_sleep.focus = f


## the weather on the captain picks his walk and idle (dust storm: forearm over the face, rain: hunched,
## gale into his face: leaning in), and a lightning flash makes him duck
var _flash_was := 0.0
var _bolt_seen := 0
var _flinch_cool := 0.0
func _captain_weather() -> void:
	var cs: CaptainSprite = captain.sprite
	if cs == null:
		return
	var spd := Vector2(captain.velocity.x, captain.velocity.z).length()
	var into := cs.facing.normalized().dot(-weather.wind_dir)
	var wx: StringName = &""
	if captain.mode == "world":
		if weather.cur["dust"] > 0.4:
			wx = &"dust"
		elif weather.cur["rain"] > 0.35:
			wx = &"rain"
		elif weather.wind_now > 10.0 and (into > 0.2 or spd < 0.15):
			wx = &"wind"
		# (Grigor 2026-12-13: flinching was too much) once per strike at most, only for close strikes, not every
		# time, never more than once in 30 s, and only when he is standing or strolling (a walk cancels it anyway)
		if weather.bolt_seq != _bolt_seen:
			_bolt_seen = weather.bolt_seq
			var d := Vector2(weather.bolt_at.x - captain.global_position.x, weather.bolt_at.z - captain.global_position.z).length()
			var chance := clampf(1.0 - (d - 30.0) / 50.0, 0.0, 1.0) * 0.45
			if _flinch_cool <= 0.0 and spd < 0.6 and randf() < chance:
				cs.flinch()
				_flinch_cool = 30.0
	_flash_was = weather.flash
	cs.weather = wx


## the global height buffer follows the camera focus, and (performance round 1) grows with the zoom so the
## shadows cover everything on screen: 144 m on foot up to 512 m at the widest zoom, centre in steps of 1/16
func _hf_follow() -> void:
	var f: Vector3 = rig._focus
	var h: float = rig.camera.size
	var vp := get_viewport().get_visible_rect().size
	var w := h * vp.x / maxf(vp.y, 1.0)
	var need := clampf(ceilf(((w + h / sin(deg_to_rad(35.0))) * 0.71 + 40.0) / 64.0) * 64.0, HF_EXTENT, maxf(QualityGovernor.hf_max, HF_EXTENT))
	# shadow tier 2 (2026-12-14): the square carries a margin of one step each side and moves in steps of a sixth,
	# so flying across the map redraws it about a third as often as with 1/16 steps (each redraw = every still
	# caster twice + the mask bake)
	var snap := need / 6.0
	var ext := minf(need + snap * 2.0, 640.0)
	var c := Vector2(snappedf(f.x, snap), snappedf(f.z, snap))
	hf.view_center = c
	hf.view_ext = ext
	if c == _hf_c and is_equal_approx(ext, hf.extent):
		return
	_hf_c = c
	hf.frame(c, ext, hf.z1, hf.march)


## where the cave rock's mouth is (Halden has one; other places built on this scene may not)
func _cave_lip() -> Vector3:
	var v = place.get("cave_lip")
	return v if v is Vector3 else Vector3.ZERO
