extends Node3D
## Pixel pivot phase 1: the valley test (Sennet Wash). The whole world is flat lit pixel pictures (ground, plants, rocks,
## landmarks, the parked ship); only the captain and the flying Brask are live. Walk from the pad down to the creek and the
## cave, follow the debris to the wreck, or take the Brask up the valley to the forest clearing. Time of day cycles
## (TIME button) so the sun, shadows, lamps and flashlight show. Link options: t=6..21 (start hour), fly=1 (start in the
## air), at=x,z (captain), zoom=N, hud=0 (photo), time_run=0 (hold the hour), shadows=0.
## Readout top centre (project rule): fps, draws, objects drawn, video memory.

const Rig := preload("res://scripts/camera_rig.gd")
const BRASK_PATH := "res://scripts/brask.gd"

class FlightState:
	var phase := "ground"           # ground | air
	var alt := 0.0

var rig: Node3D
var ground: PixelGround
var pieces: PixelPieces
var scatter: ValleyScatter
var hf: HeightField
var lights: MovingLights
var pixel: PixelLook
var captain: Node3D
var cs: CaptainSprite
var ship: Node3D                     # the flying 3D Brask (null while parked)
var critters: Critters
var fauna: Fauna                       # the animals of every land (pixel/fauna.gd)
var ship_anchor: Node3D              # where the parked ship stands (MovingLights reads main.ship)
var flight := FlightState.new()
var core: FlightCore
# Version 2's flight pieces (12-21): gear, the flight ring, Ines at the controls
const GEAR_TIME := 7.0          # s, end to end (bay doors open, legs fold in, doors close)
const GEAR_MIN := 4.0           # m: the gear only moves above this; with the gear not down she holds here
const ALIGN_ALT := 30.0         # m: gear down below, up above (AUTO)
var _gear_up := false
# Grigor 12-22 23:00Z: "I want to say we take off, gear up and so on ... Like it was in V1". STEPS (default): aboard,
# he calls each step himself: ENGINES ON, LIFT OFF, GEAR UP / GEAR DOWN, LAND, then LEAVE SEAT and walk out. Nothing automatic:
# landing with the gear up is his call (Ines warns; the belly scrapes). Link steps=0 = the old automatic flow (tests).
var steps := true
var aboard_parked := false      # he is in the Brask on the ground (steps): the step bar shows
var engines_on := false
var _gear_nag := false
var flight_ring_on := true
var flight_ring: Control
var _fly_pick := {}             # his DIR / CPL picks, kept from one flight to the next
var _pilot_t := 0.0             # s since Ines took her (a thumb already on the glass doesn't take her straight back)
var _said_ms := -100000         # when the flight core last spoke (a toast at most every 12 s)
var night := 0.0
var folk: Node3D
var zoom_detail: ZoomDetail = null     # finer pictures as he zooms in, place by place (pixel/zoom_detail.gd; link zoomfine=0 = none)
var city: CityStreet = null            # link go=street: the first street of a capital, with a house to walk through (pixel/city/)
var _fly_focus: Node3D        # where the flying ship really is (the camera follows it; the ship picture is drawn nearer the camera)
var ship_grow := 1.0
var sk: ShipKind = null         # the ship he flies: all her numbers (pixel/ship_kind.gd; link ship=brask = the Brask)
var hour := 19.2
var time_run := true
## real seconds per game hour. Grigor 12-31: "time seems to be going pretty quick ... a little slower": was 45 s
## (a whole day in 18 minutes), now 75 s = a day in 30 minutes. Link hour_s=45 = old; anything on game hours slows with it
var hour_s := 75.0
const RUN_V := 4.0                # his run, m/s (Grigor 12-23 NOTE "running seems too fast": was 5.0)
var opts := {}
var _glow_fixed: Array = []
var rich: RichLight
var _env: Environment
var _wanted := {}
var _small_r := 0.0
var _blown := false                  # the ship's downwash lays the grass over
var hud: CanvasLayer                 # the V3 interface (pixel/ui/v3_hud.gd)
var ctl: V3Controls                  # stick or tap-to-go, altitude buttons or slider (Grigor 12-20 19:59Z)
var fly_zoom := 1.0                  # pinch in flight (Grigor 12-20 21:35Z "zoom in and out when I fly too"): x on the flight view
const FLY_ZOOM_MIN := 0.3
const HOVER_GEAR_DOWN := 0.75             # x hover top speed with her legs down (Mule 30 m/s, Brask 45)
const HOVER_GEAR_UP := 1.6                # legs up (Mule 64 m/s, Brask 96)
const FLY_TOP := 230.0                     # m/s, FLIGHT top speed (Grigor 12-25 23:37Z; was 140)
const FLY_CEIL := 1200.0                   # m over the ground in FLIGHT (was 400 for both)
const HOVER_CEIL := 400.0
## the whole planet (12-31, his plan: "climb higher and faster"): above HIGH_Y in FLIGHT the air is thin, and she covers more
## ground for the same handling, up to FAR_K times as much at the new ceiling (about 1,150 m/s: the next land in a minute or two)
const PLANET_CEIL := 4000.0
const HIGH_Y := 700.0
const FAR_K := 5.0
const EDGE_M := 260.0                      # the soft turn-back starts this far inside the valley's edge
const FLY_ZOOM_MAX := 1.8                # past this the streamed land and its shadows run out at the edges


## a pinch: on foot the camera's own zoom (today's view = furthest out); in flight a factor on the flight view,
## both ways (in for a close look at her, out to see further)
func view_zoom(f: float) -> void:
	if flight.phase == "air":
		fly_zoom = clampf(fly_zoom * f, FLY_ZOOM_MIN, FLY_ZOOM_MAX)
	elif rig != null:
		rig.zoom_by(f)
var show_readout := true
var _btn := {}
var _stick := Vector2.ZERO
var _stick_id := -1
var _stick_o := Vector2.ZERO
var _up := 0.0
var low_up := false                       # crouched, but up on his feet for a run (low_pace)
var stance_pick := 0                    # his own stance from Action's STANCE row (V2): 0 stand, 1 crouch
var _parked := true
var _ship_at := Vector3.ZERO
var _ship_key := "ship"          # the chunk her parked picture stands in
var fleet := ShipFleet.new()     # more ships of his, standing about (pixel/ship_fleet.gd)
var ship_ground := ShipGround.new(self)      # the land under them on a slope (pixel/ship_ground.gd)
var _landing := false
var _cloud_off := Vector2.ZERO
var _sun_last := Vector3.ZERO
var _pieces_mats: Array = []
var walk_in: Node = null
var plants: PlantField = null  # who pushes which plants aside (pixel/plants/plant_field.gd)
var wind_now := Vector4(1, 0, 0.35, 0)      # the way it blows (x, z) and how hard
var _wind_t := 0.0
var bits: WindBits = null         # leaves, sand, seeds on the wind (pixel/plants/wind_bits.gd)
var _bits_look := 0.0
var grass: LongGrass = null    # the long grass round the view (pixel/plants/grass.gd)
var trail: TrailMap = null     # tracks + run-over plants (pixel/trail_map.gd)
var _foot_d := 0.0
var _foot_t := 0.0             # when his last print was laid (trail.now)
var trial: BodyTrial = null      # the live body's test yard (pixel/play/body_trial/, 01-02; link trial=1), never in the game itself
var footfall: V3Steps = null     # what each step presses into and throws up (pixel/play/v3_steps.gd)
var _foot_side := 1.0
var _foot_last := Vector3.INF
var in_cave_dark := false        # round 7: inside the walk-in cave (MovingLights turns the torch on)
var _fire: CPUParticles3D
var _flies: CPUParticles3D
var _brask_script: GDScript
var pshadows: Node
var _hb := {}                        # ship id -> [Image, size]: the baked top-down outline (shadows + where he can't walk)
var feedback: FeedbackHook        # test builds: the NOTE button's picture + state (pixel/feedback.gd)
var play: PixelPlay                  # Version 3 gameplay (saving, sound, ... ported from Version 2: pixel/play/)
var frame_cap: FrameCap
var storm: V3Storm                    # the sandstorm (pixel/play/v3_storm.gd, 12-28; link wx=0 never)
var mood: V3Mood                      # the air of each land: tint, haze, frost, heat (pixel/play/v3_mood.gd, 12-31; link mood=0 none)
var welcome: V3Welcome                # the start screen, the first minutes, settings and help (pixel/ui/v3_welcome.gd, 12-29)
var land: WideLand                   # the land round the valley and how much of it is charted (pixel/wide/wide_land.gd)
var rover: Node3D                    # the Burro rover (pixel/burro/burro_rover.gd), live 3D like the flying Brask



func _ready() -> void:
	_read_opts()
	var linked := opts.duplicate()
	var pre_save := PixelPlay.pre_load(opts, get_tree())   # a saved game fills at= / t= / rover_at= / ship= (pixel/play/play_save.gd)
	fleet.begin(self, linked, pre_save.loaded, get_tree().get_script() != null)     # his other ships, standing where he left them
	sk = ShipKind.by_id(str(opts.get("ship", "mule")))
	if not sk.here():                # her pictures ride in their own small pack on the phone: the Mule until they're here
		_sk_wait = sk
		sk = ShipKind.mule()
	var asked := opts.duplicate()
	if not pre_save.loaded.is_empty():
		for k in PlaySave.PLACING:
			asked.erase(k)                 # the save's own places, not a photo link's
	var fresh := V3Welcome.pre(opts, pre_save, get_tree())  # a new game: morning on the pad, the crew beside him
	_setup_input()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.1, 0.1, 0.12)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	MetalLook.fit(_env)
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	hf = HeightField.new()
	if opts.get("hfold", "0") == "1":
		hf.z0 = -1.0
	hf.name = "HeightField"
	hf.min_top = 140.0
	hf.slices = clampi(int(opts.get("bake", "4")), 1, 16)      # 12-29 speed: the still-shadow bake over 4 frames (bake=1 = one go)
	hf.crossfade = opts.get("sunfade", "1") != "0"      # Grigor 12-29: shadows fade between the sun's steps
	add_child(hf)
	# people's shadows that bend over what they cross (link ppsh=0 = the flat ground cards only)
	pshadows = load("res://people/shadows/people_shadows.gd").new()
	pshadows.name = "PeopleShadows"
	pshadows.on = opts.get("ppsh", "1") != "0"
	CaptainSprite.pp_on = pshadows.on
	CaptainSprite.lean = opts.get("crowd", "1") != "0"      # link crowd=0: every person fully worked out each frame (before 12-30)
	add_child(pshadows)
	if opts.get("shadows", "1") == "0":
		hf.set_mode("off")
	ground = PixelGround.new()
	ground.name = "Ground"
	add_child(ground)
	ground.overlay = _ship_floor
	ground.sink = func(x: float, z: float) -> float: return scatter.cave_sunk(x, z) if scatter != null else 0.0
	ground.sink_rect = CaveSite.rect.grow(4.0)
	ground.wide_on = opts.get("wide", "1") != "0"    # the land round the valley (pixel/wide/)
	ground.corner_on = opts.get("corner", "1") != "0"
	if ground.wide_on and opts.get("planet", "1") != "0":      # and the whole planet round that (pixel/planet/; link planet=0: none)
		ground.planet = Planet.new()
		_planet_start(pre_save)
	ground.setup("res://pixel/valley/valley_h.png", "res://pixel/valley/valley_k.png", Vector4(ValleyMap.X0, ValleyMap.Z0, ValleyMap.W, ValleyMap.D), Vector2(ValleyMap.H0, ValleyMap.H1))
	CaptainSprite.ground_at = func(x: float, z: float) -> float: return ground.height_at(x, z)
	PixelPieces.tree_art = opts.get("trees", "r")
	pieces = PixelPieces.new()
	pieces.name = "Pieces"
	pieces.hmat = hf.material
	add_child(pieces)
	scatter = ValleyScatter.new(ground, pieces)
	scatter.thin = float(opts.get("fthin", "1"))                # 12-25: groves and glades (0 = the 12-24 thickness)
	scatter.tree_gap = float(opts.get("fspace", "4.0"))         # 12-24: forest trees keep room apart (0 = the old crowding)
	land = WideLand.new()
	add_child(land)
	land.setup(self)
	scatter.land = land
	scatter.arch_domes = opts.get("archdome", "0") == "1"
	pieces.under_on = opts.get("under", "1") != "0"
	# the captain: the 8-direction lit sprite set, his feet on the land
	captain = (load("res://pixel/captain_spot.gd") as GDScript).new()
	captain.name = "Captain"
	add_child(captain)
	var at := Vector2(-6, 40)
	if opts.has("at"):
		var xz: PackedStringArray = str(opts["at"]).split(",")
		at = Vector2(float(xz[0]), float(xz[1]))
	captain.position = Vector3(at.x, ground.height_at(at.x, at.y), at.y)
	ship_anchor = Node3D.new()
	ship_anchor.name = "ShipSpot"
	add_child(ship_anchor)
	rig = Rig.new()
	rig.name = "Rig"
	rig.target = captain
	add_child(rig)
	rig._goal = 50.0                 # a little closer than the 3D game: the captain reads as a person, not a dot
	rig.size = 50.0
	# Grigor 12-20: pinch in for detail; this view (50 m of screen height) is the furthest out on foot
	rig.zoom_max = rig._goal
	rig.zoom_min = 14.0
	rig.lean_on = opts.get("lean", "1") != "0"     # link lean=0: the view stays centred on him
	if opts.has("zoom"):
		rig._goal = float(opts["zoom"])
		rig.size = rig._goal
	trail = TrailMap.new()
	trail.name = "Trail"
	add_child(trail)
	# plants give way to everyone and swing back; long grass that stands (12-30; link bend=0 / grass=0 off)
	plants = PlantField.new()
	plants.on = opts.get("bend", "1") != "0"
	add_child(plants)
	trail.plants = plants
	footfall = V3Steps.new()                 # what each step leaves and throws up, by the ground (01-01)
	footfall.name = "Steps"
	add_child(footfall)
	footfall.setup(self)
	trail.steps = footfall
	if opts.get("grass", "1") != "0" and pieces.lib["atlases"].has("blender"):
		grass = LongGrass.new()
		add_child(grass)
		grass.setup(pieces.lib)
		grass.pop_old = opts.get("grasspop", "0") == "1"
	cs = CaptainSprite.new()
	captain.add_child(cs)
	cs.camera = rig.camera
	if opts.has("outfit"):      # link outfit=suit|armour|hazmat: wear it from the start (checks; the kit sets it in play)
		cs.set_meta("outfit", String(opts["outfit"]))
	# Grigor 12-20 (iPhone): a ghost of him through whatever hides him, no see-through hole; strong enough to find on
	# warm roofs and sand (cool white, a little more than V2's 0.2)
	cs._gmat.set_shader_parameter("ghost", Color(0.86, 0.93, 1.0))
	cs._gmat.set_shader_parameter("strength", 0.42)
	cs._gmat.set_shader_parameter("cave_keep", 0.6)
	if opts.get("trial", "0") == "1":
		rig.zoom_min = 5.5
		if not opts.has("zoom"):
			rig._goal = 11.0
			rig.size = 11.0
		_trial_start.call_deferred()
	lights = MovingLights.new()
	lights.main = self
	add_child(lights)
	pixel = PixelLook.new()
	add_child(pixel)
	pixel.setup(self, opts)
	# speed round 1 (12-19): phones draw at most 30 frames a second, and 20 while nothing moves (link fps=, idle=)
	var cap := FrameCap.new()
	cap.name = "FrameCap"
	add_child(cap)
	frame_cap = cap
	cap.setup(str(opts.get("fps", "")), OS.has_feature("ios"), self, str(opts.get("idle", "")))
	pieces.right_axis = Basis(Vector3.UP, rig.yaw).x
	# V3 clean look (link clean=1, Grigor 12-21 "why is the game not cleanly drawn as these examples"): crisp one-tone
	# sun shadows (still live: they move with the sun, the ship, the people), lighter contact shade
	var cl := 1.0 if opts.get("clean", "1") == "1" else 0.0     # Grigor 12-21 15:13Z liked the sharp shadows: on by default (clean=0 = soft)
	RenderingServer.global_shader_parameter_set("px_clean", Vector4(cl, cl, cl, 0.0))
	_glow_fixed = scatter.fixed(false) + land.lamps()
	if CityStreet.wanted(opts):
		city = CityStreet.new()
		city.setup(self)
		_glow_fixed += city.glow()
	elif opts.get("zoomfine", "1") != "0":
		zoom_detail = ZoomDetail.new(self)
		var gr := ground                  # (every land of the planet is such a place, wherever it lies)
		ZoomDetail.land_at = func(x: float, z: float) -> String: return String(LandKits.at(gr, x, z).get("id", "valley"))
	# richer light and exact shadows, in the game since 01-01 (Grigor: "Publish"); link rich=0 = the look before
	if opts.get("rich", "1") != "0":
		if opts.get("richsh", "1") != "0":
			hf.set_exact()
			CaptainSprite.lamp_k = 2.2
			var still := []
			for l in _glow_fixed:
				still.append([l[0], l[2]])
			var ch: PackedInt32Array = hf.set_lamps(still)
			for i in still.size():
				_still_ch[still[i][0]] = ch[i]
		rich = RichLight.new()
		add_child(rich)
		rich.setup(self, opts)
	_ship_at.y = ground.height_at(_ship_at.x, _ship_at.z) if fleet.on else _ship_at.y
	_set_parked_picture_at(_ship_at)
	fleet.stand()
	# test stills: link props=id@x,z[@k[@f]];... sets library pieces down on the ground (shadow examples)
	if opts.has("props"):
		pieces.begin_chunk("demo")
		for spec in str(opts["props"]).split(";"):
			var bits := spec.split("@")
			if bits.size() < 2:
				continue
			var xz := bits[1].split(",")
			var px := float(xz[0])
			var pz := float(xz[1])
			var said := {}                     # @paint=green&with=band+stairs&rust=0.5 (PieceLooks)
			for kv in (bits[4].split("&") if bits.size() > 4 else PackedStringArray()):
				var key := kv.get_slice("=", 0)
				var val := kv.get_slice("=", 1)
				said[key] = Array(val.split("+", false)) if key == "with" else (val if key == "paint" else float(val))
			pieces.add(bits[0], Vector3(px, ground.height_at(px, pz), pz), float(bits[2]) if bits.size() > 2 and bits[2] != "" else 1.0, bits.size() > 3 and bits[3] == "f", 1.0, said)
		pieces.end_chunk()
		hf.mark_dirty()
	if opts.get("sand", "1") == "0":            # 12-23 sand detail + boot prints off (the before still)
		for m in [ground.mat, ground.far_mat]:
			m.set_shader_parameter("sand_v2", 0.0)
	if opts.get("ruts", "1") == "0":            # 12-24 rut relief, tread, zoomed-out prints off (the before still)
		for m in [ground.mat, ground.far_mat]:
			m.set_shader_parameter("ruts", 0.0)
	if opts.get("farcano", "1") == "0":         # 12-24 canopy past the height buffer's square off (the before still)
		for m in [ground.mat, ground.far_mat]:
			m.set_shader_parameter("far_canopy", 0.0)
	if scatter.thin > 0.0 and ground.planet != null and ground.planet.sights != null:      # 12-25 groves and glades: the far canopy opens the same glades
		ground.planet.sights.set_grove(scatter.grove_map())
		for m in [ground.mat, ground.far_mat]:
			m.set_shader_parameter("grove_thin", scatter.thin)
	# Halden's worn ground: ruts down the road, foot paths from the doors (link wear=0 off)
	if opts.get("wear", "1") != "0":
		var tw: Dictionary = (load("res://pixel/town_wear.gd") as GDScript).build(scatter.doors, ValleyMap.ROAD_Z, ValleyMap.OUTPOST)
		for m in [ground.mat, ground.far_mat]:
			m.set_shader_parameter("wear", tw["tex"])
			m.set_shader_parameter("wear_rect", tw["rect"])
	# link ship_at=x,z: the Brask parked somewhere else from the start (to check a landing spot in a shot)
	if opts.has("ship_at"):
		var sxz: PackedStringArray = str(opts["ship_at"]).split(",")
		_ship_at = Vector3(float(sxz[0]), 0, float(sxz[1]))
		_ship_at.y = ground.height_at(_ship_at.x, _ship_at.z)
		_set_parked_picture_at(_ship_at)
	# walk-in buildings (phase 2 round 4): step through a door and the room shows (link walkin=0 off)
	if opts.get("walkin", "1") != "0":
		walk_in = (load("res://pixel/walk_in.gd") as GDScript).new()
		walk_in.name = "WalkIn"
		add_child(walk_in)
		walk_in.setup(self)
	# Halden's people (phase 2 round 2): the captain's body recoloured, walking the road between the doors (link folk=0 off)
	if opts.get("folk", "1") != "0":
		folk = (load("res://pixel/townsfolk.gd") as GDScript).new()
		folk.name = "Townsfolk"
		add_child(folk)
		folk.setup(self)
	_pieces_mats = pieces.materials() + ground.materials()
	_mule_gain()
	if grass != null:
		_pieces_mats.append(grass.mat)
		grass.setup_land(ground.tex_h, ground.tex_k, ground.planet)
	if opts.get("bits", "1") != "0":
		bits = WindBits.new()
		add_child(bits)
		bits.setup(self)
		_pieces_mats.append(bits.mat)
	hour = float(opts.get("t", "19.2"))
	time_run = opts.get("time_run", "1") != "0"
	hour_s = maxf(1.0, float(opts.get("hour_s", "75")))
	_make_fx()
	_make_hud()
	get_viewport().size_changed.connect(_fit)
	_fit()
	if opts.get("fly", "0") == "1":
		call_deferred("_take_off", true)
	if opts.get("rover", "1") != "0":
		# 12-30: the Outrider takes the Burro's place; link rover=burro = the old one
		rover = (load(RoverKind.named(opts.get("rover", "")).script_path) as GDScript).new()
		var ra := Vector2(-16, 34)        # parked on the pad edge beside where the captain starts, nose west
		if opts.has("rover_at"):
			var rx: PackedStringArray = str(opts["rover_at"]).split(",")
			ra = Vector2(float(rx[0]), float(rx[1]))
		rover.setup(self, ra, float(opts.get("rover_h", str(PI))))
		# Grigor 12-26 game note: "The directional drive without the throttle was better for the rover driving":
		# back to the 12-20 directional stick (how far he pushes = how fast); link lever=1 = the 12-23 aim + lever
		rover.lever_mode = opts.get("lever", "0") == "1"
		rover.back_cone_on = opts.get("backcone", "1") != "0"
		add_child(rover)
		if opts.get("drive", "0") == "1":
			rover.call_deferred("get_in", true)
	for i in 2:
		var ck: Node = load("res://pixel/frame_clock.gd").new()
		ck.first = i == 0
		ck.process_priority = -100000 if i == 0 else 100000
		ck.name = "ClockA" if i == 0 else "ClockB"
		add_child(ck)
		if i == 1:
			_clock_b = ck
	feedback = FeedbackHook.new()
	feedback.name = "Feedback"
	feedback.main = self
	add_child(feedback)
	play = PixelPlay.new()
	add_child(play)
	play.setup(self, pre_save)
	storm = V3Storm.new()
	add_child(storm)
	storm.setup(self)
	mood = V3Mood.new()
	add_child(mood)
	mood.setup(self)
	welcome = V3Welcome.new()             # start screen, first minutes, settings, help: last, so it hears touches first
	add_child(welcome)
	welcome.setup(self, fresh, get_tree(), asked)
	call_deferred("_unstick_late")


func _trial_start() -> void:
	while not BodyData.here():
		await get_tree().create_timer(0.2).timeout
	trial = BodyTrial.new()
	add_child(trial)
	trial.setup(self)


func _unstick_late() -> void:
	# after the save's own deferred placing (the parked ship) has run
	await get_tree().process_frame
	_unstick()
	_wire_play()
	_warm_shaders()
	ChipPictures.watch(self)


## Grigor 12-30 NOTE ("I just landed and I'm lagging a lot", 6 fps, a frame of 847 ms): a game that starts in the air drew
## the inside of the ship and the captain for the first time as she touched down, and the browser prepares a shader when
## it is first drawn: 27 programs within two seconds. They are drawn once here, too small to see, while the game is
## still coming up (link warmsh=0 = as before)
func _warm_shaders() -> void:
	if opts.get("warmsh", "1") == "0" or rig == null or rig.camera == null:
		return
	var box := Node3D.new()
	box.name = "WarmShaders"
	rig.camera.add_child(box)
	box.position = Vector3(0, 0, -10)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.00001, 0.00001)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = 1
	var cut := MultiMeshInstance3D.new()
	cut.multimesh = mm
	cut.material_override = ShaderMaterial.new()
	(cut.material_override as ShaderMaterial).shader = PixelPieces.SHADER_CUT
	var all: Array = [cut]
	if footfall != null:                          # the first step's dust
		var grain := MultiMeshInstance3D.new()
		grain.multimesh = mm
		grain.material_override = footfall._mat
		all.append(grain)
	var ms: Array = [cs._mat, cs._gmat, cs._hmat, cs._smat]
	if storm != null and storm.auto:
		ms.append_array([storm._tint.material_override if storm._tint else null, storm._dust.material_override if storm._dust else null])
	for sh in ["res://pixel/fx/breath.gdshader", "res://pixel/fx/mood.gdshader", "res://pixel/fx/ground_air.gdshader"] + (["res://pixel/fx/snow_fall.gdshader"] if ground.planet != null else []):
		var sm := ShaderMaterial.new()
		sm.shader = load(sh)
		ms.append(sm)
	for m in ms:
		if m is ShaderMaterial:
			var q := MeshInstance3D.new()
			q.mesh = quad
			q.material_override = m
			all.append(q)
	for q in all:
		(q as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(q as GeometryInstance3D).custom_aabb = AABB(Vector3(-50, -50, -50), Vector3(100, 100, 100))
		box.add_child(q)
	for i in 3:
		await RenderingServer.frame_post_draw
	if is_instance_valid(box):
		box.queue_free()


## the gameplay's voices reach the interface: speech = bubbles, notices = toasts (a death = a big centre line)
func _wire_play() -> void:
	if play == null or hud == null:
		return
	play.said.connect(func(who, nm, text):
		if who != null and who == _hearing:
			_heard = text                 # the one he is talking to: their words belong to the window
			return
		hud.say(who, nm, text, clampf(2.5 + text.length() * 0.045, 3.0, 7.0)))
	play.noted.connect(_on_note)
	var cr: String = play.crash_report() if play.has_method("crash_report") else ""
	if cr != "":
		var first := cr.split("\n")[0]
		hud.toast(first, 5.0)


func _on_note(t: String) -> void:
	if hud.talking() and (t.begins_with("Paid ") or t.begins_with("Job taken")):
		return                            # the window says so itself
	if t.begins_with("You died") or t.begins_with("You wake") or t.begins_with("Day "):
		hud.headline(t)
	else:
		hud.toast(t, clampf(2.0 + t.length() * 0.04, 2.5, 6.0))


func _setup_input() -> void:
	var keys := {"zoom_in": [KEY_EQUAL, KEY_KP_ADD], "zoom_out": [KEY_MINUS, KEY_KP_SUBTRACT]}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)


func _read_opts() -> void:
	var raw := []
	raw.append_array(OS.get_cmdline_user_args())
	if OS.has_feature("web"):
		var q := str(JavaScriptBridge.eval("location.search", true))
		raw.append_array(q.trim_prefix("?").split("&", false))
	for a in raw:
		var kv := String(a).trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			opts[kv[0]] = kv[1].uri_decode()
	if has_meta("opts"):
		opts.merge(get_meta("opts"), true)
	if opts.get("trial", "0") == "1":
		opts.merge({"hud": "0", "save": "0", "new": "1", "wx": "0", "welcome": "0", "traffic": "0", "time_run": "0", "t": "9.5", "blow": "0.3", "fps": "60", "idle": "0"}, true)
	CityStreet.opts_for(opts)
	# flight steps by hand (default); scripted test runs keep the old automatic flow unless they ask for steps=1
	steps = opts.get("steps", "0" if get_tree().get_script() != null else "1") == "1"


func _fit() -> void:
	var px := Vector2(get_window().size)
	var dpr := AppBuild.dpr()
	if OS.has_feature("web"):
		dpr = maxf(1.0, float(JavaScriptBridge.eval("window.devicePixelRatio || 1")))
	var s0 := minf(px.x / 800.0, px.y / 450.0)
	var want := dpr if minf(px.x, px.y) / dpr < 600.0 else s0
	get_window().content_scale_factor = want / maxf(s0, 0.001) * s0 / maxf(s0, 0.001) if false else want
	if pixel:
		pixel.apply()


# ------------------------------------------------------------------ the world round the view
var _hf_added := false
var _hf_wait := 0.0
var _hf_ext := 0.0
var _sun_at := Vector3.ZERO
var _still_ch := {}              # a lamp that stands still -> its channel in the baked lamp shadows (HeightField.set_lamps)


## pixel/play/ship_aloft.gd: he walks about inside her while Ines flies. _parked then stays true (her inside stands still)
## and core flies, so: does she fly? in_air(). Does she stand on the ground? landed(). Where is he really? where()
var aloft := ShipAloft.new(self)


func in_air() -> bool:
	return core != null


func landed() -> bool:
	return _parked and not aloft.on


## the spot on the land he is at, or over
func where() -> Vector3:
	if aloft.on and core != null:
		return Vector3(core.pos.x, core.y, core.pos.y)
	return rig.target.global_position if not _parked else captain.global_position


## her legs and pods: her flying picture, or what stands in for it while he walks about inside
func hull():
	return ship if ship != null else aloft.body


## Ines (or whoever speaks for the ship) to him, wherever he is in her
func ines_says(t: String, secs := 4.0) -> void:
	if hud == null:
		return
	if ship != null:
		hud.say(ship, "Ines", t, secs)
		return
	var c = play.crew if play != null else null
	var nd = c.home["Ines"]["node"] if c != null and c.home.has("Ines") else null
	hud.say(nd if nd != null and nd.visible and aloft.on else captain if captain.visible else _seat, "Ines", t, secs)


## how far one look of a thing has given way to the next, 0..1: it changes over when the view passes the middle of the band
## (a little later on the way back) and then runs through in half a second, whatever the view does meanwhile
var _hands := {}
func _hand_over(id: String, lo: float, hi: float, view: float) -> float:
	var mid := (lo + hi) * 0.5
	var slack := (hi - lo) * 0.08
	if not _hands.has(id):
		_hands[id] = [view > mid, 1.0 if view > mid else 0.0]
	var h: Array = _hands[id]
	h[0] = view > mid - slack if h[0] else view > mid + slack
	h[1] = move_toward(h[1], 1.0 if h[0] else 0.0, get_process_delta_time() * 2.0)
	return h[1]


