class_name V3Surface
extends Node
## What the ground and the water do to a person (Grigor 12-29: "Walking through water should have its own animation,
## slow me down, and leave me wet. If it is cold, it should also make me cold. If deep, it should require me to swim.
## If there is a current, I should be swept by it a bit" and "Whatever effect there is on me ... it should have the
## same impact on NPCs as well"). ONE set of rules for the captain, the squad, townsfolk, raiders, Kesh and anyone
## added later: CaptainSprite.drive() asks feel() for whoever it draws, so nobody can be forgotten. The numbers are
## Version 2's (mechanics/water/water_mover.gd, body_state.gd), eased where a phone crossing would drag.
##
##   feel(cs, delta, speed, stance)   sets the person's move (wade / swim / mud), how deep they stand in it, the shiver
##                                    and what their clothes take on. Called by CaptainSprite.drive for everyone
##   pace(p) -> float                 share of their speed the ground at p leaves them (whoever moves them multiplies it)
##   drift(p, moving) -> Vector2      the current's push there, m/s
##   water_at(p), mud_at(x, z)        metres of water (0 on the footbridge), mud 0..1 (the ground shader draws the same)
##   of(cs) -> Dictionary             {depth, mud, wet, cold, swim}: wet and cold are 0..1
## 01-01: loose ground too. Ash and the dune sea give under a boot, slow a walk and get their own walk (the "sand" one from
## Version 2); what lies there greys or reddens boots and trousers, theirs as well as his (GroundKind.KINDS, V3Steps.going)

const SWIM_IN := 1.2             # chest deep: they swim ...
const DEEP_G := 0.6              # ... as the kinds picture has it (g = metres / 2): only swimmers go past this
const SWIM_OUT := 1.05           # ... and stand up again here
const FLOAT := 1.22              # swimming: how far the soles hang under the surface (shoulders and head out)
const FLOAT_TREAD := 1.36
const WADE := 0.18               # deeper than this the walk is a wade
const SWIM_V := 0.85             # m/s
const MUD_ON := 0.4
const MUD_SINK := 0.11           # metres the boots go in
const FLOW := 0.95               # the creek's middle, m/s
const SHIVER := 0.5              # colder than this they shiver
const FREEZE := 0.97
const WET_S := 2.5               # seconds to soak to the waterline
const NEAR := 60.0               # the water pictures are fetched when anyone is this close to water (or cold)

var main: Node3D
var play: Node
var st := {}                     # CaptainSprite instance id -> state
var swam_t := 999.0            # seconds since the captain last swam (the squad follows him in for a while)
var _say_t := 0.0
var _seen_t := 0.0
var _cold_said := false
var _mud := true
var _splash: CPUParticles3D
var _clods: CPUParticles3D
var _rings: Array = []           # [x, z, born, strength], newest last (the ground shader draws them)
var _was_rings := false
var snow: V3Snow                # deep snow, breath (v3_snow.gd)
var _land_t := NAN             # how much warmer the land he is in is than Halden, C
var _soaked := 0.0             # how wet the rain has left the land (0..1)


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	CaptainSprite.surface = self if p.on("surface") else null
	if String(m.get("opts").get("mud", "1")) == "0":       # link mud=0: no mud (to compare)
		_mud = false
		main.ground.mat.set_shader_parameter("mud_on", 0.0)
	_splash = _bits(Color(0.62, 0.74, 0.78, 1.0), 24, 0.5)
	_clods = _bits(Color(0.25, 0.17, 0.11, 1.0), 18, 0.55)
	snow = V3Snow.new()
	add_child(snow)
	snow.setup(m, self)


func _exit_tree() -> void:
	if CaptainSprite.surface == self:
		CaptainSprite.surface = null


# ------------------------------------------------------------------ what is there
## metres of water at a world point: the creek and the seep pool; 0 on the footbridge (the cave: cave_at)
func water_at(p: Vector3) -> float:
	var d: float = main.ground.kinds_at(p.x, p.z).g * 2.0
	if d > 0.0 and main.ground.planet != null and main.ground.planet.sights.barred(p.x, p.z):
		return 0.0                          # (lava and boiling mud are no water)
	var up := _storm_n("creek_up")           # the river after rain: deeper, and out over its banks (rain_common.gdshaderinc
	if up > 0.004 and ValleyMap.creek_on(p.x):      # draws the same shape: change both)
		var w := (1.0 - smoothstep(2.0, 7.5 + 2.0 * sin(p.x * 0.03) + up * 9.0, absf(p.z - ValleyMap.creek_z(p.x)))) * (0.9 + up)
		d = maxf(d, w)
	if d <= 0.0:
		return 0.0
	if main.scatter != null and not is_nan(main.scatter.deck_y(p.x, p.z)):
		return 0.0
	return d


