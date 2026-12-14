class_name BodyState
extends RefCounted
## What the world is doing to one body, worked out the same way for the captain, the effects walker and every
## NPC: water (WaterMover), how the ground takes the feet (snow to the shin, mud sucking at the boots, ice), the
## weather on them, the engine blast, and what their clothes take on. The body asks it each physics frame and then
## moves and draws itself its own way (a CharacterBody3D captain, a floating walker, a greybox NPC).
##
##   var st := BodyState.new()                 # st.size = height / 1.8 m
##   st.update(delta, fx, feet_pos, facing, own_speed, stance, sky)   # sky: {"dust": 0..1, "hail": bool} from the place
##   stance = st.stance_ok(stance)
##   top = st.top_speed(top)                   # water, deep ground (move pace comes from MoveBook)
##   velocity += st.water.drift()              # currents
##   st.ground  -> &"swim" / &"wade" / &"snow" / &"mud" / &"ice" / &"sand" / &""
##   st.weather -> &"wind" / &"hail" / &"dust" / &"rain" / &"cold" / &"heat" / &""
##   st.flinched -> true on the frame the engine blast hits (a duck, then they brace into it)
##   st.sink   -> metres the feet are down in snow / mud (eased)
##   st.slope  -> SlopeGrip: steep walk (slope.way), slips, falls, slides and get-ups on steep ground (slope_grip.gd)
##   st.move_state(speed, stance, health) -> the dictionary MoveBook.walk_move / idle_move take
##   st.wear_ctx(speed, stance) -> the dictionary CaptainCoat.update takes (wet, mud, dust, snow on the clothes)
##   BodyState.snow_hide(fx, floor_pos, cam_back, ground_fn) -> how much of a body standing down in a cleared
##     snow path the snow between it and the camera hides

const BLAST_HIT := 14.0        # m/s of blast wind that makes people duck as it arrives
const BLAST_BRACE := 10.0      # m/s of blast (or any wind into the face) they brace and lean into
const SINK_K := [1.0, 0.55, 0.3]   # share of the ground's sink by stance (standing, kneeling, crawling ride higher)

var size := 1.0
var water := WaterMover.new()
var slope := SlopeGrip.new()   # steep ground: grip, slip, fall, slide
var feel := Vector3(0, 1, 0)   # eased Fx.ground_feel: x sink m, y speed kept, z suck
var sink := 0.0                # metres the feet are down in snow / mud, eased
var key := &""                 # ground type under the feet (FxSurfaces key)
var ground := &""              # ground move
var weather := &""             # weather move
var wind := Vector2.ZERO       # wind on the body incl. engine blast (m/s)
var blast := 0.0               # engine blast speed on the body (m/s)
var flinched := false          # the blast arrived this frame
var slippery := false          # treat firm ground as ice (panels, spilt oil ...)
var indoor := false
var frozen := false
var _blast_was := 0.0
var _calm_t := 9.0