func _stream() -> void:
	var c := Vector2(rig.camera.global_position.x, rig.camera.global_position.z)
	var f: Node3D = rig.target
	var fc := Vector2(f.global_position.x, f.global_position.z)
	# Grigor 12-23 (flying film: "the trees seem to load further away in a weird way"): the world round the view was
	# centred under the ship, but high up the camera looks past her: the middle of the screen is the ground the view
	# ray hits, ~altitude / tan(35 deg) further on, so the top of the screen showed a straight edge where the trees
	# stopped. Centre everything on the ground at the middle of the screen.
	var cf: Vector3 = -rig.camera.global_basis.z
	var gy0: float = ground.height_at(fc.x, fc.y)
	if cf.y < -0.05 and rig.camera.global_position.y > gy0 + 1.0:
		var hit: Vector3 = rig.camera.global_position + cf * ((rig.camera.global_position.y - gy0) / -cf.y)
		fc = Vector2(hit.x, hit.z)
	var view: float = rig.camera.size
	BraskSprite.view_m = view
	BraskSprite.focus = fc
	# forest level of detail (Grigor 12-24): the wider the view (high flight), the more the forest is one canopy
	# 01-01: the two looks hand over in half a second once the view has passed the middle of the band. Going by the view's width
	# alone, a ship that kept its height in between flew over trees made of loose dots, with ghosts of crowns on the ground
	# The app keeps the painted trees up to a view of 660 m, in the valley's forest as on the planet (the blocky crowns from
	# 105 m on were the "boxy" forest); the browser hands over as early as it always did.
	var app := AppBuild.on()
	var cano := 0.0
	if opts.get("canopy", "1") != "0":
		cano = _hand_over("valley", float(opts.get("cano0", "560" if app else "85")), float(opts.get("cano1", "760" if app else "125")), view)
	var crowns := _hand_over("planet", 560.0 if app else 300.0, 760.0 if app else 480.0, view)
	var high := _hand_over("high", 700.0, 1000.0, view)
	# (the shaders know the bands 300..480 and 700..1000 m: they get a view from before or behind them)
	var view_trees := lerpf(minf(view, 300.0), maxf(view, 480.0), crowns)
	if view_trees >= 480.0:
		view_trees = lerpf(minf(view_trees, 700.0), maxf(view_trees, 1000.0), high)
	# z = metres per art pixel: pictures of about 3 art pixels or less are left out (12-24 flight video: from the air the small
	# rocks and tufts were single pixels that blinked on and off as the view slid over them)
	var art_m := view / maxf(pixel.low_size().y, 1.0) if pixel != null and pixel.pix != 0 else 0.0
	# w = how far round the view's focus the scenery is dressed (reach, below): the tree pictures give way to the far
	# canopy over its outer quarter and the canopy takes over past it (Grigor 12-25 23:30Z "the way the forest was being
	# loaded when I get closer is a bit jumping from one type to another": chunks of trees popped in at the edge of the
	# dressed ground, over bare forest floor). Link fband=0 = the old hard edge.
	var reach0 := clampf(view * 1.4, 110.0, 900.0)
	RenderingServer.global_shader_parameter_set("px_lod", Vector4(cano, view_trees, art_m if opts.get("specks", "1") != "0" else 0.0,
			reach0 if opts.get("fband", "1") != "0" else 0.0))
	for fa in ["forest", "trees", "land_forest", "land_jungle", "land_wetland", "snow"]:
		if pieces.mats.has(fa):
			(pieces.mats[fa] as ShaderMaterial).set_shader_parameter("lod_tree", 2.0 if fa.begins_with("land_") or fa == "snow" else 1.0)
			(pieces.mats[fa] as ShaderMaterial).set_shader_parameter("tree_true", 0.0 if opts.get("tlight", "1") == "0" else 1.0)
	if pieces.mats.has("snow"):
		(pieces.mats["snow"] as ShaderMaterial).set_shader_parameter("snowy", 1.0)
	if pieces.mats.has("town"):
		(pieces.mats["town"] as ShaderMaterial).set_shader_parameter("true_depth", 0.0 if opts.get("tdepth", "1") == "0" else 1.0)
	RenderingServer.global_shader_parameter_set("px_focus", Vector4(fc.x, ground.height_at(fc.x, fc.y), fc.y, float(opts.get("fread", "1"))))
	ground.follow(fc, view)
	_sights_step(fc)
	if grass != null:
		var gs: Vector2 = pixel.low_size() if pixel != null else Vector2(9, 16)
		grass.follow(fc, view, float(gs.x) / maxf(gs.y, 1.0), walk_in != null and walk_in.cave_fade() > 0.6 or aloft.out_k > 0.9)
		# none grows up through the parked ship, the rover or the squad's camp
		var clear := [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
		if _parked:
			clear[0] = Vector4(_ship_at.x, _ship_at.z, sk.half.size.y * 0.62, 0.0)
		for e in fleet.standing():
			clear[3] = Vector4(e[0].x, e[0].z, e[1].half.size.y * 0.62, 0.0)
		if rover != null:
			clear[1] = Vector4(rover.position.x, rover.position.z, 1.5, 0.0)
		if play != null and play.get("camp") != null and String(play.camp.phase) in ["up", "set", "down"]:
			clear[2] = Vector4(play.camp.fire.x, play.camp.fire.y, 7.5, 0.0)
		grass.mat.set_shader_parameter("clear_at", clear)
		# the ground hidden under the tall grass is painted simply while the grass stands full (link hidegrass=0 = in full)
		ground.mat.set_shader_parameter("tuft_on", 1.0 if grass.visible and grass._show > 0.98 and not _blown and float(grass.mat.get_shader_parameter("reach")) > 1.0e5
				and opts.get("hidegrass", "1") != "0" else 0.0)
		ground.mat.set_shader_parameter("clear_at", clear)
	rig.vel_cap = 3000.0 if flight.phase == "air" else 400.0
	var reach := clampf(view * 1.4, 110.0, 900.0)        # 1.4: the 3/4 view's lower corners (was 1.25)
	if fleet.on:
		fleet.in_sight()
	pieces.look_close(rig.camera if _in_rooms() else null, _ship_key)
	pieces.close_keep = aboard_parked
	if not _roomy and walk_in != null and walk_in.fade < 0.99:
		pieces.own_back()
	# how far past that a set of pictures is fetched before it is seen: much on the way down from a flight, little on foot
	pieces.lead = 160.0 if flight.phase == "air" or view > 60.0 else 70.0
	pieces.stream(fc, reach, get_process_delta_time())
	land.stream(fc, reach)
	# (12-24 flight video: the zoom follows the speed, so the view kept crossing 150 m and every chunk was rebuilt with
	# or without its small clutter, over and over: specks popping on the sand and frames lost. A band now: the clutter
	# goes past 160 m and comes back under 140 m)
	if _small_on and view > 160.0:
		_small_on = false
	elif not _small_on and view < 140.0:
		_small_on = true
	var small := _small_on
	var want := {}
	var r := int(ceil(reach / ValleyScatter.CH)) + 1
	var kc := Vector2i(floori(fc.x / ValleyScatter.CH), floori(fc.y / ValleyScatter.CH))
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			var k := kc + Vector2i(i, j)
			var cc := (Vector2(k) + Vector2(0.5, 0.5)) * ValleyScatter.CH
			if cc.distance_to(fc) < reach + ValleyScatter.CH * 0.7:
				want[k] = small
	if aloft.on:
		want = {}
	_want_now = want
	_want_mid = fc
	# drop what left the view (or lost / gained its small clutter)
	for k in pieces.chunks.keys():
		if k is Vector2i and (not want.has(k) or _wanted.get(k, false) != want[k]):
			pieces.drop_chunk(k)
			_wanted.erase(k)
	# build the nearest missing chunk(s), a couple per frame
	var todo := []
	var near_k := false                  # one that could be in sight is missing
	for k in want:
		if not pieces.chunks.has(k):
			near_k = near_k or ((Vector2(k) + Vector2(0.5, 0.5)) * ValleyScatter.CH).distance_to(fc) < view * 1.4 + ValleyScatter.CH * 0.7
			if scatter.busy == null or k != scatter.busy:
				todo.append(k)
	todo.sort_custom(func(a, b): return Vector2(a).distance_squared_to(Vector2(kc)) < Vector2(b).distance_squared_to(Vector2(kc)))
	var built := 0
	var t0 := Time.get_ticks_usec()
	if scatter.busy != null:
		if near_k:
			scatter.finish()
		else:
			scatter.carry_on(DRESS_US)
		if scatter.busy == null:
			built += 1
			todo = [] if not near_k else todo.filter(func(k): return not pieces.chunks.has(k))
	elif not near_k and slow_dress and todo.size() <= 9 and not todo.is_empty():
		# all he can see stands: the next row, still out of sight, is set out a little a picture (ValleyScatter.dress_slowly)
		_wanted[todo[0]] = want[todo[0]]
		scatter.dress_slowly(todo[0], want[todo[0]], DRESS_US)
	if scatter.busy != null:
		todo = []
	for k in todo:
		scatter.dress(k, want[k])
		_wanted[k] = want[k]
		built += 1
		if Time.get_ticks_usec() - t0 > (14000 if aloft.out_k >= 1.0 else 6000):      # (in the dark nothing else is drawn)
			break
	# new scenery only appears at the view's edge: keep the still shadows meanwhile and redraw at most twice a second
	# (round 3 fix: every built chunk dropped them = a live march over the whole screen, ~20 times a second in flight)
	if built > 0:
		_hf_added = true
	_hf_wait -= get_process_delta_time()
	if _hf_added and _hf_wait <= 0.0:
		hf.mark_added()
		_hf_added = false
		_hf_wait = 0.5
	# the square only grows in 64 m steps and shrinks once it is well too big (speed changes the zoom all the time)
	var want_ext := clampf(view * 2.6, 130.0, 600.0)      # the 3/4 view sees about 2.5 x its height of ground
	var grid := 64.0
	var sq_at := fc
	if hf.exact and ship == null:
		# 01-01: as small as the view allows, so a cell is ~10 cm close up instead of 20; what is to spare lies towards the sun,
		# where the shadows come from
		var vs := get_viewport().get_visible_rect().size
		var seen := (view * vs.x / maxf(vs.y, 1.0) + view * 1.5) * 0.707
		want_ext = clampf(seen + 30.0, 90.0, 600.0)
		grid = 32.0
		var sl := Vector2(_sun_at.x, _sun_at.z)
		if sl.length() > 0.02:
			sq_at += sl.normalized() * clampf((_hf_ext - seen) * 0.5 - 8.0, 0.0, 24.0)
		hf.wall_y0 = _flat_y0(fc)
	if want_ext > _hf_ext or want_ext < _hf_ext * 0.7:
		_hf_ext = minf(ceilf(want_ext / grid) * grid, 640.0)
	var ext := _hf_ext
	var top: float = land.shadow_top(fc, ext)         # 140 over the valley; the flying ship is not in the buffer (its own shadow map)
	# the square moves in 8 m steps, not every texel: each move redraws the buffer and drops the still-shadow bake
	# for a few frames (a costly live march that also looks a touch different = the shadows "tripping" as you walk)
	var step := 8.0 if ship == null else 24.0
	# far up nothing that casts a shadow is bigger than a pixel, and the square moves on every frame: off (12-31)
	if ground.planet != null and hf.mode != "baked":
		var up: float = flight.alt if flight.phase == "air" else 0.0
		if hf.mode == "live" and up > 1600.0:
			hf.set_mode("off")
			_hf_off = true
		elif _hf_off and up < 1450.0:
			hf.set_mode("live")
			_hf_off = false
	hf.slack = land.slack(fc, ext)
	if not aloft.on:                     # (at NOWHERE there is no sun shadow: the square of heights stays out in the world, or her own hull went dull)
		hf.frame((sq_at / step).round() * step, ext + step, top, 90.0)


## the walls' shade (HeightField.walls) is kept as heights over 24 m, so it is for flat places; in the hills the walls march
func _flat_y0(at: Vector2) -> float:
	var lo := 1.0e9
	var hi := -1.0e9
	for i in 5:
		for j in 5:
			var y := ground.height_at(at.x + (i - 2) * 24.0, at.y + (j - 2) * 24.0)
			lo = minf(lo, y)
			hi = maxf(hi, y)
	return floorf(lo) - 1.0 if hi - lo < 7.0 else -1000.0


# ------------------------------------------------------------------ time of day (style guide strips)
const KEYS := [
	# hour, sun colour, sky fill, shade, bounce, grade, haze, background (display space: the pipeline shows colours as written)
	[4.5, Color(0.22, 0.27, 0.44), Color(0.20, 0.24, 0.38), Color(0.12, 0.13, 0.24), Color(0.10, 0.10, 0.14), Color(0.86, 0.92, 1.08), 0.25, Color(0.06, 0.07, 0.12)],
	[6.0, Color(0.95, 0.58, 0.42), Color(0.38, 0.38, 0.56), Color(0.24, 0.21, 0.44), Color(0.35, 0.28, 0.26), Color(1.0, 0.93, 0.93), 0.35, Color(0.55, 0.50, 0.55)],
	[8.5, Color(0.98, 0.82, 0.62), Color(0.36, 0.42, 0.60), Color(0.26, 0.26, 0.50), Color(0.50, 0.38, 0.28), Color(1.0, 1.0, 1.0), 0.18, Color(0.78, 0.72, 0.62)],
	[13.0, Color(1.00, 0.92, 0.78), Color(0.38, 0.44, 0.62), Color(0.28, 0.28, 0.52), Color(0.52, 0.40, 0.30), Color(1.0, 1.0, 1.0), 0.15, Color(0.80, 0.76, 0.66)],
	[17.5, Color(1.05, 0.74, 0.48), Color(0.36, 0.38, 0.58), Color(0.26, 0.22, 0.48), Color(0.54, 0.38, 0.26), Color(1.02, 0.97, 0.92), 0.2, Color(0.80, 0.64, 0.50)],
	[19.3, Color(1.08, 0.66, 0.40), Color(0.34, 0.34, 0.54), Color(0.22, 0.20, 0.44), Color(0.48, 0.32, 0.24), Color(1.0, 0.96, 0.94), 0.26, Color(0.60, 0.48, 0.44)],
	[20.4, Color(0.30, 0.30, 0.50), Color(0.26, 0.27, 0.44), Color(0.16, 0.16, 0.30), Color(0.16, 0.14, 0.18), Color(0.9, 0.92, 1.05), 0.28, Color(0.14, 0.14, 0.22)],
	[21.5, Color(0.22, 0.27, 0.44), Color(0.20, 0.24, 0.38), Color(0.12, 0.13, 0.24), Color(0.10, 0.10, 0.14), Color(0.86, 0.92, 1.08), 0.25, Color(0.06, 0.07, 0.12)],
	[28.5, Color(0.22, 0.27, 0.44), Color(0.20, 0.24, 0.38), Color(0.12, 0.13, 0.24), Color(0.10, 0.10, 0.14), Color(0.86, 0.92, 1.08), 0.25, Color(0.06, 0.07, 0.12)],
]


## Grigor 12-23 NOTE ("the transition between different times of the day should be more gradual visually too"):
## the keys used to ease in and out one by one (smoothstep: the colours stood still at every key, then rushed to the
## next one); now one smooth curve runs through all of them (Hermite, slopes from the neighbours), no stops.
func _key(h: float) -> Array:
	var t := fmod(h, 24.0)
	if t < KEYS[0][0]:
		t += 24.0
	var n := KEYS.size()
	for i in n - 1:
		var a: Array = KEYS[i]
		var b: Array = KEYS[i + 1]
		if t >= a[0] and t <= b[0]:
			var span: float = float(b[0]) - float(a[0])
			var u: float = (t - float(a[0])) / span
			var u2 := u * u
			var u3 := u2 * u
			var h00 := 2.0 * u3 - 3.0 * u2 + 1.0
			var h10 := u3 - 2.0 * u2 + u
			var h01 := -2.0 * u3 + 3.0 * u2
			var h11 := u3 - u2
			var out := [t]
			for j in range(1, a.size()):
				var ma: Variant = _slope(i, j) * span
				var mb: Variant = _slope(i + 1, j) * span
				var v: Variant = a[j] * h00 + ma * h10 + b[j] * h01 + mb * h11
				if v is Color:
					var c: Color = v
					v = Color(maxf(c.r, 0.0), maxf(c.g, 0.0), maxf(c.b, 0.0), c.a)
				out.append(v)
			return out
	return KEYS[0]


func _slope(i: int, j: int) -> Variant:
	if i <= 0 or i >= KEYS.size() - 1:
		return KEYS[i][j] * 0.0
	return (KEYS[i + 1][j] - KEYS[i - 1][j]) * (1.0 / (float(KEYS[i + 1][0]) - float(KEYS[i - 1][0])))


func _day(delta: float) -> void:
	if time_run:
		hour = fmod(hour + delta / hour_s * (play.testing.clock if play != null and play.testing != null else 1.0), 24.0)
	var e := sin((hour - 6.0) / 14.0 * PI)          # sun height -1..1 (sunrise 6:00, sunset 20:00)
	var az := (hour - 6.0) / 14.0 * PI
	var d := Vector3(cos(az) * 0.8, maxf(e, 0.0) * 0.55 + 0.10, 0.45 - sin(az) * 0.3).normalized()   # V3 drama: a lower sun all day = long shadows
	if e < -0.02:
		# moonlight from up left, on the camera's side
		d = Vector3(-0.45, 0.8, 0.35).normalized()
	night = clampf((0.25 - e) * 4.0, 0.0, 1.0)      # lamps come on in the golden hour
	ground.mat.set_shader_parameter("pad_lit", night)
	ground.far_mat.set_shader_parameter("pad_lit", night)
	var k := _key(hour)
	# Grigor 12-23 NOTE (06:08, "more gradual"): at 05:55 and 20:05 the light swapped from the moon to the sun in one
	# frame: every shadow jumped round and the low sun was at full strength straight away. Now the direct light fades
	# out into a shadowless twilight before the swap and fades back in after it (dawn/dusk: the sky carries the light).
	var w := smoothstep(-0.02, 0.28, e) if e >= -0.02 else smoothstep(-0.02, -0.15, e)
	_sun = d
	_sun_at = d
	RenderingServer.global_shader_parameter_set("sun_dir", d)
	CaptainSprite.sun = d
	CaptainSprite.sun_k = (0.3 if e < -0.02 else 0.85 * clampf(e * 6.0 + 0.2, 0.0, 1.0)) * w     # faint moon shadows at night
	if opts.get("pshadow", "1") == "0":
		CaptainSprite.sun_k = 0.0
		CaptainSprite.lamps = []
	# before the swap the direct light is the MOON's (it was taking the dawn's orange: orange light from the moon side)
	var direct: Color = (k[1] if e >= -0.02 else KEYS[0][1]) * w
	var shut: float = storm.shade() if storm != null else 0.0
	if shut > 0.0:                                # dust, rain clouds or fog take the sun: weaker light, fainter shadows
		var sd: float = 1.0 - shut
		direct *= sd
		CaptainSprite.sun_k *= sd
	RenderingServer.global_shader_parameter_set("sun_color", direct * (mood.tint("sun") if mood != null else Color.WHITE))
	# (a closed sky spreads part of what it takes from the sun: grey, not dark)
	RenderingServer.global_shader_parameter_set("sky_color", (k[2] + k[1] * ((1.0 - w) * 0.45 * clampf(e * 8.0 + 1.6, 0.0, 1.0))) * (1.0 + 0.55 * (storm.rain_node.shade() if storm != null else 0.0)) * (mood.tint("sky") if mood != null else Color.WHITE))
	RenderingServer.global_shader_parameter_set("shade_color", k[3])
	RenderingServer.global_shader_parameter_set("bounce_color", k[4])
	_env.background_color = (k[7] as Color).lerp(ShipAloft.DARK, aloft.out_k)
	if d.distance_to(_sun_last) > 0.01:
		_sun_last = d
		hf.sun_changed()
	var gr: Color = k[5]
	for m in _pieces_mats:
		var o: Array = aloft.shade(m, gr, k[7], k[6])
		m.set_shader_parameter("grade", Vector4(o[0].r, o[0].g, o[0].b, o[2]))
		m.set_shader_parameter("haze_col", Vector3(o[1].r, o[1].g, o[1].b))


# ------------------------------------------------------------------ glow halos round the lamps (light beauty)
var _halo: MultiMeshInstance3D


func _halos(gp: Array, gc: Array) -> void:
	if _halo == null:
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = q
		mm.instance_count = 16
		_halo = MultiMeshInstance3D.new()
		_halo.multimesh = mm
		var m := ShaderMaterial.new()
		m.shader = load("res://pixel/glow_halo.gdshader")
		_halo.material_override = m
		_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_halo.extra_cull_margin = 2000.0
		add_child(_halo)
	var mm2 := _halo.multimesh
	var n := 0
	for i in gp.size():
		var c: Vector4 = gc[i]
		var p: Vector4 = gp[i]
		if c.x + c.y + c.z < 0.05 or c.w < 0.0:          # (flicker below 0: light with no lamp to see, as daylight in the cave)
			continue
		var size := clampf(p.w * 0.32, 1.2, 6.0)
		mm2.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(size, size, size)), Vector3(p.x, p.y, p.z)))
		mm2.set_instance_color(n, Color(c.x * 0.32, c.y * 0.32, c.z * 0.32, c.w))
		n += 1
	mm2.visible_instance_count = n


# ------------------------------------------------------------------ lamps, wind, clouds, people bending the grass
func _lamp_channel(l: Array) -> float:
	return float(_still_ch.get(l[0], 0))


func _shared(delta: float) -> void:
	var at: Vector3 = rig.target.global_position
	var lamps := []
	for l in _glow_fixed:
		lamps.append([at.distance_to(l[0]), l])
	if walk_in:
		for l in walk_in.lamps():
			lamps.append([at.distance_to(l[0]) - 30.0, l])      # the room's own lamps first while inside
	# the parked ship: red nav lights at the pod tips, the open ramp glowing warm
	if _parked and (play == null or play.ship_lights()):
		var s := _ship_at
		for o in sk.nav:
			lamps.append([at.distance_to(s + o[0]), [s + o[0], (Color(1.0, 0.12, 0.08) if o[1] else Color(0.10, 1.0, 0.25)) * 1.4 * night, sk.nav_r, 0.0]])
		if ramp_open:
			lamps.append([at.distance_to(s), [s + sk.ramp_glow, Color(1.0, 0.7, 0.35) * 2.2 * maxf(night, 0.15), sk.glow_r, 0.02]])
	for e in fleet.standing():
		for o in e[1].nav:
			lamps.append([at.distance_to(e[0] + o[0]), [e[0] + o[0], (Color(1.0, 0.12, 0.08) if o[1] else Color(0.10, 1.0, 0.25)) * 1.4 * night, e[1].nav_r, 0.0]])
		if e[2]:
			lamps.append([at.distance_to(e[0] + e[1].foot), [e[0] + e[1].ramp_glow, Color(1.0, 0.7, 0.35) * 2.2 * maxf(night, 0.15), e[1].glow_r, 0.02]])
	if land.traffic != null:
		for l in land.traffic.lamps(night):
			lamps.append([at.distance_to(l[0]), l])
	if play:
		for l in play.lamps():
			lamps.append([at.distance_to(l[0]), l])
	lamps.sort_custom(func(a, b): return a[0] < b[0])
	var gp := []
	var gc := []
	var lit := maxf(night, 0.9 * storm.gloom()) if storm != null else night      # Halden puts its lamps on in a sandstorm
	var dark := clampf(lit * 1.2 + 0.08, 0.08, 1.0)
	var shm := 0           # the nearest 3 lamps marked as shadow casters (entry [5]) trace their light on the ground
	var shn := 0
	var gk := PackedFloat32Array()
	gk.resize(16)
	hf.lamps_lit = lit > 0.12
	hf.lamps_out = lit < 0.02
	for i in mini(16, lamps.size()):
		var l: Array = lamps[i][1]
		if hf.lamps_ok and i < 16:
			gk[i] = _lamp_channel(l)
		if gk[i] < 0.5 and shn < 3 and night > 0.25 and l.size() > 5 and l[5]:
			shm |= 1 << i
			shn += 1
		gp.append(Vector4(l[0].x, l[0].y, l[0].z, l[2]))
		var c: Color = l[1] * (1.0 if l.size() > 4 and l[4] else dark)
		gc.append(Vector4(c.r, c.g, c.b, l[3]))
	_halos(gp, gc)
	if rich:
		rich.tick(lit, night)
	(_halo.material_override as ShaderMaterial).render_priority = 111 if storm != null and storm.hazy() and not in_cave_dark else 0   # glows through dust, rain and fog
	while gp.size() < 16:
		gp.append(Vector4.ZERO)
		gc.append(Vector4.ZERO)
	if storm != null:
		storm.rain_node.lamps(gp, gc, mini(16, lamps.size()))
	_cloud_off += Vector2(-3.0, 1.2) * delta
	var wind := Vector4(1, 0, 0.35 + 0.15 * sin(Time.get_ticks_msec() * 0.0002), 0)
	if storm != null:
		wind.z = maxf(wind.z, 1.15 * storm.wind_here())
	if opts.has("blow"):
		wind.z = float(opts["blow"])          # (link blow=1: as hard as that, whatever the weather)
	# the wind's own clock runs faster the harder it blows: gusts roll faster without a jump (shaders/tree_sway.gdshaderinc)
	_wind_t = fposmod(_wind_t + delta * (0.72 + 0.8 * wind.z), 7200.0)
	wind_now = wind
	RenderingServer.global_shader_parameter_set("tree_wind", Vector4(wind.x, wind.y, wind.z if opts.get("treewind", "1") != "0" else 0.0, _wind_t))
	if bits != null:
		_bits_look -= delta
		if _bits_look <= 0.0 and mood != null and _want_mid != Vector2.ZERO:
			_bits_look = 1.1
			bits.shares = mood.lands(Vector3(_want_mid.x, 0, _want_mid.y))
		var gs: Vector2 = pixel.low_size() if pixel != null else Vector2(9, 16)
		# (the camera's own size: in flight it sees two to three times as far as rig.size says)
		bits.follow(_want_mid, rig.camera.size, float(gs.x) / maxf(gs.y, 1.0), wind, _wind_t, delta, walk_in != null and walk_in.cave_fade() > 0.6 or aloft.out_k > 0.9, in_air())
	var push := []
	if ship and not _parked:
		var alt := flight.alt
		var r := clampf(40.0 - alt * 0.5, 0.0, 40.0)
		var tp: Vector3 = _fly_focus.global_position if _fly_focus else ship.global_position
		push.append(Vector4(tp.x, tp.z, r, clampf(1.6 - alt * 0.04, 0.0, 1.6)))
	_blown = not push.is_empty() and push[0].z > 0.0
	while push.size() < 4:
		push.append(Vector4.ZERO)
	for m in _pieces_mats:
		m.set_shader_parameter("glow_p", gp)
		m.set_shader_parameter("glow_c", gc)
		m.set_shader_parameter("glow_n", mini(16, lamps.size()))
		if hf.exact:
			m.set_shader_parameter("glow_k", gk)
		m.set_shader_parameter("glow_sh", shm if opts.get("glowsh", "1") != "0" else 0)
		m.set_shader_parameter("wind", wind)
		m.set_shader_parameter("cloud", Vector4(_cloud_off.x, _cloud_off.y, 0.35, 0.0 if aloft.on else 0.28 * (1.0 - night)))      # (no cloud goes over the empty spot her rooms stand at)
		m.set_shader_parameter("pushers", push)
		m.set_shader_parameter("night", lit)
	# people's shadows are their own pictures now (CaptainSprite._place_shadow, Grigor 12-22 NOTE); the captain's old
	# capsule is off (link capsule=1 brings it back)
	RenderingServer.global_shader_parameter_set("cap0", Vector4(captain.global_position.x, captain.global_position.y, captain.global_position.z, 0.3) if captain.visible and opts.get("capsule", "0") == "1" else Vector4.ZERO)
	var sl := []
	for i in mini(16, lamps.size()):
		var l: Array = lamps[i][1]
		var c: Color = l[1] * (1.0 if l.size() > 4 and l[4] else dark)
		sl.append([l[0], float(l[2]), (c.r + c.g + c.b) / 3.0])
	CaptainSprite.lamps = sl if opts.get("pshadow", "1") != "0" else []
	if pshadows:
		pshadows.camera = rig.camera
		pshadows.focus = captain.global_position


func _make_fx() -> void:
	# smoke from the wreck: soft pixel puffs drifting with the wind
	var w := ValleyMap.WRECK
	_fire = CPUParticles3D.new()
	_fire.position = Vector3(w.x - 4, ground.height_at(w.x, w.y) + 3.0, w.y + 2)
	_fire.amount = 40
	_fire.lifetime = 9.0
	_fire.preprocess = 9.0
	_fire.direction = Vector3(0, 1, 0)
	_fire.spread = 12.0
	_fire.gravity = Vector3(1.2, 1.4, -0.4)
	_fire.initial_velocity_min = 2.0
	_fire.initial_velocity_max = 3.5
	_fire.scale_amount_min = 1.0
	_fire.scale_amount_max = 1.8
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.4))
	sc.add_point(Vector2(1, 2.6))
	_fire.scale_amount_curve = sc
	var q := QuadMesh.new()
	q.size = Vector2(5, 5)            # puff size in the mesh (particle scale is not applied to billboards here)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for j in 16:
		for i in 16:
			var dd := Vector2(i - 7.5, j - 7.5).length() / 7.5
			img.set_pixel(i, j, Color(1, 1, 1, clampf(1.0 - dd, 0.0, 1.0) * 0.8))
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	q.material = m
	_fire.mesh = q
	var gr := Gradient.new()
	gr.set_color(0, Color(0.30, 0.27, 0.25, 0.8))
	gr.add_point(0.35, Color(0.48, 0.45, 0.43, 0.55))
	gr.set_color(gr.get_point_count() - 1, Color(0.66, 0.64, 0.62, 0.0))
	_fire.color_ramp = gr
	add_child(_fire)
	# the camp fire in the clearing: small flames licking up, a thin smoke above
	var cf := ValleyScatter.camp_fire()
	var cy := ground.height_at(cf.x, cf.y)
	for kind in ["flame", "smoke"]:
		var pf := CPUParticles3D.new()
		pf.position = Vector3(cf.x, cy + (0.15 if kind == "flame" else 1.0), cf.y)
		pf.amount = 18 if kind == "flame" else 14
		pf.lifetime = 0.7 if kind == "flame" else 5.0
		pf.preprocess = pf.lifetime
		pf.direction = Vector3(0, 1, 0)
		pf.spread = 15.0
		pf.gravity = Vector3(0.3, 0.8, -0.1) if kind == "smoke" else Vector3(0, 1.5, 0)
		pf.initial_velocity_min = 0.6 if kind == "flame" else 0.6
		pf.initial_velocity_max = 1.2 if kind == "flame" else 1.0
		pf.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		pf.emission_sphere_radius = 0.18
		var pq := QuadMesh.new()
		pq.size = Vector2(0.45, 0.6) if kind == "flame" else Vector2(1.4, 1.4)
		pq.material = m
		pf.mesh = pq
		var pg := Gradient.new()
		if kind == "flame":
			pg.set_color(0, Color(1.0, 0.92, 0.55, 1.0))
			pg.add_point(0.4, Color(1.0, 0.55, 0.15, 0.9))
			pg.set_color(pg.get_point_count() - 1, Color(0.8, 0.2, 0.05, 0.0))
		else:
			pg.set_color(0, Color(0.42, 0.40, 0.38, 0.0))
			pg.add_point(0.2, Color(0.50, 0.48, 0.46, 0.35))
			pg.set_color(pg.get_point_count() - 1, Color(0.62, 0.60, 0.58, 0.0))
		pf.color_ramp = pg
		add_child(pf)
	# fireflies over the creek and the forest edge at night
	_flies = CPUParticles3D.new()
	_flies.amount = 130
	_flies.lifetime = 6.0
	_flies.preprocess = 6.0
	_flies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_flies.emission_box_extents = Vector3(42, 2, 42)
	_flies.direction = Vector3(0, 1, 0)
	_flies.spread = 180.0
	_flies.gravity = Vector3.ZERO
	_flies.initial_velocity_min = 0.2
	_flies.initial_velocity_max = 0.8
	var q2 := QuadMesh.new()
	q2.size = Vector2(0.22, 0.22)
	var m2 := StandardMaterial3D.new()
	m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m2.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m2.albedo_color = Color(1.0, 0.92, 0.45)
	m2.vertex_color_use_as_albedo = true
	q2.material = m2
	_flies.mesh = q2
	var g2 := Gradient.new()
	g2.set_color(0, Color(1, 0.9, 0.4, 0))
	g2.add_point(0.3, Color(1, 0.95, 0.5, 1))
	g2.add_point(0.7, Color(1, 0.9, 0.4, 0.2))
	g2.set_color(g2.get_point_count() - 1, Color(1, 0.9, 0.4, 0))
	_flies.color_ramp = g2
	add_child(_flies)
	# live animals (Blender sheets): grazer herds by the pad and down by the creek, wreck crows circling high over
	# the wreck (seen from far off, they lead you to it)
	critters = Critters.new()
	critters.name = "Critters"
	add_child(critters)
	critters.setup(self, [[Vector2(-29, 71), 4], [Vector2(200, 214), 6]], w)   # one in sight below the pad, one by the creek
	fauna = Fauna.new()
	fauna.name = "Fauna"
	add_child(fauna)
	fauna.setup(self)


