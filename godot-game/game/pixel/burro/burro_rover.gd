extends Node3D
class_name BurroRover
## Brask R-7 "Burro": the Brask's 6-wheel expedition rover, live 3D in the pixel valley (like the flying Brask and
## the captain). The captain drives it with the stick (up = throttle, sides = steer, as the ship rule), or the squad
## rides with him: MOUNT UP / DISMOUNT, and Rook Osei (driver-mechanic) drives to a spot he taps. Parked, the mast
## raises and SCAN sends a ping ring over the land. Effects: suspension per wheel on the height map, body roll, dust by
## ground kind, creek splash, fading tyre tracks, headlights at night (MovingLights lamps), camera pulls out with speed.
## Greybox round 1 (team: Gale engineering, Sam numbers, Lili play, Tim buttons, Pip checks).
## Link options: rover=0 (no rover), drive=1 (start at the wheel), rover_at=x,z.

const PAINT := preload("res://shaders/paint.gdshader")
const GLB := "res://pixel/burro/burro.glb"          # (not in the phone build: link rover3d=1 is for the computer)
const HOOKS := "res://pixel/burro/burro_hooks.scn"  # the same parts without their meshes (tools/burro_hooks.gd)
const CREW_NAMES := ["Rook", "Kaia", "Mira", "Odile", "Sefu"]     # the away team (12-21: 5, Odile + Sefu joined)

# her numbers: pixel/library/rover_kind.gd, one list per rover
var VMAX: float
var VREV: float
var TOWN_V: float
var ACC: float
var BRAKE: float
var STEER_MAX: float
var WADE_MAX: float
var CLIMB_MAX: float
var WHEELBASE: float
var WR: float
var WHEELS: Dictionary
var TRACK: float
var AXLE_F: float
var AXLE_M: float
var AXLE_R: float
var RUT: float
var FRONT: float
var NOSE_W: float
var BODY_X: Vector2           # tail .. nose (local x)
var BODY_HW: float
var BODY_H: float             # roof height the shadow comes from (the Burro's open cage casts little)
var title: String
var turret_on := false        # she has a turret he can aim and fire himself
var kind: RoverKind
var ride: WaterRide             # what she does in water (01-02; null: deep water is a wall to her)
# seats: rider node per seat (0 driver, 1 scanner, 2..4 rear, 5 gunner who stands in the ring)
const SEAT_LIFT := -0.45          # own seated pose: picture anchor (feet) below the rider hook (hips)
const SEAT_LIFT_GUN := -0.6
const SEAT_HULL := 0.75         # how much of a seated picture (from its anchor up) the hull side hides
const SEAT_HULL_GUN := 0.9
const SEAT_DROP := 1.1          # seated crew drawn this far above the 3D rider hook (the hull card hides anything lower)
const FWD_Z := false            # the rover's nose: local +x (its doors run along x)
const SEAT_RIDER := ["rider_0", "rider_1", "rider_2", "rider_3", "rider_4", "rider_gunner"]

var main: Node
var model: Node3D
var parts := {}
var sprite: Node3D             # the pixel turns (null with link rover3d=1)
var _rest := {}                # part -> its own basis from the glb (wheels lie on their side there)
var heading := PI              # world yaw (rotation.y); PI = nose towards -x (off the Brask's ramp)
var speed := 0.0
var steer := 0.0
var driving := false           # the captain is at the wheel
var directional := true        # the stick points where to go (Grigor 12-20); false = up gas, sides steer
## Grigor 12-23: "directional aim on the left and a slider for forward, stop and back on the right". The left stick
## only aims (where her nose should point); the right lever sets the pace and stays where he leaves it: up forward,
## middle stop, down back. false = the 12-20 directional stick (how far he pushes = how fast).
var lever_mode := true
var lever := 0.0               # -1 back .. 0 stop .. 1 forward (the HUD's lever)
var _aim_h = null              # the heading the left stick last asked for (null: drive straight)
var backing := false           # directional: pushed against her nose, she is reversing
var no_reverse := false        # tap-to-go far behind her: turn round instead of backing all the way
## Grigor 12-31: a wedge behind her on the stick: inside it she backs straight, never turns round (link backcone=0 = old)
const BACK_CONE := 0.42         # half-width, radians (about 24 degrees each side of straight back)
var back_cone_on := true
var in_back_cone := false
var aboard := false            # the captain is in the rover (driving or riding)
var auto_to = null             # Vector2: Rook drives here
var back_to = null             # Vector2: Rook backs her straight out to here first (out of the Brask's hold, nose in)
var picking := false           # next tap on the land = where Rook drives
var seats := ["", "", "", "", "", ""]     # who sits where ("captain", "Rook", ...)
var crew := {}                 # name -> {node, cs, state: "out"/"walk"/"in", seat}
var _wz := {}                  # wheel name -> smoothed suspension offset
var _spin := 0.0
var steady := SteadyDrive.new()     # how she drives, as a part of the library: gas, brakes, springs, soft ground
var _body_y: float:
	get: return steady.y
	set(v): steady.y = v
var _pitch: float:
	get: return steady.pitch
	set(v): steady.pitch = v
var _roll: float:
	get: return steady.roll
	set(v): steady.roll = v
var _vy: float:
	get: return steady.vy
	set(v): steady.vy = v
var _gas := 0.0                      # what was asked of her a moment ago
var _sat := false                    # fast in the mud: somebody has said so
var lights_on := false         # his ring: headlights + mast work light on, whatever the hour (false = auto)
var _mast := 0.0               # 0 stowed .. 1 up
var _turret := 0.0
var _ping_t := -1.0
var _ping_r := V3World.ROVER_R      # how far the scan now running (or the last one) reaches: fixed when it starts
var _ping_kind := ""              # what it looks for, and whether the mast was up, when it went out
var _ping_mast := false
var _ping: MeshInstance3D
var _ping_mat: ShaderMaterial
var _spray: MultiMeshInstance3D     # what the tyres throw up, by the ground (pixel/burro/rover_spray.gd)
var _tracks: MultiMeshInstance3D
var _track_i := 0
var _track_d := 0.0
var _wheel_at: Array = []         # each wheel's last point on the ground (rear, front; left, then right)
var _load := [Vector3.ZERO, Vector3.ZERO]   # what the tyres carry, left and right: sand, mud, water (0..1)
var _odo := 0.0                   # metres rolled (the tread's step)
var _skid := 0.0
var _spd_was := 0.0
var _track_age: PackedFloat32Array
var _shadow: BodyShadow            # under her and along the sun (pixel/library/abilities/body_shadow.gd)
var _lamps: Array = []
var _lamp_mats: Array = []
var _mats: Array = []
var _hud: CanvasLayer
var _btn := {}
var _hint: Label
var _ui_t := 0.0
var _say_t := 0.0
var _checking := false
var _back_t := 0.0             # Rook backing up to turn round something
var _unstick_t := 0.0          # directional: nosed into something, she backs off (or pulls off) turning toward the stick
var _unstick_dir := 0.0
var _unstick_side := 0.0       # which way she turns while backing off and pulling round (+1 = heading up)
var _back_run := 0.0           # directional: metres backed since she started backing
var _swing := 0.0              # directional: backed far enough, she swings her nose round this way (+1 / -1)
var _tries := 0
var bumps := 0                   # Rook's drives: times the nose met something and she stopped dead (tests count them)
var camp := false               # parked camp: work light on, mast up, crew kneel round the rover, ping reaches twice as far
var _camp_lamp: Lamp
var camp_light := true          # the work light has power and its mast is up (V3Camp)
var _wet := 0.0                 # 0..1, tyres wet / muddy after the creek; dries over ~90 s
var _mud := 0.0                 # share of that wet that is mud (forest soil) rather than water
var _tyre_mats: Array = []
var _track_wet: PackedFloat32Array
var _path: Array = []
var _merged: Array = []         # [{lut: ImageTexture, img: Image, src: [ShaderMaterial]}]: each part drawn as ONE mesh (draws ~41 -> ~11)
var _lut_t := 0.0          # Rook's waypoints round the ship, the wreck, deep water and cliffs


func _init() -> void:
	take(RoverKind.burro())


## her numbers from the list
func take(k: RoverKind) -> void:
	kind = k
	title = k.title
	turret_on = k.carries.has("turret")
	VMAX = k.vmax
	VREV = k.vrev
	TOWN_V = k.town_v
	ACC = k.acc
	BRAKE = k.brake
	STEER_MAX = k.steer
	WADE_MAX = k.wade
	CLIMB_MAX = k.climb
	WHEELBASE = k.wheelbase
	WR = k.wheel_r
	WHEELS = k.wheels
	TRACK = k.track
	AXLE_F = k.axles.x
	AXLE_M = k.axles.y
	AXLE_R = k.axles.z
	RUT = k.rut
	FRONT = k.front
	NOSE_W = k.nose_w
	BODY_X = k.body_x
	BODY_HW = k.body_hw
	BODY_H = k.body_h


func setup(m: Node, at: Vector2, yaw: float) -> void:
	main = m
	heading = yaw
	position = Vector3(at.x, main.ground.height_at(at.x, at.y), at.y)
	_body_y = position.y


func _ready() -> void:
	name = "Burro"
	var solid: bool = main.opts.get("rover3d", "0") == "1" and ResourceLoader.exists(GLB)
	model = (load(GLB if solid else HOOKS) as PackedScene).instantiate()
	add_child(model)
	for n in model.find_children("*", "MeshInstance3D", true, false):
		parts[n.name] = n
		_rest[n.name] = n.basis
		if n.mesh != null:
			_paint(n)
		_wz[n.name] = 0.0
	for r in parts:
		if String(r).begins_with("rider_"):
			parts[r].visible = false      # seat 5 = the gunner standing in the roof ring; rider_5 (seated) is never used
	# Grigor 12-21 04:11Z "have it all true pixel game": the rover draws as pre-rendered turns (tools/bake_ship_turns.gd
	# kind=burro); the glb's parts stay as invisible hooks (seats, lamps, wheels for the logic). Link rover3d=1 = old.
	if not solid:
		for n in parts:
			parts[n].visible = false
		_make_sprite()
	elif main.opts.get("merge", "1") != "0":
		for n in parts:
			if not String(n).begins_with("rider_"):
				_merge_part(parts[n])
	_make_lamps()
	_make_fx()
	if kind.hull != "" and main.opts.get("swim", "1") != "0":
		ride = WaterRide.new(main, self, kind.hull)
	_make_crew()
	_make_hud()
	_place(0.0)


func _make_sprite() -> void:
	var bs := BraskSprite.new()
	bs.name = "Turns"
	bs.data = "res://pixel/ships/burro_turns.json"
	if main.opts.get("roverhd", "1") != "0":      # link roverhd=0 = the old single set
		bs.hd_data = "res://pixel/ships/burro_turns_hd.json"      # close-up set (12-24 NOTE)
		bs.hd_pack = "rover_hd"
	bs.set_name = "parked"
	bs.ghost = main.opts.get("rghost", "1") != "0"      # link rghost=0 = no ghost when trees hide it
	bs.pieces = main.pieces
	sprite = bs
	add_child(bs)


# ------------------------------------------------------------------ look: the ship's painted shader on every part
func _paint(mi: MeshInstance3D) -> void:
	for s in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(s)
		var mname := src.resource_name if src else ""
		var col := Color(0.6, 0.58, 0.52)
		if src is BaseMaterial3D:
			col = src.albedo_color
		var m := ShaderMaterial.new()
		m.shader = PAINT
		m.set_shader_parameter("albedo", col)
		var metal := 0.0
		var emit := 0.0
		var zone := 0.0
		if mname.contains("frame") or mname.contains("hub"):
			metal = 0.6
		if mname.contains("plate"):
			zone = 1.0
			m.set_shader_parameter("albedo", Color(0.62, 0.58, 0.49))   # tan-grey yard plate
			m.set_shader_parameter("grime", 0.2)
			m.set_shader_parameter("wear", 0.4)
			m.set_shader_parameter("rust", 0.15)
		if mname.contains("tyre"):
			m.set_meta("base", col)
			_tyre_mats.append(m)
		if mname.contains("lamp") or mname.contains("red"):
			emit = 0.2
			m.set_shader_parameter("emission_color", Color(1.0, 0.95, 0.85) if mname.contains("lamp") else Color(1.0, 0.12, 0.06))
			_lamp_mats.append(m)
		m.set_shader_parameter("metal", metal)
		m.set_shader_parameter("emission", emit)
		m.set_shader_parameter("paint_zone", zone)
		m.set_shader_parameter("grain", 0.03)
		mi.set_surface_override_material(s, m)
		_mats.append(m)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _make_lamps() -> void:
	for side in [-1.0, 1.0]:
		var l := Lamp.headlight()
		# Grigor 12-21 NOTE: headlights should throw shadows like the torch: aimed flatter and further (they dipped
		# -0.22 and lit only a pool 5-10 m ahead, where things in front threw almost no shadow)
		l.reach = 38.0
		l.name = "Headlight"
		l.on = false
		# Grigor 12-21 NOTE (driving uphill at night): the lights went out on slopes. They hung off the rover's root,
		# which never pitches, so climbing a hill the lamps sank into the slope ahead (every ray blocked) and going
		# down they shone flat over the falling land. They ride the body now: pitch and roll with it.
		model.add_child(l)
		l.transform = Transform3D(Basis.looking_at(Vector3(1.0, -0.09, 0.08 * side).normalized(), Vector3.UP), Vector3(3.3, 1.2, 0.66 * side))
		_lamps.append(l)
	# camp work light high on the scanner mast: an all-round warm pool
	_camp_lamp = Lamp.new()
	_camp_lamp.name = "CampLight"
	_camp_lamp.on = false
	_camp_lamp.reach = 15.0
	_camp_lamp.cone_deg = 180.0
	_camp_lamp.core = 0.35
	_camp_lamp.power = 1.1
	_camp_lamp.color = Color(1.0, 0.82, 0.58)
	add_child(_camp_lamp)
	_camp_lamp.transform = Transform3D(Basis.looking_at(Vector3(0, -1, 0.001), Vector3.FORWARD), Vector3(-3.1, 3.4, -0.78))