## metres of water in a cave pool (over its bed), 0 when there is none
func cave_at(p: Vector3) -> float:
	if main.scatter == null:
		return 0.0
	var w: float = main.scatter.cave_water(p.x, p.z)
	return 0.0 if is_nan(w) else maxf(0.0, w - main.scatter.cave_floor_dy(p.x, p.z))


## mud 0..1 on the low banks (ValleyMap.mud: the inside of the creek's bends and round the pool, where slow water
## drops its silt); none on the footbridge
func mud_at(x: float, z: float) -> float:
	if _mud and main.ground.planet != null and main.ground.planet_w(x, z) >= 1.0:
		return main.ground.planet.mud_at(x, z)
	var m := ValleyMap.mud(x, z, _soaked) if _mud else 0.0
	if m > 0.0 and main.scatter != null and not is_nan(main.scatter.deck_y(x, z)):
		return 0.0
	return m


## the current at a point (m/s, world x z): down the creek along its line, strongest in the middle, slack in the pool
func flow_at(x: float, z: float) -> Vector2:
	if main.ground.planet != null and main.ground.planet_w(x, z) >= 1.0:
		return main.ground.planet.sights.current(x, z)
	if not ValleyMap.creek_on(x) or Vector2(x, z).distance_to(ValleyMap.POOL) < 44.0:
		return Vector2.ZERO
	var off := absf(z - ValleyMap.creek_z(x))
	if off > 9.5:
		return Vector2.ZERO
	var dz := (ValleyMap.creek_z(x + 1.0) - ValleyMap.creek_z(x - 1.0)) * 0.5
	return -Vector2(1.0, dz).normalized() * FLOW * (1.0 - smoothstep(2.5, 9.0, off))


## the creek is cold out of the forest and warms on its way down; the pool stands in the sun; cave water is cold
func water_temp(p: Vector3) -> float:
	var pl = main.ground.planet
	if pl != null and main.ground.planet_w(p.x, p.z) >= 1.0:       # rivers follow their land's air, a hot spring doesn't
		var c: float = pl.sights.water_c(p.x, p.z)
		return c if not is_nan(c) else clampf(13.0 + float(pl.land_at(p.x, p.z).get("temp", 0.0)) * 0.6 + 2.0 * clampf((_air() - 12.0) / 19.0, 0.0, 1.0), 2.0, 26.0)
	var day: float = clampf((_air() - 12.0) / 19.0, 0.0, 1.0)
	if Vector2(p.x, p.z).distance_to(ValleyMap.POOL) < 60.0:
		return 16.0 + 5.0 * day
	return lerpf(14.0, 8.0, smoothstep(-300.0, 1300.0, p.x)) + 2.0 * day


## the open air, C (V3Body's night and day), colder in rain and fog (the weather's chill)
func _air() -> float:
	var h: float = main.hour
	return 12.0 + 19.0 * clampf(sin((h - 6.0) / 14.0 * PI), 0.0, 1.0) - 14.0 * _storm_n("chill") + land_warmth()


## each land has its own air (PlanetRecipe.LANDS "temp"); crossing into another it changes over some seconds
func land_warmth() -> float:
	if is_nan(_land_t):
		_land_t = _land_goal()
	return _land_t


func _land_goal() -> float:
	var pl = main.ground.planet
	if pl == null:
		return 0.0
	var c: Vector3 = main.rig.target.global_position if main.rig != null and main.rig.target != null else main.captain.global_position
	var w: float = Planet.weight(c.x, c.z)
	return 0.0 if w <= 0.0 else float(pl.land_at(c.x, c.z).get("temp", 0.0)) * w


## what the weather says (V3Storm), 0 while it has no such thing
func _storm_n(f: String) -> float:
	var s = main.get("storm")
	return float(s.call(f)) if s != null and s.has_method(f) else 0.0


func _rain_at(p: Vector3) -> float:
	var s = main.get("storm")
	return float(s.call("wet_at", p)) if s != null and s.has_method("wet_at") else 0.0


# ------------------------------------------------------------------ how it slows them
func depth_pace(d: float) -> float:
	if d < 0.08:
		return 1.0
	if d < 0.3:
		return lerpf(0.95, 0.7, (d - 0.08) / 0.22)
	return lerpf(0.7, 0.45, smoothstep(0.3, 1.0, d))