# ------------------------------------------------------------------ the Brask: a picture parked, live 3D in the air
func _take_off(now := false) -> void:
	ramp_open = false
	_ramp_move = 0.0
	if not _parked:
		return
	_make_ship()
	_make_core()
	core.pos = Vector2(_ship_at.x, _ship_at.z)
	core.y = _ship_at.y
	core.h = 0.0
	core.vy_goal = 6.0
	if _rover_away():
		hud.toast("The rover rides along in the hold.", 3.5)
	_landing = false
	_up_there()
	if now:
		core.y += float(opts.get("falt", "60"))
		core.vy_goal = null


## her flying picture
func _make_ship() -> void:
	# Grigor 12-21 04:11Z "have it all true pixel game": she flies as pre-rendered pixel turns (BraskSprite). The old
	# live 3D ship (245k vertices, the take-off/landing crashes on his iPhone) only with link ship3d=1.
	if opts.get("ship3d", "0") == "1":
		if _brask_script == null:
			_brask_script = load(BRASK_PATH)
		ship = _brask_script.new()
	else:
		ship = BraskSprite.new()
		ship.pieces = pieces
		ship.data = sk.fly
		if opts.get("lean", "1") != "0":       # her lean shows (12-25 "the 3D and the inertia"); link lean=0 = level only
			ship.lean_data = sk.lean
	ship.name = sk.title
	ship.solid_below = -1000.0       # no walk collision while she flies (the pixel valley walks on the picture's outline)
	ship.merge_static = opts.get("merge", "1") != "0"   # parts that keep still draw as a few merged meshes (~300 draws down to ~10)
	add_child(ship)
	ship.tilt = 1.0                   # she lifts off on her pods pointing down (hover); they follow the flight model
	ship.set_tilt_goal(1.0)


## what flies her: the flight model with her numbers
func _make_core() -> void:
	core = FlightCore.new()
	core.P = sk.profile()
	core.ground = func(x: float, z: float) -> float: return ground.height_at(x, z)
	core.s2g = func(v: Vector2) -> Vector2:
		var r := Vector3(rig.camera.global_basis.x.x, 0, rig.camera.global_basis.x.z).normalized()
		var u := Vector3(-rig.camera.global_basis.z.x, 0, -rig.camera.global_basis.z.z).normalized()
		var g := r * v.x - u * v.y
		return Vector2(g.x, g.z)
	# Grigor 12-20: "for flight, it should be directional ... the way I had it in the previous" (Version 2): push the
	# stick the way she should go on screen and she turns and flies there; CLIMB / DESCEND stay on the rocker.
	# Link dir=0 = the nose-relative stick (up = forward, sides turn) of 12-19.
	core.directional = bool(_fly_pick.get("dir", opts.get("dir", "1") == "1"))
	core.coupled = bool(_fly_pick.get("cpl", true))     # (not set_coupled: that would pin the height to the pad)
	# Grigor 12-21 02:13Z: the Version 2 flying "was pretty good". The turn numbers are V2's again (turn 0.27 rad/s
	# directional, 0.19 nose-relative, yaw_damp 0.6, descend 4 m/s): a heavy ship that swings round slowly. The
	# 12-19 lift fix stays (it was the real cause of his "up/down inverted": the V2 lift engines took ~1 s to spool, so
	# DOWN kept her climbing for almost 2 s): spool 0.3, v_gain 3.5, min_lift -0.8. Link tune=v3 = the 12-20 numbers.
	if opts.get("tune", "v2") == "v3":
		core.P.turn = 0.5
		core.P.rel_turn = 0.42
		core.P.yaw_damp = 1.3
		core.P.climb_down = 5.5
	core.P.spool = 0.3
	core.P.v_gain = 3.5
	core.P.min_lift = -0.8
	# Grigor 12-25 23:39-23:40Z: "I liked the feeling and controls of flying in v1", "The 3D and the inertia the most".
	# V3's flight model, sticks and modes ARE Version 1's (v227: left = go that way, right = height + slide, FLIGHT right
	# = throttle, left = turn + nose). What V3 changed was the lift engines' weight (12-19 fix above). V1 weight back,
	# as far as his 12-19 "not inverted" line allows: spool 0.5 s, v_gain 2.6, min_lift -0.45. Measured on the core: DOWN
	# after a full climb sinks after 0.97 s (V1 1.7 s = his "inverted" feel, today 0.7 s); let go and she settles 3.7 m
	# on. Link v1=0 = today's numbers.
	if opts.get("v1", "1") == "1":
		core.P.spool = 0.5
		core.P.v_gain = 2.6
		core.P.min_lift = -0.45
	# Grigor 12-25 23:37Z: "in flying mode it should be faster and be able to go higher". FLIGHT only (HOVER as it was):
	# top 140 -> 230 m/s with a long build-up (~30 s to the top), wider turns at speed, the same early braking; the
	# ceiling is FLY_CEIL in FLIGHT, HOVER_CEIL in HOVER. Link fast=0 = the old numbers.
	if opts.get("fast", "1") == "1":
		core.P.flight_top = FLY_TOP
		core.P.flight_acc = sk.top_acc
		core.P.turn_hi = sk.top_turn
	if sk.nimble:                        # a small ship answers sooner (V1's Mule), still with a little weight in the lift
		core.P.spool = 0.35
		core.P.v_gain = 3.0
		core.P.min_lift = -0.6
	_gear_up = false
	_gear_nag = false


## the rover in her hold is part of her while she is the flying picture: gone with her, back with her inside
func _rover_away() -> bool:
	if rover == null or rover.aboard or not sk.rover_fits or rover_zone() != "hold":
		return false
	_rover_hold = [rover.position - _ship_at, rover.heading]     # she carries it: gone with her, back on landing
	rover.visible = false
	rover.process_mode = Node.PROCESS_MODE_DISABLED
	rover.position = Vector3(0, -500, 0)
	return true


func _rover_back() -> void:
	if _rover_hold == null or rover == null:
		return
	rover.position = _ship_at + _rover_hold[0]
	rover.position.y = rover_ground(rover.position.x, rover.position.z)
	rover.heading = _rover_hold[1]
	rover.visible = true
	rover.process_mode = Node.PROCESS_MODE_INHERIT
	_rover_hold = null


## from here on she is a picture in the sky over core.pos, the view on her
func _up_there() -> void:
	_parked = false
	_stand_up()
	pieces.drop_chunk(_ship_key)     # Grigor 12-21 NOTE: "I took off and it left a copy of my ship on the ground"
	_pose = ""
	hf.mark_dirty()
	captain.visible = false
	cs.visible = false
	if _fly_focus == null:
		_fly_focus = Node3D.new()
		_fly_focus.name = "FlyFocus"
		add_child(_fly_focus)
	# where she stands, not ship.position: that one can still say the origin for a frame, and V3World then took the
	# marker on Halden for reached, far away in the valley (play_job_run_test, the flight home)
	_fly_focus.position = _ship_at + Vector3(0, sk.mid, 0)
	rig.target = _fly_focus
	flight.phase = "air"


var _land_pending := false
const PAD_CLEAR := 12.0         # m: she slides over to a pad's middle no lower than this
var _pad_clear := PAD_CLEAR
var _pad_snap := false
var _pad_at := Vector2.ZERO      # the pad centre she lines up on


func _land() -> void:
	if core == null or _landing or aloft.busy():
		return
	# she must fit where she sets down (Grigor 12-21 NOTE, landed on the balanced rock; the slice play-through: roofs,
	# the creek): land_blocked() below is the rule, play.land_check adds water + the rover, Ines says where open ground is.
	# Hovering, the spot is under her now; moving, she first brakes to a stop and the check runs there (_land_check)
	_land_pending = play != null and core != null and opts.get("land_any", "0") != "1"
	if _land_pending and _pad_target() != null:
		_land_pending = false             # over a pad: the pad is made for her, she lines up on its middle
	if _land_pending and core.speed() < 3.0 and core.mode == "hover" and not core.locked():
		_land_pending = false
		var chk: Dictionary = play.land_check(core.pos)
		if not chk["ok"]:
			ines_says(play.land_refusal(core.pos, chk["why"]), 5.0)
			return
	if aloft.on:                          # she does all of it herself
		core.take_pilot(false)
		core.dest = null
		_gear_up = false
	elif core and core.pilot:
		pilot_off(false)
	if steps and _gear_up:
		ines_says("Captain, the gear's still up!", 4.0)
	elif not steps:
		_gear_up = false
	if ctl:
		ctl.alt_set = null
		ctl.clear_goto()
	_landing = true
	core.heading_goal = 0.0
	core.no_turn = true
	core.stop = true
	# Grigor 12-25 NOTE: "When landing and there is a pad within 10 meters of where the ship is going to land, let the
	# ship adjust and land right in the middle of the pad", and 23:22Z: tap the pad, she flies there, LAND, and "if the
	# position is within the square of the pad, it finds the center of the pad and lands in the center". Anywhere over
	# the square or within 10 m of its kerb: she climbs clear of the pad gear, slides over the middle, then comes down
	# (link padsnap=0 = off)
	var pt = _pad_target()
	_pad_snap = pt != null and core.pos.distance_to(pt) > 0.3
	if pt != null:
		_pad_at = pt
	if _pad_snap:
		var taken: String = fleet.in_way(ValleyMap.pad_under(core.pos)) if ValleyMap.pad_under(core.pos) != null else ""
		_pad_clear = PAD_CLEAR if taken == "" else 22.0          # over the ship that stands there
		ines_says("Pad's right here, lining her up on it." if taken == "" else "The %s has the pad. I'll put us down beside it." % taken, 3.5)


func _pad_target():
	if opts.get("padsnap", "1") == "0" or core == null:
		return null
	var pad = ValleyMap.pad_under(core.pos)
	if pad != null and fleet.in_way(pad) != "":
		return fleet.spot_beside(pad)     # another of his ships stands on it: the ground beside it
	return pad


## what stops her setting down at xz (her hull outline, nose east: sk.half), or "" if it is open
func land_blocked(at: Vector2) -> String:
	if fleet.in_way(at) != "":
		return "another ship"
	if at.length() < ValleyMap.PAD_R * 0.5:
		return ""                     # the pad is made for her
	var hr := Rect2(sk.half.position + at, sk.half.size)
	if CaveSite.rect.grow(4.0).intersects(hr) or at.distance_to(ValleyMap.MESA) < 45.0 + sk.half.size.x * 0.5:
		return "hollow ground under her" if CaveSite.rect.grow(4.0).intersects(hr) else "rock under her"
	var gy := ground.height_at(at.x, at.y)
	var lo := gy
	var hi := gy
	for ix in int(hr.size.x / sk.step) + 1:
		for iz in int(hr.size.y / sk.step) + 1:
			var p := Vector3(hr.position.x + ix * sk.step, 0.0, hr.position.y + iz * sk.step)
			p.y = ground.height_at(p.x, p.z)
			lo = minf(lo, p.y)
			hi = maxf(hi, p.y)
			for r in scatter.solids:
				if r.has_point(Vector2(p.x, p.z)):
					return "something in the way"
			if play != null and play.props != null:
				# her belly clears small stones and her gear straddles them: only big rocks and machines stop her
				for e in play.props.near(Vector2(p.x, p.z), 8.0):
					if e["cls"] != "brush" and e["cls"] != "cactus" and (float(e["h"]) >= sk.rock_h or float(e["r"]) >= sk.rock_r) \
							and Vector2(p.x, p.z).distance_to(e["pos"]) < float(e["r"]) + 1.0:
						return "rocks under her"
			if not scatter.cave_walkable(p.x, p.z):
				return "rock under her"
	if hi - lo > sk.rise:
		return "too steep"
	return ""


## Version 2's gear and pods: AUTO = gear up above 30 m, down below (and for landing); the gear only moves above 4 m.
## The pods follow the flight model (down in hover, tipping forward with speed, swung aft in FLIGHT).
func _gear_and_pods(dt: float) -> void:
	if core == null:
		return
	var hl = hull()
	if not _landing and not steps:
		_gear_up = flight.alt >= ALIGN_ALT or (_gear_up and flight.alt >= GEAR_MIN)
	if steps and not _gear_up and not _gear_nag and core.mode == "hover" and core.speed() > core.htop() * 0.9 and flight.alt >= GEAR_MIN:
		_gear_nag = true
		ines_says("Gear's still down, Captain. Fold her legs and she'll go faster.", 4.0)
	var goal := 1.0 if _gear_up else 0.0
	if opts.get("gear", "1") == "0":
		goal = 0.0
	if goal > hl.gear and flight.alt < GEAR_MIN - 0.01:
		goal = hl.gear
	hl.gear = move_toward(hl.gear, goal, dt / GEAR_TIME)
	# Grigor NOTE 12-30 r1798609847216: in HOVER, legs down she stays careful, legs up she can go much faster
	core.hover_scale = lerpf(HOVER_GEAR_DOWN, HOVER_GEAR_UP, hl.gear)
	hl.set_tilt_goal(0.0 if aloft.levelling() else core.pods())


## the HOVER / FLIGHT button between the sticks, CPL / DEC and DIR / REL above it in hover (Version 2)
func flight_pills() -> Array:
	if core == null or _landing:
		return []
	var out := []
	var lab := "HOVER"
	if core.locked():
		lab = "TO FLIGHT" if core.ho_dir > 0 else "TO HOVER"
	elif core.mode == "flight":
		lab = "FLIGHT"
	out.append({"id": "f_mode", "label": lab, "on": core.mode == "flight" or core.locked(), "off": core.locked()})
	if core.mode == "hover" and not core.locked():
		out.append({"id": "f_cpl", "label": "CPL" if core.coupled else "DEC", "on": not core.coupled})
		out.append({"id": "f_dir", "label": "DIR" if core.directional else "REL", "on": not core.directional})
	return out


## Ines takes the controls (Version 2: she flew when he stood up). She flies to his waypoint, or holds course.
func pilot_on() -> void:
	if core == null or core.pilot and not aloft.on:
		return
	var wp = map_marker()                # his marker, set on the world or on the device's map
	core.take_pilot(true)
	core.dest_hover = INES_HOVER         # Grigor 12-31: "get to that location and hover ... at around 300 meters"
	_ines_landing = false
	# Ines brings her over ground she can set down on, near his marker (slice polish 12-21: "Halden Flats" put her
	# over the roofs, and LAND then said no)
	if wp != null and play != null and not play.land_check(wp)["ok"]:
		var q = play.land_near(wp, 120.0)
		if q != null:
			wp = q
	core.dest = wp
	core.arrived = false
	_pilot_t = 0.0
	if ctl:
		ctl.clear_goto()
		ctl.alt_set = null
	if wp != null:
		var nm: String = play.world.waypoint_name if play.world.waypoint == wp and play.world.waypoint_name != "" else "your marker"
		ines_says("I have her, captain. Taking us to %s." % nm, 4.5)
	else:
		ines_says("I have her, captain. Holding this heading.", 4.5)


func pilot_off(by_stick: bool) -> void:
	if core == null or not core.pilot:
		return
	core.take_pilot(false)
	core.dest = null
	core.dest_hover = 40.0
	ines_says("Your ship, captain." if by_stick else "She's yours.", 3.0)


## the flight itself, one frame: with him at the stick, or with him somewhere in her rooms (aloft.on: no stick of his)
func _fly_step(delta: float) -> void:
	if core == null:
		return
	var his: bool = not aloft.on and not aloft.busy()
	# the twin sticks (Version 2): left = where she goes, right = height (HOVER) or throttle (FLIGHT), sideways slides
	var r := Vector2.ZERO
	var r_held := false
	if his and hud and hud.hstick_on:
		r = hud.hstick_v
		r_held = true
	if his and absf(_up) > 0.01:
		r.y = _up
		r_held = true
	# Ines has her until he takes the stick again
	if core.pilot and his:
		_pilot_t += delta
		if _pilot_t > 0.4 and (_stick.length() > 0.12 or r.length() > 0.12):
			pilot_off(true)
	core.L = _stick if his else Vector2.ZERO
	core.R = r
	# lift-off climbs on its own to 12 m, then UP / DOWN are his (or at once, if he presses one)
	if not _landing and core.vy_goal != null and (flight.alt > (12.0 if his else ShipAloft.UP_M) or absf(r.y) > 0.01):
		core.vy_goal = null
		core.hold_y = NAN                       # hold where the climb ends (a stale hold from the pad pulled her back down)
	core.R_held = r_held
	if ctl and absf(r.y) > 0.01:
		ctl.alt_set = null                     # the buttons / keys / height stick take over from a set height
	var hold_alt = ctl.fly_goal() if ctl and his and not _landing else null
	if hold_alt != null:
		core.vy_goal = hold_alt
		core.R_held = true
	if _landing:
		var gy := ground.height_at(core.pos.x, core.pos.y)
		var a := core.y - gy
		if core.mode == "flight" or core.locked():
			# LAND in FLIGHT: she hands back to hover first (pods swing down), then comes down
			if core.mode == "flight" and not core.locked():
				core.toggle_mode(a)
			core.vy_goal = 0.0
		elif _land_pending:
			# LAND pressed on the move: she holds her height while she brakes; stopped, the spot under her is checked
			core.vy_goal = 0.0
			if core.speed() < 2.0:
				_land_pending = false
				var chk: Dictionary = play.land_check(core.pos)
				if not chk["ok"]:
					_landing = false
					core.stop = false
					core.no_turn = false
					core.heading_goal = null
					core.vy_goal = null
					ines_says(play.land_refusal(core.pos, chk["why"]), 5.0)
		else:
			core.vy_goal = -clampf(a * 0.35, 1.2, 9.0) if absf(wrapf(core.h, -PI, PI)) < 0.05 or a > 6.0 else 0.0
			if _pad_snap:
				var to_pad: Vector2 = _pad_at - core.pos
				core.hold_pos = _pad_at              # her station-keeping flies her over the middle
				if to_pad.length() < 0.05 and core.vel.length() < 0.2:
					core.pos = _pad_at
				if to_pad.length() > 0.4:
					# above the pad gear (windsock, scaffold, crane: none taller than 6.2 m) till she's over the middle
					core.vy_goal = 0.0 if a >= _pad_clear else (_pad_clear - a) * 0.8
			if hull().gear > 0.02 and a < GEAR_MIN + 0.5 and not (steps and _gear_up):
				core.vy_goal = maxf(float(core.vy_goal), (GEAR_MIN - a) * 0.8)    # holds at 4 m until the gear is down
		if a < 0.25:
			if aloft.on:
				aloft.touch_down(gy)
			else:
				_touch_down(gy)
			return
	if core.pilot and core.dest != null and core.mode == "flight" and not core.locked() and core.thr <= 0.01 and core.speed() < FlightCore.V_HOVER:
		core.toggle_mode(flight.alt)              # she slows into a hover over the marker
	if ground.planet == null:
		_edge_guard()
	core.speed_k = _far_k()
	if core.pilot and core.dest != null and not _landing:
		# Grigor 12-31: "find the most optimal way to fly to that location". Far off on the planet she takes her up
		# into the fast air and lets her down over the last 35 km; any longer leg she flies on the wings, not hovering;
		# and high ground on the way she clears by 120 m rather than fly into it
		var off := core.pos.distance_to(core.dest)
		core.dest_up = clampf((off - 2500.0) * 0.1, 0.0, 3300.0) if ground.planet != null else 0.0
		core.dest_up = maxf(core.dest_up, _ridge_ahead(core.dest) + 120.0 - ground.height_at(core.dest.x, core.dest.y) - core.dest_hover)
		if core.mode == "hover" and not core.locked() and off > (4000.0 if ground.planet != null else 1500.0) and flight.alt > 60.0:
			core.toggle_mode(flight.alt)
	else:
		core.dest_up = 0.0
	if storm != null and not _landing:            # low down in a sandstorm she gets shoved about
		core.vel += storm.gust(core.pos, flight.alt, delta)
	core.step(delta, 0.0, _ceiling())
	_planet_step()
	if core.said != "":
		if core.said.begins_with("Ines: "):
			ines_says(core.said.substr(6), 4.5)
		elif Time.get_ticks_msec() - _said_ms > 12000:
			hud.toast(core.said)              # (the ground guard says it once, not every frame it works)
			_said_ms = Time.get_ticks_msec()
		core.said = ""
	_gear_and_pods(delta)
	var gy2 := ground.height_at(core.pos.x, core.pos.y)
	flight.alt = core.y - gy2
	if ship != null:
		_fly_show()


## her picture in the sky, its shadow and the view
func _fly_show() -> void:
	var true_at := Vector3(core.pos.x, core.y + sk.fly_dy, core.pos.y)
	_fly_focus.position = true_at
	# Grigor 12-19 23:54Z: the ship must stay modest on screen so he can see around; the view widens as he climbs (the
	# V2 zoom-with-altitude). Going up reads from the land shrinking below and her shadow drifting away from her.
	# (The 'grow as she climbs' trick of 22:30Z filled the screen and is gone; link grow=1 brings it back to compare.)
	var a_c := clampf(flight.alt, 0.0, 400.0)
	ship_grow = (1.0 + minf(a_c, 180.0) / 1500.0) if opts.get("grow", "0") == "1" else 1.0
	ship.position = true_at
	ship.rotation = Vector3(0, lerp_angle(0.0, core.h, smoothstep(0.0, 1.0, aloft.turn_k)), 0)
	ship.rotate_object_local(Vector3(0, 0, 1), core.pitch)
	ship.rotate_object_local(Vector3(1, 0, 0), core.roll + (storm.rock(core.pos, flight.alt) if storm != null else 0.0))
	ship.scale = Vector3.ONE * ship_grow
	_shadow_card()
	_fly_view()


func _fly_view() -> void:
	var spd := core.speed()
	# flight view: about 200 m tall at take-off (the 58 m ship about two thirds of a phone's width, eased in over ~2 s),
	# then out with speed and height as in V2
	var fly_view := sk.view / maxf(rig._goal, 10.0)
	# (12-25 faster + higher: the speed part stops growing at the old top speed and above 400 m the view widens only a
	# little more, so the land streamed round her and the phone's load stay about what they were at 400 m)
	var hi_k := 4.5 * clampf(flight.alt, 0.0, 400.0) / 300.0 + 2.0 * clampf(flight.alt - 400.0, 0.0, 800.0) / 800.0
	if ground.planet != null:                     # higher still she sees far: about 2 km of land on the screen at the top
		hi_k += smoothstep(1200.0, PLANET_CEIL, flight.alt) * maxf(1050.0 / sk.view, 3.0)
	rig.boost = fly_view * (1.0 + sk.speed_view * minf(spd, 140.0) / 120.0 + hi_k) * fly_zoom
	rig.tier_boost = 1.0 + hi_k
	if aloft.levelling():                       # getting up: the view comes in on her while she turns
		rig.boost = 1.0
		rig.tier_boost = 1.0


func _ceiling() -> float:
	if opts.get("fast", "1") != "1":
		return HOVER_CEIL
	if core.mode == "flight":
		return FLY_CEIL if ground.planet == null else PLANET_CEIL
	# (back in HOVER from far up: she keeps her height and sinks as he asks, she is never dropped to 400 m)
	return HOVER_CEIL if ground.planet == null else maxf(HOVER_CEIL, minf(core.y - ground.height_at(core.pos.x, core.pos.y) + 1.0, PLANET_CEIL))


const SHIP_CLEAR := 36.0        # m round a parked ship's middle that must be free of lava (the Brask is 58 m long)
## where in the world the game's x, z lie, and the jumps that keep them small (pixel/planet/planet.gd)
func _planet_start(pre_save) -> void:
	var pl: Planet = ground.planet
	var o = pre_save.loaded.get("planet", []) if pre_save != null else []
	if o is Array and o.size() == 2:
		pl.origin = Vector2i(int(o[0]), int(o[1]))
	# link go=<land> or go=lat,lon starts there (stills, tests): go=snow&fly=1&falt=300
	if opts.has("go"):
		var g := str(opts["go"])
		if CityStreet.wanted(opts):
			var ca := CityStreet.AT
			opts.merge({"at": "%f,%f" % [ca.x - 25.5, ca.y], "ship_at": "%f,%f" % [ca.x - 130.0, ca.y + 70.0], "wx": "0", "t": "15.2", "zoom": "26"})
			return
		var ll: Vector2 = pl.heart(g) if not g.contains(",") else Vector2(float(g.get_slice(",", 0)), float(g.get_slice(",", 1)))
		var at := pl.here_of(ll)
		at += pl.jump(at)
		opts["at"] = "%f,%f" % [at.x, at.y]
		var by := at + Vector2(14.0, -6.0)
		if opts.get("fly", "0") != "1" and ground.lava_near(by.x, by.y, SHIP_CLEAR):
			var look := PlanetJump.new(self)          # (the same search as the jump in the game)
			var q = look.dry(by)
			look.free()
			if q != null:
				by = q
				at = by - Vector2(14.0, -6.0)
				opts["at"] = "%f,%f" % [at.x, at.y]
		opts["ship_at"] = "%f,%f" % [by.x, by.y]


## far from home the numbers grow too big for a phone to place things finely: everything that goes with him steps back by
## a whole number of the ground's own repeats, in one frame, and nothing on the screen moves
func _planet_step() -> void:
	var pl: Planet = ground.planet
	if pl == null or core == null:
		return
	var d := pl.jump(core.pos)
	if d != Vector2.ZERO:
		scatter.finish()
		numbers_shift(d)


var _sights_air: SightsAir = null
var sights_turn := 0            # counts up when the land changed shape under somebody (V3Walk looks again)
func here_xz() -> Vector2:
	return core.pos if core != null else Vector2(rig.target.global_position.x, rig.target.global_position.z)


## everything steps along by d
func numbers_shift(d: Vector2) -> void:
	var d3 := Vector3(d.x, 0.0, d.y)
	var rover_in: bool = aloft.on and rover_zone() == "hold"
	if core != null:
		core.pos += d
		if core.hold_pos != null:
			core.hold_pos += d
		if core.dest != null:
			core.dest += d
		if ship != null:
			ship.position += d3
			_fly_focus.position += d3
	else:
		_ship_at += d3
		if _pose != "":
			_put_pose(_ship_at)
	_pad_at += d
	trail.shift(d)
	if not aloft.on:                     # (her inside stands where it stands, whatever happens to the world's numbers)
		captain.position += d3
		_foot_last += d3
		rig.shift(d3)
	_cloud_off -= d
	fleet.shift(d3)
	if fauna != null:
		fauna.shift(d)
	if rover != null and _rover_hold == null and not rover_in:
		rover.position += d3
	if play != null and play.world != null:
		play.world.shift(d)
		play.scan.shift(d)
		storm.shift(d)
		if play.surface != null:
			play.surface.snow.shift(d)
		if play.mine != null:
			play.mine.fx.shift(d3)
			play.ore.changed()
	if hud != null and hud.device != null:
		hud.device.shift(d)
	ground.planet_moved()
	_sights_step(here_xz(), true)
	hf.mark_dirty()
	jumps += 1


var jumps := 0                  # for tests


## the sights of the land round the view (PlanetSights). Where one appears that was not there when its squares were set
## out (its pictures come late), they are set out again
func _sights_step(fc: Vector2, hurry := false) -> void:
	if ground.planet == null:
		return
	var si: PlanetSights = ground.planet.sights
	if _sights_air == null and _fire != null:
		_sights_air = SightsAir.new()
		_sights_air.setup(self)
		add_child(_sights_air)
	si.step(fc, hurry)
	rig.high_m = 0.0 if si.wonder.is_empty() else 420.0
	if si.changed.is_empty():
		return
	scatter.finish()
	for e in si.changed:
		for k in pieces.chunks.keys():
			if k is Vector2i and ((Vector2(k) + Vector2(0.5, 0.5)) * ValleyScatter.CH).distance_to(e[0]) < float(e[1]) + 100.0 and ground.planet_w(k.x * ValleyScatter.CH, k.y * ValleyScatter.CH) > 0.0:
				pieces.drop_chunk(k)
	si.changed.clear()
	sights_turn += 1
	hf.mark_dirty()


# ------------------------------------------------------------------ the testing menu's jump (pixel/planet/planet_jump.gd)
var jumper: PlanetJump = null


## he is set down at this latitude and longitude, with his ship, the rover and the squad; flying he keeps his height.
## "" = on his way, else a short line that says why not
func jump_to(ll: Vector2) -> String:
	if jumper == null:
		jumper = PlanetJump.new(self)
		add_child(jumper)
	return jumper.to(ll)


## where a menu can send him: [{id, name, group, ll}], groups: Large cities, Lands, Halden and the valley, Round the valley
func jump_spots() -> Array:
	if jumper == null:
		jumper = PlanetJump.new(self)
		add_child(jumper)
	return jumper.spots()


## is all the ground in view dressed?
## (within: only what lies as near as that to the middle of the view)
func dressed(within := INF) -> bool:
	for k in _want_now:
		if not pieces.chunks.has(k) and (within == INF or ((Vector2(k) + Vector2(0.5, 0.5)) * ValleyScatter.CH).distance_to(_want_mid) < within):
			return false
	return true


const DRESS_US := 2500
var slow_dress := true              # (tests: false = every square at once)
var _want_now := {}
var _want_mid := Vector2.ZERO
var _hf_off := false


## how much further she goes for the same speed, by height; close to where Ines is taking her it eases off
func _far_k() -> float:
	if ground.planet == null:
		return 1.0
	var k := lerpf(1.0, FAR_K, smoothstep(HIGH_Y, PLANET_CEIL, flight.alt)) if core.mode == "flight" else 1.0
	if core.pilot and core.dest != null:
		k = minf(k, 1.0 + maxf(core.pos.distance_to(core.dest) - 2500.0, 0.0) / 1500.0)
	return move_toward(core.speed_k, k, get_process_delta_time() * 1.5)


## the valley's edge (Grigor 12-25: faster flight must not hit it hard): inside EDGE_M of the charted land and still
## heading out, she swings back toward the middle on her own, the way a heavy ship turns: wide, and said once. Ines
## or the pilot's own stick pointing back in ends it.
var _edge_on := false
func _edge_guard() -> void:
	var lr: Rect2 = land.rect                  # the charted land (Grow the map 12-29: 3, 6, 12 or 24 km)
	var p: Vector2 = core.pos
	var v: Vector2 = core.vel
	# the margin grows with speed: at 230 m/s she needs room to slow and swing round
	var m := clampf(v.length() * 4.0, EDGE_M, 900.0)
	var mz := minf(m, lr.size.y * 0.5 - 120.0)
	var lo := lr.position + Vector2(m, mz)
	var hi := lr.end - Vector2(m, mz)
	var out := Vector2(-1.0 if p.x < lo.x else 1.0 if p.x > hi.x else 0.0, -1.0 if p.y < lo.y else 1.0 if p.y > hi.y else 0.0)
	var heading_out := out != Vector2.ZERO and v.length() > 8.0 and v.normalized().dot(out.normalized()) > -0.2
	if heading_out:
		var c := lr.get_center()
		var to_c := c - p
		core.heading_goal = atan2(-to_c.y, to_c.x)
		core.heading_rate = 0.32                # a firmer swing than the line-up's
		if core.mode == "flight":
			# off the throttle (slower is a tighter turn); close in, the engines go quiet altogether
			var room := minf(minf(p.x - lr.position.x, lr.end.x - p.x), minf(p.y - lr.position.y, lr.end.y - p.y))
			core.thr = minf(core.thr, 0.35 if room > mz * 0.5 else 0.0)
		if not _edge_on:
			_edge_on = true
			hud.toast("Edge of the charted land. Bringing her round.", 3.0)
	elif _edge_on:
		_edge_on = false
		core.heading_goal = null
		core.heading_rate = 0.17
	# past the edge itself (a hard push in): the land ends, so does the way on
	if not lr.grow(-40.0).has_point(p):
		core.pos = p.clamp(lr.position + Vector2(40.0, 40.0), lr.end - Vector2(40.0, 40.0))
		core.vel *= 0.96


