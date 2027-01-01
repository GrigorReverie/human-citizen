class_name MoveBook
extends RefCounted
## The shared move catalogue for the captain AND every NPC (Grigor RULE 2026-12-13 06:47Z: one animation library
## for captain + NPCs, both ways). A move is a name ("wade", "wind_walk", "flinch" ...); each rig (the captain's
## sprites, the greybox people, later NPC sprites) draws the moves it has and falls back along FALLBACK for the
## rest, so any move made for one rig is picked for every other the moment that rig gets its art.
##
##   var mv := MoveBook.walk_move(state, has)   # state: {stance, speed, ground, weather, health}
##   var mv := MoveBook.idle_move(state, has)   # has: Callable(move) -> bool, what this rig can draw
##   MoveBook.top_speed(mv, normal)             # the pace each move is made for
##   MoveBook.STRIDE / STRIKES / FOOT_AT        # loop lengths and heel strikes (footprints land under the heel)
##
## Picking order (captain round 8): down > crawl > swim > steep slope > snow / mud / wade > ice > health walk > run >
## weather walk > sand > walk.
## Steep ground (round 9, SlopeGrip): slope_up / slope_down walks; slope_slip (catches himself on a knee and both
## hands going up; going down the ice slip is used), fall_fwd > slide_fwd > getup_fwd (belly, facing up the slope),
## fall_back > slide_back > getup_back (on his back, facing down). Drawn on a 30 degree slope.

## moves that play once and hand back
const ONCE := ["jump", "press", "kneelin", "crawlin", "slip", "flinch", "faint", "getup", "dizzy_touch", "dizzy_stumble", "wave", "point", "pickup", "drink", "med", "teeter",
		"slope_slip", "fall_fwd", "fall_back", "getup_fwd", "getup_back",
		"hop_down", "ledge_down", "ladder_on", "ladder_top", "ladder_side", "sit_down"]
## moves a body lies in while it slides down a slope (held until the slide stops, like "down")
const SLIDES := {&"fwd": ["fall_fwd", "slide_fwd", "getup_fwd"], &"back": ["fall_back", "slide_back", "getup_back"]}
## Crouched, everyone has three paces (Grigor 12-30: "I move slow but I want to also be able to move a bit faster ... if I
## drag far out ... get up, run and when I stop or slow down go back into crouch. The npc and squad mates should have the
## same dynamic"): the slow crouch, over LOW_FAST the faster one ("lowrun", bent double), and over LOW_UP they get up and
## run; slowing under LOW_DOWN puts them back down. CaptainSprite.drive() holds whoever it draws to this.
const LOW_FAST := 1.45
const LOW_UP := 2.75
const LOW_DOWN := 2.4
## metres covered by one loop of each moving move
const STRIDE := {"ladder_rope": 0.6, "walk": 1.552, "run": 2.364, "crouch": 0.90, "snow": 1.10, "mud": 1.00, "ice": 0.80, "sand": 1.28,
		"wade": 1.02, "crawl": 0.30, "cold_walk": 1.25, "wind_walk": 1.28, "rain_walk": 1.55, "dust_walk": 1.30,
		"hail_walk": 1.45, "tired_walk": 1.12, "limp": 1.00, "arm_walk": 1.35, "dizzy_walk": 2.10, "bleed_walk": 1.12, "swim": 0.9,
		"slope_up": 0.92, "slope_down": 0.80, "squeeze": 0.5, "carry": 1.20, "lowrun": 1.56, "g_lowrun": 1.56,
		"g_walk": 1.10, "g_rwalk": 1.45, "g_run": 2.364, "g_crouch": 0.90}      # weapon in hand (WeaponBook)