func _make_fx() -> void:
	_shadow = BodyShadow.new(main, self, Vector2(8.2, 3.4))
	# dust, grains, torn grass, clods, water off the tyres: one draw for all of it (12-30)
	_spray = MultiMeshInstance3D.new()
	_spray.set_script(load("res://pixel/burro/rover_spray.gd"))
	add_child(_spray)
	_spray.setup(main, self)
	# tyre tracks: 600 marks laid flat on the land, fading over two minutes (top level: they stay where they were laid)
	_tracks = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var tq := QuadMesh.new()
	tq.size = Vector2(0.62, 0.42)
	tq.orientation = PlaneMesh.FACE_Y
	mm.mesh = tq
	mm.instance_count = 600
	mm.visible_instance_count = 0
	_tracks.multimesh = mm
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.vertex_color_use_as_albedo = true
	_tracks.material_override = tm
	_tracks.top_level = true
	_tracks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tracks)
	_track_age.resize(600)
	_track_wet.resize(600)
	# scanner ping: a ring that sweeps out over the land from the mast
	_ping = MeshInstance3D.new()
	var pq := QuadMesh.new()
	pq.size = Vector2(2, 2)
	pq.orientation = PlaneMesh.FACE_Y
	_ping.mesh = pq
	_ping_mat = ShaderMaterial.new()
	_ping_mat.shader = load("res://pixel/fx/ring_ping.gdshader")     # the beacon's crisp pixel ring, at any size
	_ping.extra_cull_margin = 700.0
	_ping.material_override = _ping_mat
	_ping.top_level = true
	_ping.visible = false
	add_child(_ping)


# ------------------------------------------------------------------ the squad (Wren: Rook Osei drives, Kaia Lund and Mira Castell ride)
func _make_crew() -> void:
	var spots := [Vector3(-1.0, 0, -3.2), Vector3(1.5, 0, -3.6), Vector3(-3.0, 0, -3.4), Vector3(-4.6, 0, -2.6), Vector3(3.0, 0, -3.0)]
	for i in CREW_NAMES.size():
		var n: String = CREW_NAMES[i]
		crew[n] = make_member(n, to_global(spots[i]))


## one crewmate's body (their own look, people/captain/crew_<name>/), standing at p; V3Crew keeps the ones not with
## him aboard the ship (Grigor 12-31: the squad is whoever he says comes with him)
func make_member(n: String, p: Vector3) -> Dictionary:
	var node := Node3D.new()
	node.name = "Crew_" + n
	node.top_level = true
	add_child(node)
	var cs := CaptainSprite.new()
	cs.set_meta("crew", n)
	node.add_child(cs)
	cs.camera = main.rig.camera
	node.global_position = Vector3(p.x, main.ground.height_at(p.x, p.z), p.z)
	cs.facing = Vector2(cos(heading + PI * 0.5), -sin(heading + PI * 0.5))
	return {"node": node, "cs": cs, "state": "out", "seat": -1}


func _seat_free(pref: Array) -> int:
	for s in pref:
		if seats[s] == "":
			return s
	return -1


## where someone climbs in or steps out: beside their seat, on the left (driver's) side
func _door(seat: int) -> Vector3:
	var x: float = [1.02, 1.02, 0.16, 0.16, -0.74, -0.74][seat]
	var z := 2.4 if seat in [1, 3] else -2.4
	return to_global(Vector3(x, 0, z))


## only: these names (the interface's Command: picked crew + tap the rover, Grigor 12-22); empty = everyone out
func mount_up(only: Array = []) -> void:
	var vc = _v3_camp()
	if vc != null and vc.kind == "rover" and vc.phase in ["look", "up", "set"]:
		if only.is_empty():            # the camp is packed first, then they climb in
			vc.strike([])
			return
	else:
		camp = false
	var pref := {"Rook": [1, 0], "Kaia": [2, 3, 4], "Mira": [5, 4, 3], "Odile": [4, 3, 2], "Sefu": [3, 4, 2]}
	if not aboard:
		pref["Rook"] = [0, 1]
	for n in crew:
		if not only.is_empty() and not only.has(n):
			continue
		var c: Dictionary = crew[n]
		if only.is_empty() and c.get("busy", false):      # away on something he asked for (V3Asks)
			continue
		if c["state"] != "out" and c["state"] != "camp" and c["state"] != "order":   # "order": V3Crew (pixel/play) had them
			continue
		var s := _seat_free(pref.get(n, [2, 3, 4, 1, 5]))
		if s < 0:
			continue
		seats[s] = n
		c["seat"] = s
		c["state"] = "walk"
	_say("Mount up!")


## the crew stay aboard where the water would come in with the ramp down
func _stay_dry() -> bool:
	if ride == null or not ride.deep():
		return false
	_say("Rook: Too deep to open her up. Get us to the shallows first.")
	return true


func dismount() -> void:
	if _stay_dry():
		return
	auto_to = null
	speed = minf(speed, 0.0) if absf(speed) < 0.5 else speed
	# Grigor NOTE 12-26: "When one squad mate is inside but the rest are outside and I say dismount ... It should be
	# just that one squad mate." Only the riders (and anyone climbing in) step out; the rest keep doing what they do.
	var outside := 0
	var got_out := []
	var riders := 0
	for n in crew:
		if not (crew[n]["state"] in ["in", "walk"]):
			outside += 1
	for n in crew:
		var c: Dictionary = crew[n]
		if not (c["state"] in ["in", "walk"]):
			continue
		got_out.append(n)
		if c["state"] == "in":
			riders += 1
		if c["state"] == "walk":
			if c["seat"] >= 0:
				seats[c["seat"]] = ""
			c["seat"] = -1
			c["state"] = "out"           # on the way in: they just stop where they are
			continue
		var s: int = c["seat"]
		if s >= 0:
			seats[s] = ""
			_rider(s, false)
		c["seat"] = -1
		c["state"] = "out"
		var d := _door(maxi(s, 0)) + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.4, 0.4))
		d.y = main.ground.height_at(d.x, d.z)
		c["node"].global_position = d
		c["node"].visible = true
		if CaptainSprite.moves != null:
			CaptainSprite.moves.hop(c["cs"])          # down off the step
	if got_out.is_empty():
		return
	var pc = main.get("play")
	var cr = pc.get("crew") if pc != null else null
	if outside == 0 and riders == got_out.size() and cr != null and cr.has_method("ring_rover"):
		cr.ring_rover(got_out, global_position, heading)    # the whole squad out: a ring round her, about 10 m
		_say("Everyone out. Ring round the %s." % title)
	else:
		_say("Out." if got_out.size() == 1 else "Everyone out.")


func _rider(seat: int, on: bool) -> void:
	var r: String = SEAT_RIDER[seat]
	if parts.has(r):
		parts[r].visible = on and sprite == null     # (pixel turns: no 3D riders; seated crew are not drawn yet)


func _crew_step(delta: float) -> void:
	for n in crew:
		var c: Dictionary = crew[n]
		if c["state"] == "ride":       # in or at somebody's truck (pixel/play/v3_rides.gd)
			continue
		if c["state"] == "camp" and c.get("v3", false) and not c.has("exit"):      # at the camp (pixel/play/v3_camp.gd)
			continue
		if c["state"] == "order":      # moved by the crew orders (pixel/play/v3_crew.gd)
			if c.has("exit"):
				c.erase("exit")
				node_out(c)
			continue
		if _crew_own(n, c, delta):
			continue
		var node: Node3D = c["node"]
		var cs: CaptainSprite = c["cs"]
		var spd := 0.0
		if c["state"] != "in" and cs.push != 0.7:      # stepped out: drawn and cast like everyone on foot again
			cs.push = 0.7
			cs.sink = 0.0
			cs.shadow_on = true
		if c["state"] == "walk":
			var goal := _door(c["seat"])
			var d := Vector2(goal.x - node.global_position.x, goal.z - node.global_position.z)
			if d.length() < 0.5:
				c["state"] = "in"
				node.visible = sprite != null       # pixel turns: they sit in it, drawn (Grigor 12-22 "show them in it")
				_rider(c["seat"], true)
			else:
				var dir := d.normalized()
				spd = 4.2 if d.length() > 6.0 else 2.0
				node.global_position += Vector3(dir.x, 0, dir.y) * minf(spd * delta, d.length())
				cs.facing = dir
		elif c["state"] == "camp":
			var g: Vector3 = c.get("camp_at", node.global_position)
			var d2 := Vector2(g.x - node.global_position.x, g.z - node.global_position.z)
			if d2.length() > 0.3:
				var dir2 := d2.normalized()
				spd = 2.0
				node.global_position += Vector3(dir2.x, 0, dir2.y) * minf(spd * delta, d2.length())
				cs.facing = dir2
			else:
				# settled: kneel and face the rover (rest by the work light)
				cs.facing = Vector2(position.x - g.x, position.z - g.z).normalized()
				node.global_position.y = main.ground.height_at(node.global_position.x, node.global_position.z)
				cs.drive(delta, 0.0, 1)
				continue
		if c["state"] == "in":
			# seated (pixel turns): at their seat, low (crouched), facing the way the rover points
			if sprite != null and parts.has(SEAT_RIDER[c["seat"]]):
				node.visible = true
				# Grigor 12-22 NOTE ("not sitting accurately ... not a sitting body position. The gunner ... isn't
				# either"): the squad's own seated pose (thighs level, hands on knees) and the gunner braced on the
				# grips; a look without them sits low (kneel) as before. The seated picture's anchor is the ground
				# under the hips, ~0.28 m further below the hips than the crouch's
				var gun: bool = c["seat"] == 5
				var mv := "gun" if gun else "sit"
				cs.water_sink = 0.0              # climbed in out of the creek or the mud: up on the seat, not down in it
				cs.position.y = 0.0
				var own := cs.has_held(mv)
				# Grigor 12-23 NOTE "the squad still doesn't seem to be sitting in the correct spots": they were lifted
				# 0.8-1.1 m above their seats so the rover's picture (one card, drawn 3 m nearer the camera) would not
				# hide them. Now they sit at their true seat and are drawn just in front of that card (orthographic
				# camera: same spot on screen), with the part the hull would hide cut off at the hull's side height.
				var lift := SEAT_LIFT_GUN if gun else (SEAT_LIFT if own else SEAT_DROP)
				node.global_position = (parts[SEAT_RIDER[c["seat"]]] as Node3D).global_position + Vector3(0, lift, 0)
				if own:
					cs.push = 3.0 + 0.7
					cs.sink = SEAT_HULL_GUN if gun else SEAT_HULL
					cs.shadow_on = false        # the rover's own shadow covers them
				var fw := -global_basis.z if FWD_Z else global_basis.x
				cs.facing = Vector2(fw.x, fw.z).normalized()
				if own or not gun:
					cs.play(mv)
					cs.advance(delta, 0.0)
				else:
					cs.drive(delta, 0.0, 0)
			continue
		node.global_position.y = main.ground.height_at(node.global_position.x, node.global_position.z)
		cs.drive(delta, spd, 0)


func node_out(c: Dictionary) -> void:
	if not c["node"].visible:
		c["node"].global_position = _door(0)
		c["node"].global_position.y = main.ground.height_at(c["node"].global_position.x, c["node"].global_position.z)
		c["node"].visible = true


## a rover with its own way in and out (the Outrider's ramp) moves her people itself: true = done with this one
func _crew_own(_n: String, _c: Dictionary, _delta: float) -> bool:
	return false


## she can't roll just now (the Outrider: her ramp is down)
func _held(_delta: float) -> bool:
	return false


func crew_aboard() -> int:
	var k := 0
	for n in crew:
		if crew[n]["state"] == "in":
			k += 1
	return k


# ------------------------------------------------------------------ the captain gets in / out
func near_captain() -> bool:
	if aboard or not main.captain.visible:
		return false
	var p: Vector3 = main.captain.position
	var l := to_local(Vector3(p.x, position.y, p.z))
	return absf(l.x) < BODY_X.y + 0.85 + 3.0 and absf(l.z) < BODY_HW + 0.15 + 3.0     # within 3 m of the body, any side


func get_in(at_wheel := true) -> void:
	if seats[0] != "" and seats[0] != "captain":
		# Rook slides over to the scanner seat
		var who: String = seats[0]
		var s := _seat_free([1, 2, 3, 4])
		if at_wheel and s >= 0:
			seats[0] = ""
			_rider(0, false)
			seats[s] = who
			crew[who]["seat"] = s
			_rider(s, true)
	var seat := 0 if at_wheel and seats[0] == "" else _seat_free([1, 2, 3, 4, 0])
	if seat < 0:
		return
	seats[seat] = "captain"
	_rider(seat, true)
	aboard = true
	driving = seat == 0
	main.captain.visible = false
	main.cs.visible = false
	main.rig.target = self
	main._stick = Vector2.ZERO