var _sun := Vector3(0, 1, 0)
var _ss_ready := false
var _ss_size := 100.0
var ss_strength := 0.0          # the flying ship's shadow map strength (0 = off; tests read it)


## The flying ship's shadow (round 3 fix, Grigor: "losing fps"): the ship's baked top-down outline, blurred twice on
## the CPU at start, read by the ground like the old game's ship-shadow map (ss_*), placed under the ship along the
## sun each frame. No height-buffer redraw and no live shadow march while flying = the still shadows keep working.
## Grigor 12-26 ("a little less reduction ... more as a general oval shape and more blurred in the edges"): the
## shadow levels used higher up ease from her true outline into an oval of the same area with wide soft edges.
## Levels: 128 outline, 64 outline, 32 = half outline / half oval, 16 = oval (wider soft edge).
func _oval_levels(cv: Image, sx: float, sz: float) -> Array:
	var n := cv.get_width()
	var m_px := _ss_size / float(n)
	var area := 0.0
	for y in n:
		for x in n:
			area += cv.get_pixel(x, y).b
	area *= m_px * m_px
	var a := sqrt(area * sx / (PI * sz))          # semi-axis along her picture's u (m)
	var b := a * sz / sx
	var out := []
	var sizes := [128, 64, 32, 16]
	var mixk := [0.0, 0.0, 0.5, 1.0]
	var soft := [0.0, 0.0, 0.35, 0.6]
	for li in sizes.size():
		var w: int = sizes[li]
		if w > n:
			continue
		var im := cv.duplicate() as Image
		im.resize(w, w, Image.INTERPOLATE_BILINEAR)
		if mixk[li] > 0.0:
			var c := (w - 1) * 0.5
			var pm := _ss_size / float(w)
			for y in w:
				for x in w:
					var u := (x - c) * pm / a
					var v := (y - c) * pm / b
					var r := sqrt(u * u + v * v)
					var o := 1.0 - smoothstep(1.0 - soft[li], 1.0 + soft[li], r)
					var t := im.get_pixel(x, y).b
					im.set_pixel(x, y, Color(0, 0, lerpf(t, o, mixk[li]), 1))
		out.append(ImageTexture.create_from_image(im))
	return out


func _shadow_card() -> void:
	if not _ss_ready:
		_ss_ready = true
		var top: Dictionary = pieces.piece(sk.pic).get("top", {})
		if top.is_empty():
			return
		var hb: Image = MetalLook.picture(top["img"])
		if hb.is_compressed():
			hb.decompress()
		hb.convert(Image.FORMAT_RGBA8)
		var sx: float = top["size"][0]
		var sz: float = top["size"][1]
		_ss_size = maxf(sx, sz) + sk.shadow_pad                     # room for the blur
		var ppm := float(hb.get_width()) / sx
		var n := int(nearest_po2(int(_ss_size * ppm)))
		var cv := Image.create(n, n, false, Image.FORMAT_RGBA8)
		cv.fill(Color(0, 0, 0, 1))
		var cov := Image.create(hb.get_width(), hb.get_height(), false, Image.FORMAT_RGBA8)
		for y in hb.get_height():
			for x in hb.get_width():
				var a := hb.get_pixel(x, y).a
				cov.set_pixel(x, y, Color(0, 0, a, 1))
		cov.resize(int(sx / _ss_size * n), int(sz / _ss_size * n), Image.INTERPOLATE_BILINEAR)
		cv.blit_rect(cov, Rect2i(Vector2i.ZERO, cov.get_size()), (Vector2i(n, n) - cov.get_size()) / 2)
		var lv := []
		var im := cv
		while im.get_width() > 16:
			im = im.duplicate()
			im.resize(im.get_width() / 2, im.get_height() / 2, Image.INTERPOLATE_BILINEAR)   # each halving = 2 x 2 average
			if im.get_width() <= 128:
				lv.append(ImageTexture.create_from_image(im))
		# lv[0] = 128 px (about 0.9 m a texel), lv[2] = 32 px (soft, up high)
		var none := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		none.fill(Color(0, 0, 0, 1))
		RenderingServer.global_shader_parameter_set("ss_l0", ImageTexture.create_from_image(none))
		RenderingServer.global_shader_parameter_set("ss_a", lv[0])
		RenderingServer.global_shader_parameter_set("ss_b", lv[mini(2, lv.size() - 1)])
		set_meta("ss_sizes", [lv[0].get_width(), lv[mini(2, lv.size() - 1)].get_width()])
		set_meta("ss_lv", lv)
		set_meta("ss_lv_oval", _oval_levels(cv, sx, sz))
	if ship == null or not has_meta("ss_sizes"):
		RenderingServer.global_shader_parameter_set("ss_on", Vector4.ZERO)
		RenderingServer.global_shader_parameter_set("ss_ship", Vector4.ZERO)
		ss_strength = 0.0
		return
	var sizes: Array = get_meta("ss_sizes")
	var sp: Vector3 = _fly_focus.global_position if _fly_focus else ship.global_position
	var base := sp.y                          # (her picture's origin; for the Brask 1 m under her gear, as it always was)
	var gy := ground.height_at(sp.x, sp.z)
	var L := _sun
	L.y = maxf(L.y, 0.2)
	var mid := base + sk.shadow_mid
	var c := sp - L * ((mid - gy) / L.y)
	c.y = gy
	var hx := Vector3(cos(core.h), 0, -sin(core.h))      # the card's local x (its picture's u)
	var hz := Vector3(sin(core.h), 0, cos(core.h))       # local z (its picture's v)
	var alt := maxf(base - gy, 0.0)
	RenderingServer.global_shader_parameter_set("ss_c", Vector4(c.x, c.y, c.z, _ss_size))
	RenderingServer.global_shader_parameter_set("ss_r", Vector4(hx.x, hx.y, hx.z, sizes[0]))
	RenderingServer.global_shader_parameter_set("ss_u", Vector4(-hz.x, -hz.y, -hz.z, sizes[1]))
	RenderingServer.global_shader_parameter_set("ss_z", Vector4(0.0, 1.0, base, base + sk.shadow_top))
	var strength := lerpf(1.0, 0.55, clampf(alt / 300.0, 0.0, 1.0))
	var blend := clampf(alt / 120.0, 0.0, 1.0)
	if opts.get("shfade", "1") != "0":
		# Grigor 12-26 card "Try it": her shadow stays crisp by the ground, then softens and fades as she climbs
		# (she now goes to 1,200 m). Walks down the blur levels 128 -> 64 -> 32 -> 16 px (about 0.6 -> 5 m a texel)
		# by height, two at a time, so the change is smooth; strength eases from full to a faint hint up high.
		var lv: Array = get_meta("ss_lv_oval", []) if opts.get("shoval", "1") != "0" else get_meta("ss_lv", [])
		var stops := [0.0, 20.0, 60.0, 160.0]
		var i := 0
		while i < mini(lv.size(), stops.size()) - 2 and alt > stops[i + 1]:
			i += 1
		var j := mini(i + 1, lv.size() - 1)
		blend = clampf((alt - stops[i]) / (stops[mini(i + 1, stops.size() - 1)] - stops[i]), 0.0, 1.0) if j > i else 0.0
		RenderingServer.global_shader_parameter_set("ss_a", lv[i])
		RenderingServer.global_shader_parameter_set("ss_b", lv[j])
		RenderingServer.global_shader_parameter_set("ss_r", Vector4(hx.x, hx.y, hx.z, (lv[i] as Texture2D).get_width()))
		RenderingServer.global_shader_parameter_set("ss_u", Vector4(-hz.x, -hz.y, -hz.z, (lv[j] as Texture2D).get_width()))
		strength = lerpf(1.0, 0.55, pow(clampf((alt - 8.0) / 700.0, 0.0, 1.0), 0.8))
	ss_strength = strength
	RenderingServer.global_shader_parameter_set("ss_ship", Vector4(ship.global_position.x, ship.global_position.z, sk.shadow_r * ship_grow, 2.0 + smoothstep(12.0, 120.0, alt) if opts.get("shfade", "1") != "0" else 1.0))
	RenderingServer.global_shader_parameter_set("ss_on", Vector4(strength, blend, 0.25, 1.0))


func _touch_down(gy: float) -> void:
	var belly: bool = steps and ship.gear > 0.5
	_ship_at = Vector3(core.pos.x, gy, core.pos.y)
	lights.landing.clear()           # its landing lights go with it
	# Grigor 12-24 flight video: the ship jumped to its finer landed picture in one frame. The flying picture now stays
	# a moment over the landed one and dithers away while the landed one dithers in (_handover)
	_hand_done()
	if ship is BraskSprite and opts.get("handover", "1") != "0":
		_hand = ship
		_hand_t = 0.0
		ship.set_process(false)
		_mule_gain()
		_pic_set("fade_k", 1.0 if sk.pics_line_up else 0.001)
	else:
		ship.queue_free()
	ship = null
	core = null
	_shadow_card()
	_parked = true
	_landing = false
	_pad_snap = false
	flight.phase = "ground"
	flight.alt = 0.0
	_shut_k = 1.0                    # down with the ramp shut and the pods still pointing down; then they swing level
	_pods_k = 1.0
	_pods_goal = 0.0
	if not steps:
		_shut_k = 0.0
		_pods_k = 0.0
		if sk.lands_open:
			ramp_open = true
	_set_parked_picture_at(_ship_at)
	_rover_back()
	captain.position = _ship_at + sk.foot
	captain.position.y = ground.height_at(captain.position.x, captain.position.z)
	rig.boost = 1.0
	rig.tier_boost = 1.0
	_gear_up = false
	if belly:
		belly_landing()
	if steps:
		# he stays in his seat: LIFT OFF again, or LEAVE SEAT (the ramp stays as it is)
		aboard_parked = true
		engines_on = true
		_sit()
		rig.target = captain
		return
	captain.visible = true
	cs.visible = true
	rig.target = captain
	_ramp_down()


## she came down with her legs folded
func belly_landing() -> void:
	if play == null or play.get("wear") == null:
		return
	play.wear.bump("hull", 0.12)
	play.wear.bump("engines", 0.04)
	play.note("Belly landing: the gear was up. Hull plating scraped.")
	hud.toast("BELLY LANDING: the gear was up. Hull scraped.", 3.5)


var _small_on := true
var _clock_b: Node
var _hand: Node3D = null
var _hand_t := 0.0
const HAND_S := 0.5


func _handover(delta: float) -> void:
	if _hand == null:
		return
	_hand_t += delta
	var k := clampf(_hand_t / HAND_S, 0.0, 1.0)
	if is_instance_valid(_hand) and _hand.get("_mat") is ShaderMaterial:
		(_hand.get("_mat") as ShaderMaterial).set_shader_parameter("fade_k", 1.0 - k)
	_pic_set("fade_k", 1.0 if sk.pics_line_up else maxf(k, 0.001))      # (the Mule's two pictures line up: hers stands whole under the one that goes)
	if k >= 1.0:
		_hand_done()


func _hand_done() -> void:
	if _hand != null and is_instance_valid(_hand):
		_hand.queue_free()
	_hand = null
	_pic_set("fade_k", 1.0)


## to the pictures she is parked in
func _pic_set(what: String, v: float) -> void:
	if pieces == null:
		return
	for a in sk.pic_atlases():
		if pieces.mats.has(a):
			(pieces.mats[a] as ShaderMaterial).set_shader_parameter(what, v)


## her parked picture stands in its own chunk wherever she is (it was built into the pad's fixed chunk before, and every
## take-off and landing rebuilt all of that)
func _set_parked_picture_at(p: Vector3) -> void:
	_pose = sk.pose(_shut_k, _pods_k)
	_put_pose(p)
	hf.mark_dirty()
	_place_room()


# --- the parts that move while she stands: the ramp folds up and down, the pods swing (a few drawn steps each)
const PODS_S := 1.4
var _pose := ""
var _sk_wait: ShipKind = null        # another ship asked for (link ship=brask), her pictures still on the way
var _shut_k := 0.0                   # 0 ramp down .. 1 shut
var _pods_k := 0.0                   # 0 pods level .. 1 pointing down
var _pods_goal := 0.0


func _pose_tick(delta: float) -> void:
	fleet.tick()
	ship_ground.tick()
	if _sk_wait != null and _parked and captain.visible and _auto.is_empty() and in_ship(captain.position) == "" and _sk_wait.here():
		sk = _sk_wait
		_sk_wait = null
		if play != null:
			play.new_ship()
		_ss_ready = false
		scatter.inside.erase(_room)
		_room = {}
		_set_parked_picture_at(_ship_at)
		_unstick()
	if not _parked or _pose == "":
		return
	var want_open: bool = _ramp_want if _ramp_move > 0.0 else ramp_open
	_shut_k = move_toward(_shut_k, 0.0 if want_open and _pods_k <= 0.0 else 1.0, delta / _ramp_s)
	if _shut_k >= 1.0:
		_pods_k = move_toward(_pods_k, _pods_goal, delta / (ShipAloft.PODS_S if aloft.on else PODS_S))
	var p := sk.pose(_shut_k, _pods_k)
	if p == _pose:
		return
	_pose = p
	_put_pose(_ship_at)


## one picture, or a body with its ramp and pods laid on ("a+b+c")
func _put_pose(at: Vector3) -> void:
	pieces.drop_chunk(_ship_key)
	pieces.begin_chunk(_ship_key)
	for n in _pose.split("+"):
		pieces.add(n, at, 1.0)
	pieces.end_chunk()


# --- her room (pixel/walk_in.gd shows it): the roof and near wall lift off while he is inside
var _room := {}


func _place_room() -> void:
	if sk.cut == "" or scatter == null:
		return
	if _room.is_empty():
		_room = {"id": "ship", "ship": true, "spec": {"lamps": sk.lamps}, "zoom": sk.room_zoom}
	_room["cut"] = sk.cut
	_room["p"] = _ship_at
	var o := Vector2(_ship_at.x, _ship_at.z)
	_room["rect"] = Rect2(sk.room.position + o, sk.room.size)
	_room["enter"] = Rect2(sk.enter.position + o, sk.enter.size)
	if not scatter.inside.has(_room):
		scatter.inside.append(_room)


## is her room on show? While he is in it; seated, only once her ramp and pods have stopped (they move on the outside)
func ship_room_on(cp: Vector2) -> bool:
	if not _parked or _room.is_empty():
		return false
	if aloft.roof_on():
		return false
	if aboard_parked:
		return _ramp_move <= 0.0 and _pods_k <= (0.7 if aloft.on else 0.0) and _pods_goal <= 0.0
	if sk.decks != null:
		return (sk.decks.level != "" or rover_in_view()) and _pods_k <= 0.0
	return (_room["enter"] as Rect2).has_point(cp) and _pods_k <= 0.0


## which part of the ship in use the rover stands in: "ramp", "hold" or "". She only ever knows the hold's own floor,
## whichever storey he is on (the catwalks hang over it)
func rover_zone() -> String:
	if rover == null or not _parked or not sk.rover_fits or _rover_hold != null:
		return ""
	return _wheel_zone(rover.position)


func _wheel_zone(p: Vector3) -> String:
	return sk.zone(p.x - _ship_at.x, p.z - _ship_at.z, "") if sk.decks != null else in_ship(p)


## he is well inside a ship with rooms, her roof off and he not on his way out of her: her outside picture and the far land's
## can go from the phone's memory (PixelPieces.look_close). By the ramp, in the lift down or in the pilot's seat they are back
var _roomy := false
func _in_rooms() -> bool:
	_roomy = false if opts.get("close", "1") == "0" or not _parked or sk.decks == null or walk_in == null or not captain.visible and not aboard_parked or sk.decks.level == "" \
		or not walk_in.is_inside("ship") or walk_in.fade < 0.99 or sk.decks.riding() and sk.decks.car_to < 1.0 \
		else sk.decks.level == "up" or captain.position.x - _ship_at.x > sk.ramp_x.y + (6.0 if _roomy else 8.0)
	return _roomy


## 01-01 (257 MB of the phone's 256 by the Brask's ramp, zoomed in): on his feet beside a parked ship with the view this close,
## nothing but her and the pad is in the picture. The land's and the town's pictures wait outside it (PixelPieces.close_r)
## and come back one at a time as he zooms out or walks off
var _ship_close := false
func _close_by_ship() -> void:
	var was := _ship_close
	_ship_close = opts.get("close", "1") != "0" and _parked and not aloft.on and captain.visible and pieces.close_cam == null and zoom_detail.on == "" \
		and maxf(rig.camera.size, float(rig._goal)) < (24.0 if was else 20.0) and captain.position.distance_to(_ship_at) < (50.0 if was else 45.0)
	if _ship_close:
		if not was:
			for s in ["mule", "brask"]:
				for a in ShipKind.by_id(s).pic_atlases():
					pieces.close_more[a] = 30.0
		pieces.close_r = maxf(pieces.close_r, rig.camera.size * 1.5 + 14.0)
	elif was and zoom_detail.places.is_empty():
		pieces.close_r = 0.0


## 0 outdoors, 1 on the ramp .. 2 under the ship's roof (how the rover is lit when the roof is off)
func rover_indoors() -> float:
	return 0.0 if rover_zone() == "" else 1.0 + smoothstep(-2.5, 2.5, rover.position.x - _ship_at.x - sk.ramp_x.y)


## the ground under her wheels: with him upstairs, height_at answers with the storey he is on
func rover_ground(x: float, z: float) -> float:
	var d: ShipDecks = sk.decks if _parked else null
	if d == null or d.level != "up":
		return ground.height_at(x, z)
	d.level = "main"
	var h: float = ground.height_at(x, z)
	d.level = "up"
	return h


## he drives her in (Grigor 12-31 NOTE: "I should be able to drive the rover inside and have the inside view of the
## brask"): the roof comes off as her nose reaches the hold, and goes back on once she has backed down again
var _drive_in := false


func rover_in_view() -> bool:
	if rover == null or not rover.aboard:
		_drive_in = false
	else:
		var z := rover_zone()
		var x: float = rover.position.x - _ship_at.x - sk.ramp_x.y
		_drive_in = z == "hold" or z == "ramp" and x > (-4.0 if _drive_in else -3.2)
	return _drive_in


## which cutaway: with the ramp down or shut
func ship_cut() -> String:
	return sk.cut_shut if _shut_k > 0.5 and sk.cut_shut != "" else sk.cut


# --- in his seat: the parked ship shows him at the controls. The game counts him as aboard (captain.visible false),
# so his picture moves over to a spot of its own
var _seat: Node3D = null


func _sit() -> void:
	captain.visible = false
	if sk.seat == null:
		cs.visible = false
		return
	var at: Vector3 = _ship_at + (sk.seat as Vector3)
	captain.position = Vector3(at.x, _ship_at.y + sk.floor_y + sk.seat_dy, at.z)
	if _seat == null:
		_seat = Node3D.new()
		_seat.name = "PilotSeat"
		add_child(_seat)
	_seat.position = _seat_at()
	if cs.get_parent() == captain:
		captain.remove_child(cs)
		_seat.add_child(cs)
	cs.facing = Vector2(1, 0)
	captain.facing = cs.facing
	_seat_tick(0.0)


func _stand_up() -> void:
	if _seat != null and cs.get_parent() == _seat:
		_seat.remove_child(cs)
		captain.add_child(cs)
		LadderRide.done_on(cs)
	cs.visible = captain.visible


func _seat_tick(delta: float) -> void:
	if _seat == null or cs.get_parent() != _seat:
		return
	cs.visible = aboard_parked and walk_in != null and walk_in.is_inside("ship")
	if cs.visible:
		_seat.position = _seat_at()
		LadderRide.sit_on(cs, 1.0, delta)
		cs.drive(delta, 0.0, 0)


# ------------------------------------------------------------------ walking
func _walk(delta: float) -> void:
	if trial != null:
		trial.walk(delta)
		return
	if opts.get("dbg", "0") == "1" and Engine.get_process_frames() % 30 == 0:
		var sp: Vector2 = rig.camera.unproject_position(captain.global_position)
		var p0: Vector2 = rig.camera.unproject_position(Vector3(0, 0, 0))
		print("DBG stick %s captain_screen %s pad_screen %s" % [str(_stick), str(sp.round()), str(p0.round())])
	if not captain.visible:
		return
	_free_t = maxf(_free_t - delta, 0.0)
	var v := _stick
	if v.length() < 0.08 or play != null and play.on("moves") and play.moves.holds(cs):      # down, sliding or getting up
		v = Vector2.ZERO
	var low := low_pace(v.length(), delta)
	var run := v.length() > 0.85 and (play == null or play.can_run())
	var spd := (low if low >= 0.0 else (RUN_V if run else 1.9) * minf(v.length() / 0.85, 1.0)) * (play.speed_factor() if play else 1.0)
	var r := Vector3(rig.camera.global_basis.x.x, 0, rig.camera.global_basis.x.z).normalized()
	var u := Vector3(-rig.camera.global_basis.z.x, 0, -rig.camera.global_basis.z.z).normalized()
	# stick up (v.y > 0, a drag up the screen) walks him UP the screen (Grigor 12-19: it walked him down)
	var dir := (r * v.x + u * v.y)
	if play != null and play.lava.leap_dir() != Vector3.ZERO:       # in the air over a lava stream
		dir = play.lava.leap_dir()
		spd = maxf(spd, 3.0)
	if city != null and city.level != "":                   # in a house with storeys (CityStreet)
		if dir.length() > 0.01:
			dir = dir.normalized()
			captain.position = city.walk(captain.position, dir, spd * delta)
			cs.facing = Vector2(dir.x, dir.z)
			captain.facing = cs.facing
	elif sk.decks != null and sk.decks.level != "":           # up inside a ship with storeys: her own floors and walls (ShipDecks)
		if dir.length() > 0.01:
			dir = dir.normalized()
			captain.position = sk.decks.walk(captain.position, dir, spd * delta)
			cs.facing = Vector2(dir.x, dir.z)
			captain.facing = cs.facing
	elif dir.length() > 0.01:
		dir = dir.normalized()
		var np := captain.position + dir * spd * delta
		# trapped (a save or a spawn left him inside a hull, a wall or deep water): every way out is open, so he can
		# never stand frozen (Grigor 12-20 "I can't move my character": a saved game put him inside the Brask)
		var trapped := _trapped(captain.position) or _free_t > 0.0
		if play and not trapped:
			var was := np
			np = play.step(captain.position, np)
			# held against ground too steep every way round (a cliff face): after a moment, let him off it
			_steep_t = _steep_t + delta if np == captain.position and was != np else 0.0
			if _steep_t > 1.2:
				_steep_t = 0.0
				if _cliff_locked(captain.position):
					_free_t = 2.5
		if not trapped and not scatter.cave_step_ok(captain.position, np) and not (play != null and play.cave.rope_step()):
			np = captain.position                       # a drop's face, the ledge (round 8 cave)
		var k := ground.kinds_at(np.x, np.z)
		var cw := scatter.cave_water(np.x, np.z)       # cave water deeper than 1.2 m: swim, like the creek
		if not is_nan(cw) and cw - scatter.cave_floor_dy(np.x, np.z) > 1.2:
			k.g = maxf(k.g, V3Surface.DEEP_G)
		var on_deck := not is_nan(scatter.deck_y(np.x, np.z))     # the footbridge: walk over the creek
		if trapped or ((k.g < V3Surface.DEEP_G or on_deck or (play != null and play.can_swim())) and not _solid(np)):        # deep water (unless he can swim) and ship hulls stop him
			captain.position = np
		elif np != captain.position:
			_slide(dir, spd * delta)
		cs.facing = Vector2(dir.x, dir.z)
		captain.facing = cs.facing
	# a fight: his aim holds the raider he's on while he walks or stands (a sprint frees him) (gameplay G9)
	if play != null:
		var fl: Vector2 = play.combat.face_lock()
		if fl != Vector2.ZERO:
			cs.facing = fl
			captain.facing = fl
	# Action (V2): the right thumb's look stick turns him to face where it points, walking or standing
	if hud != null and hud.foot != null:
		var ld: Vector2 = hud.foot.look_dir()
		if ld != Vector2.ZERO:
			cs.facing = ld
			captain.facing = ld
	# in her hold the whole hull hides him: a stronger, cooler ghost so he is easy to find on the cream paint
	var aboard_ship := sk.cut == "" and in_ship(captain.position) == "hold"
	if aboard_ship != _ghost_ship:
		_ghost_ship = aboard_ship
		cs._gmat.set_shader_parameter("ghost", Color(0.50, 0.74, 1.0) if aboard_ship else Color(0.86, 0.93, 1.0))
		cs._gmat.set_shader_parameter("strength", 0.72 if aboard_ship else 0.42)
	# the current takes him a little: a swimmer goes with it, a wader leans on it (V3Surface)
	if play != null and play.on("surface"):
		var fl2: Vector2 = play.surface.drift(captain.position, dir.length() > 0.01)
		if fl2 != Vector2.ZERO:
			var fp := captain.position + Vector3(fl2.x, 0.0, fl2.y) * delta
			if not _solid(fp):
				captain.position = fp
	var gy := ground.height_at(captain.position.x, captain.position.z)
	var fdy := scatter.cave_floor_dy(captain.position.x, captain.position.z)
	if sk.decks != null and sk.decks.level != "" and sk.decks.room(sk.decks.level, captain.position.x - _ship_at.x, captain.position.z - _ship_at.z) == 0:
		gy = captain.position.y                     # (a hand's breadth off her floor, out of a seat or round a table: not through it)
	captain.position.y = gy + fdy             # (in water he stands on its bed; how deep he is drawn in it, wading, swimming
	#                                            and mud are V3Surface's, asked by cs.drive for everyone alike)
	if play != null and play.on("camp") and play.camp != null:
		var tfl: float = play.camp.floor_y(captain.position)        # on the big tent's floor
		if not is_nan(tfl):
			captain.position.y = tfl
	if city != null:
		city.stand()
	var dk := scatter.deck_y(captain.position.x, captain.position.z)
	if not is_nan(dk) and dk > captain.position.y - 0.3:
		captain.position.y = maxf(captain.position.y, dk)       # on the bridge's planks: dry feet
		# Grigor 12-23 NOTE ("walking on the bridge but the ghosting appears as if I was under it"): the bridge picture's
		# depth is its card plane, so on the far half of the deck he was "behind" it. On the planks he is drawn in front.
		cs.push = 5.0
		cs.ghost_on = false
	elif scatter.in_cut(captain.position):
		cs.push = ValleyScatter.CUT_PUSH
	elif cs.push == 5.0 or cs.push == ValleyScatter.CUT_PUSH:
		cs.push = 0.7
		cs.ghost_on = true
	cs.drive(delta, spd if dir.length() > 0.01 else 0.0, maxi(play.stance() if play else 0, 0 if low_up else stance_pick))


## Crouched (CROUCH or SNEAK), how far the thumb is dragged picks his pace (Grigor NOTE 12-30): a little = the slow
## crouch, further = the faster one, bent double, and right out = he gets up and runs. Easing off or letting go puts him
## back down. m/s before what he carries and the ground take off, or -1 when he isn't crouched.
const LOW_SLOW_V := 1.05
const LOW_FAST_V := 2.2
const LOW_MID := 0.55               # stick 0..1: from here the faster crouch (back to the slow one under LOW_MID_OFF)
const LOW_MID_OFF := 0.45
const LOW_OUT := 0.93               # ... and from here up and running (down again under LOW_OUT_OFF)
const LOW_OUT_OFF := 0.80
const LOW_RISE_S := 0.12            # held out this long first: a flick past the edge doesn't stand him up in plain sight
var _low_quick := false
var _low_out_t := 0.0


func low_now() -> bool:
	return stance_pick > 0 or play != null and play.on("combat") and String(play.combat.status) == "sneak"


func low_pace(m: float, delta: float) -> float:
	if not low_now():
		low_up = false
		_low_quick = false
		return -1.0
	_low_quick = m > (LOW_MID_OFF if _low_quick else LOW_MID)
	_low_out_t = _low_out_t + delta if m >= LOW_OUT else 0.0
	low_up = (low_up and m > LOW_OUT_OFF or _low_out_t >= LOW_RISE_S) and (play == null or play.can_run())
	if low_up:
		return RUN_V
	if _low_quick:
		return lerpf(LOW_FAST_V * 0.8, LOW_FAST_V, clampf((m - LOW_MID_OFF) / (LOW_OUT_OFF - LOW_MID_OFF), 0.0, 1.0))
	return LOW_SLOW_V * minf(m / LOW_MID, 1.0)


var _steep_t := 0.0
var _free_t := 0.0


## every direction round p is too steep up or down (only the ground rules: a rope would have freed him)
func _cliff_locked(p: Vector3) -> bool:
	if play == null:
		return false
	for k in 8:
		var a := TAU * k / 8.0
		var s: float = play.ground.slope_at(p, Vector2(cos(a), sin(a)))
		if s <= V3Ground.UP_MAX and s >= -V3Ground.DOWN_MAX:
			return false
	return true


## standing somewhere he could never walk into: inside a hull or wall, or in deep water he can't swim
func _trapped(p: Vector3) -> bool:
	if _solid(p):
		return true
	if ground.kinds_at(p.x, p.z).g >= V3Surface.DEEP_G:
		return play == null or not play.ground.can_swim()
	return false


# ------------------------------------------------------------------ the parked Brask's ramp + hold (Grigor 12-20:
# "I can't seem to go up the ramp or get the rover inside"). She always lands nose east, so these are plain boxes
# round her (ship-local x east, z south). The ramp in her picture comes down off her stern on the starboard half.
var _ghost_ship := false
var _rover_hold = null                      # [local offset, heading] while the rover rides in the hold


## "ramp", "hold", "cabin" or "" for a ground point round the parked ship
func in_ship(p: Vector3) -> String:
	if not _parked:
		return ""
	if sk.decks != null and sk.decks.level != "" and p.y < _ship_at.y + 1.4 and p.y != 0.0:
		return sk.zone(p.x - _ship_at.x, p.z - _ship_at.z, "")          # someone on the ground under her
	return sk.zone(p.x - _ship_at.x, p.z - _ship_at.z)


## on the ramp's side edge where it stands more than 0.6 m off the ground (wheels and feet go up its middle)
func _ramp_edge(p: Vector3) -> bool:
	return _parked and sk.ramp_edge(p.x - _ship_at.x, p.z - _ship_at.z)


## the ramp + hold floor height at (x, z), or NAN (PixelGround.overlay: the captain, the rover and every step rule
## walk on it like ground)
func _ship_floor(x: float, z: float) -> float:
	var h: float = _ship_at.y + sk.floor_at(x - _ship_at.x, z - _ship_at.z, ship_ground.low(sk)) if _parked else NAN
	return h if not is_nan(h) or fleet.others.is_empty() else fleet.floor_at(x, z)