## cave moves: the body travels along a curve while the move plays (CaveMove in mechanics/cave_moves.gd)
## heel strikes in each loop: [phase, foot] (+1 left, -1 right); crawl drags, no prints
const STRIKES := {"limp": [[0.0, 1], [0.60, -1]], "dizzy_walk": [[0.0, 1], [0.25, -1], [0.5, 1], [0.75, -1]], "crawl": [], "swim": [], "squeeze": [[0.42, 1], [0.92, -1]]}
## where the ankle lands at a heel strike: metres ahead of the body, metres to the side (for footprints)
const FOOT_AT := {"walk": Vector2(0.42, 0.085), "run": Vector2(0.27, 0.06), "crouch": Vector2(0.26, 0.10),
		"snow": Vector2(0.32, 0.105), "mud": Vector2(0.32, 0.10), "ice": Vector2(0.24, 0.12), "sand": Vector2(0.38, 0.09),
		"wade": Vector2(0.32, 0.10), "cold_walk": Vector2(0.36, 0.075), "wind_walk": Vector2(0.38, 0.085),
		"rain_walk": Vector2(0.42, 0.085), "dust_walk": Vector2(0.37, 0.085), "hail_walk": Vector2(0.38, 0.085),
		"tired_walk": Vector2(0.35, 0.085), "limp": Vector2(0.32, 0.09), "arm_walk": Vector2(0.38, 0.085),
		"dizzy_walk": Vector2(0.34, 0.11), "bleed_walk": Vector2(0.34, 0.085),
		"carry": Vector2(0.32, 0.10), "slope_up": Vector2(0.27, 0.10), "slope_down": Vector2(0.26, 0.115),
		"squeeze": Vector2(0.14, 0.02), "g_walk": Vector2(0.30, 0.10), "g_rwalk": Vector2(0.38, 0.09), "g_run": Vector2(0.27, 0.06),
		"g_crouch": Vector2(0.26, 0.10), "lowrun": Vector2(0.30, 0.105), "g_lowrun": Vector2(0.30, 0.105)}
## top walking speed (m/s) each move is made for; the game slows the body to this
const TOP := {"snow": 0.72, "mud": 0.80, "ice": 1.05, "sand": 1.25, "wade": 0.85, "swim": 0.6, "crawl": 0.512, "crouch": 1.3, "lowrun": 2.5,
		"limp": 0.95, "bleed_walk": 1.05, "dizzy_walk": 0.85, "tired_walk": 1.0, "arm_walk": 1.45, "cold_walk": 1.3,
		"wind_walk": 1.15, "hail_walk": 1.5, "dust_walk": 1.2,
		"slope_up": 0.85, "slope_down": 1.0}
## health states that stop running
const NO_RUN := [&"leg", &"bleed", &"dizzy", &"tired", &"faint"]
const WALK_OF := {&"leg": "limp", &"arm": "arm_walk", &"bleed": "bleed_walk", &"dizzy": "dizzy_walk",
		&"tired": "tired_walk", &"sick": "tired_walk"}
const IDLE_OF := {&"arm": "arm_idle", &"bleed": "bleed_idle", &"dizzy": "dizzy_idle", &"headache": "headache_idle",
		&"tired": "pant_idle", &"sick": "nausea_idle"}