func pace(p: Vector3) -> float:
	var s = main.get("storm")
	return _ground_pace(p) * (float(s.pace(p)) if s != null and s.has_method("pace") else 1.0)       # leaning into a storm


## what the dry ground is like to walk on: {kind, pace, in, gait, coat} (GroundKind.KINDS)
func loose(p: Vector3) -> Dictionary:
	var f = main.get("footfall")
	return f.going(p.x, p.z) if f != null else GroundKind.KINDS[GroundKind.PACK]


func _ground_pace(p: Vector3) -> float:
	var d := water_at(p)
	if d >= SWIM_IN:
		return SWIM_V / 1.9
	var m := mud_at(p.x, p.z) if d < 0.25 else 0.0
	return depth_pace(d) * lerpf(1.0, 0.62, smoothstep(0.25, 0.7, m)) * snow.pace(p) * (float(loose(p)["pace"]) if d < 0.04 else 1.0)


## a run ends in water past the shins and in real mud
func run_ok(p: Vector3) -> bool:
	return water_at(p) < WADE and mud_at(p.x, p.z) < MUD_ON + 0.1 and snow.run_ok(p)


## someone who moves at v (m/s) here goes this fast: running drops to a walk's top speed before the ground slows it
func slowed(p: Vector3, v: float) -> float:
	if v <= 0.0:
		return v
	var k := pace(p)
	if k > 0.98:
		return v
	return minf(v if run_ok(p) else minf(v, 1.9), 4.2) * k


## the current's push on a body: a swimmer goes with it, a wader is moved a little, more the deeper; standing still
## he holds his footing until it is past his thighs
func drift(p: Vector3, moving: bool) -> Vector2:
	var d := water_at(p)
	if d < 0.15:
		return Vector2.ZERO
	var f := flow_at(p.x, p.z)
	if d >= SWIM_IN:
		return f
	return f * (0.34 * smoothstep(0.15, 0.9, d) if moving else 0.16 * smoothstep(0.6, 0.9, d))


## where the current has moved someone standing at p after delta seconds (never into a rock)
func swept(p: Vector3, moving: bool, delta: float) -> Vector3:
	var f := drift(p, moving)
	if f == Vector2.ZERO:
		return p
	var q := p + Vector3(f.x, 0.0, f.y) * delta
	return p if main._solid(q) else q


# ------------------------------------------------------------------ one person, every frame (from CaptainSprite.drive)
func of(cs: Object) -> Dictionary:
	return st.get(cs.get_instance_id(), {"depth": 0.0, "mud": 0.0, "wet": 0.0, "line": 0.0, "cold": 0.0, "swim": false})


func _new(cs: CaptainSprite) -> Dictionary:
	var s := {"depth": 0.0, "mud": 0.0, "wet": 0.0, "line": 0.0, "cold": 0.0, "swim": false, "dirt": 0.0, "dirt_h": 0.0,
			"cake": 0.0, "cake_h": 0.0, "snow": 0.0, "room": false, "next": randf() * 0.3, "dt": 0.0, "rain": 0.0, "step": 0.0, "ring": 0.0, "dip": 0.0, "shiver": false, "set": false, "on": false, "muddy": false}
	st[cs.get_instance_id()] = s
	cs.tree_exiting.connect(func(): st.erase(cs.get_instance_id()), CONNECT_ONE_SHOT)
	return s


## suits keep the water and the cold out (the pieces over his own clothes don't)
static func sealed(cs: CaptainSprite) -> bool:
	return cs._outfit_now() in ["suit", "hazmat", "armour"]