## at start: a captain standing where he can't be (an old save, a hull that landed on him) steps to the nearest free
## ground, searched outward in rings
func _unstick() -> void:
	if not captain.visible or not _trapped(captain.position):
		return
	var c := captain.position
	if _parked and Vector2(c.x - _ship_at.x, c.z - _ship_at.z).length() < sk.near + 5.0:
		var rp := _ship_at + sk.off_at          # out by the ramp, where he steps off her
		rp.y = ground.height_at(rp.x, rp.z)
		if not _trapped(rp):
			captain.position = rp
			print("V3: captain started inside the ship, moved out to the ramp")
			return
	for ri in range(1, 90):
		var r := ri * 1.5
		var n := maxi(8, int(TAU * r / 1.5))
		for k in n:
			var a := TAU * k / n
			var q := Vector3(c.x + cos(a) * r, 0.0, c.z + sin(a) * r)
			q.y = ground.height_at(q.x, q.z)
			if not _trapped(q) and not _cliff_locked(q):
				captain.position = q
				BugReports.tell("trapped at the start", str(c.round()))
				print("V3: captain started trapped at %s, moved to %s" % [str(c.round()), str(q.round())])
				return


## walking into a wall, a rock or a hull at an angle slides him along it instead of stopping him dead (slice polish
## 12-21, gameplay thread: in the cave's narrow passages and round the town's props a thumb that is a little off held
## him still). Only round solid things: steep ground, drops, the pit and the squeeze still stop him (their own rules).
var _slide_side := 1.0
func _slide(dir: Vector3, step: float) -> void:
	var at := captain.position
	# round the parked rover or a truck also when he walks square into her: he steps out at her back, and pushing on
	# towards what lies ahead of her held him there (the Find Kesh walk, two minutes behind the rover in Halden)
	var ahead := at + dir * step
	var round_her: bool = rover != null and not rover.aboard and rover.has_method("blocks") and rover.blocks(ahead) or land.traffic != null and land.traffic.blocks(ahead)
	# [how far he turns off his way, to which side]; round her one side is tried out first, or he dithers left and right
	var tries := [[0.55, 1.0], [0.55, -1.0], [1.05, 1.0], [1.05, -1.0]]
	if round_her:
		tries = [[0.55, 1.0], [1.05, 1.0], [1.5, 1.0], [1.8, 1.0], [2.15, 1.0], [0.55, -1.0], [1.05, -1.0], [1.5, -1.0], [1.8, -1.0], [2.15, -1.0]]
	for t in tries:
		var a: float = t[0]
		var sgn: float = t[1] * _slide_side
		var d := dir.rotated(Vector3.UP, a * sgn)
		var c := at + d * step * maxf(cos(a), 0.5)
		if _solid(c):
			continue
		var kc := ground.kinds_at(c.x, c.z)
		if kc.g >= V3Surface.DEEP_G and is_nan(scatter.deck_y(c.x, c.z)):
			continue
		if not scatter.cave_step_ok(at, c) or (play != null and not play.slide_ok(at, c)):
			continue
		captain.position = c
		_slide_side = sgn
		return


## a parked ship or the wreck stands here (its top-down outline, below head height)
# ------------------------------------------------------------------ Kaia's scan beacon (Grigor 12-25 15:53Z NOTE)
## plant a beacon at pos (on the ground there); it unfolds over 0.6 s. The squad order (v3_crew.gd) calls these three.
func scan_beacon(pos: Vector3) -> Node3D:
	var b: Node3D = load("res://pixel/fx/scan_beacon.gd").new()
	b.name = "ScanBeacon"
	add_child(b)
	b.global_position = Vector3(pos.x, ground.height_at(pos.x, pos.z), pos.z)
	return b


## the scan ring from the beacon nearest pos (about 4 s, out to r metres)
func scan_ping(pos: Vector3, r: float, tint := Color(0.45, 0.95, 1.0)) -> void:
	var best: Node3D = null
	for c in get_children():
		if c.name.begins_with("ScanBeacon") and c.has_method("ping") and (best == null or c.global_position.distance_to(pos) < best.global_position.distance_to(pos)):
			best = c
	if best == null:
		best = scan_beacon(pos)
	best._ring_mat.set_shader_parameter("tint", tint)
	best.ping(r, 4.0)


## the ring of a scan with no beacon or rover under it: his own round his feet, or the ship's
func scan_ring(at: Vector2, r: float, secs: float, tint := Color(0.45, 0.95, 1.0)) -> void:
	var n: MeshInstance3D = load("res://pixel/fx/scan_ring.gd").new()
	n.reach = r
	n.tint = tint
	n.secs = secs
	add_child(n)
	n.global_position = Vector3(at.x, ground.height_at(at.x, at.y) + 0.25, at.y)


## she picks it up: it folds away and is gone (nothing stays in the world)
func scan_beacon_lift(node: Node) -> void:
	if node != null and is_instance_valid(node) and node.has_method("lift"):
		node.lift()


## everyone who walks finds their way with one helper (pixel/play/v3_walk.gd, Grigor 12-25 20:18Z): the squad, the
## raiders, the town's people, and the plan map's shading all ask walk_open
var _walker = null
func walker():
	if _walker == null:
		_walker = (load("res://pixel/play/v3_walk.gd") as GDScript).new(self)
	return _walker


func walk_open(p: Vector3) -> bool:
	return walker().open(p)


func walk_route(a: Vector3, b: Vector3) -> Array:
	return walker().route(a, b)


func _solid(p: Vector3) -> bool:
	if rover and not rover.aboard and rover.has_method("blocks") and not (scatter.below and CaveSite.rect.has_point(Vector2(p.x, p.z))) and rover.blocks(p):
		return true                       # (parked over the cave she is on its roof)
	if land.traffic != null and land.traffic.blocks(p):
		return true
	return _solid_still(p)


## all that stands where it is put (V3Walk remembers these answers; the rover it asks about fresh)
func _solid_still(p: Vector3) -> bool:
	if land.past_edge(p):
		return true
	for r in scatter.solids:
		if r.has_point(Vector2(p.x, p.z)):
			return true
	# (on a rope he climbs over the cliff's own blocks: they are the cliff)
	if play != null and play.props != null and not (play.ground != null and play.on("ground") and (rover == null or not rover._checking) and not play.ground.rope_near(p).is_empty()) and play.props.blocks(p, "drive" if (rover != null and rover._checking) else "walk"):
		return true                       # rocks, trunks and cacti (pixel/play/v3_props.gd)
	if ground.planet != null and ground.planet.sights.barred(p.x, p.z):
		return true                       # lava, boiling mud
	return _solid_shapes(p)


## the things with an outline of their own: the cave's rock, the wrecks, the parked ship
func _solid_shapes(p: Vector3) -> bool:
	if rover != null and rover._checking:
		if scatter.ledge_blocks(p.x, p.z, 0.5):
			return true
	elif CaveSite.rect.grow(4.0).has_point(Vector2(p.x, p.z)) and not scatter.cave_walkable(p.x, p.z):
		return true
	if _parked:
		var wheels: bool = rover != null and rover._checking
		var zn := _wheel_zone(p) if wheels else in_ship(p)
		if zn == "ramp" and not ramp_open:
			return true                   # the ramp's up: her stern is shut
		if zn != "" and not sk.rover_fits and rover != null and rover._checking:
			return true                   # the Burro is wider than this hold
		if zn != "":
			if sk.blocked(p.x - _ship_at.x, p.z - _ship_at.z):
				return true               # her furniture and door frames
			if _ramp_edge(p):
				return true               # the ramp's raised side edges: a drop, not a slope to drive up
			# up her ramp and in the hold: the hold's own walls are the hull round it
		elif _in_outline(sk.pic, p.x - _ship_at.x, p.z - _ship_at.z) or sk.decks != null and sk.decks.under(p.x - _ship_at.x, p.z - _ship_at.z):
			return true
	if not fleet.others.is_empty() and fleet.solid(p):
		return true
	if _in_outline("brask_wreck", p.x - ValleyMap.WRECK.x, p.z - ValleyMap.WRECK.y):
		return true
	var dw: Vector3 = land.dune_wreck()
	return _in_outline("brask_wreck", p.x - dw.x, p.z - dw.z)


## is this point (from the middle of a ship's picture) under her body, below head height
func _in_outline(pic: String, dx: float, dz: float) -> bool:
	var e = _hb.get(pic)
	if e == null:
		var top: Dictionary = pieces.piece(pic).get("top", {})
		if top.is_empty():
			return false
		e = [MetalLook.picture(top["img"]), Vector2(top["size"][0], top["size"][1])]
		_hb[pic] = e
	var sz: Vector2 = e[1]
	var u := dx / sz.x + 0.5
	var v := dz / sz.y + 0.5
	if u < 0.0 or v < 0.0 or u >= 1.0 or v >= 1.0:
		return false
	var img: Image = e[0]
	var c := img.get_pixel(int(u * img.get_width()), int(v * img.get_height()))
	return c.a > 0.5 and c.g * 24.0 < 2.0


## 12-29: does something on screen move fast enough that 20 pictures a second would show (over 12 art pixels a second)?
## Then the resting rate (FrameCap) stays off: his squad or townsfolk walking by, the creek running, a sandstorm.
var _pm_t := 0
var _pm := false


func picture_moving() -> bool:
	var now := Time.get_ticks_msec()
	if now - _pm_t < 300:
		return _pm
	_pm_t = now
	_pm = false
	if opts.get("rest", "") == "old" or rig == null or rig.camera == null:
		return false
	if storm != null and storm.on:
		_pm = true
		return true
	var cam: Camera3D = rig.camera
	var art := cam.size / maxf(pixel.low_size().y, 1.0) if pixel != null else 0.2
	for id in CaptainSprite.walkers.keys():          # [where, m/s, when]
		var w: Array = CaptainSprite.walkers[id]
		if now - int(w[2]) > 5000:
			CaptainSprite.walkers.erase(id)
		elif now - int(w[2]) < 400 and float(w[1]) > art * 12.0 and cam.is_position_in_frustum(w[0]):
			_pm = true
			return true
	# water: a few points across the ground on screen
	var f := -cam.global_basis.z
	if f.y > -0.05:
		return false
	var gy: float = ground.height_at(rig.target.global_position.x, rig.target.global_position.z)
	var half := Vector2(cam.size * low_aspect(), cam.size) * 0.5
	for j in 5:
		for i in 3:
			var o := cam.global_position + cam.global_basis.x * half.x * (i - 1) * 0.8 + cam.global_basis.y * half.y * (j - 2) * 0.45
			var p := o + f * ((o.y - gy) / -f.y)
			if ground.kinds_at(p.x, p.z).g > 0.03:
				_pm = true
				return true
	return false


func low_aspect() -> float:
	var s := get_viewport().get_visible_rect().size
	return s.x / maxf(s.y, 1.0)


func _process(delta: float) -> void:
	scatter.watch(captain.position, _parked and (rover == null or not rover.aboard))
	_handover(delta)
	_keys()
	if sk.decks != null:
		sk.decks.main = self
		sk.decks.tick(delta)
	if city != null:
		city.tick(delta)
	elif zoom_detail != null:
		zoom_detail.tick(delta)
		_close_by_ship()
	aloft.tick(delta)
	_ramp_tick(delta)
	_pose_tick(delta)
	_seat_tick(delta)
	_rook_wp_tick()
	_ines_tick()
	_ines_land_tick()
	if ctl:
		_talk_walk_tick()
		ctl.pre(delta)
	if _parked:
		if not _auto.is_empty():
			_auto_step(delta)
		elif rover == null or not rover.aboard:
			_walk(delta)
	if core != null:
		_fly_step(delta)
	_day(delta)
	_torch()
	_trail_step()
	_shared(delta)
	_stream()
	var at: Vector3 = rig.target.global_position
	# fireflies only by the water and in the forest, after dark
	var kk := ground.kinds_at(at.x, at.z)
	var wet_near := absf(at.z - ValleyMap.creek_z(at.x)) < 45.0 or kk.r > 0.3
	if ground.planet != null and ground.planet_w(at.x, at.z) > 0.5:
		wet_near = fauna != null and fauna.fly_here
	_flies.position = at + Vector3(0, 1.5, 0)
	_flies.emitting = night > 0.6 and wet_near
	_flies.visible = night > 0.5
	if hud:
		# 12-24 (his flight video, 21-24 fps over the forest): "game N ms" is the time the game's own code takes each
		# frame, so a phone recording shows whether the phone waits on the code or on the drawing
		hud.readout = "" if not show_readout else "%d%s fps%s · game %d ms · %d draws · %d MB · %02d:%02d" % [Engine.get_frames_per_second(), " of %d" % roundi(FrameCap.rate()) if FrameCap.cap_fps > 0.0 and not FrameCap.idle else "", " resting" if FrameCap.idle else (" · slowest %d ms" % roundi(frame_cap.worst_ms()) if FrameCap.cap_fps > 0.0 else ""), roundi(float(_clock_b.get("ms"))) if _clock_b != null else 0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, int(hour), int(fmod(hour, 1.0) * 60.0)]
		hud.readout2 = feedback.info_line() if show_readout and feedback != null and feedback.on else ""


# ------------------------------------------------------------------ no snapping (Grigor 12-20): getting on and off things
# takes time and is seen: he walks to the rover's door, climbs up and settles into the seat; climbs back down; walks to
# the Brask's ramp, up it and in, a moment while she spools up, then she lifts; after landing he walks down her ramp.
# A queue of small steps the captain plays instead of the stick: walk (on the ground, to a point), move (straight
# from where he is to a point in the air: climbing), wait, call. The stick cancels a walk to the door, never a climb.
var _auto: Array = []
var _auto_pos = null        # where the last auto step left him: moved elsewhere by other code (a load, a test) = cancel


var _auto_what := ""                 # what the walk-in / climb queue is doing, for the main button


func auto_busy() -> bool:
	return not _auto.is_empty()


## run what is left of a walk / climb at once (tests, skipping a scene)
func auto_finish() -> void:
	var n := 0
	while not _auto.is_empty() and n < 64:
		_auto_pos = null
		_auto_step(60.0)
		n += 1
	_auto.clear()
	_auto_pos = null


func _auto_step(delta: float) -> void:
	if _auto_pos != null and captain.position.distance_to(_auto_pos) > 2.0:
		_auto.clear()
		_auto_pos = null
		return
	var s: Dictionary = _auto[0]
	var kind: String = s["k"]
	s["t"] = float(s.get("t", 0.0)) + delta
	var done := false
	var spd := 0.0
	var stance: int = int(s.get("stance", 0))
	match kind:
		"walk":
			if _stick.length() > 0.3 and s.get("cancel", true):
				_auto.clear()
				return
			var to: Vector3 = s["to"]
			var d := Vector2(to.x - captain.position.x, to.z - captain.position.z)
			spd = float(s.get("spd", 4.2 if d.length() > 8.0 else 1.9))      # jogs a long way, walks the last steps
			if d.length() <= spd * delta or s["t"] > float(s.get("max", 20.0)):
				captain.position.x = to.x
				captain.position.z = to.z
				done = true
			else:
				var dir := d.normalized()
				captain.position += Vector3(dir.x, 0, dir.y) * spd * delta
				cs.facing = dir
				captain.facing = dir
			captain.position.y = ground.height_at(captain.position.x, captain.position.z) + scatter.cave_floor_dy(captain.position.x, captain.position.z)
			if city != null:
				city.stand()
		"move":
			if not s.has("from"):
				s["from"] = captain.position
			var a: Vector3 = s["from"]
			var b: Vector3 = s["to"]
			var k: float = clampf(s["t"] / float(s["dur"]), 0.0, 1.0)
			var e := k * k * (3.0 - 2.0 * k)
			var gy := lerpf(a.y - ground.height_at(a.x, a.z), b.y - ground.height_at(b.x, b.z), e)
			var p := a.lerp(b, e)
			if sk.decks == null or sk.decks.level == "":       # (in her rooms straight across: under a seat there may be no floor to read)
				p.y = ground.height_at(p.x, p.z) + gy
			captain.position = p
			var fd := Vector2(b.x - a.x, b.z - a.z)
			if fd.length() > 0.05:
				cs.facing = fd.normalized()
				captain.facing = cs.facing
			spd = float(s.get("spd", 0.7))
			done = k >= 1.0
		"wait":
			done = s["t"] >= float(s["dur"])
		"call":
			(s["fn"] as Callable).call()
			done = true
		"until":                              # waits for something (the rover's ramp to be down)
			done = bool((s["fn"] as Callable).call()) or s["t"] >= float(s.get("max", 10.0))
		"climb", "lift":                      # a ladder or the lift in a ship with storeys
			done = sk.decks == null or sk.decks.ride_step(s, delta)
			spd = ShipDecks.CLIMB_V if kind == "climb" and cs.cave_move == "" and not done else 0.0
		"seat":                               # into or out of the pilot's chair
			done = sk.seat == null or _seat_step(s, delta)
		"deck":                               # up or down the Outrider's ramp
			var px := captain.position
			spd = float(s.get("spd", 1.9))
			done = s["rover"].deck_walk(captain, float(s["to"]), spd, delta)
			var pd := Vector2(captain.position.x - px.x, captain.position.z - px.z)
			if pd.length() > 0.001:
				cs.facing = pd.normalized()
				captain.facing = cs.facing
	if captain.visible:
		cs.drive(delta, spd, stance)
	if done and not _auto.is_empty() and _auto[0] == s:
		_auto.pop_front()
	_auto_pos = captain.position if not _auto.is_empty() else null


## walk round the hull (not through it) to a point beside the parked Brask
func _round_ship(to: Vector3) -> Array:
	var out: Array = []
	var c := captain.position - _ship_at
	if c.x > -sk.round.x:                   # not on the ramp side: go round her nose or tail first
		var side := 1.0 if c.z >= 0.0 else -1.0
		out.append({"k": "walk", "to": _ship_at + Vector3(c.x, 0, (maxf(sk.round.z, absf(c.z)) if not sk.big else sk.round.z) * side)})
		out.append({"k": "walk", "to": _ship_at + Vector3(-sk.round.y, 0, sk.round_tail * side)})
	out.append({"k": "walk", "to": to})
	return out


# ------------------------------------------------------------------ the ramp (Grigor 12-24 05:23Z: "the same way I have a
# button to start the engines and then take off, I want a button to raise and lower the ramp")
const RAMP_TIME := 3.0
var ramp_open := true
var _ramp_move := 0.0                  # seconds left while it moves
var _ramp_s := RAMP_TIME
var _lift_warned := false


func ramp_toggle(open = null) -> void:
	if aloft.on:
		hud_say("The ramp stays shut in the air.")
		return
	if not _parked or _ramp_move > 0.0:
		return
	var want: bool = (not ramp_open) if open == null else bool(open)
	if want == ramp_open or want and aloft.shut:
		return
	_ramp_s = RAMP_TIME * (play.wear.ramp_slow() if play and play.wear and play.wear.has_method("ramp_slow") and steps else 1.0)      # a worn ramp motor crawls
	_ramp_move = _ramp_s + (_pods_k * PODS_S if want else 0.0)      # the pods swing level first
	if not want:
		ramp_open = false               # going up: shut at once (nobody steps on); coming down: open once it's down
	hud_say("Ramp coming down." if want else "Ramp coming up.")
	_ramp_want = want


## is he at the ship's ramp: on the ground by its foot or beside it, or in the hold at its head
const RAMP_REACH := 7.0
func _at_ramp() -> bool:
	if not landed() or aboard_parked or auto_busy() or sk.foot == sk.ramp_top:
		return false
	var c := _cap2() - Vector2(_ship_at.x, _ship_at.z)
	var a := Vector2(sk.foot.x, sk.foot.z)
	var b := Vector2(sk.ramp_top.x, sk.ramp_top.z)
	return c.distance_to(Geometry2D.get_closest_point_to_segment(c, a, b)) < RAMP_REACH


## who stands on it, so it can't go up yet ("" = nobody)
func _rover_on_ramp() -> bool:
	if rover == null or not rover.visible or not sk.rover_fits or not _parked:
		return false
	for x in [-3.4, 0.0, 3.4]:                    # (the ramp only takes it lengthwise)
		if _wheel_zone(rover.position + Vector3(x, 0, 0)) == "ramp":
			return true
	return false


func _on_ramp() -> String:
	if in_ship(captain.position) == "ramp" and captain.visible:
		return "Step off the ramp first."
	if _rover_on_ramp():
		return "The rover stands on the ramp."
	if play != null and play.crew != null:
		for c in play.crew.members().values() + play.crew.home.values():
			var nd: Node3D = c.get("node")
			if nd != null and nd.visible and in_ship(nd.global_position) == "ramp":
				return "Wait, somebody is on the ramp."
	return ""


var _ramp_want := true
func _ramp_tick(delta: float) -> void:
	if _ramp_move <= 0.0:
		return
	_ramp_move -= delta
	if _ramp_move <= 0.0:
		ramp_open = _ramp_want


## the Brask: walk to her ramp, up it into the hold, a moment while she spools up, then lift
func board_ship() -> void:
	if not _parked or not captain.visible or auto_busy():
		return
	var inside := in_ship(captain.position) in ["hold", "cabin"]
	var lift_way := [] if inside else _under_to_lift()
	if not lift_way.is_empty():         # he is nearer her nose: up by the lift under her belly, the ramp can stay as it is
		_auto_what = "Boarding"
		_auto = lift_way + _to_seat(true)
		_seat_then()
		return
	if not ramp_open and not inside:    # (inside he only sits down: a ramp he raised stays up)
		ramp_toggle(true)               # she lowers it for him; he walks up once it's down
		_auto_what = "Ramp coming down"
		_auto = [{"k": "wait", "dur": _ramp_move + 0.1}, {"k": "call", "fn": func(): _auto.clear(); board_ship()}]
		return
	_auto_what = "Boarding"
	if inside:
		_auto = []                      # he is already inside: on to the seat
	else:
		var top := _ship_at + sk.ramp_top
		top.y = ground.height_at(top.x, top.z)
		top.y += sk.ramp_top_y
		_auto = _round_ship(_ship_at + sk.foot) if in_ship(captain.position) != "ramp" else []
		_auto.append({"k": "move", "to": top, "dur": sk.ramp_s, "spd": 1.7})
	_auto.append_array(_to_seat())
	_seat_then()


## the walk to the lift under a ship that has one, if that is clearly nearer than her ramp ([] = it isn't)
func _under_to_lift() -> Array:
	if sk.decks == null or in_ship(captain.position) != "":
		return []
	var c := Vector2(captain.position.x - _ship_at.x, captain.position.z - _ship_at.z)
	if c.distance_to(sk.decks.lift) + 6.0 > c.distance_to(Vector2(sk.foot.x, sk.foot.z)):
		return []
	var by: Vector2 = sk.decks.lift + (c - sk.decks.lift).normalized() * 1.8
	return walk_route(captain.position, _ship_at + Vector3(by.x, 0, by.y)).map(func(p): return {"k": "walk", "to": p, "spd": 3.6, "max": 20.0})


func _seat_then() -> void:
	if steps:
		_auto.append({"k": "call", "fn": func():
			if aloft.on:
				aloft.sit_down()
				return
			aboard_parked = true
			_sit()
			engines_on = false
			hud_say("Aboard. Engines cold.")})
		return
	_auto.append({"k": "call", "fn": func():
		captain.visible = false
		cs.visible = false
		hud_say("Engines spooling up")})
	_auto.append({"k": "wait", "dur": 1.6})
	_auto.append({"k": "call", "fn": func(): _take_off()})


## from wherever he stands inside, through her rooms to the pilot's seat (and the same way back out)
func _to_seat(from_under := false) -> Array:
	var out := []
	if sk.seat == null:
		return out
	if sk.decks != null:
		var c := captain.position - _ship_at
		var lv: String = sk.decks.level
		var w0: Vector3 = sk.way[-1]
		out = sk.decks.route_lift("ground" if from_under else "main" if lv == "" else lv, Vector2(c.x, c.z) if lv != "" else Vector2(sk.ramp_top.x, sk.ramp_top.z), "up", Vector2(w0.x, w0.z))
		out.append({"k": "seat"})
		return out
	var lx := captain.position.x - _ship_at.x if in_ship(captain.position) in ["hold", "cabin"] else -99.0
	for w in sk.way:
		if (w as Vector3).x > lx + 0.1:
			out.append({"k": "walk", "to": _ship_at + (w as Vector3), "spd": 2.3})
	if sk.seat_from != null:
		out.append({"k": "walk", "to": _ship_at + (sk.seat_from as Vector3), "spd": 1.3, "max": 3.0})
	out.append({"k": "seat"})
	return out


## Grigor 12-31: "There should be an animation of when I sit on the chair, so the character should make an animation". The step
## that sits him down (or up = true: gets him up again): the last small steps backwards to the chair while he turns to face
## forward, hands to the arms, down (LadderRide has the numbers the pictures were posed on). What comes after is queued behind it.
func _seat_step(s: Dictionary, delta: float) -> bool:
	var getting_up: bool = s.get("up", false)
	if not s.has("from"):
		s["from"] = captain.position
		if getting_up:
			var w: Vector3 = _ship_at + ((sk.way[-1] if sk.seat_from == null else sk.seat_from) as Vector3)
			s["from"] = Vector3(w.x, _seat_floor().y, w.z)
		s["far"] = cs.facing
	var k := clampf(float(s["t"]) / LadderRide.SIT_T, 0.0, 1.0)
	var u := 1.0 - k if getting_up else k
	captain.position = (s["from"] as Vector3).lerp(_seat_at(), LadderRide.seat_step(u))
	cs.facing = V3Crew._turn(cs.facing, Vector2(1, 0), delta * 1.5) if k < 1.0 else Vector2(1, 0)
	captain.facing = cs.facing
	LadderRide.sit_on(cs, minf(u, 0.999), delta)
	if k >= 1.0 and getting_up:
		LadderRide.done_on(cs)
	return k >= 1.0


## the middle of the pilot's chair on the floor, and where his feet are when he sits in it (low in it for a look without pictures)
func _seat_floor() -> Vector3:
	return _ship_at + Vector3(sk.chair.x, sk.floor_y + sk.seat_dy, sk.chair.z)


func _seat_at() -> Vector3:
	if cs.draws("seated"):
		return LadderRide.seat_mark(_seat_floor(), Vector2(1, 0)) + Vector3(0, sk.chair.y - LadderRide.HIP, 0)
	return Vector3(_ship_at.x + (sk.seat as Vector3).x, _seat_floor().y + (sk.seat as Vector3).y, _ship_at.z + (sk.seat as Vector3).z)


## her systems' marks (V3ShipSys.go): the way to a spot in or beside her, down her middle and round the furniture. [] = he
## can't get there from here (the ramp is up)
func walk_to_spot(at: Vector3, outside: bool) -> Array:
	var inside := in_ship(captain.position) in ["hold", "cabin"]
	var out := []
	var here := captain.position - _ship_at
	if outside:
		if inside:
			return []
		for w in walk_route(captain.position, _ship_at + at):
			out.append({"k": "walk", "to": w, "spd": 2.6, "max": 8.0})
		return out
	if not inside:
		if not ramp_open or _ramp_move > 0.0 or not _near_ship():
			return []
		if in_ship(captain.position) != "ramp":
			out = _round_ship(_ship_at + sk.foot)
		var top := _ship_at + sk.ramp_top
		top.y = ground.height_at(top.x, top.z) + sk.ramp_top_y
		out.append({"k": "move", "to": top, "dur": sk.ramp_s, "spd": 1.7})
		here = sk.ramp_top
	var mid := func(x: float) -> Vector3: return Vector3(x, 0, -0.68 if x > 2.0 else 0.0)      # her aisle: the middle, past the seats on their far side
	var pts := []
	if Vector2(here.x - at.x, here.z - at.z).length() > 1.2:
		pts.append(mid.call(here.x))
		for x in ([1.6, 2.05] if at.x > here.x else [2.05, 1.6]):          # the step round the second seat
			if (x - here.x) * (x - at.x) < 0.0:
				pts.append(mid.call(x))
		pts.append(mid.call(at.x))
	pts.append(at)
	for p in pts:
		out.append({"k": "walk", "to": _ship_at + p, "spd": 2.3})
	return out


func _deck_clear(a: Vector3, b: Vector3) -> bool:
	var n := maxi(1, ceili(Vector2(b.x - a.x, b.z - a.z).length() / 0.1))
	for i in range(1, n + 1):
		if _solid(a.lerp(b, float(i) / n)):
			return false
	return true


## a tap on the screen while he stands inside her (V3Controls.goto_screen asks first; true = handled here). A tap on
## her deck means the deck, not the ground under it; a tap on the land outside walks him down her aisle and the ramp, then
## on to the spot. Her walls and hull = no walk out by mistake
func ship_tap(sp: Vector2) -> bool:
	if city != null and city.tap(sp):
		return true
	if sk.seat == null or not _parked or not captain.visible or auto_busy() or not in_ship(captain.position) in ["hold", "cabin"]:
		return false
	var o: Vector3 = rig.camera.project_ray_origin(sp)
	var d: Vector3 = rig.camera.project_ray_normal(sp)
	if d.y > -0.05:
		return false
	if sk.decks != null:
		return _deck_tap(sp, o, d)
	var deck := o + d * ((_ship_at.y + sk.floor_y - o.y) / d.y)
	if in_ship(deck) in ["hold", "cabin"]:
		# (her aisle is narrower than the way-finder's half-metre cells can tell: her own rooms, her own way)
		var at := Vector3(deck.x - _ship_at.x, 0, deck.z - _ship_at.z)
		if _deck_clear(captain.position, deck):
			walk_steps([{"k": "walk", "to": deck, "spd": 2.3}], "Walking")
		else:
			if _solid(deck):
				at.z = -0.68 if at.x > 2.0 else 0.0          # on a seat, a bunk, the crates: as near as her aisle goes
			walk_steps(walk_to_spot(at, false), "Walking")
		return true
	var out = ctl.ground_hit(sp)
	if out == null or in_ship(out) in ["hold", "cabin"] or _solid(out) or _solid(deck):
		return true
	if not ramp_open:
		hud.toast("The ramp is moving." if _ramp_move > 0.0 else "The ramp is up. RAMP DOWN opens the way out.", 3.0)
		return true
	var st := walk_to_spot(sk.ramp_top, false)
	st.append({"k": "walk", "to": _ship_at + sk.foot, "spd": 2.3})
	st.append({"k": "call", "fn": func():
		_auto.clear()
		if out.distance_to(captain.position) > 1.0 and in_ship(out) == "":
			ctl.goto = out})
	walk_steps(st, "Walking out")
	return true


## the same in a ship with storeys: a tap means the floor he is on; past her hull = out by the ramp and on to the spot
func _deck_tap(sp: Vector2, o: Vector3, d: Vector3) -> bool:
	var dk: ShipDecks = sk.decks
	var c := captain.position - _ship_at
	var h: float = sk.floor_y + (sk.seat_dy if dk.level == "up" else 0.0)
	var at := Vector2.INF
	for i in 2:                          # (some floors lie a step higher: look again at that height)
		var q := o + d * ((_ship_at.y + h - o.y) / d.y) - _ship_at
		at = dk.nearest(dk.level, q.x, q.z, 1.8)
		if at == Vector2.INF:
			break
		h = dk.y_at(dk.level, at.x, at.y)
	if at != Vector2.INF:
		walk_steps(dk.route(dk.level, Vector2(c.x, c.z), dk.level, at, 2.6), "Walking")
		return true
	var out = ctl.ground_hit(sp)
	if out == null or _solid(out) or in_ship(out) != "" or absf(out.x - _ship_at.x) < 32.0 and absf(out.z - _ship_at.z) < 9.0:
		return true
	if aloft.on:
		return true
	if not ramp_open:
		hud.toast("The ramp is moving." if _ramp_move > 0.0 else "The ramp is up. RAMP DOWN opens the way out.", 3.0)
		return true
	var st := _deck_way_out()
	st.append({"k": "call", "fn": func():
		_auto.clear()
		if out.distance_to(captain.position) > 1.0:
			ctl.goto = out})
	walk_steps(st, "Walking out")
	return true