func update(delta: float, fx: Fx, p: Vector3, facing: Vector2, speed: float, stance: int, sky := {}) -> void:
	water.size = size
	water.sense(fx, p)
	flinched = false
	if fx == null:
		key = &""
		ground = &""
		weather = &""
		return
	key = fx.surface_at(p)
	indoor = fx.is_indoor(p)
	feel = feel.lerp(fx.ground_feel(p), minf(1.0, delta * 5.0))
	sink = move_toward(sink, feel.x * SINK_K[clampi(stance, 0, 2)], delta * 0.8)
	frozen = fx.ice > 0.5 and (fx.wet > 0.2 or fx.puddles > 0.05)
	# the ground move
	var g := water.ground_move()
	if g == &"":
		if key == &"snow" and feel.x > 0.12:
			g = &"snow"
		elif key == &"mud" and feel.x > 0.08 and not frozen:
			g = &"mud"
		elif (slippery or frozen) and key in [&"hard", &"salt", &"dust", &"mud"]:
			g = &"ice"
		elif key == &"sand":
			g = &"sand"
	ground = g
	slope.update(delta, fx, p, facing, facing, speed, stance, key, fx.wet + 0.6 * fx.rain, frozen or slippery or g == &"ice",
			water.depth > 0.35)
	# the engine blast is wind too (Grigor 2026-12-13: people react to it with their body)
	var bw: Vector2 = fx.blast_wind(p)
	blast = bw.length()
	water.shove = bw * 0.035                 # a swimmer under a hovering ship is pushed out across the water
	# a duck when the blast reaches them after a calm spell (a sudden gust front, or a ship coming down on them),
	# not again while it keeps blowing
	if blast > BLAST_HIT and (_blast_was < BLAST_BRACE * 0.7 or _calm_t > 2.0):
		flinched = true
		_calm_t = 0.0
	_calm_t = _calm_t + delta if blast < 5.0 else (0.0 if blast > BLAST_HIT else _calm_t)
	_blast_was = blast
	wind = (fx.wind * (fx.rules.wind_k() if fx.rules else 1.0)) + bw
	var wl := wind.length()
	var into := facing.normalized().dot(-wind / maxf(wl, 0.01)) if facing.length() > 0.01 else 0.0
	var wx := &""
	if not indoor and fx.air > 0.0:
		if blast > BLAST_BRACE:
			wx = &"wind"
		elif sky.get("hail", false):
			wx = &"hail"
		elif float(sky.get("dust", 0.0)) > 0.4:
			wx = &"dust"
		elif fx.rain > 0.35 and fx.temp > 1.0:
			wx = &"rain"
		elif fx.temp < 3.0:
			wx = &"cold"
		elif wl > BLAST_BRACE and (into > 0.2 or speed < 0.15):
			wx = &"wind"
		elif fx.temp > 32.0:
			wx = &"heat"
	weather = wx


func stance_ok(stance: int) -> int:
	return water.stance_ok(stance)


## the top speed water and deep ground leave of a normal top speed (each move's own pace: MoveBook.top_speed)
func top_speed(normal: float) -> float:
	return minf(normal * feel.y, water.top_speed())


func move_state(speed: float, stance: int, health := &"") -> Dictionary:
	return {"stance": stance, "speed": speed, "ground": ground, "weather": weather, "health": health, "slope": slope.way}


## what the clothes take on (CaptainCoat.update ctx)
func wear_ctx(fx: Fx, speed: float, stance: int) -> Dictionary:
	if fx == null:
		return {"indoor": true, "temp": 20.0, "stance": stance, "speed": speed}
	return {"water": water.coat_water(), "ground": &"paving" if key == &"hard" else key, "sink": sink, "speed": speed,
			"stance": stance, "rain": fx.rain, "snow": fx.snow, "wind": wind.length(), "temp": fx.temp,
			"indoor": indoor, "age": fx.age_speed, "ground_wet": fx.wet}


## A body standing down on the floor of the path it cleared through snow: only what the snow between it and the
## camera covers is hidden. Look from the feet toward the camera and find the highest snow top above the line of
## sight (the near wall of the path, or untouched snow when facing the camera). floor_pos = where the feet are.
static func snow_hide(fx: Fx, floor_pos: Vector3, cam_back: Vector3) -> float:
	var flat := Vector3(cam_back.x, 0.0, cam_back.z)
	var sl := cam_back.y / maxf(flat.length(), 0.05)
	flat = flat.normalized()
	var hide := 0.0
	for i in 33:
		var x := 0.05 * float(i)
		var q := floor_pos + flat * x
		var top: float = fx.ground_y(q)
		if fx.surface_at(q) == &"snow":
			top += -fx.deform.depth_at(q) + fx.deform.pile_at(q)
		hide = maxf(hide, top - floor_pos.y - sl * x)
	return hide