func get_out() -> void:
	if not aboard:
		return
	var seat := seats.find("captain")
	if seat >= 0:
		seats[seat] = ""
		_rider(seat, false)
	aboard = false
	driving = false
	auto_to = null
	back_to = null
	var d := _door(maxi(seat, 0))
	d.y = main.ground.height_at(d.x, d.z)
	main.captain.position = d
	main.captain.visible = true
	main.cs.visible = true
	main.rig.target = main.captain
	main.rig.boost = 1.0


func take_wheel() -> void:
	if not aboard or driving:
		return
	var my := seats.find("captain")
	var who: String = seats[0]
	if who != "":
		seats[0] = ""
		seats[my] = who
		crew[who]["seat"] = my
	else:
		seats[my] = ""
		_rider(my, false)
	seats[0] = "captain"
	_rider(0, true)
	driving = true
	auto_to = null
	back_to = null


## Rook takes the wheel (captain moves over if he was driving), then the next tap on the land is where to go
func rook_drives() -> void:
	if not crew.has("Rook") or crew["Rook"]["state"] != "in":
		return
	var rs: int = crew["Rook"]["seat"]
	if seats[0] == "captain":
		seats[0] = "Rook"
		seats[rs] = "captain"
		crew["Rook"]["seat"] = 0
	elif seats[0] == "":
		seats[rs] = ""
		_rider(rs, false)
		seats[0] = "Rook"
		crew["Rook"]["seat"] = 0
		_rider(0, true)
	driving = false
	picking = true
	_say("Rook: Where to, Captain? Tap the spot.")


# ------------------------------------------------------------------ driving
## the fastest she goes and the furthest her wheels turn, as she stands now
func _top() -> float:
	return VMAX


func _lock() -> float:
	return STEER_MAX


## the ground takes its share of her pull and her brakes, and holds her when she stops in deep mud
func _on_soft(delta: float) -> void:
	var g := GoingKind.row("hard")
	if main.rover_zone() == "" and not (ride != null and ride.afloat()):
		g = GoingKind.at(main, position.x, position.z)
	steady.acc = ACC
	steady.brake = BRAKE
	steady.careful = not driving                # (Rook keeps her rolling)
	steady.ground(delta, g, speed, _gas)
	ACC = steady.acc
	BRAKE = steady.brake
	if steady.stuck > 0.9 and not _sat:
		_sat = true
		_say("Rook: We're stuck. Rock her, back and forth." if seats.has("Rook") else "Stuck in the mud. Rock her back and forth.")
	elif _sat and steady.stuck <= 0.0:
		_sat = false


var _far_t := 0.0
func _process(delta: float) -> void:
	# 12-24 speed in flight: parked, nobody at the wheel or walking to her, and far from what the camera follows, she
	# only needs a look four times a second (her full update cost about 1 ms a frame while he flew over the forest)
	var tg = main.rig.target if main != null and main.get("rig") != null else null
	if tg != null and not driving and not aboard and auto_to == null and absf(speed) < 0.01 and _ping_t < 0.0 \
			and Vector2(tg.global_position.x - position.x, tg.global_position.z - position.z).length() > 350.0 and not _crew_moving():
		_far_t += delta
		if _far_t < 0.25:
			return
		delta = _far_t
		_far_t = 0.0
	delta = minf(delta, 0.05)
	# in water her wheels hold on with what weight is left on them (WaterRide): afloat they only paddle
	ACC = ride.hold(kind.acc) if ride != null else kind.acc
	BRAKE = maxf(ride.hold(kind.brake), 0.35) if ride != null else kind.brake
	_on_soft(delta)
	var throttle := 0.0
	var want_steer := 0.0
	var cruise := -1.0          # driving forward: the speed the stick asks for (m/s)
	if driving and directional and lever_mode:
		var st: Vector2 = main._stick
		if st.length() > 0.15:
			var cam: Camera3D = main.rig.camera
			var r := Vector3(cam.global_basis.x.x, 0, cam.global_basis.x.z).normalized()
			var u := Vector3(-cam.global_basis.z.x, 0, -cam.global_basis.z.z).normalized()
			var w3 := (r * st.x + u * st.y).normalized()
			_aim_h = atan2(-w3.z, w3.x)
		else:
			_aim_h = null                  # thumb off the aim: wheels straight
		backing = lever < -0.05
		if lever > 0.05:
			var da: float = angle_difference(heading, _aim_h) if _aim_h != null else 0.0
			want_steer = clampf(da * 1.6, -STEER_MAX, STEER_MAX)
			throttle = 1.0
			cruise = _top() * pow(lever, 1.7) * (0.45 + 0.55 * maxf(0.0, cos(da)))     # eases off through a hard turn
			if ValleyMap.OUTPOST.grow(12.0).has_point(Vector2(position.x, position.z)):
				cruise = minf(cruise, TOWN_V)
		elif backing:
			# backing: the stick says where her TAIL should go
			var db: float = angle_difference(heading + PI, _aim_h) if _aim_h != null else 0.0
			want_steer = clampf(-db * 1.6, -STEER_MAX, STEER_MAX)
			throttle = lever * 0.8
		else:
			throttle = 0.0
	elif driving and directional:
		# Grigor 12-20: "directional as well, same as the ship": push the stick the way she should go on screen; she
		# turns toward it and drives, easing off while the turn is big (a U-turn when he pulls straight back)
		var st: Vector2 = main._stick
		var mg := minf(st.length(), 1.0)
		if mg > 0.08:
			var cam: Camera3D = main.rig.camera
			var r := Vector3(cam.global_basis.x.x, 0, cam.global_basis.x.z).normalized()
			var u := Vector3(-cam.global_basis.z.x, 0, -cam.global_basis.z.z).normalized()
			var w3 := (r * st.x + u * st.y).normalized()
			var want_h := atan2(-w3.z, w3.x)
			var da := angle_difference(heading, want_h)
			# Grigor 12-20 21:32Z: push the opposite way to her nose and she backs up (tail first, wheels turned
			# the other way) instead of swinging round; once backing, she keeps backing until he pushes ahead again
			var start_back := absf(da) > 2.1 and speed < 3.0 and not no_reverse
			if _unstick_t > 0.0:
				# slice polish 12-21 (rover play-through): nosed into the Brask's hull or a rock she used to sit there
				# for good (every push forward was stopped again, and she cannot turn without rolling). Now she backs
				# off (or pulls off, if her tail hit) a few metres turning toward the stick, then drives on
				# two beats: 1.2 s off the thing turning one way, then 1.2 s the other way on the same lock, so she comes
				# round it instead of straight back into it
				_unstick_t -= delta
				var first := _unstick_t > 1.2
				var dirn := _unstick_dir if first else -_unstick_dir
				throttle = dirn * 0.6
				want_steer = _unstick_side * STEER_MAX * signf(dirn)
				backing = false
				_swing = 0.0
				_back_run = 0.0
			elif (backing and absf(da) > PI * 0.5 and not no_reverse) or start_back:
				if not backing:
					_back_run = 0.0
					_swing = 0.0
				backing = true
				_back_run += absf(speed) * delta
				var db := angle_difference(heading + PI, want_h)
				in_back_cone = back_cone_on and absf(db) < BACK_CONE
				if in_back_cone:
					# Grigor 12-31: "a cone within the rover joystick that if I stay within it, it goes straight back and
					# doesn't try to turn around": thumb inside the wedge behind her = wheels straight, back as far as he
					# holds it, no three-point turn
					_back_run = 0.0
					_swing = 0.0
					want_steer = 0.0
					throttle = -mg * 0.85
				elif _back_run > 8.0:
					# backing a short way is a nudge (Grigor 12-20: push against her nose and she backs up); held
					# on past 8 m he wants to go that way: she swings her nose round in reverse, a three-point turn
					if _swing == 0.0:
						_swing = signf(da) if absf(da) > 0.05 else 1.0
					want_steer = -_swing * STEER_MAX
					throttle = -mg * 0.7
				else:
					want_steer = clampf(-db * 1.6, -STEER_MAX, STEER_MAX)
					throttle = -mg * (0.3 + 0.7 * maxf(0.0, cos(db)))
			else:
				backing = false
				in_back_cone = false
				_swing = 0.0
				want_steer = clampf(da * 1.6, -STEER_MAX, STEER_MAX)
				throttle = mg * (0.3 + 0.7 * maxf(0.0, cos(da)))
				if back_cone_on and not no_reverse and absf(angle_difference(heading + PI, want_h)) < BACK_CONE:
					# thumb in the wedge while she still rolls forward: brake straight, then she backs (no U-turn)
					in_back_cone = true
					want_steer = 0.0
					throttle = -mg
				# Grigor 12-21: "sometimes it seems to be going too fast". Any push used to keep speeding her up to
				# 60 km/h; now how far he pushes is how fast she goes (a gentle curve: half way ~18 km/h, three
				# quarters ~36, full 60), and in Halden's streets she keeps to 30 km/h
				cruise = _top() * pow(mg, 1.7)
				if ValleyMap.OUTPOST.grow(12.0).has_point(Vector2(position.x, position.z)):
					cruise = minf(cruise, TOWN_V)
		else:
			backing = false
			in_back_cone = false
			_unstick_t = 0.0
	elif driving:
		var st: Vector2 = main._stick
		throttle = st.y
		want_steer = -st.x * STEER_MAX if absf(st.x) > 0.08 else 0.0
	elif back_to != null:
		# reversing out (Grigor 12-31, the rover out of the Brask): tail first down her ramp, steering the tail
		var bd: Vector2 = (back_to as Vector2) - Vector2(position.x, position.z)
		if bd.length() < 2.0:
			back_to = null
			speed = 0.0
		else:
			var aim_b := angle_difference(heading + PI, atan2(-bd.y, bd.x))
			want_steer = clampf(-aim_b * 1.5, -STEER_MAX, STEER_MAX)
			throttle = -0.5
			cruise = -1.0
			if speed < -2.2:
				speed = move_toward(speed, -2.2, BRAKE * delta)
	elif auto_to != null:
		var here := Vector2(position.x, position.z)
		_snag_t = maxf(0.0, _snag_t - delta)
		if on_road() and _road["way"].s >= _road["way"].length - 3.0 or not on_road() and not _legs.is_empty() and here.distance_to(_leg_to) < 9.0 and _at_lane(here):
			_next_leg()
		while _path.size() > 1 and here.distance_to(_path[0]) < 6.0:
			_path.pop_front()
			if long_trip and LC <= LC_FINE:
				_tries = 0                     # a leg done: a later snag gets his full set of tries again
		if _look_t <= delta:                   # (as often as he looks ahead)
			while _went_past(here):
				_path.pop_front()
		if long_trip and LC > LC_FINE and here.distance_to(_mend_at) > 60.0 and main.ground.kinds_at(here.x, here.y).r > WOOD:
			_mend_way(here)                    # in the trees on a long haul: pick the way through as they come into view
		var to: Vector2 = _path[0] if _path.size() > 0 else _leg_to
		var d := to - here
		if here.distance_to(auto_to) < 5.0 or here.distance_to(auto_to) < 9.0 and absf(speed) < 2.0 and _legs.is_empty() and minf(float(_pick[1]), float(_pick[2])) < 3.5:
			# (the last bit is tight: he stops there rather than work her in between the walls)
			auto_to = null
			long_trip = false
			_tries = 0
			_back_t = 0.0
			_say("Rook: Here we are.")
		elif not _moves.is_empty():
			# between walls with no room either way: small moves on full lock until there is (ShuffleOut)
			var m: Array = _moves[0]
			want_steer = m[1]
			throttle = 0.0
			if absf(steer - clampf(want_steer, -_lock(), _lock())) > 0.06:
				speed = 0.0
			else:
				var v := minf(1.6, sqrt(2.0 * ACC * 0.5 * maxf(m[2], 0.05)))
				speed = move_toward(speed, m[0] * v, ACC * 1.2 * delta)
				m[2] -= absf(speed) * delta
				if m[2] <= 0.0:
					speed = 0.0
					_moves.pop_front()
					if _moves.is_empty():
						_tries = 0
						_back_t = 0.0
						_look_t = 0.0
						if not on_road():
							_open_leg(here, _leg_to)
		elif on_road() and _back_t <= 0.0:
			cruise = _keep_road(here, delta)
			want_steer = _road_steer
			throttle = 0.8 if speed < cruise else 0.0
			if speed > cruise + 0.3:
				speed = move_toward(speed, cruise, BRAKE * 0.7 * delta)
		else:
			var fwd := Vector2(cos(heading), -sin(heading))
			var ang := fwd.angle_to(d.normalized())
			# Grigor NOTE 12-24 03:55Z: "pro and very good at avoiding obstacles and not hit them". He looks ahead
			# along a fan of headings across her full width, takes the clearest one nearest where he's going, steers
			# for it early and only drives as fast as he can stop in the clear road he sees.
			_look_t -= delta
			if _look_t <= 0.0:
				_look_t = 0.12
				_pick = _best_way(atan2(-d.y, d.x), d.length())
			var aim: float = angle_difference(heading, float(_pick[0]))
			var clear: float = minf(float(_pick[1]), float(_pick[2]))   # where she's going now and where he's turning to
			if _back_t > 0.0:
				# a three-point turn: reverse with the wheels the other way, so the nose swings round toward the way on
				_back_t -= delta
				throttle = -0.6
				cruise = -1.0
				want_steer = -_back_side * STEER_MAX
				if float(_pick[3]) < 1.5 or (absf(aim) < 0.35 and float(_pick[2]) > 6.0):
					_back_t = 0.0                # room behind used up, or she's pointing the right way: forward again
			elif absf(speed) < 2.5 and ((absf(aim) > 1.15 and float(_pick[2]) < 10.0) or float(_pick[2]) < 3.5) and float(_pick[3]) > 2.0:
				_back_t = 2.2                    # too tight to swing round going forward: back and fill
				if here.distance_to(_rock_at) > 12.0:
					_rock_at = here
					_rocks = 0
				_rocks += 1
				if _rocks % 4 == 0:              # rocking to and fro on one spot gets him nowhere: another way out, or another way
					_back_t = 0.0
					if _freed < 6 and _work_free(here):
						_freed += 1
					elif not _new_way(here):
						_give_up()
				_back_side = signf(aim) if absf(aim) > 0.05 else 1.0
				throttle = 0.0
				speed = move_toward(speed, 0.0, BRAKE * delta)
			else:
				want_steer = clampf(aim * 1.8, -STEER_MAX, STEER_MAX)
				var v_ok := sqrt(2.0 * maxf(BRAKE, 1.5) * 0.5 * maxf(clear - 4.5, 0.0))      # he can stop before it
				# tight turns slow: the sharper the turn ahead, the slower
				cruise = clampf(minf(v_ok, VMAX * lerpf(1.0, 0.3, clampf(absf(aim) / 1.2, 0.0, 1.0))), 2.0, VMAX * 0.9)
				if _let_by(here, delta):
					cruise = 0.0
					want_steer = 0.0
					speed = move_toward(speed, 0.0, BRAKE * 0.5 * delta)
				elif _legs.is_empty() or _path.size() > 1:
					cruise = minf(cruise, maxf(d.length() * 0.6, 3.0))
				throttle = 0.8 if speed < cruise else 0.0
				if speed > cruise + 0.5:
					speed = move_toward(speed, cruise, BRAKE * delta)
	if _parked_for_camp(delta) or _held(delta):
		throttle = 0.0
		cruise = -1.0
		want_steer = 0.0
		speed = move_toward(speed, 0.0, BRAKE * delta)
	steer = move_toward(steer, clampf(want_steer, -_lock(), _lock()), delta * 1.8)
	# throttle / brake
	# (nobody driving: Rook pulls up / handbrake. Thumb off: she slows to a stop, like the ship holding (slice polish 12-21: was BRAKE x0.6,
	# a 33 m coast from full speed, so she rolled on past the cave slot he let go at; now ~20 m))
	speed = steady.pull(speed, throttle, cruise, 0.7 if not driving and auto_to == null else 0.9 if driving and directional else -1.0, delta)
	_gas = throttle
	# ground: slope along the nose, water depth
	var fwd3 := Vector3(cos(heading), 0, -sin(heading))
	var hf_: float = main.ground.height_at(position.x + fwd3.x * 2.5, position.z + fwd3.z * 2.5)
	var hb: float = main.ground.height_at(position.x - fwd3.x * 2.5, position.z - fwd3.z * 2.5)
	var grade: float = (hf_ - hb) / 5.0 * signf(speed if absf(speed) > 0.1 else 1.0)
	speed = steady.slope(speed, grade, ride.grip if ride != null and ride.on else 1.0, delta)
	var k: Color = main.ground.kinds_at(position.x, position.z)
	var depth := k.g * 2.0
	var vmax := VMAX * (1.0 - 0.45 * k.r)                 # forest floor is slower
	if main.play != null and main.play.surface != null:
		vmax *= 1.0 - 0.55 * smoothstep(0.15, 0.9, main.play.surface.snow.depth(position))       # deep snow drags at her
	if main.play != null and main.play.lava != null:
		vmax *= main.play.lava.tyre_pace()                # tyres gone soft on lava
	if depth > 0.15 and ride == null:
		vmax = minf(vmax, 4.5)                            # fording
	speed = steady.hold(clampf(speed, -minf(VREV, _top()), vmax), delta)
	if speed > _top():
		speed = move_toward(speed, _top(), BRAKE * 0.4 * delta)      # just lowered: she eases down to it
	if driving and directional and not lever_mode and speed > 0.0:
		# how far the stick is pushed is how fast she goes (slice polish 12-21: a light push used to wind her up to
		# full speed in the end, so there was no creeping up to a door or the slot on a phone)
		var cap_v := _top() * clampf(minf(main._stick.length(), 1.0), 0.25, 1.0)
		if speed > cap_v:
			speed = move_toward(speed, cap_v, BRAKE * 0.6 * delta)
	# what's ahead: deep water, too steep, the parked ship or the wreck stop it
	var feel := FRONT
	if auto_to != null and absf(speed) < 2.0:      # a careful driver between walls: up to a hand's breadth of her nose and tail
		feel = (BODY_X.y if speed > 0.0 else -BODY_X.x) + (0.5 if _moves.is_empty() else 0.15)
	var ahead := position + fwd3 * signf(speed) * feel + fwd3 * speed * delta
	var ka: Color = main.ground.kinds_at(ahead.x, ahead.z)
	var steep: float = (main.ground.height_at(ahead.x, ahead.z) - main.ground.height_at(position.x, position.z)) / feel
	if absf(speed) > 0.01 and (_too_deep(ka) or steep > CLIMB_MAX or _hits(ahead)):
		if driving and directional and not lever_mode and _unstick_t <= 1.2:
			if _unstick_t <= 0.0:
				_unstick_dir = -signf(speed)
				# turn toward his stick; dead ahead, toward whichever side is open
				var sd := 0.0
				var st2: Vector2 = main._stick
				if st2.length() > 0.08:
					var cam: Camera3D = main.rig.camera
					var w3 := (Vector3(cam.global_basis.x.x, 0, cam.global_basis.x.z).normalized() * st2.x
							+ Vector3(-cam.global_basis.z.x, 0, -cam.global_basis.z.z).normalized() * st2.y)
					sd = angle_difference(heading, atan2(-w3.z, w3.x))
				if absf(sd) > 0.3 and absf(sd) < 2.8:
					_unstick_side = signf(sd)
				else:
					_unstick_side = 1.0 if _free(heading + 0.6) or not _free(heading - 0.6) else -1.0
			else:
				_unstick_side = -_unstick_side    # the pull-round hit too: next time the other way
			_unstick_t = 2.4
		elif driving and directional:
			_unstick_t = 0.0                  # boxed in both ways: stop, his stick picks again
		if auto_to != null and absf(speed) > 0.5:
			bumps += 1
		speed = 0.0
		if auto_to != null and _snag_t > 0.0:
			_back_t = 0.0                         # hit behind as well, straight after: a breath, then the next idea
		elif auto_to != null and _back_t <= 0.0:
			_snag_t = 0.7
			var sp := Vector2(position.x, position.z)
			if long_trip and LC > LC_FINE:
				if sp.distance_to(_snag_at) > 60.0:
					_tries = 0                 # legs are hundreds of metres out there: a new place is a new snag
				_snag_at = sp
				_mend_way(sp)
			if on_road():
				_off_and_on()
			if not _moves.is_empty():
				_moves = []
			_tries += 1                       # one try per snag (it used to count every frame she sat against it)
			if long_trip and _tries == 4:
				_path = _plan_long(Vector2(position.x, position.z), _leg_to)
				_back_t = 2.5
			elif _tries > 8 and _patience > 0 and _traffic() != null and _traffic().busy(sp, 16.0):
				_patience -= 1                 # hemmed in by a truck or two: they will sort themselves out
				_tries = 4
				_back_t = 2.5
			elif _tries % 3 == 2 and _freed < 6 and _work_free(sp):
				_freed += 1
			elif _tries > 8 and _new_way(sp):
				pass
			elif _tries > 8:
				_give_up()
			else:
				_back_t = 2.5
				if not long_trip and _tries % 3 == 0:
					var np := _plan(Vector2(position.x, position.z), _leg_to)
					if not np.is_empty():
						_path = np            # a fresh look at the way from where she's got to
	if ride == null:
		heading += steady.turn(speed, steer, WHEELBASE) * delta
		position += fwd3 * speed * delta
	else:
		# what pushes her off the bottom is what pushes her along: as hard as he asks, no harder than he wants to go
		var go := throttle
		if cruise >= 0.0 and throttle > 0.0:
			go = throttle * clampf((cruise - speed) * 1.5, 0.0, 1.0)
		ride.step(delta, speed, go, steer / maxf(_lock(), 0.01), steady.turn(speed, steer, WHEELBASE), [_body_y, _pitch, _roll, _vy])
		heading += ride.spin * delta
		if absf(ride.side) > 0.02 and _side_hits(signf(ride.side)):
			ride.move -= ride.move.project(Vector2(sin(heading), cos(heading)))
			ride.side = 0.0
		position += Vector3(ride.move.x, 0.0, ride.move.y) * delta
		speed = ride.ahead(heading) if ride.on else speed
	if camp and absf(speed) > 0.5:
		set_camp(false)
	_sync_luts(delta)
	_place(delta)
	_effects(delta, k, depth)
	_crew_step(delta)
	if aboard:
		main.captain.position = position
		main.rig.boost = 1.0 + 0.55 * absf(speed) / VMAX
	_dress(delta)
	_ping_step(delta)
	_ui(delta)