func _deck_way_out() -> Array:
	var c := captain.position - _ship_at
	var st: Array = sk.decks.route(sk.decks.level, Vector2(c.x, c.z), "main", Vector2(sk.ramp_top.x, sk.ramp_top.z))
	st.append({"k": "walk", "to": _ship_at + sk.foot, "spd": 2.6})
	return st


func walk_steps(st: Array, what: String) -> void:
	if auto_busy():
		return
	_auto_what = what
	_auto = st


## STEPS: up out of the seat, and he is free to walk about inside her
func stand_up() -> void:
	if ship != null and core != null:
		aloft.rise()
		return
	if aloft.busy() or not aboard_parked or sk.seat == null or auto_busy() or _ramp_move > 0.0:
		return
	aboard_parked = false
	engines_on = false
	_leave_seat()
	_auto_what = "Getting up"


func _leave_seat() -> void:
	captain.visible = true
	_stand_up()
	captain.position = _seat_at()
	rig.target = captain
	if sk.decks != null:
		sk.decks.level = "up"
	_auto = [{"k": "seat", "up": true}]
	if sk.seat_from != null:
		_auto.append({"k": "walk", "to": _ship_at + (sk.way[-1] as Vector3), "spd": 1.3, "max": 3.0})


## STEPS: the engines spool (a moment), then she is ready to lift
func engines(on: bool) -> void:
	if aloft.busy() or aloft.on or not aboard_parked or auto_busy():
		return
	if not on:
		engines_on = false
		hud_say("Engines off.")
		return
	_auto_what = "Spooling up"
	_auto = [{"k": "wait", "dur": 1.6}, {"k": "call", "fn": func():
		engines_on = true
		hud_say("Engines hot. Ready to lift.")}]


var _crew_in := false
func lift_off() -> void:
	if aloft.busy() or aloft.on or not aboard_parked or not engines_on or auto_busy() or _ramp_move > 0.0:
		return
	# nobody left behind: the crew say who's still out there (press LIFT OFF again to go anyway)
	var cr = play.crew if play != null and play.get("crew") != null else null
	var outside: Array = cr.left_outside() if cr != null else []
	if not outside.is_empty() and not _lift_warned:
		_lift_warned = true
		hud.toast("Ines: %s still outside, Captain. Lift off again to leave without them." % _names(outside), 5.0)
		return
	if ramp_open and _rover_on_ramp():
		hud.toast("The rover stands on the ramp, so it can't come up. Drive it all the way in, or off.", 4.5)
		return
	_lift_warned = false
	if ramp_open and cr != null and cr.yard.boarding() and not _crew_in:
		# those who live round her are still on their way up the ramp: a moment for them
		_auto_what = "Crew coming aboard"
		_auto = [{"k": "until", "max": ShipYard.HOLD_UP, "fn": func(): return not cr.yard.boarding()}, {"k": "call", "fn": func():
			_auto.clear()
			_crew_in = true
			lift_off()
			_crew_in = false}]
		return
	aboard_parked = false
	if ramp_open:
		ramp_toggle(false)               # up before she lifts
		_auto_what = "Ramp coming up"
		_auto = [{"k": "wait", "dur": _ramp_move + 0.1}]
	if sk.decks != null:
		sk.decks.car_to = sk.decks.stop_y("main")        # the lift comes up off the ground with the ramp
	if not sk.pods_swing():
		if _auto.is_empty():
			_take_off()
		else:
			_auto.append({"k": "call", "fn": func(): _take_off()})
		return
	# her pods swing down, then she lifts on them
	if _auto.is_empty():
		_auto_what = "Pods down"
	_auto.append({"k": "call", "fn": func():
		_auto_what = "Pods down"
		_pods_goal = 1.0})
	_auto.append({"k": "wait", "dur": PODS_S + 0.1})
	_auto.append({"k": "call", "fn": func(): _take_off()})


func _names(a: Array) -> String:
	if a.size() == 1:
		return "%s is" % a[0]
	return "%s and %s are" % [", ".join(a.slice(0, a.size() - 1)), a[-1]]


## STEPS: out of her: engines off, the ramp comes down and he walks down it
func get_out() -> void:
	if aloft.busy() or aloft.on or not aboard_parked or auto_busy() or _ramp_move > 0.0:
		return
	if not ramp_open:
		ramp_toggle(true)                # the ramp comes down first, then he walks down it
		_auto_what = "Ramp coming down"
		_auto = [{"k": "wait", "dur": _ramp_move + 0.1}, {"k": "call", "fn": func(): _auto.clear(); get_out()}]
		return
	aboard_parked = false
	engines_on = false
	if sk.seat != null:
		# out of the seat, back through her rooms and down the ramp
		_leave_seat()
		_auto_what = "Getting out"
		if sk.decks != null:
			var w0: Vector3 = sk.way[-1]
			_auto.append_array(sk.decks.route_lift("up", Vector2(w0.x, w0.z), "main", Vector2(sk.ramp_top.x, sk.ramp_top.z)))
			_auto.append({"k": "walk", "to": _ship_at + sk.foot, "spd": 2.3})
			return
		for i in range(sk.way.size() - 2, -1, -1):
			_auto.append({"k": "walk", "to": _ship_at + (sk.way[i] as Vector3), "spd": 2.3})
		_auto.append({"k": "walk", "to": _ship_at + sk.ramp_top, "spd": 2.3})
		_auto.append({"k": "walk", "to": _ship_at + sk.foot, "spd": 1.9})
		return
	captain.position = _ship_at + sk.foot
	captain.position.y = ground.height_at(captain.position.x, captain.position.z)
	captain.visible = true
	cs.visible = true
	rig.target = captain
	_ramp_down()


func gear_toggle() -> void:
	if core == null or _landing and not _gear_up:
		return
	if flight.alt < GEAR_MIN:
		hud.toast("Climb above %d m first: the legs need room to fold." % int(GEAR_MIN))
		return
	_gear_up = not _gear_up
	if _gear_up and ctl:
		ctl.clear_goto()                  # tap-to-fly is a gear-down thing (Grigor 12-23): the stick has her now
	ines_says("Gear coming up." if _gear_up else "Gear coming down.", 2.5)


## after landing: the ramp comes down and he walks down it (from halfway up, so he is soon on the ground)
func _ramp_down() -> void:
	_stand_up()
	var mid := _ship_at + Vector3(sk.ramp_x.y, 0, sk.foot.z)
	mid.y = ground.height_at(mid.x, mid.z) + sk.ramp_mid_y
	var foot := captain.position
	captain.position = mid
	_auto = [{"k": "move", "to": foot, "dur": 4.0, "spd": 1.7}]


## the rover: walk to the seat's door, climb up (crouched, slow) and settle in; then the rover takes over
func board_rover(at_wheel := true) -> void:
	if rover == null or rover.aboard or not captain.visible or auto_busy():
		return
	if aloft.on:
		hud_say("Not in the air.")
		return
	var seat := 0 if at_wheel and rover.seats[0] == "" else -1
	if seat < 0:
		for i in [1, 2, 3, 4, 0]:
			if rover.seats[i] == "":
				seat = i
				break
	if seat < 0:
		return
	if rover.has_method("board_steps"):
		_auto_what = "To the ramp"
		_auto = rover.board_steps(at_wheel)
		return
	var door: Vector3 = rover._door(seat)
	var sp: Vector3 = door
	var rn: String = rover.SEAT_RIDER[seat]
	if rover.parts.has(rn):
		sp = (rover.parts[rn] as Node3D).global_position
	var g := ground.height_at(door.x, door.z)
	var step := door.lerp(sp, 0.45)
	step.y = g + 0.75
	var seat_p := door.lerp(sp, 0.85)
	seat_p.y = g + 1.25
	door.y = g
	_auto_what = "To the wheel" if at_wheel else "Climbing in"
	_auto = [{"k": "walk", "to": door, "max": 8.0},
		{"k": "move", "to": step, "dur": 0.7, "stance": 1, "spd": 0.6},
		{"k": "move", "to": seat_p, "dur": 0.6, "stance": 1, "spd": 0.5},
		{"k": "call", "fn": func(): rover.get_in(at_wheel)}]


## climb down from the rover: out of the seat, down the side, feet on the ground
func leave_rover() -> void:
	if rover == null or not rover.aboard or auto_busy():
		return
	if rover.has_method("leave_steps"):
		_auto_what = "Getting out"
		_auto = rover.leave_steps()
		return
	var seat: int = maxi(rover.seats.find("captain"), 0)
	var sp: Vector3 = rover._door(seat)
	var rn: String = rover.SEAT_RIDER[seat]
	if rover.parts.has(rn):
		sp = (rover.parts[rn] as Node3D).global_position
	rover.get_out()
	var door := captain.position
	var g := ground.height_at(door.x, door.z)
	var high := door.lerp(sp, 0.8)
	high.y = g + 1.25
	var step := door.lerp(sp, 0.4)
	step.y = g + 0.7
	captain.position = high
	_auto_what = "Getting out"
	_auto = [{"k": "move", "to": step, "dur": 0.6, "stance": 1, "spd": 0.5},
		{"k": "move", "to": door, "dur": 0.6, "stance": 1, "spd": 0.6},
		{"k": "wait", "dur": 0.25}]


func hud_say(t: String) -> void:
	if hud and hud.has_method("toast"):
		hud.toast(t, 2.0)


## boot prints in the sand (left, right, every 0.75 m) and plants he walks through bend down a little and come back
func _trail_step() -> void:
	var p := captain.global_position
	trail.follow(Vector2(p.x, p.z))
	plants.follow(Vector2(p.x, p.z))
	if not captain.visible or not _parked or (walk_in != null and walk_in.cur >= 0) \
			or p.y > ground.height_at(p.x, p.z) + 0.3 or in_ship(p) != "":    # climbing, ramp, hold: no prints in the air
		_foot_last = Vector3.INF
		return
	plants.walker("him", Vector2(p.x, p.z), 0.95, 1.1)
	if _foot_last == Vector3.INF:
		_foot_last = p
		return
	var d := Vector2(p.x - _foot_last.x, p.z - _foot_last.z)
	_foot_last = p
	if d.length() > 3.0:                        # a jump (respawn, set down): no prints across the gap
		return
	_foot_d += d.length()
	var fv := _foot_d / maxf(trail.now - _foot_t, 0.05)
	if _foot_d < TrailMap.stride(fv) or d.length() < 0.001:
		return
	_foot_t = trail.now
	_foot_d = 0.0
	_foot_side = -_foot_side
	trail.boot(Vector2(p.x, p.z), d, _foot_side, 0.55, "him", TrailMap.running(fv))
	trail.trample(Vector2(p.x, p.z), 1.1, 0.35)


func _keys() -> void:
	if _stick_id >= 0 or (hud != null and hud.controls_busy()):
		return
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		v.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		v.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		v.y += 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		v.y -= 1
	if Input.is_key_pressed(KEY_SHIFT):
		v *= 1.0
	else:
		v *= 0.8
	_stick = v
	if not _btn_held():
		_up = (1.0 if Input.is_key_pressed(KEY_SPACE) else 0.0) - (1.0 if Input.is_key_pressed(KEY_C) else 0.0)


func _btn_held() -> bool:
	return hud != null and hud.rocker_held()


# ------------------------------------------------------------------ phone controls + HUD (pixel/ui/v3_hud.gd)
func _make_hud() -> void:
	ctl = V3Controls.new()
	ctl.name = "Controls"
	add_child(ctl)
	ctl.setup(self)
	hud = (load("res://pixel/ui/v3_hud.gd") as GDScript).new()
	hud.name = "V3Hud"
	add_child(hud)
	hud.setup(self)
	hud.mark_style = String(opts.get("marks", "tick"))     # link marks=glint|tick|badge (the look is Grigor's pick)
	flight_ring = (load("res://pixel/ui/v3_flight_ring.gd") as GDScript).new()
	flight_ring.name = "FlightRing"
	flight_ring.main = self
	hud.add_child(flight_ring)
	hud.move_child(flight_ring, 0)            # under the buttons and sticks
	if opts.get("ring", "1") == "0":
		flight_ring_on = false
	if opts.get("hud", "1") == "0":
		hud.visible = false
	if opts.has("tab"):
		hud.device.call_deferred("open", str(opts["tab"]))


func _next_time() -> void:
	var stops := [6.4, 12.5, 17.6, 19.2, 22.0]
	for s in stops:
		if s > hour + 0.05:
			hour = s
			return
	hour = stops[0]


## V3 night drama (lighting study): the captain's flashlight throws long (40 m, a narrow warm beam held low, so rocks,
## people and buildings cast long shadows away from him) and its beam shows faintly in the night air (link beam=0 off)
var _beam: MeshInstance3D
var _torch_set := false

func _torch() -> void:
	var t: Lamp = lights.torch
	if t == null:
		return
	if not _torch_set:
		_torch_set = true
		t.reach = 30.0
		t.cone_deg = 30.0
		t.core = 0.2         # soft all round: the pool fades in from his feet instead of starting at a hard arc
		t.power = 1.6
		t.color = Color(1.0, 0.90, 0.74)
		if opts.get("beam", "0") == "1":      # off (Grigor 12-20: read as a second light, cut a line where it met the ground)
			_beam = MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.04
			cm.bottom_radius = tan(deg_to_rad(t.cone_deg * 0.8)) * 1.0
			cm.height = 1.0
			cm.radial_segments = 12
			cm.rings = 1
			cm.cap_top = false
			cm.cap_bottom = false
			_beam.mesh = cm
			var m := ShaderMaterial.new()
			m.shader = load("res://pixel/torch_beam.gdshader")
			m.render_priority = 105
			_beam.material_override = m
			_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_beam.top_level = true
			add_child(_beam)
	# indoors (walk-in rooms have their own lamps) he points it at the floor: a soft pool, no beam in the air
	var wf: float = walk_in.room_fade() if walk_in else 0.0
	in_cave_dark = walk_in != null and walk_in.cave_fade() > 0.2      # the torch comes on in the cave, day or night
	t.power = 1.6 * (1.0 - 0.75 * wf)
	t.reach = 30.0 - 22.0 * wf
	# Grigor 12-24 NOTE in the cave butte ("The light is not casting in the ground in the cave so I can barely see
	# where I'm going"): the cave counts as a walk-in room, so the torch was turned down to a quarter like in a lit
	# room. Underground it is the only light: full power, and it reaches down the passage
	# ... and its light was blocked: its rays march through the height buffer, and in the cave that holds the butte's
	# top (the roof over him), so every floor point was "behind rock". Underground the torch casts no buffer shadows.
	t.shadows = not in_cave_dark
	if in_cave_dark:
		t.power = 2.2 * (1.0 + 0.5 * float(night))          # (the night's colours darken the cave's picture too)
		t.reach = 18.0
	if play != null and play.cave != null:
		var ck: float = play.cave.torch_k()          # the torch's cell running down (pixel/play/v3_cave_deep.gd)
		t.power *= ck
		t.reach *= lerpf(0.25, 1.0, ck)
	# held low and nearly level: the beam rakes along the ground instead of making a pool at his feet
	var f: Vector2 = captain.facing
	lights.torch_tilt = -0.15
	t.cone_deg = 30.0
	t.core = 0.2
	# Grigor 12-21 NOTE in Lowhollow: the lamp didn't show the path or himself. Underground the level beam only lit
	# far walls: point it at the floor ahead in a wider cone, and let a little of it spill back onto him.
	if in_cave_dark:
		lights.torch_tilt = -0.36
		t.cone_deg = 40.0
		t.core = 0.32
	_cave_spill(t)
	var aim := Vector3(f.x, lights.torch_tilt, f.y).normalized()
	if _beam:
		_beam.visible = t.on and captain.visible and wf < 0.5
		if _beam.visible:
			var L := 13.0
			var from := t.global_position + aim * 0.3
			# the cylinder's axis is its +y: point -y along the beam, scale it to L
			var y := -aim
			var x := y.cross(Vector3.UP).normalized()
			if x.length() < 0.1:
				x = Vector3.RIGHT
			var z := x.cross(y).normalized()
			_beam.global_transform = Transform3D(Basis(x * L, y * L, z * L), from + aim * L * 0.5)


var _spill: Lamp = null


## underground only: the torch's own spill (walls and his hands bounce it back) keeps him and the floor round him seen
func _cave_spill(t: Lamp) -> void:
	if _spill == null:
		_spill = Lamp.new()
		_spill.name = "CaveSpill"
		_spill.cone_deg = 180.0
		_spill.core = 0.4
		_spill.reach = 8.0
		_spill.color = Color(1.0, 0.88, 0.72)
		_spill.shadows = false
		add_child(_spill)
	_spill.on = in_cave_dark and t.on and captain.visible
	if _spill.on:
		_spill.power = 0.95 * clampf(t.power / 1.6, 0.0, 1.0)
		var f: Vector2 = captain.facing
		_spill.global_transform = Transform3D(Basis.looking_at(Vector3(0, -1, 0.001), Vector3.FORWARD),
			captain.global_position + Vector3(f.x * 0.6, 2.2, f.y * 0.6))


# ------------------------------------------------------------------ what the V3 interface asks the valley
## (pixel/ui/v3_hud.gd + v3_device.gd). Other threads feed new actions, rows and lines through these.
var torch_off := false              # the captain switched his torch off (ring TORCH); MovingLights reads it
var _said := []                     # last thoughts, so he does not repeat himself
const CREW_FULL := {"Rook": ["Rook Osei", "Driver"], "Kaia": ["Kaia Lund", "Scanner"], "Mira": ["Mira Castell", "Gunner"],
	"Odile": ["Odile Marr", "Loadmaster"], "Sefu": ["Sefu Achterberg", "Medic"], "Ines": ["Ines Varga", "Pilot"], "Tomas": ["Tomas Brell", "Engineer"]}


func _cap2() -> Vector2:
	return Vector2(captain.global_position.x, captain.global_position.z)


func _near_ship() -> bool:
	return _parked and captain.visible and _cap2().distance_to(Vector2(_ship_at.x, _ship_at.z)) < sk.near


func _near_rover() -> bool:
	return rover != null and captain.visible and not rover.aboard and rover.near_captain()


## the context buttons by the right thumb: the first with main = true is the big amber one
func ui_actions() -> Array:
	var out := []
	if auto_busy() and flight.phase != "air":
		# getting on or off takes time and is seen (no snapping): the main button says so; a tap stops it
		return [{"id": "auto_stop", "label": _auto_what if _auto_what != "" else "Moving", "icon": "close", "main": true, "busy": true,
			"off": _auto_what in ["Getting out", "On the rope"]}]
	if aloft.busy() and aloft.phase != "board":
		return []                            # from the rooms to the sky or back: a moment, nothing to press
	if flight.phase == "air":
		var by_her: bool = core != null and core.pilot and not _landing
		out.append({"id": "land", "label": "Landing" if _landing or _ines_landing else ("Ines: land" if by_her else "Land"), "icon": "land", "main": true, "off": _landing or _ines_landing})
		if steps and ship != null and sk.decks != null:
			# (Grigor 12-31: "ask Ines to fly us to location while I still walk around")
			out.append({"id": "step_stand", "label": "Leave seat", "icon": "exit", "off": not aloft.can_rise()})
		if steps and ship != null:
			var moving: bool = ship.gear > 0.01 and ship.gear < 0.99
			out.append({"id": "step_gear", "label": ("Gear moving" if moving else ("Gear down" if _gear_up else "Gear up")), "icon": "down" if _gear_up else "up",
				"off": moving or flight.alt < GEAR_MIN})
		return out
	if aboard_parked:
		if engines_on:
			out.append({"id": "step_lift", "label": "Lift off", "icon": "fly", "main": true})
			out.append({"id": "step_engines_off", "label": "Engines off", "icon": "close"})
		else:
			out.append({"id": "step_engines", "label": "Spool up", "icon": "bolt", "main": true})
		out.append({"id": "ines_go", "label": "Ines: flying" if ines_trip else _ines_label(), "icon": "waypoint" if map_marker() == null else "map", "off": ines_trip})
		out.append({"id": "step_ramp", "label": "Ramp moving" if _ramp_move > 0.0 else ("Ramp up" if ramp_open else "Ramp down"),
			"icon": "up" if ramp_open else "down", "off": _ramp_move > 0.0})
		if sk.seat != null:
			# (Grigor 12-30: "I want leave seat instead. And that should not trigger the ramp to lower")
			out.append({"id": "step_stand", "label": "Leave seat", "icon": "exit"})
		else:
			out.append({"id": "step_out", "label": "Get out", "icon": "exit"})
		return out
	if rover and rover.aboard:
		if rover.turret_on:
			# the turret: his right thumb aims it, the big button works what he picked (never the stick itself)
			out.append({"id": "r_fire", "label": rover.fire_label(), "icon": {"gun": "combat", "scan": "scan", "light": "torch"}[rover.tool], "main": true})
			out.append({"id": "r_tool", "label": {"gun": "Gun", "scan": "Scanner", "light": "Light"}[rover.tool], "icon": "more"})
		if play != null and play.on("ore"):
			out.append_array(play.ore.actions())           # ore in the laser's reach, or her bed at the ship
		out.append({"id": "r_out", "label": "Get out", "icon": "exit", "main": not rover.turret_on})
		if rover.turret_on:
			# (Grigor 12-30: "tapping on the rover or tap and hold on the rover and then more options through it that way, so it
			# doesn't have too many buttons around the main controls") the rest is her ring's: _outrider_ring
			if not rover.driving:
				out.append({"id": "r_wheel", "label": "Wheel", "icon": "drive"})
			if not _rover_told and rover.driving:
				_rover_told = true
				hud.toast("Tap the rover for the mast, the crew and the rest.", 5.0)
			return out
		out.append_array(_rover_extras(true))
		return out
	if play and play.get("combat") != null and captain.visible and play.combat.in_fight():
		# a fight (Grigor 12-21 "I got shot, but I can't shoot back"): his gun fires by itself at the locked raider;
		# the thumb gets TAKE COVER and the squad's tactics (V2's tactics board, one tap each)
		# Grigor 12-26 (combat tidy, layout A picked): the squad's tactics moved into SQUAD's hold (ATTACK / FLANK /
		# SUPPRESS); the thumb keeps TAKE COVER alone, and holding it brings his own fight moves (RELOAD)
		var in_cover := true
		for it in play.combat.self_items():
			if String(it[1]) == "cover_me":
				in_cover = false
		out.append({"id": "p:cover_me", "label": "In cover" if in_cover else "Take cover", "icon": "down", "main": true, "off": in_cover})
		return out
	var ns := _near_ship()
	var nr := _near_rover() and not aloft.on
	var ship_first: bool = ns and (not nr or _cap2().distance_to(Vector2(_ship_at.x, _ship_at.z)) - sk.near * 0.62 < _cap2().distance_to(Vector2(rover.position.x, rover.position.z)))
	if ns and ship_first:
		out.append({"id": "fly", "label": "Take the seat" if aloft.on else "Fly" if fleet.others.is_empty() else "Fly " + sk.title, "icon": "fly", "main": true})
	if steps and sk.seat != null and aloft.aboard() and aloft.phase == "":
		out.append({"id": "ines_go", "label": "Ines: flying" if ines_trip else _ines_label(), "icon": "waypoint" if map_marker() == null else "map", "off": ines_trip or _landing})
		if aloft.on:
			out.append({"id": "land", "label": "Landing" if _landing else "Land", "icon": "land", "off": _landing})
	# on his feet inside her with the ramp up: the way out is his to open, from any room. At the ramp, outside or in the hold,
	# he works it either way (Grigor 12-31 NOTE at the Brask: "I also want to be able to lower or raise it")
	if captain.visible and _at_ramp():
		out.append({"id": "ship_ramp", "label": "Ramp moving" if _ramp_move > 0.0 else ("Ramp up" if ramp_open else "Ramp down"), "icon": "up" if ramp_open else "down", "off": _ramp_move > 0.0})
	elif not aloft.on and steps and sk.seat != null and captain.visible and (not ramp_open or _ramp_move > 0.0) and in_ship(captain.position) in ["hold", "cabin"]:
		out.append({"id": "ship_ramp", "label": "Ramp moving" if _ramp_move > 0.0 else "Ramp down", "icon": "down", "off": _ramp_move > 0.0})
	if nr:
		var rb: Dictionary = rover.ramp_button() if rover.has_method("ramp_button") else {}
		if rb.is_empty() or rover.ramp > 0.0 and not rb["off"]:
			out.append({"id": "r_drive", "label": "Drive" if rb.is_empty() else "Get in", "icon": "drive", "main": not ship_first})
		if not rb.is_empty():
			# (Grigor 12-30: "I want a way to get to the back and press a button to open the ramp"; hold it: Drive does it all)
			out.append({"id": "r_ramp", "label": rb["label"], "icon": rb["icon"], "off": rb["off"], "main": not ship_first and (rover.ramp <= 0.0 or rb["off"])})
		if not rover.turret_on:
			out.append_array(_rover_extras(false))
	if ns and not ship_first:
		out.append({"id": "fly", "label": "Fly" if fleet.others.is_empty() else "Fly " + sk.title, "icon": "fly"})
	# what the land gives right here (Grigor 12-24 05:27Z, refill at the river, forage): a button on the spot, so he
	# doesn't have to know it's in his own ring
	var bd = play.get("body") if play else null
	if bd != null and captain.visible and not auto_busy():
		for it in bd.gather_options():
			if String(it[1]) in ["fill", "murk", "forage"]:
				out.append({"id": "p:" + String(it[1]), "label": _short_cap(String(it[0])), "icon": "water" if it[1] in ["fill", "murk"] and V3Style.ICONS.has("water") else ("leaf" if V3Style.ICONS.has("leaf") else "more"), "main": out.is_empty() and it[1] != "murk"})
	if play != null and play.on("ore") and captain.visible and not auto_busy():
		for it in play.ore.actions():                     # a rock he can cut, or what he brought to the ship
			it["main"] = it.get("main", false) and not out.any(func(a): return a.get("main", false))
			out.append(it)
	# by the wreck's leaking fuel and coolant (where the crew pull theirs on): his packed hazmat suit, one tap
	var kt = play.get("kit") if play else null
	if kt != null and captain.visible and _cap2().distance_to(ValleyMap.WRECK) < 55.0 and not kt.haz_wearing() \
			and kt.pack.count("hazpack") > 0 and Gear.family(String(kt.gear.worn.get("top", "cl_top"))) != "em":
		out.append({"id": "p:haz", "label": "Hazmat on", "icon": "oxygen" if V3Style.ICONS.has("oxygen") else "more", "main": out.is_empty()})
		if not _haz_told:
			_haz_told = true
			hud.toast("Fuel and coolant in the air here. Your packed hazmat suit: HAZMAT ON, or in ITEMS.", 5.0)
	return out


var _haz_told := false
var _rover_told := false


func _short_cap(t: String) -> String:
	return t.substr(0, 1) + t.substr(1).to_lower()


## hold the rover (Grigor 12-22 23:00Z "when I tap hold on it to see option for it. Come up with fun stuff"): drive,
## all aboard, its box, lights, the horn, the roof rack (cargo jobs), Rook checks her over, a scan from the roof mast
## the marker he set on the map (the device's, or a place's Guide me), or null
func map_marker():
	if play and play.get("world") != null and play.world.waypoint != null:
		return play.world.waypoint
	if hud and hud.get("device") != null and hud.device.waypoint != null:
		return hud.device.waypoint
	return null


func _rover_ring() -> Array:
	if rover.turret_on:
		return _outrider_ring()
	var items := []
	if _near_rover() and not rover.aboard:
		items.append({"id": "r_drive", "label": "Drive", "icon": "drive", "main": true})
	for it in _rover_extras(rover.aboard):
		if it["id"] == "r_squad":
			it["label"] = "All out" if rover.crew_aboard() > 0 else "All aboard"
		if it["id"] != "r_scan":
			items.append(it)
	if play and play.kit.rover_near():
		items.append({"id": "r_box", "label": "Rover box", "icon": "cargo"})
	if play and play.get("cargo") != null:
		for m in play.cargo.markers():
			if m.get("key", "") == "cargo_rover":
				for it in m["items"]:
					items.append({"id": "p:" + String(it[1]), "label": _short(String(it[0]).capitalize()), "icon": "crate"})
	items.append({"id": "r_lights", "label": "Lights: auto" if rover.lights_on else "Lights on", "icon": "sun"})
	items.append({"id": "r_horn", "label": "Horn", "icon": "ping"})
	if rover._mast > 0.95 and not rover.aboard or rover.seats[1] != "" or rover.camp:
		items.append({"id": "r_scan", "label": "Roof scan", "icon": "scan", "off": rover._mast < 0.95})
	if play and play.get("roles") != null and play.roles.can_check_rover():
		items.append({"id": "r_check", "label": "Rook: check her", "icon": "wrench"})
	if rover.aboard:
		# at the wheel the buttons by his thumb already have some of these: the ring holds the rest (hold-button rule)
		var shown := ui_actions().map(func(a): return String(a["id"]))
		items = items.filter(func(it): return not shown.has(String(it["id"])))
	return items


## everything the Outrider does but driving and her turret: what he uses most in the ring itself, the small things under More
func _outrider_ring() -> Array:
	var near := _near_rover()
	var items := []
	var more := []
	if near and not rover.aboard:
		items.append({"id": "r_drive", "label": "Drive", "icon": "drive", "main": true})
	if not rover.camp:
		items.append({"id": "r_mast", "label": "Mast down" if rover.mast_want else "Mast up", "icon": "mast"})
	if not (rover.aboard and rover.tool == "scan"):              # (then the big button is the scan)
		items.append({"id": "r_scan", "label": "Scan", "icon": "scan"})
	for it in _rover_extras(rover.aboard):
		if it["id"] == "r_squad":
			it["label"] = "All out" if rover.crew_aboard() > 0 else "All aboard"
		if not it["id"] in ["r_scan", "r_wheel"]:
			items.append(it)
	if rover.aboard:
		items.append({"id": "r_low", "label": "Raise" if rover.stay_low else "Lower", "icon": "up" if rover.stay_low else "down"})
	elif near:
		items.append({"id": "r_paint", "label": "Paint", "icon": "paint", "dim": rover.garage().is_empty()})
	if play and play.get("cargo") != null:
		for m in play.cargo.markers():
			if m.get("key", "") == "cargo_rover":
				for it in m["items"]:
					items.append({"id": "p:" + String(it[1]), "label": _short(String(it[0]).capitalize()), "icon": "crate"})
	if play and play.on("ore") and not play.ore.bed.is_empty():
		more.append({"id": "p:ore_bed", "label": "Ore %d/%d" % [play.ore.bed.size(), V3Ore.BED], "icon": "crate"})
	if play and play.kit.rover_near():
		more.append({"id": "r_box", "label": "Rover box", "icon": "cargo"})
	if near and not rover.aboard and play and play.get("breaks") != null and play.on("breaks"):
		more.append({"id": "p:brk:check", "label": "Repairs", "icon": "wrench"})
	more.append({"id": "r_lights", "label": "Lights: auto" if rover.lights_on else "Lights on", "icon": "sun"})
	more.append({"id": "r_horn", "label": "Horn", "icon": "ping"})
	if play and play.get("roles") != null and play.roles.can_check_rover():
		more.append({"id": "r_check", "label": "Rook: check her", "icon": "wrench"})
	items.append({"id": "r_more", "label": "More", "icon": "more", "group": more})
	return items