## returns the stance he can hold there (nobody crouches or crawls in deep water)
func feel(cs: CaptainSprite, delta: float, speed: float, stance: int) -> int:
	var s: Dictionary = st.get(cs.get_instance_id(), {})
	if s.is_empty():
		s = _new(cs)
	var me: bool = cs == main.cs
	s["dt"] = float(s["dt"]) + delta
	s["next"] = float(s["next"]) - delta
	# far from any water, dry and warm: looked at four times a second (thirty townsfolk cost nothing)
	# (12-30: the captain too while he is dry and clean, ten times a second: his clothes were worked over every frame)
	if not bool(s["on"]) and float(s["next"]) > 0.0:
		return stance
	s["next"] = 0.1 if me else 0.25
	var dt: float = s["dt"]
	s["dt"] = 0.0
	var p := cs.global_position - Vector3(0.0, cs.position.y, 0.0)
	var cave := cave_at(p)
	# indoors (a walk-in building, the ship): dry and warm; the cave is a walk-in too, but neither
	var room: bool = cave <= 0.0 and (cs.indoor or main.in_ship(p) != "" or (me and main.walk_in != null and main.walk_in.cur >= 0 and not _in_cave()))
	var d := 0.0 if room else (cave if cave > 0.0 else water_at(p))
	var m := 0.0 if room or cave > 0.0 or d > 0.3 else mud_at(p.x, p.z)
	var sno := 0.0 if room or cave > 0.0 or d > 0.04 else snow.depth(p)
	s["depth"] = d
	s["mud"] = m
	s["snow"] = sno
	s["room"] = room or cave > 0.0 or _in_cave()
	if bool(s["swim"]):
		s["swim"] = d > SWIM_OUT
	else:
		s["swim"] = d > SWIM_IN
	var swim: bool = s["swim"]
	# --- the move and how deep they stand in it
	var under := 0.0
	var g := &""
	if swim:
		g = &"swim"
		under = FLOAT if speed > 0.15 else FLOAT_TREAD
	elif d > 0.04:
		g = &"wade" if d > WADE else &""
		under = d
	var bog := MUD_SINK * smoothstep(MUD_ON - 0.1, 0.9, m) if d < 0.12 else 0.0
	if g == &"" and m > MUD_ON:
		g = &"mud"
	if sno > V3Snow.WADE_IN:
		g = &"snow" if me and own_clothes(cs) else &"mud"
	# loose ground: a soft sink and the walk for it; what it leaves on the boots
	var ls: Dictionary = {} if room or cave > 0.0 or d > 0.04 or m > MUD_ON or sno > 0.03 else loose(p)
	var give: float = ls.get("in", 0.0)
	var soil: StringName = ls.get("coat", &"")
	if g == &"":
		g = ls.get("gait", &"")
	var was: float = s["dip"]
	var want := under if under > 0.0 else maxf(maxf(bog, sno * V3Snow.LEG_IN), give)
	var dip := move_toward(was, want, dt * (1.6 if swim or was > 1.0 else 1.1))
	s["dip"] = dip
	if g != &"" or cs.ground in [&"wade", &"swim", &"mud", &"snow", &"sand"]:
		cs.ground = g
	if sno > 0.0:
		snow.wade(cs, s, p, sno, dip, speed, dt)
	elif cs.snow_in != Vector3.ZERO:
		cs.snow_in = Vector3.ZERO
		main.trail.wade(cs.get_instance_id(), Vector2(p.x, p.z), 0.0)
	cs.sink = dip if cs.snow_in.z <= 0.0 else 0.0                    # (in deep snow the way's own edge covers his legs, not a line)
	cs.water_sink = dip if under > 0.0 or was > MUD_SINK + 0.02 else 0.0
	# the valley's water lies on the land's own height, so a body in it is drawn that much lower; the cave's pools
	# have a real bed (whoever walks him there has set him on it): a swimmer floats up off it
	cs.position.y = cave - dip if cave > 0.0 else -dip
	# --- wet, dirty, cold
	var tight := sealed(cs)
	var rain := 0.0 if room or cave > 0.0 else _rain_at(p)
	s["rain"] = clampf(float(s["rain"]) + dt * (rain / 90.0 if rain > 0.05 else -_dry_k(cs, room)), 0.0, 1.0)
	_soak(s, cs, dt, speed, stance, d, dip, bog, room, tight)
	if not (me and cs._outfit_now() == ""):
		_dust(s, cs, dt, speed, soil if bog <= 0.02 else &"mud")
	_chill(s, dt, p, room, tight, cs)
	# snow packs on up to where he stands in it, and falls off or melts again
	var cake: float = s["cake"]
	if sno > 0.08 and speed > 0.15:
		s["cake_h"] = move_toward(float(s["cake_h"]), maxf(float(s["cake_h"]), dip + 0.04), dt * 0.6)
		cake = minf(1.0, cake + dt * 0.10)
	else:
		cake = maxf(0.0, cake - dt * (1.0 / 12.0 if room or warm_spot(p) else 1.0 / 90.0 if _air() < 1.0 else 1.0 / 30.0))
		if cake <= 0.0:
			s["cake_h"] = 0.0
	s["cake"] = cake
	var own := cs._outfit_now()
	if me and own == "":
		# his own clothes keep every splash where it landed (Version 2's coat of wet and mud)
		cs.soak_line(0.0, 0.0, 0.0, 0.0)
		cs.snow_line = Vector2.ZERO
		cs.wear(dt, {"water": dip + 0.03 if under > 0.0 else 0.0, "ground": &"mud" if m > MUD_ON else &"snow" if sno > 0.03 else soil, "sink": dip if sno > 0.03 else maxf(bog, minf(give, 0.045)), "speed": speed,
				"stance": stance, "temp": 60.0 if warm_spot(p) else 22.0 if room else _air(), "indoor": room, "wind": 2.0, "rain": rain, "snow": 0.0 if room or cave > 0.0 else _snow_on(p)})
	else:
		cs.soak_line(s["line"], s["wet"], s["dirt_h"], s["dirt"], s["rain"])
		cs.snow_line = Vector2(s["cake_h"], cake)
		if not me:
			cs.coat.snow_top = move_toward(cs.coat.snow_top, 0.0 if room else minf(1.0, _snow_on(p) * 1.2), dt * (0.02 if not room else 0.1))
	var shiver: bool = float(s["cold"]) > (SHIVER - 0.08 if bool(s["shiver"]) else SHIVER)
	s["shiver"] = shiver
	# everyone hunches in the rain as he does (his own is the weather's to set); shivering shows over it
	if not me and rain > 0.3 and cs.weather == &"":
		cs.weather = &"rain"
	elif not me and rain < 0.2 and cs.weather == &"rain":
		cs.weather = &""
	if shiver and (cs.weather == &"" or cs.weather == &"rain"):
		cs.weather = &"cold"
		s["set"] = true
	elif not shiver and bool(s["set"]):          # (only what was set here is cleared)
		if cs.weather == &"cold":
			cs.weather = &""
		s["set"] = false
	s["on"] = d > 0.0 or m > 0.0 or dip > give + 0.001 or float(s["wet"]) > 0.02 or float(s["dirt"]) > 0.02 and bool(s["muddy"]) or float(s["cold"]) > 0.02 or sno > 0.0 or cake > 0.0
	if d > 0.04 or m > MUD_ON:
		_stir(s, p, dt, speed, d, m, swim)
	return 0 if swim or maxf(d, sno) > 0.55 and stance == 1 or maxf(d, sno) > 0.3 and stance == 2 else stance