func _dress(delta: float) -> void:
	# mast + turret
	var up_ok := absf(speed) < 0.5
	_mast = move_toward(_mast, 1.0 if up_ok else 0.0, delta * 1.2)
	if sprite is BraskSprite:
		(sprite as BraskSprite).set_name = "parked" if _mast > 0.5 else "drive"
		# Grigor 12-21 NOTE "when I drive uphill with the 2D rover the front seems to dig into the ground": the
		# picture stands on a flat card through its middle, so rising land in front covered its nose. The camera is
		# orthographic: drawn 3 m nearer along the view it looks the same and the slope no longer cuts it.
		var cam: Camera3D = main.rig.camera if main and main.get("rig") else null
		if cam:
			sprite.global_position = global_position + cam.global_basis.z * 3.0
	if parts.has("scanner"):
		parts["scanner"].basis = Basis(Vector3(0, 0, 1), -lerpf(1.1, 0.0, _mast)) * _rest["scanner"]    # folds forward over the rack while moving
	if parts.has("turret") and seats[5] != "":
		_turret += delta * 0.35
		parts["turret"].basis = Basis(Vector3.UP, sin(_turret) * 1.2) * _rest["turret"]        # the gunner sweeps the ground ahead
	if parts.has("antenna"):
		parts["antenna"].basis = Basis(Vector3(0, 0, 1), sin(Time.get_ticks_msec() * 0.006) * 0.04 * (0.3 + absf(speed) / VMAX) - speed * 0.006) * _rest["antenna"]


func _place(delta: float) -> void:
	var b := Basis(Vector3.UP, heading)
	var hs := {}
	var lsum := 0.0
	var rsum := 0.0
	var fsum := 0.0
	var bsum := 0.0
	var all := 0.0
	for w in WHEELS:
		var o: Vector2 = WHEELS[w]
		var p := position + b * Vector3(o.x, 0, o.y)
		var h: float = main.rover_ground(p.x, p.z) - steady.dig          # (she stands in what her wheels have sunk into)
		hs[w] = h
		all += h
		if o.y < 0:
			lsum += h
		else:
			rsum += h
		if o.x > AXLE_F - 0.5:
			fsum += h
		elif o.x < AXLE_R + 0.5:
			bsum += h
	if ride != null and ride.on:
		# in water the sums of FloatBody carry her: on the bed, off it, or a bit of both
		var fb := ride.body
		_body_y = fb.y
		_vy = fb.vy
		_pitch = fb.pitch
		_roll = fb.roll
		for i in 6:
			hs[WHEELS.keys()[i]] = maxf(fb.bed[i], fb.y - 0.10)
		all = (_body_y * 6.0)
	var gy := all / 6.0
	var pitch := atan2(fsum / 2.0 - bsum / 2.0, AXLE_F - AXLE_R)
	var roll := atan2(rsum / 3.0 - lsum / 3.0, TRACK * 2.0)
	# body on springs: it lags the land a little, squats under throttle and leans out in turns
	if ride == null or not ride.on:
		steady.ride(delta, gy, pitch, roll, speed, steady.turn(speed, steer, WHEELBASE))
	position.y = _body_y
	model.basis = Basis.IDENTITY
	rotation = Vector3(0, heading, 0)
	model.rotate_object_local(Vector3(0, 0, 1), _pitch)
	model.rotate_object_local(Vector3(1, 0, 0), -_roll)
	# wheels: each follows its own patch of land (suspension), spins with the speed, the front pair steers
	_spin += (lerpf(7.0 * clampf(speed + 0.0, -1.0, 1.0), speed / WR, ride.grip) if ride != null and ride.on else speed / WR) * delta
	var inv := model.global_transform.affine_inverse()
	for w in WHEELS:
		if not parts.has(w):
			continue
		var o: Vector2 = WHEELS[w]
		var mi: MeshInstance3D = parts[w]
		var gp := global_transform * Vector3(o.x, 0, o.y)
		gp.y = hs[w] + WR
		var lp := inv * gp
		var off := clampf(lp.y - WR, -0.28, 0.28)
		_wz[w] = lerpf(_wz[w], off, 1.0 - exp(-delta * 18.0)) if delta > 0.0 else off
		mi.position = Vector3(o.x, WR + _wz[w], o.y)
		var st := steer if o.x > 0 else 0.0
		mi.basis = Basis(Vector3.UP, st) * Basis(Vector3(0, 0, 1), -_spin) * _rest[w]
	if _shadow != null:
		_shadow.faint = move_toward(_shadow.faint, 0.45 if ride != null and ride.on and ride.body.sunk > 0.2 else 1.0, delta * 1.5)
		_shadow.step(heading, BODY_H - (ride.body.sunk if ride != null else 0.0), _shadow_pts)