## the horn: animals near bolt, the crew have something to say about it
func _horn() -> void:
	if rover == null:
		return
	var rp := Vector2(rover.position.x, rover.position.z)
	rover._say("%s: BAA-MP BAA-MP!" % rover.title)
	if play:
		play.sound.life.one("rover_horn", rover.global_position, play.sound.life.near(rover.global_position, 60.0))
	var n := 0
	if critters != null:
		for a in critters.animals:
			var ap: Vector3 = a["pos"]
			if a["state"] != "flee" and Vector2(ap.x, ap.z).distance_to(rp) < 90.0:
				critters._bolt(a, rp)
				n += 1
	if fauna != null:
		n += fauna.scare(rp, 90.0)
	if play and play.get("crew") != null and _once_horn():
		var who := ""
		for nm in ["Kaia", "Rook", "Odile", "Mira", "Sefu"]:
			var nd: Node3D = play.crew.node_of(nm)
			if nd != null and nd.visible and Vector2(nd.global_position.x, nd.global_position.z).distance_to(rp) < 40.0:
				who = nm
				break
		if who != "":
			play.crew._say(who, {"Kaia": "So much for sneaking.", "Rook": "She's got a voice on her, hasn't she.", "Odile": "Subtle, Captain.",
				"Mira": "Every animal in the valley heard that.", "Sefu": "My ears, Captain."}[who])
	if n > 0 and play:
		play.note("The horn sent %d animal%s running." % [n, "" if n == 1 else "s"])


var _horn_t := -100.0
func _once_horn() -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _horn_t < 20.0:
		return false
	_horn_t = now
	return true


func _rover_extras(aboard: bool) -> Array:
	var out := []
	var crew_near := false
	for n in rover.crew:
		if rover.crew[n]["state"] in ["out", "camp"] and rover.crew[n]["node"].global_position.distance_to(rover.position) < 30.0:
			crew_near = true
	if rover.crew_aboard() > 0:
		out.append({"id": "r_squad", "label": "Dismount", "icon": "crew"})
	elif crew_near:
		out.append({"id": "r_squad", "label": "Mount up", "icon": "crew"})
	if aboard and not rover.driving:
		out.append({"id": "r_wheel", "label": "Wheel", "icon": "drive"})
	if aboard and rover.crew.has("Rook") and rover.crew["Rook"]["state"] == "in" and not rover.picking:
		# one button (Grigor NOTE 12-24 03:54Z): Rook drives to his waypoint; none yet = the map opens to place one
		out.append({"id": "r_rook", "label": ("Rook: go" if rover.seats[0] == "Rook" else "Rook drives") if map_marker() == null else "Rook: marker",
			"icon": "waypoint" if map_marker() == null else "map"})
	if (rover.seats[1] != "" or rover.camp) and not (rover.turret_on and aboard):
		out.append({"id": "r_scan", "label": "Scan", "icon": "ping", "off": rover._mast < 0.95})
	if absf(rover.speed) < 0.5 or aboard:                 # (12-30: also on the move, she pulls up and the squad sets up)
		out.append({"id": "r_camp", "label": "Break camp" if rover.camp else "Set up camp", "icon": "camp"})
	return out


## Grigor 12-31: "I want to be able to assign Ines to move to a marker waypoint the same way I assigned Rook to drive
## the rover. Basically go to a marker ... through the Brask or even through the Mule". One button aboard (on the ground
## or in the air): no marker = the map opens and placing one sends her; she spools up, lifts (nobody left behind: she
## says who's out, a second press goes anyway), flies there and sets her down (on a pad: its middle, his 12-25 rule).
## Moving the marker re-routes her; his stick takes the ship back.
var ines_trip := false
var _ines_wp_last = null
var _ines_warned := false
var _ines_flying := false


func ines_aboard() -> bool:
	var cr = play.crew if play != null and play.get("crew") != null else null
	return cr == null or cr.home.has("Ines") or cr.flown.has("Ines") or not cr.members().has("Ines")


func _ines_label() -> String:
	return "Ines: marker" if map_marker() != null else "Ines flies"


func ines_go() -> void:
	if not ines_aboard():
		hud.toast("Ines: I'm out here with you, Captain. Get me aboard first.", 4.0)
		return
	if map_marker() == null:
		ines_trip = true
		_ines_wp_last = null
		hud.device.open("map")
		hud.toast("Mark the spot on the map: Ines flies you there")
		return
	if aboard_parked:
		var cr = play.crew if play != null and play.get("crew") != null else null
		var outside: Array = cr.left_outside() if cr != null else []
		if not outside.is_empty() and not _ines_warned:
			_ines_warned = true
			hud.toast("Ines: %s still outside, Captain. Tell me again to leave without them." % _names(outside), 5.0)
			return
	_ines_warned = false
	ines_trip = true
	_ines_wp_last = map_marker()
	_ines_flying = false
	if in_air():
		if core.pilot:
			core.take_pilot(false)             # she has her already: on to this marker
		pilot_on()
		_ines_flying = core != null and core.pilot
	elif aloft.aboard():
		ines_trip = ines_up()
	else:
		hud_say("Ines: Taking her up. Hold on.")


## he is on his feet in her rooms on the ground: she takes her up round him
func ines_up() -> bool:
	if not ines_aboard():
		hud.toast("Ines: I'm out here with you, Captain. Get me aboard first.", 4.0)
		return false
	var cr = play.crew if play != null else null
	var outside: Array = cr.left_outside() if cr != null else []
	if not outside.is_empty() and not _ines_warned:
		_ines_warned = true
		hud.toast("Ines: %s still outside, Captain. Tell me again to leave without them." % _names(outside), 5.0)
		return false
	_ines_warned = false
	var t: String = aloft.lift()
	if t != "":
		ines_says(t)
	return aloft.busy()


## her orders on the watch's crew page, by what she can do right now
func ines_chips() -> Array:
	if in_air():
		var hers: bool = core.pilot
		var out := [["FLY TO MARKER", "u:ines_go", ines_trip or hers and core.dest != null and not core.arrived], ["LAND HER", "u:land", _landing or _ines_landing]]
		if aloft.on:
			out.insert(1, ["HOLD HERE", "u:ines_hold", false])
		elif hers:
			out.append(["MY STICK", "u:ines_off", false])
		return out
	if steps and aloft.aboard():
		return [["FLY TO MARKER", "u:ines_go", ines_trip], ["TAKE HER UP", "u:ines_lift", false]]
	return []


func _ines_tick() -> void:
	if not ines_trip:
		return
	var wp = map_marker()
	if wp == null and _ines_wp_last != null:
		wp = _ines_wp_last                     # (reaching it clears the marker)
	if wp == null:
		return                                 # waiting for him to mark the spot on the map
	if _ines_wp_last == null:
		ines_go()                              # he just marked it
		if hud.device.is_open():
			hud.device.close()
		return
	if aboard_parked:
		if auto_busy() or _ramp_move > 0.0:
			return
		if not engines_on:
			engines(true)
		else:
			_lift_warned = true                    # she already told him who's outside
			lift_off()
		return
	if core == null or aloft.busy():
		return
	if not core.pilot or aloft.on and not _ines_flying:
		if _ines_flying:
			ines_trip = false                  # he took the stick back
		elif flight.alt > 10.0 and not _landing:
			pilot_on()                         # up off the ground: she has her
			_ines_flying = core.pilot
		return
	if (wp as Vector2).distance_to(_ines_wp_last) > 1.0:
		_ines_wp_last = wp
		var to = wp
		if play != null and not play.land_check(wp)["ok"]:
			var q = play.land_near(wp, 120.0)
			if q != null:
				to = q
		core.dest = to
		core.arrived = false
		ines_says("New marker. Turning for it.", 3.0)
	elif core.arrived:
		ines_trip = false                      # there: she holds a hover over it till he says land (her own words)
		_ines_flying = false


## the highest ground under her way to `to`, from here to 2 km on (sampled every 100 m)
var _ridge_t := 0.0
var _ridge := -1e9
func _ridge_ahead(to: Vector2) -> float:
	_ridge_t -= get_process_delta_time()
	if _ridge_t > 0.0:
		return _ridge
	_ridge_t = 1.0
	var d := to - core.pos
	var n := mini(int(d.length() / 100.0), 20)
	_ridge = -1e9
	for k in range(1, n + 1):
		var q: Vector2 = core.pos + d.normalized() * 100.0 * k
		_ridge = maxf(_ridge, ground.height_at(q.x, q.y))
	return _ridge


## Grigor 12-31: "I would be able to give her directions to land as well": Ines lowers the gear, then sets her down
const INES_HOVER := 300.0
var _ines_landing := false
func ines_land() -> void:
	if core == null or _landing:
		return
	ines_trip = false
	_ines_flying = false
	if steps and _gear_up:
		_ines_landing = true
		if not (hull().gear > 0.01 and hull().gear < 0.99):
			gear_toggle()
		ines_says("Gear coming down. Then I'll take her in.", 3.5)
		return
	if core.pilot:
		ines_says("Taking her down.", 3.0)
	_land()


func _ines_land_tick() -> void:
	if not _ines_landing:
		return
	if core == null or _landing:
		_ines_landing = false
	elif not _gear_up and not (hull().gear > 0.01 and hull().gear < 0.99):
		_ines_landing = false
		_land()


## Rook at the wheel follows his waypoint: set or moved on the map, he heads there (a tap on the land still works too)
var rook_to_wp := false
var _rook_wp_last = null
func _rook_go(wp) -> void:
	_rook_wp_last = wp
	rover.picking = false
	rover.drive_to(wp)
	if rover.auto_to != null:
		rover._say("Rook: On our way to your marker, Captain." + (" By road as far as it goes." if rover.by_road() else ""))


func _rook_wp_tick() -> void:
	if not rook_to_wp:
		return
	if rover == null or not rover.aboard or rover.seats[0] != "Rook":
		rook_to_wp = false
		return
	var wp = map_marker()
	if wp != null and (_rook_wp_last == null or (wp as Vector2).distance_to(_rook_wp_last) > 1.0):
		_rook_go(wp)
		if hud.device.is_open():
			hud.device.close()           # back to the road: he sees them set off


## Grigor 12-31: "tell Rook to bring the rover inside the Brask ... and to take it out and park it roughly 20 meters
## behind ... through the watch, even if he's not assigned to me as a squad mate". Only a ship whose hold takes her
func rook_park_ok(kind: String) -> bool:
	if rover == null or not landed() or aloft.boarding() or not sk.rover_fits or play == null or play.get("roles") == null:
		return false
	var in_hold := rover_zone() == "hold"
	return not in_hold if kind == "in" else in_hold


func rook_park(kind: String) -> void:
	if not rook_park_ok(kind):
		hud.toast("Rook: She's in the hold already." if kind == "in" and rover != null and rover_zone() == "hold" else "Rook: Nothing to take out, Captain." if kind == "out" else "Rook: She won't fit in this one.", 3.5)
		return
	if not ramp_open:
		ramp_toggle(true)                # the ramp comes down for her
	var to := Vector2(_ship_at.x + sk.hold.get_center().x, _ship_at.z + sk.hold.get_center().y - 0.5)
	if kind == "out":
		to = _park_behind()
	var line: String = play.roles.park_rover(kind, to)
	if line != "":
		hud.toast(line, 3.5)


## open ground about 20 m off her ramp's foot, straight out behind her first
func _park_behind() -> Vector2:
	var f := Vector2(_ship_at.x + sk.foot.x, _ship_at.z + sk.foot.z)
	for o in [Vector2(-20, 0), Vector2(-20, 6), Vector2(-20, -6), Vector2(-24, 0), Vector2(-17, 9), Vector2(-17, -9), Vector2(-24, 8), Vector2(-24, -8), Vector2(-28, 0)]:
		var q: Vector2 = f + o
		var ok := true
		for dq in [Vector2.ZERO, Vector2(3, 0), Vector2(-3, 0), Vector2(0, 2), Vector2(0, -2)]:
			var p3 := Vector3(q.x + dq.x, ground.height_at(q.x + dq.x, q.y + dq.y), q.y + dq.y)
			if _solid(p3) or ground.kinds_at(p3.x, p3.z).g > 0.3 or ground.lava_near(p3.x, p3.z, 1.0):
				ok = false
				break
		if ok:
			return q
	return f + Vector2(-20.0, 0)


func ui_press(id: String) -> void:
	if id.begins_with("crew_radio:"):
		crew_radio(id.substr(11))
		return
	if id == "rook_park_in" or id == "rook_park_out":
		rook_park(id.substr(10))
		return
	if id.begins_with("spot:"):
		_spot_press(id)
		return
	if id.begins_with("p:"):
		_play_press(id.substr(2))
		return
	if id == "r_mast":
		var said: String = rover.set_mast(not rover.mast_want)
		if said != "":
			hud.toast(said)
		return
	if id == "r_paint":
		if rover.garage().is_empty():
			hud.toast(rover.garage_hint(), 5.0)
		else:
			hud.open_stack("%s paint" % rover.title, rover.paint_rows())
		return
	if id.begins_with("r_paint:"):
		if rover.garage().is_empty():
			hud.toast(rover.garage_hint(), 5.0)
		elif not rover.set_paint(id.substr(8)):
			hud.toast("You don't have that paint yet.")
		return
	if id.begins_with("sq:team:") and hud.squad != null:
		var tp := id.split(":")
		hud.squad.set_team(tp[2], tp[3] if tp.size() > 3 else "")
		return
	if id.begins_with("sq:") and play and play.get("crew") != null:
		var line: String = play.crew.press(id.substr(3))
		if line != "" and id.begins_with("sq:crew_stance"):
			hud.toast(line)
		return
	match id:
		"fly":
			if _near_ship() or flight.phase == "ground" and _parked and _cap2().distance_to(Vector2(_ship_at.x, _ship_at.z)) < sk.near:
				board_ship()
			else:
				hud.toast("Walk to the ship first")
		"land":
			if core != null and core.pilot:
				ines_land()                    # she has her: she brings her down (gear first)
			else:
				_land()
		"step_engines":
			engines(true)
		"step_engines_off":
			engines(false)
		"step_lift":
			lift_off()
		"step_stand":
			stand_up()
		"step_out":
			get_out()
		"step_ramp", "ship_ramp":
			var on_it := _on_ramp() if ramp_open else ""
			if on_it != "":
				hud.toast(on_it, 3.0)
			else:
				ramp_toggle()
		"step_gear":
			gear_toggle()
		"r_box":
			hud.device.open("kit")
			hud.device.kit_focus = "rover"
		"r_lights":
			rover.lights_on = not rover.lights_on
			hud.toast("Rover lights on" if rover.lights_on else "Rover lights on auto")
		"r_horn":
			_horn()
		"r_check":
			if play and play.get("roles") != null:
				var t: String = play.roles.press("role_check_rover")
				if t != "":
					hud.toast(t)
		"f_mode":
			if core:
				var msg := core.toggle_mode(flight.alt)
				if msg != "":
					hud.toast(msg)
				elif core.ho_dir > 0:
					hud.toast("FLIGHT: pods swinging aft. Left stick pitches and turns, right stick is the throttle.")
				else:
					hud.toast("HOVER: pods swinging down.")
		"f_cpl":
			if core:
				core.set_coupled(not core.coupled)
				_fly_pick["cpl"] = core.coupled
				hud.toast("COUPLED: she holds height and stops when you let go." if core.coupled else "DECOUPLED: she keeps her drift and climb until you push against them.")
		"f_dir":
			if core:
				core.directional = not core.directional
				_fly_pick["dir"] = core.directional
				hud.toast("DIRECTIONAL: push where she should go on screen." if core.directional else "RELATIVE: up = forward, sides turn her.")
		"ines_fly", "ines_go":        # her trip, from the ground or the air: there by the best way, a hover at 300 m over it
			ines_go()
		"ines_off":
			pilot_off(false)
		"ines_hold":                  # he walks about in her: she stops and hangs there
			if aloft.on and core != null and not _landing:
				ines_trip = false
				core.dest = null
				ines_says("Holding here, Captain.")
		"ines_lift":
			ines_up()
		"auto_stop":
			if auto_busy() and not _auto_what in ["Getting out", "On the rope"]:
				_auto.clear()
				_auto_pos = null
				hud.toast("Stopped")
		"r_drive":
			board_rover(true)
		"r_ramp":
			if not auto_busy():
				_auto = rover.ramp_steps()
				_auto_what = "To the ramp"
		"r_out":
			leave_rover()
		"r_fire":
			rover.fire()
		"r_tool":
			rover.next_tool()
		"r_low":
			rover.set_low(not rover.stay_low)
		"r_squad":
			if rover.crew_aboard() > 0:
				rover.dismount()
			else:
				rover.mount_up()
		"r_rook", "r_rook_wp":
			# Grigor NOTE 12-24 03:54Z: "When I tell Rook to drive, he should automatically start driving to my waypoint.
			# If I don't have one, I should be able to place one on the chart in mobiGlas and he should start driving there."
			rover.rook_drives()
			if rover.seats[0] != "Rook":
				return
			rook_to_wp = true
			_rook_wp_last = null
			if map_marker() != null:
				_rook_go(map_marker())
			else:
				hud.device.open("map")
				hud.toast("Mark the spot on the map: Rook drives there (or tap the land)")
		"r_wheel":
			rover.take_wheel()
		"r_scan":
			rover.scan()
		"r_camp":
			rover.set_camp(not rover.camp)
		"torch":
			torch_off = not torch_off
			hud.toast("Torch off" if torch_off else "Torch on")
		"map", "crew", "kit", "jobs", "you":
			hud.device.open(id)
		"cargo":
			hud.device.open("kit")
		"photo":
			hud.photo_on()
		"think":
			_think()
		"time":
			_next_time()
		"look_ship":
			hud.say(captain, "", sk.look, 4.0, "thought")
		"ship_lights":
			if play:
				_play_press("ship_lights")
			else:
				hud.toast("Ship lights")
		"ship_scan":
			if play:
				_play_press("scan_ship")
			else:
				hud.toast("Scanning")
		"ship_status":
			hud.device.open("crew")
		"ship_hold":
			_play_press("kit_open:brask_hold")
		"alt_mode", "alt_mode:stick", "alt_mode:slider", "alt_mode:buttons":
			ctl.set_alt_mode(id.substr(9) if id.begins_with("alt_mode:") else ctl.next_alt_mode())
			hud.toast({"stick": "Height: the right thumb's stick (up climbs, in FLIGHT it is the throttle)",
				"slider": "Height: slider. Drag it to the height you want.",
				"buttons": "Height: climb / descend buttons"}[ctl.alt_mode])
		"move_mode":
			ctl.set_move_mode("stick" if ctl.tap_mode() else "tap")
			hud.toast("Tap the land to go there" if ctl.tap_mode() else "Stick: push the way to go")


## things that open a ring when held
func ui_targets() -> Array:
	var out := []
	if flight.phase == "ground" and captain.visible:
		out.append({"id": "captain", "at": captain.global_position + Vector3(0, 0.9, 0), "r": 36.0})
	if _parked and flight.phase == "ground":
		out.append({"id": "ship", "at": _ship_at + Vector3(0, sk.mid, 0), "r": sk.tap_r})
	elif flight.phase == "air" and _fly_focus != null:
		out.append({"id": "ship", "at": _fly_focus.global_position, "r": 60.0})
	if flight.phase == "ground":
		for e in fleet.standing():
			out.append({"id": "ship@" + e[1].id, "at": e[0] + Vector3(0, e[1].mid, 0), "r": e[1].tap_r})
	if rover and (not rover.aboard or flight.phase == "ground"):
		# aboard too (Grigor NOTE 12-24: "I can't tap and hold to get rover options" while driving): hold her = her ring
		out.append({"id": "rover", "at": rover.global_position + Vector3(0, 1, 0), "r": 42.0})
	return out


func target_at(id: String) -> Vector3:
	if id.begins_with("ship@"):
		for e in fleet.standing():
			if id == "ship@" + e[1].id:
				return e[0] + Vector3(0, e[1].mid, 0)
		id = "ship"                      # (held: she is the ship in use by now)
	if id.begins_with("m:"):
		var m := _marker(id.substr(2))
		return (m["pos"] as Vector3) - Vector3(0, 1.0, 0) if not m.is_empty() else captain.global_position
	if id.begins_with("sq:") and play and play.get("crew") != null:
		var nd: Node3D = play.crew.node_of(id.substr(3))
		if nd != null:
			return nd.global_position
	if id.begins_with("spot:"):
		var sp := _spot(id)
		return Vector3(sp.x, ground.height_at(sp.x, sp.y), sp.y)
	match id:
		"ship":
			return _fly_focus.global_position if flight.phase == "air" and _fly_focus != null else _ship_at + Vector3(0, sk.mid, 0)
		"rover":
			return rover.global_position if rover else captain.global_position
	return captain.global_position


func target_name(id: String) -> String:
	if id.begins_with("m:"):
		var m := _marker(id.substr(2))
		var nm := String(m.get("title", m.get("name", "")))
		if nm == "":
			nm = {"kit_brask": sk.title, "kit_rover": rover.title if rover else "Rover", "job_board": "Job board", "camp": "Camp", "cave_pit": "The pit", "scour_stash": "Scour camp"}.get(String(m.get("key", "")), "")
		if nm == "" and not (m.get("items", []) as Array).is_empty():
			nm = String(m["items"][0][0]).capitalize()
		return nm
	if id.begins_with("spot:"):
		return "Here"
	if id.begins_with("ship@"):
		return ShipKind.by_id(id.substr(5)).title
	return {"captain": "You", "ship": sk.title, "rover": rover.title if rover else "Rover"}.get(id, id)


## "spot:<x>:<z>" (and "spot:<verb>:<x>:<z>") -> the land point
func _spot(id: String) -> Vector2:
	var a := id.split(":")
	return Vector2(float(a[a.size() - 2]), float(a[a.size() - 1]))


## Chill's hold-still ring on the land (V2 hud.ring_items): squad picked = their orders there; else walk, run, sneak
## there, or look that way
func _spot_items(target: String) -> Array:
	var sp := _spot(target)
	var xz := "%.2f:%.2f" % [sp.x, sp.y]
	if hud.squad != null and hud.squad.picked_any():
		return hud.squad.spot_items(xz)              # Command: the extras for the picked ones there
	return [{"id": "spot:walk:" + xz, "label": "Walk here", "icon": "waypoint", "main": true},
		{"id": "spot:run:" + xz, "label": "Run here", "icon": "up"},
		{"id": "spot:sneak:" + xz, "label": "Sneak here", "icon": "sneak"},
		{"id": "spot:look:" + xz, "label": "Look", "icon": "eye"}]


func _spot_press(id: String) -> void:
	var verb := id.split(":")[1]
	var sp := _spot(id)
	var cr = play.crew if play and play.get("crew") != null else null
	match verb:
		"walk", "run", "sneak":
			if verb == "sneak" and play:
				play.press("status:sneak")
			ctl.want_run = verb == "run"
			ctl.goto = Vector3(sp.x, ground.height_at(sp.x, sp.y), sp.y)
			ctl.goto_lead = false
			ctl.goto_run = verb == "run"
			ctl.want_run = false
			ctl.used = true
			hud.foot.ping(ctl.goto)
		"look":
			var d := sp - _cap2()
			ctl.clear_goto()
			if d.length() > 0.2:
				cs.facing = d.normalized()
				captain.facing = cs.facing
		"sq_go", "sq_hold", "sq_guard", "sq_look", "sq_scan", "sq_hunt", "sq_cover", "sq_watch", "sq_ship":
			if cr and hud.squad != null and hud.squad.live_pick != "" and not hud.squad.cmd:
				hud.squad.live_send(sp, "hold" if verb == "sq_go" else verb.substr(3))
			elif cr and hud.squad != null:
				hud.squad.cmd_send(sp, Vector2.ZERO, "hold" if verb == "sq_go" else verb.substr(3))
		"sq_face":
			if cr:
				# they stay where they are (their middle) and turn to face the spot
				var mid := Vector2.ZERO
				var nn := 0
				for n in cr.picked():
					var nd: Node3D = cr.node_of(n)
					if nd != null:
						mid += Vector2(nd.global_position.x, nd.global_position.z)
						nn += 1
				if nn > 0:
					mid /= nn
					var f := (sp - mid).normalized()
					cr.press("crew_send:%f:%f:%f:%f:hold" % [mid.x, mid.y, f.x, f.y])
		"sq_back":
			if cr:
				for n in cr.picked():
					cr.press("crew:follow:" + n)
		"sq_clear":
			if cr:
				cr.press("crew_pick:none")


func ring_items(target: String) -> Array:
	if target.begins_with("m:"):
		var m := _marker(target.substr(2))
		var out := []
		for it in m.get("items", []):
			out.append(_ring_item(it))
		return out
	if target.begins_with("sq:") and hud.squad != null:
		return hud.squad.ring_for(target.substr(3))
	if target.begins_with("spot:"):
		return _spot_items(target)
	if target.begins_with("ship@"):          # another of his ships: held, she is the one in use
		return ship_systems() if fleet.take(target.substr(5)) else []
	match target:
		"captain":
			return _captain_ring()
		"ship":
			return ship_systems()
		"rover":
			return _rover_ring()
	return []


## hold the Brask (parked or flying): her own systems (Grigor 12-20 19:59Z "when I tap and hold the ship, the options come
## out for the ship, specific to the ship functions": lights, scanning, and the rest)
func ship_systems() -> Array:
	var air := in_air()
	var lit := true
	if play and play.wear:
		lit = play.wear.lights()
	var items := []
	if air:
		items.append({"id": "land", "label": "Landing" if _landing else "Land", "icon": "land", "main": true})
		if aloft.on:
			items.append({"id": "fly", "label": "Take the seat", "icon": "fly"})
			items.append({"id": "ines_go", "label": _ines_label(), "icon": "waypoint"})
			items.append({"id": "ines_hold", "label": "Hold here", "icon": "close"})
		elif core and core.pilot:
			items.append({"id": "ines_off", "label": "Take the stick", "icon": "fly"})
		elif not _landing:
			items.append({"id": "ines_fly", "label": "Ines flies", "icon": "crew"})
	elif _near_ship():
		items.append({"id": "fly", "label": "Fly" if fleet.others.is_empty() else "Fly " + sk.title, "icon": "fly", "main": true})
		items.append({"id": "ship_ramp", "label": "Ramp up" if ramp_open else "Ramp down", "icon": "up" if ramp_open else "down", "off": _ramp_move > 0.0})
	var has_sys: bool = play != null and play.wear != null and play.wear.has_method("entries")
	if has_sys:
		if air:
			items.append_array(play.wear.air_items())        # something gave way: send someone to stop it
		items.append({"id": "p:sys:list", "label": "Systems", "icon": "wrench"})
	items.append({"id": "ship_lights", "label": "Lights off" if lit else "Lights on", "icon": "sun"})
	items.append({"id": "ship_scan", "label": "Scan", "icon": "scan"})
	if not has_sys:
		items.append({"id": "ship_status", "label": "Status", "icon": "ship"})
	if air and not aloft.on:
		for am in V3Controls.ALT_MODES:            # the other height modes, each its own choice (no cycling, 12-25)
			if am != ctl.alt_mode:
				items.append({"id": "alt_mode:" + am, "label": _short(V3Controls.alt_label(am)), "icon": "up"})
	else:
		if _near_ship():
			items.append({"id": "ship_hold", "label": "Hold", "icon": "cargo"})
			if play and play.wear:
				for it in play.wear.ship_items():
					if not String(it[1]) in ["ship_lights", "sys:list"]:
						items.append({"id": "p:" + String(it[1]), "label": _short(String(it[0])), "icon": _icon_for(String(it[1]))})
		items.append({"id": "look_ship", "label": "Look", "icon": "eye"})
	items.append({"id": "move_mode", "label": "Use stick" if ctl.tap_mode() else "Tap to go", "icon": "waypoint"})
	return items


## screen distance from a tap to the nearest person in town (talking to someone right beside him)
func _person_px(p: Vector2) -> float:
	var best := INF
	if play == null or play.get("people") == null:
		return best
	var cam: Camera3D = rig.camera
	for pr in play.people.people:
		if not play.people.shown(pr):
			continue
		var n: Node3D = play.people.node_of(pr)
		if n == null or not n.visible or cam.is_position_behind(n.global_position):
			continue
		best = minf(best, p.distance_to(cam.unproject_position(n.global_position + Vector3(0, 0.9, 0))))
	return best


## a quick tap on the world: the captain thinks, a person answers
func ui_tap(p: Vector2) -> void:
	if rover and rover.picking:
		return
	if flight.phase == "air":
		if ctl and ctl.taps_go():
			ctl.goto_screen(p)          # gear down only (Grigor 12-23); gear up, the stick flies her
		return
	var cam: Camera3D = rig.camera
	var dc := p.distance_to(cam.unproject_position(captain.global_position + Vector3(0, 0.9, 0)))
	if hud.squad != null and hud.squad.send_tap(p):
		return                                 # one mate picked: the tap sends or calls them
	if captain.visible and dc < V3Style.pt(30) and _person_px(p) >= dc:
		_think()                               # him, unless someone he is standing by is closer to the finger
		return
	if play and captain.visible and _tap_play(p):
		return
	var best: Node3D = null
	var bd: float = V3Style.pt(28)
	var who := ""
	if rover:
		for n in rover.crew:
			var node: Node3D = rover.crew[n]["node"]
			if not node.visible or rover.crew[n]["state"] == "in":
				continue
			var d := p.distance_to(cam.unproject_position(node.global_position + Vector3(0, 0.9, 0)))
			if d < bd:
				bd = d
				best = node
				who = n
	if folk:
		for f in folk.folk:
			var node2: Node3D = f["node"]
			if not node2.visible:
				continue
			var d2 := p.distance_to(cam.unproject_position(node2.global_position + Vector3(0, 0.9, 0)))
			if d2 < bd:
				bd = d2
				best = node2
				who = ""
	if best == null:
		# a tap on the Outrider herself: her ring, from inside or beside her (from further off a tap walks him over)
		if rover and rover.turret_on and (rover.aboard or captain.visible and captain.global_position.distance_to(rover.global_position) < 9.0) \
				and p.distance_to(cam.unproject_position(rover.global_position + Vector3(0, 1.2, 0))) < V3Style.pt(34):
			hud.open_ring("rover")
			return
		if ctl and ctl.taps_go():
			ctl.goto_screen(p)
		return
	if who != "":
		if hud.squad != null and hud.squad.live_tap_member(who, best):
			return                               # picked: tap the land to send them, him to call them, hold for more
		_crew_talk(who, best)
	else:
		var lines := ["Pad fees went up again.", "You off the %s? Good-looking ship." % sk.title, "Cantina's open till the generator quits.",
			"Don't camp in the wash after rain.", "Haulers don't come through like they used to.", "Water's sweet up by the forest.",
			"Seen the crows over the north rim? Something's dead out there."]
		hud.say(best, "", lines[(int(best.get_instance_id()) + Time.get_ticks_msec() / 4000) % lines.size()], 4.0)


## a second tap on one of the squad: what do you need? (V3Asks; in a fight or far off just a line, as before)
func _crew_talk(n: String, node: Node3D) -> void:
	if play != null and play.on("asks") and play.asks.can_open() and not play.asks.crew_items(n).is_empty():
		play.asks.show(n)
	else:
		_crew_line(n, node)


func _crew_line(n: String, node: Node3D) -> void:
	var lines := {"Rook": ["%s's fuelled. Say the word." % (rover.title if rover else "She"), "I can get us anywhere a wheel can go.", "Mind the soft sand, Captain."],
		"Kaia": ["Scanner's warm. Point me somewhere.", "Mast's good to six hundred metres.", "Something metal out north-east. Big."],
		"Mira": ["Air's clean here. I checked twice.", "Don't touch the blue lichen, Captain.", "Quiet out here. I don't trust quiet."],
		"Odile": ["Rope's coiled and ready if you need it.", "I can carry more than you think.", "Load's tied down. Nothing's shifting."],
		"Sefu": ["How's the ankle, Captain?", "Drink something. You look dry.", "Med bag's full. Let's keep it that way."]}
	var l: Array = lines.get(n, ["Captain."])
	hud.say(node, CREW_FULL.get(n, [n])[0], l[(Time.get_ticks_msec() / 3000) % l.size()], 4.0)