const WX_WALK := {&"cold": "cold_walk", &"wind": "wind_walk", &"rain": "rain_walk", &"dust": "dust_walk", &"hail": "hail_walk"}
const WX_IDLE := {&"cold": "cold_idle", &"wind": "wind_idle", &"dust": "wind_idle", &"heat": "heat_idle"}
## what a rig shows when it doesn't have a move yet (walked until it reaches one it has)
const FALLBACK := {"swim": "wade", "tread": "idle", "wade": "walk", "snow": "walk", "mud": "walk", "ice": "walk",
		"sand": "walk", "run": "walk", "crouch": "walk", "lowrun": "crouch", "crawl": "crouch", "prone": "kneel", "kneel": "idle",
		"cold_walk": "walk", "wind_walk": "walk", "rain_walk": "walk", "dust_walk": "wind_walk", "hail_walk": "rain_walk",
		"cold_idle": "idle", "wind_idle": "idle", "heat_idle": "idle", "limp": "walk", "arm_walk": "walk",
		"bleed_walk": "limp", "dizzy_walk": "walk", "tired_walk": "walk", "arm_idle": "idle", "bleed_idle": "idle",
		"dizzy_idle": "idle", "headache_idle": "idle", "pant_idle": "idle", "nausea_idle": "idle",
		"flinch": "idle", "slip": "idle",
		"slope_up": "snow", "slope_down": "ice", "slope_slip": "slip", "fall_fwd": "slip", "fall_back": "faint",
		"slide_fwd": "prone", "slide_back": "down", "getup_fwd": "getup", "getup_back": "getup",
		"hop_down": "jump", "ledge_down": "jump", "ladder_on": "ladder", "ladder_top": "ladder", "ladder_side": "ladder", "sit_down": "kneel", "seated": "kneel", "ladder_rope": "ladder", "ladder": "idle", "wave": "idle", "point": "idle", "look_around": "idle", "sit": "idle",
		"talk": "idle", "pickup": "idle", "drink": "idle", "med": "idle", "work": "kneel", "rest": "kneel", "carry": "walk", "carry_idle": "idle", "teeter": "idle"}
## which moves each rig has art for today (both ways: a move in one list is wanted in the others)
const RIGS := {
	"captain": "people/captain/sprites.json (all moves above except wave, point, look_around, sit)",
	"greybox": "scripts/body.gd Body.POSES (people until their 8-direction sprites are rendered)",
}


## the move for a body that is moving. state keys: stance (0/1/2), speed (m/s), ground, weather, health (StringName)
static func walk_move(state: Dictionary, has := Callable()) -> String:
	var stance: int = state.get("stance", 0)
	var ground: StringName = state.get("ground", &"")
	var weather: StringName = state.get("weather", &"")
	var health: StringName = state.get("health", &"")
	var speed: float = state.get("speed", 0.0)
	var mv := "walk"
	if stance == 2:
		mv = "crawl"
	elif stance == 1:
		mv = "lowrun" if speed > LOW_FAST else "crouch"
	elif ground == &"swim":
		mv = "swim"
	elif state.get("slope", &"") == &"up":
		mv = "slope_up"
	elif state.get("slope", &"") == &"down":
		mv = "slope_down"
	elif ground in [&"snow", &"mud", &"wade"]:
		mv = String(ground)
	elif ground == &"ice":
		mv = "ice"
	elif WALK_OF.has(health):
		mv = WALK_OF[health]
	elif speed > 2.4 and not health in NO_RUN:
		mv = "run"
	elif WX_WALK.has(weather):
		mv = WX_WALK[weather]
	elif ground == &"sand":
		mv = "sand"
	return resolve(mv, has)


## the move for a body standing still
static func idle_move(state: Dictionary, has := Callable()) -> String:
	var stance: int = state.get("stance", 0)
	var ground: StringName = state.get("ground", &"")
	var weather: StringName = state.get("weather", &"")
	var health: StringName = state.get("health", &"")
	var mv := "idle"
	if stance == 2:
		mv = "prone"
	elif stance == 1:
		mv = "kneel"
	elif ground == &"swim":
		mv = "tread"
	elif IDLE_OF.has(health):
		mv = IDLE_OF[health]
	elif WX_IDLE.has(weather):
		mv = WX_IDLE[weather]
	return resolve(mv, has)


## the nearest move this rig has: the move itself, else its fallbacks in turn
static func resolve(mv: String, has := Callable()) -> String:
	if not has.is_valid():
		return mv
	var guard := 0
	while not has.call(mv) and FALLBACK.has(mv) and guard < 8:
		mv = FALLBACK[mv]
		guard += 1
	return mv


static func top_speed(mv: String, normal: float) -> float:
	return minf(normal, float(TOP.get(mv, normal)))