## (the high-stepping walk through snow is drawn for his own clothes; everyone else has the walk through mud)
func own_clothes(cs: CaptainSprite) -> bool:
	return cs._outfit_now() == ""


## how hard it snows on somebody standing here, 0..1
func _snow_on(p: Vector3) -> float:
	var s = main.get("storm")
	return float(s.snow_at(p)) if s != null and s.has_method("snow_at") else 0.0


func _in_cave() -> bool:
	return play != null and play.cave != null and play.cave.inside


func _soak(s: Dictionary, cs: CaptainSprite, dt: float, speed: float, stance: int, d: float, dip: float, bog: float, room: bool, tight: bool) -> void:
	var line: float = s["line"]
	var wet: float = s["wet"]
	if d > 0.04 and dip > 0.03:
		var top := minf(dip + (0.10 if speed > 0.15 else 0.03) + (0.35 if s["swim"] else 0.0) + (0.4 if stance == 1 else 0.0), 1.9)
		line = move_toward(line, maxf(line, top), dt * 1.9 / WET_S)
		wet = move_toward(wet, 1.0, dt / WET_S)
		s["dirt"] = maxf(0.0, float(s["dirt"]) - dt * 0.12 * (1.0 + speed))          # the water washes the mud off
	else:
		wet = maxf(0.0, wet - dt * _dry_k(cs, room) * (3.0 if tight else 1.0))
		if wet <= 0.0:
			line = 0.0
	if bog > 0.02:
		s["dirt"] = minf(1.0, float(s["dirt"]) + dt * (0.22 if speed > 0.15 else 0.05))
		s["dirt_h"] = move_toward(float(s["dirt_h"]), maxf(float(s["dirt_h"]), bog + 0.26), dt * 0.12)
	else:
		s["dirt"] = maxf(0.0, float(s["dirt"]) - dt / 600.0)                            # dries and flakes off
		if float(s["dirt"]) <= 0.0:
			s["dirt_h"] = 0.0
	s["line"] = line
	s["wet"] = wet