## the captain thinks out loud (Wren): what is round him first, then the hour, then idle
func _think() -> void:
	var c := _cap2()
	var pool := []
	if night > 0.6:
		pool.append_array(["Torch picks out every stone. Stay on the flats.", "Stars like spilled salt. Cold, though."])
	if absf(captain.global_position.z - ValleyMap.creek_z(captain.global_position.x)) < 40.0:
		pool.append("Running water this far out. Someone will build here one day.")
	if c.distance_to(ValleyMap.WRECK) < 160.0:
		pool.append("That hauler came down hard. Nobody walked away from that.")
	if c.distance_to(CaveSite.at) < 120.0:
		pool.append("Cold air breathing out of the rock. Bring a lamp.")
	if c.x > 1300.0:
		pool.append("Pine and wet moss. Smells like nowhere I've lived.")
	if ValleyMap.OUTPOST.grow(40.0).has_point(c):
		pool.append("Halden Flats. Dust, coffee, and nobody asks questions.")
	if _parked and c.distance_to(Vector2(_ship_at.x, _ship_at.z)) < 60.0:
		pool.append("She needs a wash and a new coupling. Later.")
	if hour > 5.5 and hour < 8.0:
		pool.append("Early light. Best hour on this rock.")
	if hour > 17.5 and hour < 20.0:
		pool.append("Long shadows. The wash looks deeper than it is.")
	if storm != null and storm.here() > 0.3:
		pool = ["Can't see my own boots.", "Tastes like the whole valley.", "Walls first. Then the walk."]
	elif storm != null and storm.rain() > 0.3:
		pool = ["The valley smells of iron when it's wet.", "Every track we made, gone by morning.", "Somebody will be glad of this water."]
	elif storm != null and storm.fog() > 0.5:
		pool = ["Listen first. Then walk.", "The creek's still there. I can hear it.", "Roofs floating on milk."]
	var white: bool = play != null and play.surface.snow.land_here()
	if white and storm != null and storm.rain_node.snow() > 0.3:
		pool = ["White above, white below. Pick a tree and walk to it.", "Can't feel my fingers. Keep moving.", "Our tracks won't last the hour."]
	elif white:
		pool = ["Snow eats every sound.", "Deep in the hollows. Stay on the ridges.", "A fire would be worth a week's pay.", "Nobody's been here. The snow would say so."]
	if not white:
		pool.append_array(["Quiet out here. I like quiet.", "Wind's turning. Dust by evening.", "Long way from anywhere. Good."])
	var pick := ""
	for l in pool:
		if not (l in _said):
			pick = l
			break
	if pick == "":
		pick = pool[0]
		_said.clear()
	_said.append(pick)
	hud.say(captain, "", pick, 4.0, "thought")


func place_name() -> String:
	if aloft.on:
		return "Aboard the " + sk.title
	var c: Vector2 = Vector2(rig.target.global_position.x, rig.target.global_position.z) if rig and rig.target else _cap2()
	if ValleyMap.OUTPOST.grow(30.0).has_point(c):
		return "Halden Flats"
	if c.distance_to(ValleyMap.PAD) < 60.0:
		return "Sennet Pad"
	if c.x > 1300.0 and WideMap.in_valley(c.x, c.y):
		return "Sennet Forest"
	var far_n: String = land.place_name(c)
	return far_n if far_n != "" else "Sennet Wash"


func ui_crew() -> Array:
	var out := []
	if rover == null:
		return out
	for n in rover.crew:                 # the squad: whoever he took with him (Grigor 12-31)
		if not CREW_FULL.has(n):
			continue
		var st: String = rover.crew[n]["state"]
		var where: String = {"in": "In the rover", "camp": "At camp", "walk": "Walking", "out": "On foot", "order": "With you"}.get(st, st)
		var node: Node3D = rover.crew[n]["node"]
		var d := int(Vector2(node.global_position.x, node.global_position.z).distance_to(_cap2()))
		out.append({"name": CREW_FULL[n][0], "sub": CREW_FULL[n][1] + " · " + where, "value": "%d m" % d, "id": "radio_" + n, "icon": "you"})
	return out


func ui_cargo() -> Array:
	# the starting kit until the inventory port lands (gameplay port thread feeds the real lists here)
	return [{"label": "Torch", "value": "1", "icon": "torch"}, {"label": "Water", "value": "2 L", "icon": "water_can"},
		{"label": "Medkit", "value": "1", "icon": "health"}, {"label": "Ration bars", "value": "3", "icon": "cargo"},
		{"section": "Brask hold"}, {"label": "Supplies", "value": "12", "icon": "cargo"}, {"label": "Spare parts", "value": "4", "icon": "bolt"},
		{"label": "Fuel cells", "value": "6", "icon": "bolt"}]


func ui_vitals() -> Dictionary:
	return {"health": 1.0, "oxygen": 1.0}


func ui_test_rows() -> Array:
	var rows := []
	# the gameplay port's saving + sound (main.play, pixel/play/pixel_play.gd) when it is in the build
	var pl = get("play")
	if pl != null:
		var st: Dictionary = pl.status() if pl.has_method("status") else {}
		rows.append({"id": "p_sound", "label": "Sound", "value": "Off" if st.get("muted", false) else "On", "icon": "bolt"})
		rows.append({"id": "p_save", "label": "Save now", "value": "", "icon": "cargo"})
		rows.append({"id": "p_new", "label": "New game", "value": "", "icon": "back"})
	rows.append({"id": "t_time", "label": "Time of day", "value": "%02d:%02d" % [int(hour), int(fmod(hour, 1.0) * 60.0)], "icon": "sun"})
	if _you_open == "t_time":                  # rows with several values open their choices below (Grigor 12-25: no cycling)
		for st in TIME_STOPS:
			rows.append({"id": "t_time=%s" % st[1], "label": "      " + String(st[0]), "value": "%02d:%02d" % [int(st[1]), int(fmod(st[1], 1.0) * 60.0)], "icon": ""})
	if fleet.on:
		rows.append({"id": "t_ship", "label": "Ships back to Halden", "value": "Go", "icon": "ship"})
	rows.append({"id": "t_street", "label": "City street" if city == null else "Back to your game", "value": "Go" if city == null else "", "icon": "map" if city == null else "back"})
	if storm != null:
		rows.append({"id": "t_storm", "label": "Weather", "value": storm.now_name(), "icon": "weather"})
		if _you_open == "t_storm":
			var kinds := [["snow", "Snowfall", ""], ["blizzard", "Blizzard", "Bitter cold"], ["fog", "Fog", ""]] if play != null and play.surface.snow.land_here() else []
			for w in kinds if not kinds.is_empty() else [["rain", "Rain", ""], ["pour", "Downpour", "Thunder"], ["fog", "Fog", ""], ["0", "Light sandstorm", ""], ["1", "Heavy sandstorm", "Usual"], ["2", "Blackout sandstorm", "Rare"]]:
				rows.append({"id": "t_storm=" + w[0], "label": "      " + w[1], "value": w[2], "icon": ""})
			rows.append({"id": "t_storm=off", "label": "      Clear it", "value": "", "icon": ""})
	if pl != null and pl.on("ideas"):
		rows.append({"id": "t_idea", "label": "Crew problem", "value": "", "icon": "crew"})
		if _you_open == "t_idea":
			rows.append({"id": "t_idea=door", "label": "      Depot door", "value": "", "icon": ""})
			rows.append({"id": "t_idea=pump", "label": "      Water pump", "value": "", "icon": ""})
	if pl != null and pl.on("asks"):
		rows.append({"id": "t_asks", "label": "Squad requests: start over", "value": "", "icon": "crew"})
	if pl != null and pl.get("story") != null:
		rows.append({"id": "t_skills", "label": "Your traits and skills", "value": "", "icon": "you"})
		if _you_open == "t_skills":
			for k in V3Story.START:
				rows.append({"id": "t_skill=" + k, "label": "      " + pl.story.label_of(k), "value": "%d of %d" % [pl.story.lvl[k], V3Story.LEVEL_MAX], "icon": ""})
		rows.append({"id": "t_talks", "label": "Try the talks: recorder in hand", "value": "", "icon": "talk"})
	if land != null and land.on and ground.planet == null:
		rows.append({"id": "t_land", "label": "Map size", "value": WideLand.label(land.size_id), "icon": "map"})
		if _you_open == "t_land":
			for sz in WideMap.SIZES:
				rows.append({"id": "t_land=" + sz, "label": "      " + WideLand.label(sz) + (", on" if sz == land.size_id else ""), "value": land.crossing(sz), "icon": ""})
	rows += [{"id": "t_photo", "label": "Photo (tap top right to come back)", "value": "", "icon": "camera"},
		{"id": "t_readout", "label": "Speed readout", "value": "On" if show_readout else "Off", "icon": "bolt"},
		{"id": "c_move", "label": "Moving", "value": "Tap to go" if ctl.tap_mode() else "Stick", "icon": "waypoint"},
		{"id": "c_alt", "label": "Flying height", "value": ALT_NAME[ctl.alt_mode], "icon": "up"}]
	if _you_open == "c_alt":
		for am in V3Controls.ALT_MODES:
			rows.append({"id": "c_alt=" + am, "label": "      " + String(ALT_NAME[am]), "value": "On" if am == ctl.alt_mode else "", "icon": ""})
	return rows + [{"id": "c_ring", "label": "Flight ring", "value": "On" if flight_ring_on else "Off", "icon": "ship"},
		{"id": "c_bigtext", "label": "Bigger text", "value": "On" if ctl.big_text else "Off", "icon": "settings"},
		{"id": "c_bluecrew", "label": "Crew colour", "value": "Blue" if ctl.blue_crew else "Teal", "icon": "crew"}]


var _you_open := ""
const ALT_NAME := {"stick": "Height stick", "slider": "Slider", "buttons": "Buttons"}
const TIME_STOPS := [["Morning", 6.4], ["Noon", 12.5], ["Afternoon", 17.6], ["Dusk", 19.2], ["Night", 22.0]]

func ui_device_press(id: String) -> void:
	if id.begins_with("t_time="):
		hour = float(id.substr(7))
		_you_open = "w_test"
		return
	if id.begins_with("c_alt="):
		ui_press("alt_mode:" + id.substr(6))
		_you_open = "w_test"
		return
	if id.begins_with("t_storm="):
		storm.ask(id.substr(8))
		_you_open = "w_test"
		return
	if id.begins_with("t_land="):
		hud.toast(land.pick(id.substr(7)), 3.5)
		_you_open = "w_test"
		return
	if id.begins_with("t_idea="):
		play.note(play.press("idea_test:" + id.substr(7)))
		_you_open = "w_test"
		return
	if id == "t_street":
		var told := CityStreet.travel(self, city == null)
		if told != "":
			hud.toast(told, 3.5)
		return
	if id == "t_ship":
		hud.toast(fleet.home_again(), 3.5)
		return
	if id == "t_asks":
		play.asks.load_state({})
		hud.toast("Every errand, walk and favour is new again.", 3.0)
		return
	if id.begins_with("t_skill="):              # a tap = one better, from the best back to the least
		var sk := id.substr(8)
		play.story.lvl[sk] = int(play.story.lvl[sk]) % V3Story.LEVEL_MAX + 1
		return
	if id == "t_talks":
		hud.toast(play.story.try_out(), 5.0)
		return
	if id in ["t_time", "c_alt", "t_storm", "t_idea", "t_skills", "t_land"]:
		_you_open = "w_test" if _you_open == id else id
		return
	if id.begins_with("radio_"):
		var n := id.trim_prefix("radio_")
		if rover and rover.crew.has(n):
			_crew_line(n, rover.crew[n]["node"])
			var b: Dictionary = hud.bubbles[-1]
			hud.toast("%s: %s" % [CREW_FULL[n][0].split(" ")[0], b["text"]], 3.5)
		return
	var pl = get("play")
	match id:
		"w_settings":
			welcome.open("settings")
		"w_help":
			welcome.open("help")
		"w_test":
			hud.toast(play.testing.flip(), 4.5)
		"w_back":
			var bt: String = play.testing.back()
			if bt != "":
				hud.toast(bt, 4.5)
		"p_sound":
			if pl:
				pl.press("unmute" if pl.status().get("muted", false) else "mute")
		"p_save":
			if pl:
				pl.press("save")
				hud.toast("Saved")
		"p_new":
			if pl:
				pl.press("new_game")
		"t_time":
			_next_time()
		"t_photo":
			hud.device.close()
			hud.photo_on()
		"t_notes":
			hud.device.close()
			feedback.notes.open_list()
		"t_health":
			hud.device.close()
			feedback.health.open()
		"t_readout":
			show_readout = not show_readout
		"c_move":
			ui_press("move_mode")
		"c_alt":
			ui_press("alt_mode")
		"c_ring":
			flight_ring_on = not flight_ring_on
		"c_bigtext":
			ctl.toggle_option("big_text")
		"c_bluecrew":
			ctl.toggle_option("blue_crew")



# ------------------------------------------------------------------ the gameplay through the interface (round 2)
# ------------------------------------------------------------------ conversations (Grigor 12-20 16:42Z: "say something back
## that leads to something else"). Talking to someone: the captain says his line first, they answer, then a few things he
## can say next show as small reply chips beside them (no talk box: the project rule). The game's people may offer their
## own replies with play.people.replies(pr) -> [[chip, press id, his line]]; until then the chips come from what that
## person already offers (talk, ask around, their job) plus a goodbye.
const _HIS := {"talk": ["How's things?", "Quiet day?", "What's the word in Halden?"],
	"ask": ["Heard anything out there?", "Anything I should know about?", "Seen anything odd lately?"],
	"job_pitch": ["Got any work for a ship?", "Need a pilot and a hold?"], "job_hand": ["Here. As promised.", "Found what you were after."],
	"bye": ["Take care.", "See you around.", "I'll let you get on."]}
const _CHIP := {"talk": "How's things?", "ask": "Heard anything?", "job_pitch": "Got work?", "job_hand": "Here it is", "bye": "Bye"}


func _person_of(id: String) -> Dictionary:
	if play == null or play.get("people") == null:
		return {}
	var parts := id.split(":")
	if parts.size() < 2:
		return {}
	return _who_is(parts[parts.size() - 1])


## one of the town's, one of the squad or Kesh (V3Story keeps those)
func _who_is(id: String) -> Dictionary:
	if play.people.by_id.has(id) or play.get("story") == null:
		return play.people.by_id.get(id, {})
	return play.story.person(id)


## what he can say next to this person (chip, press id, his line)
func convo_replies(pr: Dictionary, used := "") -> Array:
	if play.get("story") != null:
		var own: Array = play.story.rows_for(pr)
		if not own.is_empty():
			return own
	if play.people.has_method("replies"):
		var rep: Array = play.people.replies(pr)
		if play.jobs != null and not rep.any(func(r): return String(r[1]).begins_with("job_hand")):
			for it in play.jobs.items_for_person(pr):
				if String(it[1]).begins_with("job_hand"):       # what they are waiting for comes first
					rep.push_front(["Here it is", String(it[1]), _HIS["job_hand"][0]])
					if rep.size() > 4:
						rep.remove_at(3)
		return rep
	var out := []
	var pid := String(pr["id"])
	for it in play.people.items_for(pr):
		var pid2 := String(it[1])
		var head := pid2.split(":")[0]
		if pid2 == used and head != "talk":
			continue
		out.append([_CHIP.get(head, _short(String(it[0])).capitalize()), pid2, ""])
	out.append([_CHIP["bye"], "bye:" + pid, ""])
	return out.slice(0, 4)


func _his_line(id: String) -> String:
	var head := id.split(":")[0]
	var pool: Array = _HIS.get(head, [])
	return pool[(Time.get_ticks_msec() / 700) % pool.size()] if not pool.is_empty() else ""


var _hearing: Node3D = null      # who answers him right now: V3People's said() goes to the window, not a bubble
var _heard := ""


## a reply in the conversation window (or a person tapped): what he says, what they answer, what he can say next.
## People with something at stake come from play.story; everyone else from V3People / V3Talk.
## Grigor 12-31: a talk started from the watch, wherever they are: on the radio (the view stays on him, walking on
## doesn't end it)
var radio_who := ""
var _radio_start := false
func crew_radio(n: String) -> void:
	if hud.device.is_open():
		hud.device.close()
	var story = play.get("story") if play != null else null
	radio_who = n.to_lower()
	_radio_start = true
	var ok: bool = story != null and play.on("story") and story.crew_talk(n, true)
	_radio_start = false
	if not ok:
		radio_who = ""
		hud.toast("%s: Not now, Captain." % n if play.combat != null and play.combat.in_fight() else "%s doesn't answer." % n, 3.0)


func convo_say(id: String, line := "") -> void:
	if not _radio_start and not hud.talking():
		radio_who = ""
	var pr := _person_of(id)
	if pr.is_empty() and hud.talking():
		pr = _who_is(String(hud.talk.who.get("id", "")))
	if not pr.is_empty() and (id.begins_with("asks:") or pr["id"] == "kesh" and id.begins_with("job_")):
		hud.close_convo()                 # the squad's own window opens next; what Kesh answers to that, she says out loud
		_play_press(id)
		return
	if pr.is_empty():
		_play_press(id)
		return
	var head := id.split(":")[0]
	if head == "bye":
		hud.close_convo()
		return
	if not hud.talking() and play.on("ideas") and play.ideas.of_person(pr["id"]) != "":      # something is wrong: that first
		play.press("idea:" + play.ideas.of_person(pr["id"]))
		return
	var node: Node3D = play.people.node_of(pr)
	var fresh: bool = not hud.talking()
	var info := {"id": pr["id"], "name": pr["name"], "role": pr["role"], "kind": "foe" if pr.get("group", "") == "Scour" else pr.get("kind", "town")}
	if radio_who != "" and String(pr["id"]) == radio_who:
		node = null                       # on the radio: the view stays on him
		info["role"] = "%s · on the radio" % pr["role"]
	var to := node.global_position - captain.global_position if node != null else Vector3.ZERO
	if fresh and Vector2(to.x, to.z).length() > 0.1:
		captain.facing = Vector2(to.x, to.z).normalized()
	var view := {}
	var story = play.get("story")
	if story != null and play.on("story"):
		if head == "tale":
			view = story.press(id, pr)
			if view.is_empty():
				hud.close_convo()
				return
		elif fresh and head in ["talk", "ask", "job_pitch", "job_hand"]:
			view = story.opening(pr, head)
	if not view.is_empty():
		var more := {"you": view["you"], "chips": view["chips"]}
		if view["free"]:
			more["leave"] = func():
				story.left()
				hud.close_convo()
		hud.open_convo(node, view["items"], view["line"], info, more)
		return
	var his := line if line != "" else _his_line(id)
	_hearing = node
	_heard = ""
	var had: int = play.jobs.credits
	_play_press(id, true)
	_hearing = null
	if _heard == "":
		hud.close_convo()                 # nothing said back (a press that opened something else)
		return
	var chips := []
	if play.jobs.credits != had:
		chips.append(["%+d credits" % (play.jobs.credits - had), play.jobs.credits < had])
	hud.open_convo(node, convo_replies(pr, id), _heard, info, {"you": ["You", his, false], "chips": chips})


## a gameplay press from a ring, a floating icon or a device row: some open a screen, the rest answer in a line
func _play_press(id: String, said := false) -> void:
	if play == null:
		return
	if id.begins_with("u:"):                 # one of the ship's own buttons on a mark
		ui_press(id.substr(2))
		return
	if id == "job_kesh_talk" and play.get("story") != null and play.on("story"):
		convo_say("talk:kesh")
		return
	if id == "scan" and hud != null and flight.phase == "ground" and play.scan.can(play.scan.way()) and play.scan.kind == "ore":
		hud.light_up(play.world._here(), play.world.scan_reach())
	if not said and not _person_of(id).is_empty() and id.split(":")[0] in ["talk", "ask", "job_pitch", "job_hand"]:
		convo_say(id)
		return
	if id.begins_with("kit_open:"):
		var which := id.split(":")[1]
		hud.device.kit_focus = "" if which == "pack" else which
		hud.device.open("kit")
		return
	var r: String = play.press(id)
	if r != "" and r != _heard and not (_hearing != null and _heard != "") and not hud.said_recently(r):       # a line someone already spoke in a bubble isn't toasted again
		play.note(r)


var _marks: Array = []
var _marks_t := 0.0
## floating icons for the HUD: the gameplay's markers (nearest first), refreshed a few times a second
func ui_markers() -> Array:
	if play == null or flight.phase != "ground":
		return []
	var now := Time.get_ticks_msec() / 1000.0
	if now - _marks_t > 0.2:
		_marks_t = now
		_marks = play.markers()
	return _marks


func _marker(key: String) -> Dictionary:
	for m in ui_markers():
		if m["key"] == key:
			return m
	if play:
		for m2 in play.markers():
			if m2["key"] == key:
				return m2
	return {}


## a gameplay item [label, id, main] as a ring entry
func _ring_item(it: Array) -> Dictionary:
	var lb := String(it[0])
	return {"id": "p:" + String(it[1]), "label": _short(lb), "icon": _icon_for(String(it[1]), lb), "main": bool(it[2]) if it.size() > 2 else false}


## ring captions stay short: the first two words of long ones
func _short(lb: String) -> String:
	var w := lb.split(" ", false)
	if w.size() <= 2 or lb.length() <= 12:
		return lb.capitalize() if lb == lb.to_upper() else lb
	var t := " ".join(w.slice(0, 2))
	if w[1] in ["+", "&", "-", "AND"]:
		t = w[0]
	if w[0] in ["THE", "A", "ALL", "USE", "SET", "TAKE", "RUN", "LET", "CREW:", "HELP", "CALL"]:
		t = " ".join(w.slice(0, 3)) if lb.length() > 16 else lb
	return t.capitalize() if t == t.to_upper() else t


const _ICON_BY := {"drink": "drink", "eat": "eat", "rest": "rest", "heal": "medkit", "camp": "camp", "camp_strike": "camp", "camp_go": "camp", "camp_cook": "fire", "camp_charge": "bolt",
	"sleep": "rest", "fill": "water_can", "murk": "water", "forage": "tree", "scrap": "wrench", "sample": "scan", "buy": "cargo", "sell": "cargo",
	"scan": "scan", "scan_life": "ping", "scan_focus": "eye", "guide": "waypoint", "guide_off": "close",
	"status": "eye", "fire_rule": "firerule", "aim": "target", "search": "search", "let_go": "hand", "stash": "box", "help_up": "medkit",
	"cave_tie": "rope", "cave_look_ledge": "eye", "cave_old_rope": "rope", "cave_rope_go": "down", "cave_untie": "rope",
	"cave_pack_off": "crate", "cave_pack_on": "crate", "cave_look_squeeze": "eye", "cave_plate": "search", "cave_cell": "bolt",
	"cave_rig": "rope", "cave_climb": "down", "cave_rope_take": "rope", "cave_look_pit": "eye", "lamp_set": "lamp", "lamp_take": "lamp",
	"rope_rig": "rope", "rope_take": "rope", "repair": "wrench", "clean": "clean", "ship_lights": "sun",
	"kit_open": "cargo", "kit_move": "cargo", "kit_wear": "suit", "kit_strip": "suit", "kit_set": "suit", "kit_pack": "cargo",
	"find": "search", "tool": "wrench", "tool_stop": "close", "look": "eye", "chalk": "chalk", "beacon": "beacon", "beacon_take": "beacon",
	"talk": "talk", "ask": "more", "crew": "crew", "crew_all": "crew", "asks": "talk"}


func _icon_for(id: String, label := "") -> String:
	var head := id.split(":")[0]
	if head == "status" and id.length() > 7:
		return {"relaxed": "relax", "sneak": "sneak", "combat": "combat"}.get(id.substr(7), "eye")
	if head == "crew" or head == "crew_all":
		var o := id.split(":")[1] if id.split(":").size() > 1 else ""
		return {"follow": "you", "hold": "hand", "ship": "ship", "come": "crew"}.get(o, "crew")
	if head == "care":
		return {"list": "wrench", "do": "crew", "check": "medkit", "health": "health"}.get(id.split(":")[1], "crew")
	if head.begins_with("role_"):
		return {"role_treat": "health", "role_revive": "health", "role_carry": "crew", "role_load": "cargo", "role_unload": "cargo",
			"role_air": "oxygen", "role_scout": "eye", "role_survey": "scan", "role_rover": "rover"}.get(head, "crew")
	if head.begins_with("job"):
		if "load" in head:
			return "crate"
		if "search" in head:
			return "search"
		if "survey" in head:
			return "scan"
		if "follow" in head:
			return "you"
		if "talk" in head:
			return "talk"
		return "journal"
	if head == "deck":
		return "down" if id.ends_with("ground") or sk.decks != null and sk.decks.level == "up" else "up"
	if head == "sys":
		var k := id.split(":")[1]
		return {"look": "eye", "check": "eye", "serv": "settings", "refuel": "fuel", "list": "wrench", "ramp": "up" if ramp_open else "down", "sit": "fly",
			"eat": "eat", "drink": "drink", "stop": "hand"}.get(k, "wrench")
	if head == "kit_open" and id.ends_with("gear"):
		return "suit"
	return _ICON_BY.get(head, "more")


## which group of the captain's ring an entry joins (crowded rings fold, Grigor's V2 rule: radial, icons, groups fan out)
func _group_of(id: String) -> String:
	var head := id.split(":")[0]
	if head in ["status"]:
		return "Mode"
	if head in ["drink", "eat", "rest", "heal", "camp", "camp_strike", "camp_go", "camp_cook", "camp_charge", "sleep", "fill", "murk", "forage", "scrap", "sample"]:
		return "Body"
	if head in ["scan_life", "scan_focus", "scan", "scan_dig"]:
		return "Scan"
	if head in ["crew", "crew_all", "crew_form", "crew_careful", "asks"]:
		return "Crew"
	if head in ["tactic", "fire_rule"]:
		return "Squad"
	return "Kit"


const _GROUP_ICON := {"Mode": "eye", "Body": "health", "Scan": "scan", "Crew": "crew", "Kit": "cargo", "Squad": "combat"}


func _captain_ring() -> Array:
	# Grigor 12-23: only what the screen doesn't already offer. Map and pack are on the device button, the squad's
	# orders on the SQUAD button, photo is the faint camera top right
	var top := [{"id": "think", "label": "Think", "icon": "talk"}, {"id": "torch", "label": "Torch " + ("on" if torch_off else "off"), "icon": "torch"}]
	var squad_btn: bool = hud.squad != null and hud.squad.shown()
	if play == null:
		return top + [{"id": "crew", "label": "Crew", "icon": "crew"}, {"id": "cargo", "label": "Cargo", "icon": "cargo"}, {"id": "photo", "label": "Photo", "icon": "camera"}]
	var groups := {}
	var order := []
	for it in play.self_items():
		var sid := String(it[1])
		if sid.begins_with("kit_open:") or sid.begins_with("photo"):
			continue                               # the device's KIT tab / the camera button
		if squad_btn and (sid.begins_with("crew_all:") and sid != "crew_all:come" or sid.split(":")[0] in ["crew_form", "crew_careful", "fire_rule", "tactic"]):
			continue                               # the SQUAD button: shouts on a hold, Command on a tap
		var e := _ring_item(it)
		if e["main"] or String(it[1]) == "cave_cell":
			top.append(e)                          # urgent (thirsty, bleeding, the away team, a dying torch cell): straight on the ring
			continue
		var g := _group_of(String(it[1]))
		if not groups.has(g):
			groups[g] = []
			order.append(g)
		groups[g].append(e)
	for g in order:
		var items: Array = groups[g]
		if items.size() == 1:
			top.append(items[0])
		else:
			top.append({"id": "grp", "label": g, "icon": _GROUP_ICON.get(g, "more"), "group": items})
	return top


## a tap on a raider turns him onto them (combat), a tap on a named person talks to them
## a tap on someone too far to talk to: he walks over, then they talk. Another tap or a thumb on the stick calls it off
var _talk_walk := ""
var _talk_goal = null
func _talk_walk_tick() -> void:
	if _talk_walk == "":
		return
	var pr: Dictionary = _who_is(_talk_walk)
	var n: Node3D = play.people.node_of(pr) if not pr.is_empty() else null
	if n == null or not n.visible or not captain.visible or hud.stick_on or (ctl.goto != null and ctl.goto != _talk_goal):
		_talk_walk = ""
		return
	var there: Vector3 = play.people.pos_of(pr)
	if there.distance_to(captain.global_position) <= V3People.TALK_R:
		var id := _talk_walk
		_talk_walk = ""
		ctl.goto = null
		_stick = Vector2.ZERO
		_play_press("talk:" + id)
	elif ctl.goto == null:                    # he couldn't get there
		_talk_walk = ""
		hud.say(captain, "", "Too far to talk. Walk over first.", 2.5, "thought")
	elif Vector2(there.x - _talk_goal.x, there.z - _talk_goal.z).length() > 1.5:
		_talk_goal = Vector3(there.x, ground.height_at(there.x, there.z), there.z)      # they walk on: he follows
		ctl.goto = _talk_goal


func _tap_play(p: Vector2) -> bool:
	var cam: Camera3D = rig.camera
	var best := ""
	var bd: float = V3Style.pt(30)
	for h in play.combat.hostiles():
		if not (String(h["state"]) in ["calm", "warn", "alert"]):
			continue
		var n: Node3D = h["node"]
		if n == null or not n.visible or cam.is_position_behind(n.global_position):
			continue
		var d := p.distance_to(cam.unproject_position(n.global_position + Vector3(0, 0.9, 0)))
		if d < bd:
			bd = d
			best = "aim:" + String(h["id"])
	var folk_here: Array = play.people.people
	var kesh: Dictionary = play.story.person("kesh") if play.get("story") != null and play.on("story") else {}
	if not kesh.is_empty() and play.jobs.kesh.get("state", "") in ["lost", "wait", "town", "fire"]:
		folk_here = folk_here + [kesh]
	if play.jobs != null:
		folk_here = folk_here + play.jobs.book.folk.values()
	for pr in folk_here:
		if not play.people.shown(pr):
			continue
		var n2: Node3D = play.people.node_of(pr)
		if n2 == null or not n2.visible or cam.is_position_behind(n2.global_position):
			continue
		var d2 := p.distance_to(cam.unproject_position(n2.global_position + Vector3(0, 0.9, 0)))
		if d2 < bd:
			bd = d2
			best = "talk:" + String(pr["id"])
	if best == "":
		return false
	if best.begins_with("talk:"):
		var pr2: Dictionary = _who_is(best.substr(5))
		_talk_walk = ""
		if play.people.pos_of(pr2).distance_to(captain.global_position) > V3People.TALK_R + 2.0:
			var far: Node3D = play.people.node_of(pr2)
			if ctl and ctl.taps_go() and ctl.goto_screen(cam.unproject_position(far.global_position)):
				_talk_walk = String(pr2["id"])       # he walks over and talks (_talk_walk_tick)
				_talk_goal = ctl.goto
				return true
			hud.say(captain, "", "Too far to talk. Walk over first.", 2.5, "thought")
			return true
	_play_press(best)
	return true


## Grigor 12-30 note: "The mule seems darker than the rover. Both should look the same". The parked Mule's pictures (her
## own atlases) take the same lighter paint as her flying sprite (brask_sprite.gd MULE_GAIN); link shipgain=0 = old
func _mule_gain() -> void:
	if pieces == null or opts.get("shipgain", "1") == "0":
		return
	for k in pieces.mats:
		if str(k).begins_with("mule") and pieces.mats[k] is ShaderMaterial:
			(pieces.mats[k] as ShaderMaterial).set_shader_parameter("gain", BraskSprite.MULE_GAIN)