## the top of what she stands in or on: the water's, or her own ground
func stand_y() -> float:
	return ride.level() if ride != null and ride.on else position.y


## water she can't go through. One that floats can: him at the wheel always, Rook only where there is no dry way (_swim_ok)
var _swim_ok := false
var _saw_deep := false
func _too_deep(k: Color, share := 1.0) -> bool:
	if k.g * 2.0 <= WADE_MAX * share:
		return false
	_saw_deep = true
	return ride == null or not (driving or _swim_ok or ride.afloat())


## something stands against her flank on that side (-1 left, 1 right) as she drifts
func _side_hits(s: float) -> bool:
	var b := Basis(Vector3.UP, heading)
	for x in [BODY_X.x + 0.4, 0.0, BODY_X.y - 0.4]:
		if _hits(position + b * Vector3(x, 0.5, s * (BODY_HW + 0.25))):
			return true
	return false


const PERSON_R := 0.35                  # a person's half width (blocks(): people walk round the hull, not into it)


## the corners on the ground, and where the sun carries the roof's
func _shadow_pts(b: Basis, run: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for cx in [BODY_X.x, BODY_X.y]:
		for cz in [-BODY_HW, BODY_HW]:
			var w := b * Vector3(cx, 0.0, cz)
			var g := Vector2(position.x + w.x, position.z + w.z)
			pts.append(g)
			pts.append(g + run)
	return pts


func _effects(delta: float, k: Color, depth: float) -> void:
	var spd := absf(speed)
	var night: float = main.get("night") if main.get("night") != null else 0.0
	for l in _lamps:
		l.on = lights_on or night > 0.45 and (aboard or seats[0] != "")
	for m in _lamp_mats:
		m.set_shader_parameter("emission", 0.2 + 2.5 * night)
	var wet := depth > 0.08 or ride != null and ride.on and ride.body.deep > 0.08
	if wet:
		_wet = 1.0
		_mud = lerpf(_mud, clampf(k.r * 1.4, 0.0, 1.0), 0.05)
	else:
		_wet = maxf(0.0, _wet - delta / 90.0)
	for m in _tyre_mats:
		var base: Color = m.get_meta("base")
		var wc := Color(0.1, 0.09, 0.08).lerp(Color(0.24, 0.17, 0.1), _mud)
		m.set_shader_parameter("albedo", base.lerp(wc, 0.7 * _wet))
	for m in _mats:
		if m.get_shader_parameter("paint_zone") == 1.0:
			m.set_shader_parameter("grime", 0.2 + 0.35 * _wet * _mud)
	_camp_lamp.on = camp and camp_light and night > 0.3 or lights_on and absf(speed) < 0.5   # forced on: the mast work light too
	# in mud (V3Surface, the creek's banks): muddy tyres and sills
	var bt0 := Basis(Vector3.UP, heading)
	var rear := position + bt0 * Vector3(-RUT, 0, 0)
	var bog := 0.0
	if main.get("play") != null and main.play != null and main.play.on("surface"):
		bog = main.play.surface.mud_at(rear.x, rear.z)
	if bog > 0.35 and spd > 0.3:
		_mud = minf(1.0, _mud + delta * 0.5)
		_wet = minf(1.0, _wet + delta * 0.5)
	# what the tyres throw up takes the ground's way too, each side its own (12-30)
	var plate: bool = main.rover_zone() != ""      # on a ship's ramp or deck: bare plates, nothing to throw up or press into
	_spray.step(delta, 0.0 if plate else speed, wet, bog, _load, 0.0 if plate else _skid, _wet if _wet > 0.35 and _mud < 0.6 else 0.0)
	# tracks: two lines (left and right wheels) every 0.55 m
	_track_d += spd * delta
	var tm = main.get("trail")
	if tm != null:
		# V3 (Grigor 12-20 "I don't see tracks from the rover"): the tyres press into the ground's own trail map
		# (pixel/trail_map.gd: drawn by the ground, fading over 4 minutes) and the brush under her lies down and
		# stands back up over a minute or so; the old flat quads stay off
		_tracks.visible = false
		if plate:
			_track_d = 0.0
		elif main.opts.get("ruts", "1") != "0":
			_roll_tyres(tm, delta, wet, bog)
		elif _track_d > 0.18:
			_track_d = 0.0
			var bt := Basis(Vector3.UP, heading)
			for side in [-TRACK, TRACK]:
				for fwd in [-RUT, RUT]:
					var pw := position + bt * Vector3(fwd, 0, side)
					tm.track(Vector2(pw.x, pw.z), 0.42, 0.9 if not wet else 0.5)
			tm.trample(Vector2(position.x, position.z), TRACK + 1.9, 1.0)
	elif _track_d > 0.55 and not wet:
		_track_d = 0.0
		var b := Basis(Vector3.UP, heading)
		for side in [-TRACK, TRACK]:
			var p := position + b * Vector3(-RUT, 0, side)
			p.y = main.ground.height_at(p.x, p.z) + 0.03
			_lay_track(p, b)
			_track_wet[(_track_i - 1) % _tracks.multimesh.instance_count] = _wet
	# fade
	var mm := _tracks.multimesh
	var n := mm.visible_instance_count
	for i in n:
		_track_age[i] += delta
	if Engine.get_frames_drawn() % 15 == 0:
		for i in n:
			var a := clampf(1.0 - _track_age[i] / 120.0, 0.0, 1.0)
			var w := _track_wet[i] * clampf(1.0 - _track_age[i] / 40.0, 0.0, 1.0)
			mm.set_instance_color(i, Color(0.2, 0.14, 0.09).lerp(Color(0.09, 0.07, 0.05), w) * Color(1, 1, 1, 0.55 * a + 0.3 * w))


## the ground under a point, for the tyres: 1 = doesn't give (the pad's concrete, bare rock)
func hard_at(p: Vector3, k: Color) -> float:
	if maxf(absf(p.x), absf(p.z)) < 32.5:
		return 1.0
	return smoothstep(0.45, 0.8, k.b)


## each wheel's track (12-30, Grigor: "The rover is leaving the same tracks everywhere. Even on the pad. Tracks should be
## adapting to the terrain and surface"). The ground draws it by what it is; here the tyres pick up what they roll
## through (sand, mud, water: each side its own) and lose it again on the pad and on rock
var _water_at := Vector2.INF              # where her left rear wheel was last under water (the way rolled goes on counting)
func _roll_tyres(tm, delta: float, wet: bool, bog: float) -> void:
	var bt := Basis(Vector3.UP, heading)
	# rubber: a hard stop, or sliding round a corner
	var dv := absf(speed - _spd_was) / maxf(delta, 0.001)
	_spd_was = speed
	var slip := maxf((dv - 6.4) / 0.6, (absf(speed * speed * tan(steer) / WHEELBASE) - 5.0) / 4.0) if absf(speed) > 1.5 else 0.0
	_skid = move_toward(_skid, clampf(slip, 0.0, 1.0), delta * 6.0)
	if _wheel_at.size() < 4:
		_wheel_at = [Vector2.INF, Vector2.INF, Vector2.INF, Vector2.INF]
	var step: Vector3 = position + bt * Vector3(-RUT, 0, -TRACK)
	var s2 := Vector2(step.x, step.z)
	var gone := (_wheel_at[0] as Vector2).distance_to(s2) if _wheel_at[0] != Vector2.INF else _water_at.distance_to(s2) if _water_at != Vector2.INF else 99.0
	if _wheel_at[0] != Vector2.INF:
		_water_at = Vector2.INF
	if absf(speed) > 0.3 and tm.plants != null:    # bushes and long grass are shouldered aside, and swing back behind her
		var v := Vector2(cos(heading), -sin(heading)) * speed
		for fwd in [-1.3, 0.2, 1.7]:
			var pb := position + bt * Vector3(fwd, 0, 0)
			tm.plants.touch(Vector2(pb.x, pb.z), v, TRACK + 1.2, 1.25)
	if gone < 0.16:
		return
	if gone > 3.0:             # set down somewhere else
		for i in 4:
			_wheel_at[i] = Vector2.INF
	var i := 0
	for si in 2:
		var side: float = [-TRACK, TRACK][si]
		var rear := position + bt * Vector3(-RUT, 0, side)
		var k: Color = main.ground.kinds_at(rear.x, rear.z)
		var hard := hard_at(rear, k)
		if gone < 3.0:
			_load[si] = _pick_up(_load[si], gone, hard, k, wet or k.g > 0.02, bog)
		var l: Vector3 = _load[si]
		for fwd in [-RUT, RUT]:
			var pw := position + bt * Vector3(fwd, 0, side)
			var at := Vector2(pw.x, pw.z)
			var was: Vector2 = _wheel_at[i]
			if main.ground.kinds_at(pw.x, pw.z).g > 0.02:          # (01-02, Grigor: "the tire tracks don't make sense": water keeps none)
				_wheel_at[i] = Vector2.INF
				if i == 0:
					_water_at = at
				i += 1
				continue
			if was != Vector2.INF:
				tm.roll(was, at, _odo, lerpf(0.9, 1.0, _skid), l.x, l.y, l.z)
			_wheel_at[i] = at
			i += 1
	if gone < 3.0:
		_odo = fmod(_odo + gone, tm.LUG * 1000.0)
		tm.trample(Vector2(position.x, position.z), TRACK + 1.9, 1.0)


## what one side's tyres carry (x sand, y mud, z water) after d metres on this ground
func _pick_up(l: Vector3, d: float, hard: float, k: Color, wet: bool, bog: float) -> Vector3:
	if wet:
		return Vector3(0.0, move_toward(l.y, 0.0, d / 5.0), 1.0)
	if bog > 0.35:
		return Vector3(0.0, move_toward(l.y, 1.0, d / 4.0), l.z * exp(-d / 6.0))
	var soil := clampf(k.r * 1.6 - 0.3, 0.0, 1.0)      # forest floor: dark soil, a little of it
	var soft := 1.0 - hard
	var o := l
	o.z *= exp(-d / 12.0)
	o.x = lerpf(o.x, 1.0 - soil, soft * (1.0 - exp(-d / 5.0)))
	o.x *= exp(-d * hard / 13.0)
	o.y = lerpf(o.y, maxf(soil * 0.45, l.z * 0.35), soft * (1.0 - exp(-d / 22.0)))
	o.y *= exp(-d * hard / 16.0)
	return o


func _lay_track(p: Vector3, b: Basis) -> void:
	var mm := _tracks.multimesh
	var i := _track_i % mm.instance_count
	_track_i += 1
	mm.visible_instance_count = mini(_track_i, mm.instance_count)
	var nrm: Vector3 = main.ground.normal_at(p.x, p.z)
	var x := b.x.slide(nrm).normalized()
	var bb := Basis(x, nrm, x.cross(nrm).normalized() * -1.0)
	mm.set_instance_transform(i, Transform3D(bb, p))
	mm.set_instance_color(i, Color(0.2, 0.14, 0.09, 0.55))
	_track_age[i] = 0.0
	_track_wet[i] = 0.0


# ------------------------------------------------------------------ draws: one mesh per moving part
## Folds every surface of a part into one surface; each vertex names its material in UV2.x and paint.gdshader
## reads that material's values from a small LUT (same packing as brask.gd _merge_sync). The source
## ShaderMaterials stay the place to change values (lamps, wet tyres); _sync_luts copies them over.
func _merge_part(mi: MeshInstance3D) -> void:
	var n_s := mi.mesh.get_surface_count()
	if n_s < 2:
		return
	var st := SurfaceTool.new()
	var src := []
	for si in n_s:
		var arr := mi.mesh.surface_get_arrays(si)
		var n: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = arr[Mesh.ARRAY_VERTEX]
		out[Mesh.ARRAY_NORMAL] = arr[Mesh.ARRAY_NORMAL]
		out[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
		var uv := PackedVector2Array()
		uv.resize(n)
		out[Mesh.ARRAY_TEX_UV] = uv
		var uv2 := PackedVector2Array()
		uv2.resize(n)
		uv2.fill(Vector2(si, 0))
		out[Mesh.ARRAY_TEX_UV2] = uv2
		var one := ArrayMesh.new()
		one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
		st.append_from(one, 0, Transform3D.IDENTITY)
		src.append(mi.get_surface_override_material(si))
	var mesh := st.commit()
	var img := Image.create(src.size(), 3, false, Image.FORMAT_RGBA8)   # 8-bit: float pictures read black on some phones
	var lut := ImageTexture.create_from_image(img)
	var mat := ShaderMaterial.new()
	mat.shader = PAINT
	mat.set_shader_parameter("merged", 1.0)
	mat.set_shader_parameter("mat_lut", lut)
	for m in src:
		if m.get_shader_parameter("paint_zone") == 1.0:
			for u in ["grime", "wear", "rust"]:
				mat.set_shader_parameter(u, m.get_shader_parameter(u))
	mi.mesh = mesh
	mi.set_surface_override_material(0, mat)
	var e := {"lut": lut, "img": img, "src": src, "mat": mat}
	_merged.append(e)
	_sync_lut(e)


func _sync_lut(e: Dictionary) -> void:
	var img: Image = e["img"]
	var src: Array = e["src"]
	for i in src.size():
		var m: ShaderMaterial = src[i]
		var a: Color = m.get_shader_parameter("albedo")
		var ec = m.get_shader_parameter("emission_color")
		img.set_pixel(i, 0, Color(a.r, a.g, a.b, float(m.get_shader_parameter("paint_zone"))))
		var bs = m.get_shader_parameter("bake_src")
		img.set_pixel(i, 1, Color(float(m.get_shader_parameter("metal")), clampf(float(m.get_shader_parameter("emission")) / 8.0, 0.0, 1.0),
			(float(bs) if bs != null else 0.0) / 4.0, clampf(float(m.get_shader_parameter("grain")) * 10.0, 0.0, 1.0)))
		img.set_pixel(i, 2, ec if ec != null else Color.BLACK)
		if m.get_shader_parameter("paint_zone") == 1.0:
			e["mat"].set_shader_parameter("grime", m.get_shader_parameter("grime"))
	(e["lut"] as ImageTexture).update(img)


func _sync_luts(delta: float) -> void:
	_lut_t -= delta
	if _lut_t > 0.0:
		return
	_lut_t = 0.25
	for e in _merged:
		_sync_lut(e)


# ------------------------------------------------------------------ camp
func _v3_camp():
	var pl = main.get("play")
	return pl.get("camp") if pl != null and pl.on("camp") else null


var _camp_wait := false               ## told to set up camp while rolling: she stops first
var _park_t := -99.0


## the camp stands on her brakes: his thumb on the stick doesn't drag her out of it (BREAK CAMP lets her go)
func _parked_for_camp(delta: float) -> bool:
	if _camp_wait:
		if absf(speed) <= 0.3:
			set_camp(true)
		return true
	var vc = _v3_camp() if camp and driving and auto_to == null else null
	if vc == null or vc.kind != "rover":
		return false
	_park_t += delta
	if main._stick.length() > 0.3 and _park_t > 8.0:
		_park_t = 0.0
		_say("Rook: We're parked, Captain. Break camp first and she's yours.")
	return true


func set_camp(on: bool) -> void:
	if on == camp or on and _stay_dry():
		return
	var vc = _v3_camp()
	if vc != null:
		if not on:
			vc.strike([] if aboard and absf(speed) <= 0.5 else null)      # he's in his seat: they pack and climb back in
			camp = false
			return
		# (12-30, Grigor: "I want to be able to make the squad setup camp from the rover"): one order, from his seat or
		# beside her, on the move too: she pulls up, the squad gets out and does all of it, he can stay where he is
		auto_to = null
		long_trip = false
		if absf(speed) > 0.5:
			if not _camp_wait:
				_say("Rook: Pulling up. We'll camp here.")
			_camp_wait = true
			return
		_camp_wait = false
		if aboard and crew_aboard() == 0 and not crew.keys().any(func(n): return crew[n]["state"] != "in" and crew[n]["node"].global_position.distance_to(position) < 60.0):
			get_out()                      # nobody with him: he does it himself
		camp = true
		camp = vc.start_rover() and vc.phase != ""
		return
	if on:
		if absf(speed) > 0.5:
			return
		if aboard:
			get_out()
		dismount()
		auto_to = null
		camp = true
		# kneel spots round the rear, by the crate rack and the work light
		var spots := [Vector3(-4.4, 0, -1.6), Vector3(-4.8, 0, 0.9), Vector3(-2.6, 0, 2.6), Vector3(-0.4, 0, 2.8), Vector3(-2.4, 0, -2.9)]
		var i := 0
		for n in crew:
			var g := to_global(spots[i])
			g.y = main.ground.height_at(g.x, g.z)
			crew[n]["camp_at"] = g
			crew[n]["state"] = "camp"
			i += 1
		_say("Rook: We'll set up here. Mast up, light on.")
	else:
		camp = false
		for n in crew:
			if crew[n]["state"] == "camp":
				crew[n]["state"] = "out"
		_say("Breaking camp.")


func ping_range() -> float:
	return V3World.MAST_R if mast_raised() else V3World.ROVER_R


## a tall mast is up: her own (the Outrider's mast_up()) or the one the squad winds up on her for the camp
func mast_raised() -> bool:
	if has_method("mast_up") and call("mast_up"):
		return true
	if not camp:
		return false
	var vc = _v3_camp()
	return vc == null or vc.has("mast") and int(vc.things["mast"]["stage"]) >= 3


# ------------------------------------------------------------------ scanner
func scan() -> void:
	if _mast < 0.95 or _ping_t >= 0.0:
		return
	var w = _world()
	if w != null:
		var no: String = w.play.scan.spend("mast" if mast_raised() else "rover")
		if no != "":
			_say(no)
			return
		_ping_kind = w.play.scan.kind
		_ping_mat.set_shader_parameter("tint", w.play.scan.info()["col"])
	_ping_t = 0.0
	_ping_r = ping_range()
	_ping_mast = mast_raised()
	_ping.visible = true
	_say("Scanning…")


func _ping_step(delta: float) -> void:
	if _ping_t < 0.0:
		return
	_ping_t += delta
	var t := _ping_t / 4.0
	var r := lerpf(3.0, _ping_r, ease(t, 0.6))
	_ping.global_position = Vector3(position.x, position.y + 0.3, position.z)
	_ping.scale = Vector3(r, 1.0, r)
	_ping_mat.set_shader_parameter("radius", r)
	_ping_mat.set_shader_parameter("fade", 1.0 - t * t)
	if t >= 1.0:
		_ping_t = -1.0
		_ping.visible = false
		_report()


func _world():
	var m = get_parent()
	while m != null and m.get("play") == null:
		m = m.get_parent()
	var pl = m.play if m != null else null
	return pl.get("world") if pl != null else null


## what came back: V3Scan keeps the echoes, the crew says the nearest
func _report() -> void:
	var w = _world()
	if w == null:
		return
	var d: Dictionary = w.play.scan.ping("mast" if _ping_mast else "rover", Vector2(position.x, position.z), _ping_r, _ping_kind)
	if d["kind"] == "weather":
		_say("Kaia: " + String(d["text"]))
	elif int(d["n"]) == 0:
		_say("Kaia: Nothing but rock and dust out here.")
	elif String(d["text"]).begins_with("Same"):
		_say("Kaia: Same spot, same echo. Let's scan from somewhere else.")
	else:
		_say("Kaia: Ping shows " + "; ".join((d["lines"] as Array).slice(0, 3)) + ("." if int(d["n"]) <= 3 else ". %d more on your map." % (int(d["n"]) - 3)))


# ------------------------------------------------------------------ taps on the land (Rook's destination)
func _input(e: InputEvent) -> void:
	if not picking:
		return
	var pos = null
	if e is InputEventScreenTouch and e.pressed:
		pos = e.position
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		pos = e.position
	if pos == null:
		return
	var hit = _ground_hit(pos)
	if hit == null:
		return
	get_viewport().set_input_as_handled()
	picking = false
	drive_to(Vector2(hit.x, hit.z))


func _ground_hit(sp: Vector2):
	var cam: Camera3D = main.rig.camera
	var o := cam.project_ray_origin(sp)
	var d := cam.project_ray_normal(sp)
	var t := 0.0
	for i in 400:
		var p := o + d * t
		if p.y <= main.ground.height_at(p.x, p.z):
			return p
		t += 1.5
	return null


# ------------------------------------------------------------------ buttons (Tim: same dark glass + hairline as the valley's, left column)
func _make_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 6
	add_child(_hud)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	box.position = Vector2(12, -302)
	box.size = Vector2(120, 288)
	box.add_theme_constant_override("separation", 8)
	box.alignment = BoxContainer.ALIGNMENT_END
	_hud.add_child(box)
	for e in [["camp", "CAMP"], ["scan", "SCAN"], ["rook", "ROOK DRIVES"], ["wheel", "TAKE WHEEL"], ["squad", "MOUNT UP"], ["drive", "DRIVE"]]:
		var b := Button.new()
		b.text = e[1]
		b.custom_minimum_size = Vector2(120, 44)
		b.focus_mode = Control.FOCUS_NONE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.09, 0.1, 0.62)
		sb.border_color = Color(0.93, 0.89, 0.8, 0.55)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(4)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		var sp := sb.duplicate()
		sp.bg_color = Color(0.85, 0.55, 0.2, 0.75)
		b.add_theme_stylebox_override("pressed", sp)
		b.add_theme_font_size_override("font_size", 13)
		box.add_child(b)
		_btn[e[0]] = b
	_btn["drive"].add_theme_stylebox_override("normal", _btn["drive"].get_theme_stylebox("pressed"))
	_btn["drive"].pressed.connect(func(): get_out() if aboard else get_in(true))
	_btn["squad"].pressed.connect(func(): dismount() if crew_aboard() > 0 else mount_up())
	_btn["rook"].pressed.connect(rook_drives)
	_btn["wheel"].pressed.connect(take_wheel)
	_btn["scan"].pressed.connect(scan)
	_btn["camp"].pressed.connect(func(): set_camp(not camp))
	_hint = Label.new()
	_hint.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hint.position = Vector2(-180, 62)
	_hint.size = Vector2(360, 40)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_font_size_override("font_size", 13)
	_hint.add_theme_color_override("font_color", Color(1, 0.96, 0.88))
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	_hint.add_theme_constant_override("outline_size", 4)
	_hud.add_child(_hint)
	if main.opts.get("hud", "1") == "0":
		box.visible = false
	# the V3 interface (pixel/ui/v3_hud.gd) shows the rover's buttons by the right thumb and its words as bubbles
	if main.has_method("ui_actions"):
		box.visible = false
		box.process_mode = Node.PROCESS_MODE_DISABLED


func _say(t: String) -> void:
	if _quiet:
		return
	if main.get("hud") != null:
		# "Name: words" -> a bubble over that crew member (or the rover)
		var who: Node3D = self
		var name := ""
		var words := t
		var cut := t.find(": ")
		if cut > 0 and cut < 12:
			name = t.substr(0, cut)
			words = t.substr(cut + 2)
			if crew.has(name) and crew[name]["state"] != "in":
				who = crew[name]["node"]
		main.hud.say(who, name, words, 4.0)
		return
	_hint.text = t
	_say_t = 4.0


func _ui(delta: float) -> void:
	_say_t -= delta
	_hint.visible = _say_t > 0.0
	_ui_t -= delta
	if _ui_t > 0.0:
		return
	_ui_t = 0.15
	var near := near_captain()
	var crew_near := false
	for n in crew:
		if crew[n]["state"] in ["out", "camp", "order"] and crew[n]["node"].global_position.distance_to(position) < 30.0:
			crew_near = true
	_btn["drive"].visible = aboard or near
	_btn["drive"].text = "GET OUT" if aboard else "DRIVE"
	_btn["squad"].visible = aboard or near
	_btn["squad"].text = "DISMOUNT" if crew_aboard() > 0 else "MOUNT UP"
	_btn["squad"].disabled = crew_aboard() == 0 and not crew_near
	_btn["rook"].visible = aboard and crew.has("Rook") and crew["Rook"]["state"] == "in" and not picking
	_btn["rook"].text = "ROOK: GO TO…" if seats[0] == "Rook" else "ROOK DRIVES"
	_btn["wheel"].visible = aboard and not driving
	_btn["scan"].visible = (aboard or near) and (seats[1] != "" or camp)
	_btn["camp"].visible = aboard or near and absf(speed) < 0.5
	_btn["camp"].text = "BREAK CAMP" if camp else "CAMP"
	_btn["scan"].disabled = _mast < 0.95
	if main._btn.has("fly"):
		if aboard:
			main._btn["fly"].disabled = true


## the captain can't walk through the parked rover (its footprint, a little smaller than the body)
func blocks(p: Vector3) -> bool:
	if _checking:
		return false
	# Grigor 12-24 NOTE: "The rover should be a solid object ... no one can go through it and has to walk around it".
	# People are tested as points, so the box was the bare hull and half of a body still went into it: the hull now,
	# plus a person's half width all round
	var l := global_transform.affine_inverse() * p
	return l.x > BODY_X.x - PERSON_R and l.x < BODY_X.y + PERSON_R and absf(l.z) < BODY_HW + PERSON_R and p.y < position.y + 2.5


func _hits(p: Vector3) -> bool:
	_checking = true
	var h: bool = main._solid(p)
	_checking = false
	return h


## Rook's eyes: how far along heading h she rolls before any part of her (nose and both front corners, with a hand's
## breadth to spare) meets something solid, deep water or a slope too steep
var _look_t := 0.0
var _pick := [0.0, 99.0, 99.0, 99.0]   # heading picked, clear along it, clear dead ahead, clear behind
var _back_side := 1.0
func _clear(h: float, reach: float, from := 3.0) -> float:
	var f := Vector3(cos(h), 0, -sin(h))
	var sd := Vector3(-f.z, 0, f.x)
	var y0: float = main.ground.height_at(position.x, position.z)
	var dd := from
	while dd <= reach:
		for o in [0.0, NOSE_W, -NOSE_W]:
			var p: Vector3 = position + f * dd + sd * o
			var k: Color = main.ground.kinds_at(p.x, p.z)
			if _too_deep(k) or _hits(Vector3(p.x, main.ground.height_at(p.x, p.z) + 0.5, p.z)) \
					or (main.ground.height_at(p.x, p.z) - y0) / dd > CLIMB_MAX:
				return dd - from
		dd += 1.5 if dd < 7.5 else 2.5                # close by nothing thin may slip between two looks
	return reach


## the heading to take: as clear as can be, as near the wanted way as can be, not too far from where she points
func _best_way(want: float, togo: float) -> Array:
	var reach := clampf(absf(speed) * 2.2 + 10.0, 12.0, 30.0)
	var best := [want, 0.0]
	var top := -INF
	for o in [0.0, 0.22, -0.22, 0.45, -0.45, 0.7, -0.7, 1.0, -1.0, 1.35, -1.35]:
		var h: float = want + o
		var c := _clear(h, reach)
		var full := minf(reach, togo + 2.0)
		var score: float = minf(c, full) / full * 2.0 - absf(o) * 0.55 - absf(angle_difference(heading, h)) * 0.25
		if c >= full:
			score += 0.6
		if score > top:
			top = score
			best = [h, c]
	best.append(_clear(heading, reach))
	best.append(_clear(heading + PI, 8.0, 3.6))
	return best


## has she gone past the next point of the way without touching it? Setting off with the goal behind her she swings
## round in a wide arc and comes back to the line further on: she must not circle for a point that is behind her by then
## (12-29: she went round and round on the pad and ran out of time). True only when the point after it is in the open.
func _went_past(here: Vector2) -> bool:
	if _path.size() < 2:
		return false
	var a: Vector2 = _path[0]
	var b: Vector2 = _path[1]
	if (here - a).dot(b - a) <= 0.0 or here.distance_to(a) > 20.0:
		return false
	var n := int(ceil(minf(here.distance_to(b), 40.0) / 3.0))
	for i in range(1, n + 1):
		if not _passable(here.lerp(b, float(i) / n)):
			return false
	return true


## is the way along this heading clear for the next ~15 m (for Rook)
func _free(h: float) -> bool:
	var f := Vector3(cos(h), 0, -sin(h))
	var y0: float = main.ground.height_at(position.x, position.z)
	for dd in [6.0, 10.0, 15.0]:
		var p: Vector3 = position + f * dd
		var k: Color = main.ground.kinds_at(p.x, p.z)
		if _too_deep(k) or _hits(p) or (main.ground.height_at(p.x, p.z) - y0) / dd > CLIMB_MAX:
			return false
	return true


const FAR_TRIP := 26000.0          # m: from corner to corner of the land round Halden; further than this he won't drive

## Rook plans a way there on a 4 m grid (A*) round anything he can't drive through, then follows it. Further off he takes
## the roads as far as they help (Grigor 12-31: "I want him to prioritize using roads")
func drive_to(goal: Vector2, stuck := Vector2.INF) -> void:
	auto_to = goal
	_tries = 0
	_back_t = 0.0
	_legs = []
	_road = {}
	_moves = []
	_freed = 0
	_again = 0
	_rocks = 0
	_snag_t = 0.0
	_shun = [] if stuck == Vector2.INF else _shun + [stuck]
	var here := Vector2(position.x, position.z)
	# (12-31, the whole planet: a marker can be hundreds of km off now; planning that froze the game for 40 s)
	if here.distance_to(goal) > FAR_TRIP:
		auto_to = null
		long_trip = false
		_path = []
		_say("Rook: That's too far on wheels, captain. Best we fly.")
		return
	_by_road_trip = true
	_let_t = 0.0
	_patience = 3
	if here.distance_to(goal) > ROAD_TRIP and _by_road(here, goal):
		_say(road_words())
		return
	_by_road_trip = false
	_legs = []
	_open_leg(here, goal)
	if _path.is_empty():
		auto_to = null
		long_trip = false
		_say("Rook: No way through to there.")
	elif _swim_ok:
		_say("Rook: No dry way. She floats, we'll swim it.")
	elif long_trip:
		_say("Rook: Long haul. I'll keep to open ground.")
	else:
		_say("Rook: On our way.")


func _open_leg(here: Vector2, goal: Vector2) -> void:
	_road = {}
	_leg_to = goal
	long_trip = here.distance_to(goal) > LONG_TRIP
	# a dry way first; over the water only where there is none
	_swim_ok = false
	_saw_deep = false
	_path = _plan_long(here, goal) if long_trip else _plan(here, goal)
	if _path.is_empty() and _saw_deep and ride != null:
		_swim_ok = true
		_path = _plan_long(here, goal) if long_trip else _plan(here, goal)
	if _by_road_trip and not long_trip:
		_path = _pulled(here, _path)


## the grid's small steps out of it: straight on wherever nothing stands between, so he doesn't creep from cell to cell
func _pulled(from: Vector2, p: Array) -> Array:
	var out := []
	var i := 0
	while i < p.size():
		var j := mini(i + 9, p.size() - 1)
		while j > i:
			var n := int(ceil(from.distance_to(p[j]) / 3.0))
			var free := true
			for k in range(1, n):
				if not _passable(from.lerp(p[j], float(k) / n)):
					free = false
					break
			if free:
				break
			j -= 1
		out.append(p[j])
		from = p[j]
		i = j + 1
	return out


# ------------------------------------------------------------------ by road (RoadWay finds it, Traffic knows who else is there)
const ROAD_TRIP := 160.0              # m: nearer than this he just drives there
const ROAD_LANE := 0.9                # m right of the road's middle: her wheels fill it, so she only moves over for others
const ROAD_OVER := 1.9                # and by how much
var _legs: Array = []                 # what comes after this stretch: a Vector2 = over open ground to there, a Dictionary = a road (Traffic.guest)
var _by_road_trip := false
var _leg_to := Vector2.ZERO           # where this stretch over open ground ends
var _moves: Array = []                # small moves left to get out of a tight spot: [1 ahead | -1 back, steer, m]
var _shun: Array = []                 # where getting onto the road did not work on this trip
var _again := 0                       # and how often he has worked the whole way out again
var _rock_at := Vector2.INF           # where he last had to back and fill, and how often there
var _rocks := 0
var _snag_t := 0.0                    # s until another bump counts as a new one
var _quiet := false
var _freed := 0                       # and how often he has worked her free on this trip
var _road := {}                       # the road she is on now
var _road_steer := 0.0
var _road_free := [999.0, 99.0]
var _road_lat := 0.0
var _let_t := 0.0                     # s she has let others by before coming onto the road
var _patience := 0                    # times he may still wait for the others to clear off before he gives up


func on_road() -> bool:
	return auto_to != null and not _road.is_empty()


## on the road or on the way to it
func by_road() -> bool:
	return auto_to != null and (not _road.is_empty() or not _legs.is_empty())


func road_words() -> String:
	return "Rook: I'll take the road from here." if on_road() else "Rook: I'll get us to the road and follow it."


func _traffic() -> Traffic:
	return main.land.traffic if main.get("land") != null else null


func _by_road(here: Vector2, goal: Vector2) -> bool:
	if _traffic() == null:
		return false
	var shun := _shun.duplicate()
	for n in 3:
		var line := _traffic().way(here, goal, shun)
		if line.is_empty():
			return false
		var r := _traffic().guest(line, ROAD_LANE, Vector2(BODY_X.y, NOSE_W), TOWN_V)
		var way: FollowRoad = r["way"]
		way.cruise = VMAX * 0.9
		way.grip = 2.6
		# getting off again has to work before he sets out, and no worse than it looked
		if _bad_end(way.line[-1], goal):
			shun.append(line[-1])
			_legs = []
			continue
		way.s = way.nearest(here)
		if way.at().distance_to(here) < 7.0:            # she stands on it already
			_legs = [goal]
			_take_road(r)
			return true
		way.s = 0.0
		_legs = [r, goal]
		var best := INF                                  # on where it takes her least, so she needn't turn round on it
		var way_on := []
		var on := way.at(0.0)
		for m in [2.0, 14.0, 32.0, 55.0]:
			if m > 2.0 and (m > way.length * 0.4 or here.distance_to(way.at(m)) > LONG_TRIP):
				break
			_open_leg(here, way.at(m))
			var cost: float = _over(here, _path) - m
			if not _path.is_empty():                     # and not square across it: a street has no room for that turn
				var came: Vector2 = here
				for q in _path:
					if q.distance_to(way.at(m)) > 6.0:
						came = q
				var h := way.heading_at(m)
				cost += 14.0 * absf(Vector2(cos(h), -sin(h)).angle_to(way.at(m) - came))
			if not _path.is_empty() and cost < best - 14.0:
				best = cost
				way_on = _path
				on = way.at(m)
				way.s = m
			if best < here.distance_to(goal) * 0.25 or _over(here, _path) < here.distance_to(way.at(m)) * 1.35 and best < INF:
				break                                    # good enough: each look costs a moment
		_path = way_on
		_leg_to = on
		if _path.is_empty() or _over(here, _path) > here.distance_to(on) * 2.0 + 60.0:
			shun.append(line[0])
			continue
		return true
	_legs = []
	return false


func _bad_end(from: Vector2, goal: Vector2) -> bool:
	var d := from.distance_to(goal)
	if d < 12.0:
		return false
	var p := _plan_long(from, goal) if d > LONG_TRIP else _plan(from, goal)
	return p.is_empty() or _over(from, p) > d * 2.0 + 60.0


func _over(from: Vector2, p: Array) -> float:
	var out := 0.0
	for q in p:
		out += from.distance_to(q)
		from = q
	return out


func _take_road(r: Dictionary) -> void:
	_road = r
	_path = []
	long_trip = false
	_tries = 0
	_look_t = 0.0
	var here := Vector2(position.x, position.z)
	if _road["way"].at().distance_to(here) > 12.0:
		_road["way"].s = _road["way"].nearest(here)
	_road["way"].track(here)
	_road_lat = _road["way"].side


func _next_leg() -> void:
	var here := Vector2(position.x, position.z)
	var l = _legs.pop_front()
	_road = {}
	if l == null:                              # (the goal lies on the road)
		_open_leg(here, auto_to)
	elif l is Dictionary:
		_take_road(l)
	else:
		_open_leg(here, l)
		if _path.is_empty():
			_path = [l]


## near enough to the lane to go along it (from further off the side of the street still has things standing on it)
func _at_lane(here: Vector2) -> bool:
	if not _legs[0] is Dictionary or here.distance_to(_leg_to) < 4.0:
		return true
	var way: FollowRoad = _legs[0]["way"]
	var h := way.heading_at(way.s)
	return absf((here - _leg_to).dot(Vector2(sin(h), cos(h)))) < 3.0


## about to come onto the road: whoever is driving there goes first
func _let_by(here: Vector2, delta: float) -> bool:
	if _legs.is_empty() or not _legs[0] is Dictionary or _traffic() == null:
		_let_t = 0.0
		return false
	var d := here.distance_to(_leg_to)
	if d < 11.0 or d > 24.0 or _let_t > 12.0 or not _traffic().busy(_leg_to, 34.0):
		return false
	_let_t += delta
	return true


## nothing to put a wheel or a corner on: solid, deep, or far above where she stands
func _bad_spot(p: Vector2, here: Vector2) -> bool:
	var y: float = main.ground.height_at(p.x, p.y)
	return _too_deep(main.ground.kinds_at(p.x, p.y)) or (y - position.y) / maxf(p.distance_to(here), 3.0) > CLIMB_MAX or _hits(Vector3(p.x, y + 0.5, p.y))


func _give_up() -> void:
	auto_to = null
	_tries = 0
	_back_t = 0.0
	_say("Rook: Can't get through there.")


## stuck for good on this way: work out the whole trip again from where she stands (a few times, then he says so)
func _new_way(here: Vector2) -> bool:
	if _again >= 3 or auto_to == null:
		return false
	var left := _again + 1
	var freed := _freed
	var goal: Vector2 = auto_to
	if here.distance_to(goal) < 15.0:               # as good as there
		_leg_to = here
		auto_to = here
		return true
	_quiet = true
	drive_to(goal, here)
	_quiet = false
	_again = left
	_freed = freed
	return auto_to != null


## small moves to get out from between things, if there are any that help
func _work_free(here: Vector2) -> bool:
	_moves = ShuffleOut.plan(here, heading, BODY_X, NOSE_W, WHEELBASE, _lock(),
			func(p: Vector2): return _bad_spot(p, here), _path[0] if not _path.is_empty() else _leg_to)
	return not _moves.is_empty()


## something on the road she can't get past: round it over open ground and back on
func _off_and_on() -> void:
	var r := _road
	var way: FollowRoad = r["way"]
	way.aim = 0.0
	way.held = 0.0
	var was := way.s
	for m in [45.0, 70.0, 100.0]:
		if was + m > way.length - 5.0:
			break
		var p := way.at(was + m)
		if _passable(p):
			_open_leg(Vector2(position.x, position.z), p)
			if not _path.is_empty():
				way.s = was + m
				_legs.push_front(r)
				return
	_next_leg()


## s he waits behind somebody before he looks for a way round through the yards. Most clear up by themselves: a truck stands at
## its stop while another comes the other way, and then there is room to pass (it was 9 s, and he got lost between Halden's houses)
const PATIENCE := 45.0
var _jam := 0.0                  # s without getting on
var _yield_t := 0.0              # > 0: he backs off a little on the road


## one step along the road: how fast, and the wheels (_road_steer)
func _keep_road(here: Vector2, delta: float) -> float:
	var way: FollowRoad = _road["way"]
	way.track(here)
	way.speed = speed
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.12
		_road_free = _traffic().drive_on(_road, ROAD_OVER) if _traffic() != null else [999.0, 99.0]
		_leg_to = way.at(way.s + 15.0)
		var m := clampf(absf(speed) * 0.9 + 5.0, 7.0, 18.0)
		var t := way.ahead(m, _road_lat) - here
		var h := atan2(-t.y, t.x)
		var c := _clear(h, m)
		_pick = [h, 99.0, 99.0, 99.0]
		if c < m - 2.6 and float(_road_free[0]) > m + 6.0:      # not one of the others: something stands on the road
			_pick = _best_way(h, m)
	way.held = way.held + delta if absf(speed) < 0.3 and float(_road_free[0]) < 6.0 else 0.0
	_jam = 0.0 if speed > 3.0 else _jam + delta if float(_road_free[0]) < 6.0 else _jam
	if _jam > PATIENCE:
		_jam = 0.0
		_off_and_on()
		return 0.0
	# held up for a while: a few metres back, straight along the road, so there is room to steer round or to let the other by
	if way.held > 11.0 and _yield_t < -6.0 and _clear(heading + PI, 8.0, 3.6) > 3.0 and _traffic().back_free(_road):
		_yield_t = 3.0
		way.aim = 0.0
	_yield_t -= delta
	if _yield_t > 0.0:
		_road_steer = -clampf(angle_difference(heading, way.heading()) * 1.8, -STEER_MAX, STEER_MAX)
		_road_lat = way.off()
		if _clear(heading + PI, 8.0, 3.6) > 2.0 and _traffic().back_free(_road):
			return -1.6
		_yield_t = 0.0
	_road_lat = move_toward(_road_lat, way.off(), delta * 1.7)
	var to := way.ahead(clampf(absf(speed) * 0.9 + 5.0, 7.0, 18.0), _road_lat) - here
	var want := atan2(-to.y, to.x)
	var most := float(_road_free[1])
	if float(_pick[2]) < 90.0:
		want = float(_pick[0])
		most = minf(most, maxf(2.0, sqrt(BRAKE * maxf(minf(float(_pick[1]), float(_pick[2])) - 4.5, 0.0))))
	var turn := angle_difference(heading, want)
	if absf(turn) > 1.25 and absf(speed) < 2.5 and _clear(heading, 9.0) < 7.0 and _clear(heading + PI, 8.0, 3.6) > 2.0:
		_back_t = 2.2                          # facing the wrong way with no room to swing round: back and fill
		_back_side = signf(turn)
		return 0.0
	_road_steer = clampf(turn * 1.8, -STEER_MAX, STEER_MAX)
	most = minf(most, VMAX * lerpf(1.0, 0.25, clampf(absf(turn) / 1.2, 0.0, 1.0)))
	return way.wish(maxf(0.0, float(_road_free[0]) - 1.0), most)


## a long trip (Grigor 12-22: "Rook drives to the spot I mark on the map, for the long voyages, on good paths, not
## tight ones"): a coarse A* over the valley on a 12 m grid. A cell is shut by deep water, a slope over 70% of what
## she climbs, or anything solid in it; cells next to shut ones cost three times as much, so he keeps to open ground
## and wide gaps. The way is then pulled straight where the line between two points stays on open cells.
const LONG_TRIP := 250.0
const LC_FINE := 12.0
const WOOD := 0.45                       # forest thicker than this has trees standing in it
var LC := LC_FINE                        # the grid's step now: coarser on a trip right across the wide land (Grow the map)
var long_trip := false

var _mend_at := Vector2(INF, INF)
var _snag_at := Vector2(INF, INF)

## a long haul's way is planned on a coarse grid, from the land alone (trees and rocks kilometres off aren't standing
## yet): the next stretch of it, about 90 m, planned again on the fine 4 m grid round what stands there
func _mend_way(here: Vector2) -> void:
	_mend_at = here
	var left := 90.0
	var from := here
	var i := 0
	var t := here
	while i < _path.size():
		var leg := from.distance_to(_path[i])
		if leg >= left:
			t = from.lerp(_path[i], left / leg)
			break
		left -= leg
		from = _path[i]
		t = from
		i += 1
	for k in 6:                                   # somewhere she can stand
		if i >= _path.size() or _passable(t):
			break
		t = t.move_toward(_path[i], 7.0)
	if here.distance_to(t) < 8.0:
		return
	var fine := _plan(here, t)
	if not fine.is_empty():
		_path = fine + _path.slice(i)


func _plan_long(a: Vector2, b: Vector2) -> Array:
	LC = clampf(a.distance_to(b) / 100.0, LC_FINE, 90.0)
	var keen := 1.0 if LC <= LC_FINE else 1.7              # on a long haul any good way will do, found fast
	var room := maxf(200.0, a.distance_to(b) * 0.25)      # how far out of the way he may look for a way round
	var lo := Vector2(maxf(minf(a.x, b.x) - room, main.land.rect.position.x), maxf(minf(a.y, b.y) - room, main.land.rect.position.y))
	var hi := Vector2(minf(maxf(a.x, b.x) + room, main.land.rect.end.x), minf(maxf(a.y, b.y) + room, main.land.rect.end.y))
	var nx := int((hi.x - lo.x) / LC) + 1
	var nz := int((hi.y - lo.y) / LC) + 1
	var shut := PackedByteArray()
	shut.resize(nx * nz)
	shut.fill(2)                                  # 2 = not looked at yet, 1 = shut, 0 = open
	var hts := PackedFloat32Array()
	hts.resize(nx * nz)
	var at := func(i: int) -> Vector2: return lo + Vector2(i % nx + 0.5, i / nx + 0.5) * LC
	var cell := func(p: Vector2) -> int: return clampi(int((p.y - lo.y) / LC), 0, nz - 1) * nx + clampi(int((p.x - lo.x) / LC), 0, nx - 1)
	var is_shut := func(i: int) -> bool:
		if shut[i] == 2:
			var c: Vector2 = at.call(i)
			var bad := false
			var h0: float = main.ground.height_at(c.x, c.y)
			hts[i] = h0
			for o in [Vector2.ZERO, Vector2(4.5, 0), Vector2(-4.5, 0), Vector2(0, 4.5), Vector2(0, -4.5)]:
				var q: Vector2 = c + o
				var k: Color = main.ground.kinds_at(q.x, q.y)
				var hq: float = main.ground.height_at(q.x, q.y)
				if _too_deep(k, 0.8) or absf(hq - h0) / 4.5 > CLIMB_MAX * 0.7 or _hits(Vector3(q.x, hq + 0.5, q.y)):
					bad = true
					break
			shut[i] = 1 if bad else 0
		return shut[i] == 1
	var s: int = cell.call(a)
	var g: int = cell.call(b)
	var cost := {s: 0.0}
	var came := {}
	var heap := [[0.0, s]]                          # a binary heap of [f, cell]
	var done := {}
	var steps := 0
	while not heap.is_empty() and steps < 40000:
		steps += 1
		var top: Array = _heap_pop(heap)
		var c: int = top[1]
		if done.has(c):
			continue
		done[c] = true
		if c == g:
			var out := [b]
			while came.has(c):
				c = came[c]
				out.push_front(at.call(c))
			out.pop_front()
			return _smooth(out, a, is_shut, cell)
		var cx := c % nx
		var cz := c / nx
		var hc: float = hts[c] if shut[c] != 2 else main.ground.height_at(at.call(c).x, at.call(c).y)
		for dz in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				if dx == 0 and dz == 0:
					continue
				var mx: int = cx + dx
				var mz: int = cz + dz
				if mx < 0 or mz < 0 or mx >= nx or mz >= nz:
					continue
				var n: int = mz * nx + mx
				if done.has(n) or (n != g and is_shut.call(n)):
					continue
				var step := 1.414 if dx != 0 and dz != 0 else 1.0
				if absf(hts[n] - hc) / (LC * step) > CLIMB_MAX * 0.7:
					continue
				# tight ground: a shut cell beside this one
				var tight := 0.0
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var ox: int = mx + o.x
					var oz: int = mz + o.y
					if ox >= 0 and oz >= 0 and ox < nx and oz < nz and is_shut.call(oz * nx + ox):
						tight = 2.0
						break
				if LC > LC_FINE and main.ground.kinds_at(at.call(n).x, at.call(n).y).r > WOOD:
					tight += 5.0                  # round a forest rather than through it, where that isn't far
				var nc: float = cost[c] + step * (1.0 + tight)
				if not cost.has(n) or nc < cost[n]:
					cost[n] = nc
					came[n] = c
					var gx := g % nx - mx
					var gz := g / nx - mz
					_heap_push(heap, [nc + keen * sqrt(float(gx * gx + gz * gz)), n])
	return []


## drop the points that a straight drive between their neighbours makes needless (only over open cells)
func _smooth(pts: Array, from: Vector2, is_shut: Callable, cell: Callable) -> Array:
	var out := []
	var cur := from
	var i := 0
	while i < pts.size():
		var j := pts.size() - 1
		while j > i:
			if _clear_line(cur, pts[j], is_shut, cell):
				break
			j -= 1
		out.append(pts[j])
		cur = pts[j]
		i = j + 1
	return out


func _clear_line(a: Vector2, b: Vector2, is_shut: Callable, cell: Callable) -> bool:
	var n := int(a.distance_to(b) / (LC * 0.5)) + 1
	for k in range(1, n + 1):
		var p := a.lerp(b, float(k) / n)
		var c: int = cell.call(p)
		if is_shut.call(c):
			return false
		if LC > LC_FINE and main.ground.kinds_at(p.x, p.y).r > WOOD:
			return false                      # the way round a forest isn't straightened back through it
		for o in [Vector2(LC, 0), Vector2(-LC, 0), Vector2(0, LC), Vector2(0, -LC)]:
			if is_shut.call(cell.call(p + o)):
				return false              # keeps the wide berth along the straightened line too
	return true


func _heap_push(h: Array, e: Array) -> void:
	h.append(e)
	var i := h.size() - 1
	while i > 0:
		var p := (i - 1) / 2
		if h[p][0] <= h[i][0]:
			break
		var t = h[p]
		h[p] = h[i]
		h[i] = t
		i = p


func _heap_pop(h: Array) -> Array:
	var top: Array = h[0]
	var last: Array = h.pop_back()
	if h.is_empty():
		return top
	h[0] = last
	var i := 0
	while true:
		var l := i * 2 + 1
		var r := l + 1
		var m := i
		if l < h.size() and h[l][0] < h[m][0]:
			m = l
		if r < h.size() and h[r][0] < h[m][0]:
			m = r
		if m == i:
			break
		var t = h[m]
		h[m] = h[i]
		h[i] = t
		i = m
	return top


func _passable(p: Vector2) -> bool:
	for o in [Vector2.ZERO, Vector2(2.5, 0), Vector2(-2.5, 0), Vector2(0, 2.5), Vector2(0, -2.5)]:
		var q: Vector2 = p + o
		var k: Color = main.ground.kinds_at(q.x, q.y)
		if _too_deep(k) or _hits(Vector3(q.x, main.ground.height_at(q.x, q.y) + 0.5, q.y)):
			return false
	return true


func _plan(a: Vector2, b: Vector2) -> Array:
	for steep in [0.75, 1.0]:                         # up what she climbs with ease; the steepest only where nothing else goes
		for middle in [true, false]:
			var p := _plan_on(a, b, middle, steep)
			if not p.is_empty():
				return p
	return []


## middle: with a row of cells down the middle of where he is going (a street is only two wide), else lined up as it falls
func _plan_on(a: Vector2, b: Vector2, middle: bool, steep := 1.0) -> Array:
	const C := 4.0
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(80, 80)
	var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(80, 80)
	if middle:
		lo = b - (((b - lo) / C).ceil() + Vector2(0.5, 0.5)) * C
	var nx := int((hi.x - lo.x) / C) + 1
	var nz := int((hi.y - lo.y) / C) + 1
	if nx * nz > 40000:
		return [b]
	var cell := func(p: Vector2) -> Vector2i: return Vector2i(clampi(int((p.x - lo.x) / C), 0, nx - 1), clampi(int((p.y - lo.y) / C), 0, nz - 1))
	var at := func(c: Vector2i) -> Vector2: return lo + Vector2(c.x + 0.5, c.y + 0.5) * C
	var s: Vector2i = cell.call(a)
	var g: Vector2i = cell.call(b)
	var ok := {}
	var cost := {s: 0.0}
	var came := {}
	var open := [s]
	var steps := 0
	while open.size() > 0 and steps < 12000:
		steps += 1
		var bi := 0
		var bf := INF
		for i in open.size():
			var f: float = cost[open[i]] + Vector2(open[i] - g).length()
			if f < bf:
				bf = f
				bi = i
		var c: Vector2i = open[bi]
		open.remove_at(bi)
		if c == g:
			var out := [b]
			while came.has(c):
				c = came[c]
				out.push_front(at.call(c))
			out.pop_front()                 # the cell we stand in
			return out
		var hc: float = main.ground.height_at(at.call(c).x, at.call(c).y)
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				if dx == 0 and dz == 0:
					continue
				var n := c + Vector2i(dx, dz)
				if n.x < 0 or n.y < 0 or n.x >= nx or n.y >= nz:
					continue
				if not ok.has(n):
					ok[n] = _passable(at.call(n))
				if not ok[n] and n != g:
					continue
				if dx != 0 and dz != 0:
					# no cutting a corner through a thin wall: both cells beside the diagonal must be open too
					var skip := false
					for side in [c + Vector2i(dx, 0), c + Vector2i(0, dz)]:
						if not ok.has(side):
							ok[side] = _passable(at.call(side))
						if not ok[side]:
							skip = true
					if skip:
						continue
				var step := C * (1.414 if dx != 0 and dz != 0 else 1.0)
				var hn: float = main.ground.height_at(at.call(n).x, at.call(n).y)
				var hm: float = main.ground.height_at((at.call(n).x + at.call(c).x) * 0.5, (at.call(n).y + at.call(c).y) * 0.5)
				var up := maxf(absf(hn - hc) / step, maxf(hm - hc, hn - hm) / step * 2.0) / CLIMB_MAX
				if up > steep and n != g:
					continue
				var nc: float = cost[c] + step / C * (1.0 + 3.0 * up * up)       # round a steep bit rather than over it
				if not cost.has(n) or nc < cost[n]:
					cost[n] = nc
					came[n] = c
					if not open.has(n):
						open.append(n)
	return []


func _crew_moving() -> bool:
	for k in crew:
		if str(crew[k].get("state", "")) == "walk":
			return true
	return false