## dust, ash and salt on boots and trousers (everyone but him in his own clothes, whose coat does it): it comes on slowly
## as they walk, thinner and lower than mud, and takes the colour of what it is
func _dust(s: Dictionary, cs: CaptainSprite, dt: float, speed: float, soil: StringName) -> void:
	if soil == &"mud":
		s["muddy"] = true
	elif float(s["dirt"]) <= 0.02:
		s["muddy"] = false
	if soil == &"":
		return
	var k := 1.0 - exp(-dt * (0.5 if soil == &"mud" else 0.12))
	cs.coat.mud_col = cs.coat.mud_col.lerp(CaptainCoat.SOIL[soil] * (0.66 if soil != &"mud" else 1.0), k if float(s["dirt"]) > 0.05 else 1.0)
	if soil != &"mud" and speed > 0.15:
		if float(s["dirt"]) < 0.62:
			s["dirt"] = minf(0.62, float(s["dirt"]) + dt * 0.016 * (1.0 + speed * 0.4))
		s["dirt_h"] = move_toward(float(s["dirt_h"]), maxf(float(s["dirt_h"]), 0.30), dt * 0.02)


## how fast wet clothes dry (share a second): four minutes in the afternoon sun, twenty on a cool night, a minute and a
## half by a fire
func _dry_k(cs: CaptainSprite, room: bool) -> float:
	if warm_spot(cs.global_position):
		return 1.0 / 90.0
	return 1.0 / lerpf(1200.0, 240.0, clampf(((24.0 if room else _air()) - 10.0) / 20.0, 0.0, 1.0))


## body cold 0..1: cold water takes the warmth fast, wet clothes on a cold night slowly; dry and warm brings it back
func _chill(s: Dictionary, dt: float, p: Vector3, room: bool, tight: bool, cs: CaptainSprite) -> void:
	var c: float = s["cold"]
	var share := maxf(clampf(float(s["line"]) / 1.6, 0.0, 1.0) * float(s["wet"]), float(s["rain"]) * 0.7)        # how much of the body is wet
	var rate := -1.0 / 150.0                                                      # dry in mild air: warm again in 2.5 min
	if tight:
		rate = -1.0 / 60.0
	elif float(s["depth"]) > 0.04 and float(s["dip"]) > 0.03:
		var tc := water_temp(p)
		var gap := clampf((19.0 - tc) / 11.0, 0.0, 1.0)
		rate = -1.0 / 20.0 if tc > 30.0 else gap * clampf(float(s["dip"]) / 1.2, 0.0, 1.0) / 75.0                   # chest deep in the forest creek: shivering in ~40 s
	elif room or warm_spot(p):
		rate = -1.0 / 35.0
	else:
		var a: float = play.cave.air_temp() if _in_cave() else _air()
		if a < 4.0:
			# freezing air (12-31): dry and moving he has about ten minutes before he shivers at ten below, wet or in the wind far less
			var bite := clampf((4.0 - a) / 24.0, 0.0, 1.2)
			rate = bite * (0.5 + 1.6 * share + 0.9 * _storm_n("wind_here") + 0.35 * clampf(float(s["snow"]) - 0.3, 0.0, 0.7)) / 260.0
			if String(cs.move).begins_with("run"):
				rate *= 0.6
		elif share > 0.12 and a < 19.0:
			rate = share * clampf((19.0 - a) / 8.0, 0.0, 1.0) / 160.0
		elif a > 24.0:
			rate = -1.0 / 70.0                                                       # the desert sun
	s["cold"] = clampf(c + rate * dt, 0.0, 1.0)


## a burning camp fire close by: his own camp's (V3Camp.heat_at where there is one) or the one in the forest clearing
func warm_spot(p: Vector3) -> bool:
	if play == null:
		return false
	if main.ground.planet != null and main.ground.planet.sights.heat(p.x, p.z) > 0.15:
		return true                         # beside lava
	if Vector2(p.x, p.z).distance_to(ValleyScatter.camp_fire()) < 5.0:
		return true
	var c = play.get("camp")
	if c != null and c.has_method("heat_at"):
		return float(c.heat_at(p)) > 0.2
	return play.body != null and not play.body.camp.is_empty() and play.body._camp_pos().distance_to(p) < 5.0


# ------------------------------------------------------------------ rings, splashes, clods
func _stir(s: Dictionary, p: Vector3, dt: float, speed: float, d: float, m: float, swim: bool) -> void:
	if not _close(p):
		return
	s["step"] = float(s["step"]) + speed * dt
	s["ring"] = float(s["ring"]) - dt
	var stride := 0.9 if swim else 0.55
	if d > 0.04:
		if speed > 0.15 and float(s["step"]) >= stride:
			s["step"] = 0.0
			ring(p, 0.55 + 0.25 * minf(speed, 2.0))
			puff(_splash, p, 1 if swim else 2 if d > 0.5 else 3)
		elif speed <= 0.15 and float(s["ring"]) <= 0.0 and d > 0.25:
			s["ring"] = randf_range(1.4, 2.4)
			ring(p, 0.35)
	elif speed > 0.15 and float(s["step"]) >= 0.62:
		s["step"] = 0.0
		puff(_clods, p, 2)


func _close(p: Vector3) -> bool:
	var c: Vector3 = main.captain.global_position
	return Vector2(p.x - c.x, p.z - c.z).length() < 40.0


## a ring spreading on the water from p (the ground shader draws the newest eight)
func ring(p: Vector3, strength: float) -> void:
	_rings.append([p.x, p.z, Time.get_ticks_msec() * 0.001, strength])
	if _rings.size() > 8:
		_rings.pop_front()


## a few hard-edged drops or clods thrown up at p
func puff(e: CPUParticles3D, p: Vector3, n: int) -> void:
	if e == null:
		return
	var pts := PackedVector3Array()
	for k in 3 + n:                      # all of them here: an old point would throw drops where he no longer is
		pts.append(p + Vector3(randf_range(-0.22, 0.22), 0.05, randf_range(-0.22, 0.22)))
	e.emission_points = pts
	e.visible = true
	e.emitting = true
	e.set_meta("off", 0.35)
	if not e.material_override in main._pieces_mats:          # lamps and clouds light them as everything else
		main._pieces_mats.append(e.material_override)


func _bits(col: Color, n: int, life: float) -> CPUParticles3D:
	var e := CPUParticles3D.new()
	e.amount = n
	e.lifetime = life
	e.emitting = false
	e.visible = false
	e.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	e.mesh = q
	var mt := ShaderMaterial.new()
	mt.shader = load("res://pixel/fx/drops.gdshader")
	e.material_override = mt
	e.color = col
	e.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	e.emission_points = PackedVector3Array([Vector3(0, -50, 0)])
	e.direction = Vector3(0, 1, 0)
	e.spread = 42.0
	e.initial_velocity_min = 0.9
	e.initial_velocity_max = 2.1
	e.gravity = Vector3(0, -7.5, 0)
	e.scale_amount_min = 0.035
	e.scale_amount_max = 0.075
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(e)
	return e


# ------------------------------------------------------------------ per frame: the emitters, the rings, the captain's body
func _process(delta: float) -> void:
	if main == null or main.captain == null:
		return
	for e in [_splash, _clods]:
		if e.visible:
			var off: float = float(e.get_meta("off", 0.0)) - delta
			e.set_meta("off", off)
			if off <= 0.0:
				e.emitting = false
			if off < -e.lifetime - 0.1:
				e.visible = false
	_send_rings()
	_land_t = move_toward(land_warmth(), _land_goal(), delta * 1.5)
	_say_t = maxf(0.0, _say_t - delta)
	_seen_t -= delta
	if _seen_t <= 0.0:
		_seen_t = 0.5
		CaptainSprite.water_near = CaptainSprite.water_near or _water_close() or _any_cold() or snow.on and main.ground.planet.snow_at(main.captain.global_position.x, main.captain.global_position.z) > 0.0
		CaptainSprite.rain_near = CaptainSprite.rain_near or _storm_n("rain") > 0.02
		var sk := _storm_n("wet_ground")
		if absf(sk - _soaked) > 0.01:
			_soaked = sk
			main.ground.mat.set_shader_parameter("mud_soak", sk)
	if main.cs == null or not main.captain.visible:
		return
	var s := of(main.cs)
	_wild(s, delta)
	swam_t = 0.0 if bool(s["swim"]) else swam_t + delta
	var cold: float = s["cold"]
	if cold > SHIVER and not _cold_said:
		_cold_said = true
		play.note("You are shivering. Get dry, find a fire or get inside.")
	elif cold < 0.15:
		_cold_said = false
	if not main.time_run:
		return
	var b = play.body
	if b != null and not b.dead:
		if cold > SHIVER:
			b.rest = maxf(0.0, b.rest - delta * 0.0012 * cold)
		if cold > FREEZE and play.on("body"):
			b.damage(delta / 240.0, "the cold")


## what the land's own dangers do to him (lava: V3Lava): a scalding spring, going over a waterfall
var _over := 0.0                # metres the water has just carried him down
var _was_y := NAN
func _wild(s: Dictionary, delta: float) -> void:
	var c: Vector3 = main.captain.global_position
	if main.ground.planet == null or main.ground.planet_w(c.x, c.z) < 1.0 or not main.time_run:
		_was_y = NAN
		return
	var b = play.body
	var live: bool = b != null and not b.dead and play.on("body")
	var tight := sealed(main.cs)
	if float(s["depth"]) > 0.3 and water_temp(c) > 48.0:
		_warn("The water is scalding out here. Get back to the edge.")
		if live and not tight:
			b.damage(delta * 0.05, "scalding water")
	# a fall: the water has him and the bed drops away under it
	if not is_nan(_was_y) and float(s["depth"]) > 0.3 and c.y < _was_y and _was_y - c.y < 30.0:
		_over += _was_y - c.y
	_over = maxf(0.0, _over - delta * 2.5)
	_was_y = c.y
	if _over > 5.0:
		if live:
			b.damage(clampf(_over * 0.03, 0.15, 0.5), "a waterfall")
		_over = 0.0
		play.note("The water takes you over the edge.")


var _warn_t := 0.0
func _warn(t: String) -> void:
	if Time.get_ticks_msec() * 0.001 < _warn_t:
		return
	_warn_t = Time.get_ticks_msec() * 0.001 + 8.0
	play.note(t)


func _send_rings() -> void:
	var now := Time.get_ticks_msec() * 0.001
	while not _rings.is_empty() and now - float(_rings[0][2]) > 2.6:
		_rings.pop_front()
	if _rings.is_empty() and not _was_rings:
		return
	_was_rings = not _rings.is_empty()
	var a := PackedVector4Array()
	for r in _rings:
		a.append(Vector4(r[0], r[1], now - float(r[2]), r[3]))
	a.resize(8)
	main.ground.mat.set_shader_parameter("ring_p", a)
	main.ground.mat.set_shader_parameter("ring_n", _rings.size())


func _water_close() -> bool:
	var c: Vector3 = main.captain.global_position
	if Vector2(c.x, c.z).distance_to(ValleyMap.POOL) < 46.0 + NEAR or _in_cave():
		return true
	if main.ground.planet != null and main.ground.planet_w(c.x, c.z) >= 1.0:
		for i in 8:
			var q := Vector2(c.x, c.z) + Vector2(18.0 + 30.0 * (i % 2), 0.0).rotated(i * TAU / 8.0)
			if main.ground.planet.ground(q.x, q.y).w > 0.1:
				return true
		return false
	return ValleyMap.creek_on(c.x) and absf(c.z - ValleyMap.creek_z(c.x)) < 10.0 + NEAR


func _any_cold() -> bool:
	for k in st:
		if float(st[k]["cold"]) > 0.3:
			return true
	return false


## what shows on his own YOU page, warn first
func effects() -> Array:
	var out := []
	if main == null or main.cs == null:
		return out
	var s := of(main.cs)
	if float(s["cold"]) > FREEZE:
		out.append(["Freezing", true])
	elif float(s["cold"]) > SHIVER:
		out.append(["Shivering", true])
	if float(s["wet"]) > 0.25 and float(s["line"]) > 0.35:
		out.append(["Soaked" if float(s["line"]) > 1.2 else "Wet", false])
	if float(s.get("dirt", 0.0)) > 0.35:
		out.append(["Muddy boots" if bool(s.get("muddy", false)) else "Dusty boots", false])
	return out


## the captain's own pace and run on this ground (PixelPlay asks each system)
func speed_factor() -> float:
	return pace_cap()


func pace_cap() -> float:
	var p: Vector3 = main.captain.global_position
	var c := cave_at(p)
	if c > 0.0:
		return SWIM_V / 1.9 if c >= SWIM_IN else depth_pace(c)
	var lava = main.get("play").get("lava") if main.get("play") != null else null
	if lava != null and lava.leaping(main.cs):
		return 1.0                                     # loose ground can't hold anyone who is over it
	return pace(p)


func can_run() -> bool:
	return run_ok(main.captain.global_position) and cave_at(main.captain.global_position) < WADE


func save_state() -> Dictionary:
	var s := of(main.cs)
	return {"wet": s["wet"], "line": s["line"], "cold": s["cold"]}


func load_state(d) -> void:
	if not (d is Dictionary) or main.cs == null:
		return
	var s: Dictionary = st.get(main.cs.get_instance_id(), {})
	if s.is_empty():
		s = _new(main.cs)
	for k in ["wet", "line", "cold"]:
		s[k] = float(d.get(k, 0.0))
	s["on"] = true
