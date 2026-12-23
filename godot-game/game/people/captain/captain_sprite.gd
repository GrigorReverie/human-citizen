class_name CaptainSprite
extends Node3D
## The captain (the man, remodel round 7 + round 8 moves) as pre-rendered sprites: 8 directions, colour +
## normal/height + body-part atlases, shown on a quad that faces the fixed camera and lit live. One node any
## scene can add:
##   var cs := CaptainSprite.new(); body.add_child(cs); cs.camera = rig.camera
##   each frame: cs.facing = ground direction; cs.ground / weather / health = what he is in;
##               cs.drive(delta, speed, stance)      (stance 0 stand, 1 kneel / crouch-walk, 2 crawl)
##   clamp his speed with cs.top_speed(normal_top); one-shots: flinch(), slip(), faint(), get_up()
##   clothing: cs.coat (CaptainCoat) wears wet / mud / dust / snow, injuries; call cs.wear(delta, ctx)
## Ground moves: snow, mud (deep), ice, sand, wade, crawl (+ crawlin into it and back out), prone.
## Weather moves: cold_walk / cold_idle, wind_walk / wind_idle, rain_walk, dust_walk, hail_walk, heat_idle, flinch.
## Health moves: limp, arm_walk / arm_idle, bleed_walk / bleed_idle, dizzy_walk / dizzy_idle, headache_idle,
## tired_walk / pant_idle, nausea_idle, faint > down > getup.
## Steep ground (round 9, from BodyState.slope / SlopeGrip): slope_up, slope_down; slope_event(&"slip_up" |
## &"slip_down" | &"fall_fwd" | &"fall_back"); while sliding he lies in slide_fwd / slide_back; slope_get_up(kind).
## Loop lengths match the real stride (STRIDE), so the feet keep to the ground.

const SPRITE := preload("res://shaders/sprite.gdshader")
const GHOST := preload("res://shaders/sprite_ghost.gdshader")
const UNDER := preload("res://shaders/sprite_under.gdshader")
const SHADOW := preload("res://shaders/sprite_shadow.gdshader")
const DIR := "res://people/captain/"
const PXM := 80.0
## The move tables and the picking live in the shared animation library (mechanics/anim/move_book.gd), so the
## captain and every NPC pick moves the same way; these names stay for older callers.
const ONCE := MoveBook.ONCE
const STRIDE := MoveBook.STRIDE
const STRIKES := MoveBook.STRIKES
const FOOT_AT := MoveBook.FOOT_AT
const TOP := MoveBook.TOP
const NO_RUN := MoveBook.NO_RUN
const WALK_OF := MoveBook.WALK_OF
const IDLE_OF := MoveBook.IDLE_OF
const WX_WALK := MoveBook.WX_WALK
const WX_IDLE := MoveBook.WX_IDLE

var camera: Camera3D
var facing := Vector2(1, 0)     # ground direction he looks (world x, z)
var move := "idle"
var torch := false
var indoor := false
var sink := 0.0                 # metres of leg hidden in deep snow / mud / water
var water_sink := 0.0           # how much of sink is water: that part shows faintly through it (see-through water)
var push := 0.7                 # metres drawn towards the camera so the ground plane never cuts him; more when he stands down in a cleared path
var shown := true
var ghost_on := true
var foot_side := 0              # +1 left foot just landed, -1 right, 0 none this frame (for footprints)
var ground: StringName = &""    # &"snow", &"mud", &"ice", &"sand", &"wade", &"swim" or &"" (firm ground)
var weather: StringName = &""   # &"cold", &"wind", &"rain", &"dust", &"hail", &"heat" or &""
var slope: StringName = &""     # &"up" / &"down" on steep ground (SlopeGrip.way)
var health: StringName = &""    # &"leg", &"arm", &"bleed", &"dizzy", &"headache", &"tired", &"sick" or &""
var coat := CaptainCoat.new()   # what his clothes have been through (see captain_coat.gd)
var cave_move := ""              # set by the captain on a cave map: "walk:<posture>", "act:<kind>", "ladder:<ladder|pitch>" ("" = off)
var cave_t := 0.0               # 0..1 through the current climb / jump, or up the ladder / rope
var cave_h := 4.0               # metres of ladder or rope (one hand-over-hand cycle per 0.6 m)
var _t := 0.0
var _once := ""
var _rev := false
var _down := false
var _slide := &""                # &"fwd" / &"back" while sliding down a slope
var _stance := 0
var _sheet := {}
var _tex := {}
var _quads := {}
var _used := {}            # squad only: when each loaded move was last shown (unused ones are let go, phone memory)
var _sweep := 0.0
var _sprite: MeshInstance3D
var _ghost: MeshInstance3D
var _mat: ShaderMaterial
var _gmat: ShaderMaterial
var _was_low := false
var steady_gait := false        # crew/townsfolk: hold a gait (stand/walk/run) through small speed wobbles, no flicker
var _gait := 0                  # steady_gait: 0 standing, 1 walking, 2 running
var _gait_t := 0.0              # steady_gait: seconds in the current gait
var _learned := false
var _slip_cool := 3.0
var _dizzy_cool := 4.0
var _dizzy_amt := 0.0           # 0..1, eases in and out with the dizzy state (camera sway)
var _sway_t := 0.0
var _umat: ShaderMaterial        # the under-water pass (next_pass of _mat)
var _kick := 0.0                # extra camera lurch while a dizzy stumble plays
## real shadows for everyone (Grigor 12-22 NOTE): the shown frame laid on the ground away from the light. The valley
## sets the light each frame: the sun (towards it) and how strong its shadows are, and the lamps for the night
static var sun := Vector3(0.5, 0.6, 0.3)
static var sun_k := 0.85
static var lamps: Array = []          # [position, reach m, power] (the glow lamps near the view)
static var ground_at: Callable         # (x, z) -> ground height, for shadows across slopes
var shadow_on := true
## people's shadows that bend over what they cross (PeopleShadows): sunlit people offer their frame each frame, the
## nearest 8 get a slot and their flat ground card is hidden (the lit surfaces draw their shadow instead)
static var pp_cands: Array = []
static var pp_slot := {}               # instance id -> slot this frame
static var pp_on := true
var _shadow: MeshInstance3D
var _smat: ShaderMaterial


func _ready() -> void:
	_sheet = _packed_sheets()
	_mat = ShaderMaterial.new()
	_mat.shader = SPRITE
	_mat.set_shader_parameter("coat", coat.tex)
	_umat = ShaderMaterial.new()
	_umat.shader = UNDER
	_mat.next_pass = _umat
	_gmat = ShaderMaterial.new()
	_gmat.shader = GHOST
	_gmat.render_priority = 107   # after the leaf cards (104), before the weather air (110): the ghost reads the whole depth buffer
	_sprite = MeshInstance3D.new()
	_sprite.material_override = _mat
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sprite.top_level = true
	add_child(_sprite)
	_ghost = MeshInstance3D.new()
	_ghost.material_override = _gmat
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.top_level = true
	add_child(_ghost)
	_smat = ShaderMaterial.new()
	_smat.shader = SHADOW
	_shadow = MeshInstance3D.new()
	_shadow.material_override = _smat
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.top_level = true
	add_child(_shadow)
	_learn()
	show_frame()


## the moves in sprites.json whose pictures are really in this build (stability round 12-21: the Version 3 phone pack
## carries only idle/walk/run/wade/sand/kneel/crouch, and a missing move such as flinch or slip tried to load and drew
## nothing); read once, shared by every sprite
static var _packed: Dictionary = {}


static func _packed_sheets() -> Dictionary:
	if _packed.is_empty():
		var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "sprites.json"))
		for mv in all:
			if ResourceLoader.exists(DIR + "%s_8_c.png" % mv):
				_packed[mv] = all[mv]
	return _packed


func has_move(mv: String) -> bool:
	return _sheet.has(mv)


func _name_of(mv: String) -> String:
	var o0 := _outfit_now()
	if o0 != "" and _sheet.has(o0 + "/" + mv):
		return o0 + "/" + mv          # a look's own move (the squad's seated and gunner poses)
	if mv in HELD and not _sheet.has(mv):
		mv = "kneel"                  # no seated picture for this look: low in the seat
	if not _sheet.has(mv):
		mv = "walk" if STRIDE.has(mv) and mv != "crouch" else "idle"      # a move not packed yet
	var o := _outfit_now()
	if o != "":
		# a suit's own sheets (people/captain/<outfit>/): a move it has no sheet for plays its walk or idle, so the
		# suit never flips back to his clothes for a moment
		var k := o + "/" + mv
		if _sheet.has(k):
			return k
		return o + "/" + ("walk" if STRIDE.has(mv) and mv != "crouch" and mv != "kneel" else "idle")
	return mv + "_t" if torch and _sheet.has(mv + "_t") else mv


## what he (or a crewmate, by its "outfit" meta) has on that has its own sheets: "" = clothes
## Grigor 12-22 22:10Z, three steps per suit: "<suit>_helm" = the helmet over his clothes, "<suit>_top" = torso and
## helmet over his cargo pants and boots, "<suit>" = the whole suit (V3Kit.sprite_outfit picks one from what he wears)
const OUTFITS := ["suit", "armour", "hazmat", "suit_top", "armour_top", "hazmat_top", "suit_helm", "armour_helm", "hazmat_helm"]
const CREW_LOOKS := ["crew_ines", "crew_tomas", "crew_odile", "crew_mira", "crew_sefu", "crew_rook", "crew_kaia"]
var outfit := ""


func _outfit_now() -> String:
	var o := outfit
	if has_meta("outfit"):
		o = String(get_meta("outfit"))
		if o == "clothes":
			o = ""
	if o == "" and has_meta("crew"):
		# the squad's own looks (Grigor 12-22 23:42Z: "too similar ... more detailed and interesting"): their work
		# clothes are their own sheets, people/captain/crew_<name>/; suits stay the shared ones
		var c := "crew_" + String(get_meta("crew")).to_lower()
		if CREW_LOOKS.has(c) and OutfitPack.available(c) and _outfit_packed(c):
			return c
		return ""
	if o == "" or not OUTFITS.has(o):
		return ""
	if not OutfitPack.available(o) or not _outfit_packed(o):
		return ""
	return o


static var _outfits_read := {}


## read people/captain/<outfit>/sprites.json once into the shared sheet table as "<outfit>/<move>" (only moves whose
## pictures are in this build)
static func _outfit_packed(o: String) -> bool:
	if _outfits_read.has(o):
		return _outfits_read[o]
	var ok := false
	var path := DIR + o + "/sprites.json"
	if FileAccess.file_exists(path):
		var all = JSON.parse_string(FileAccess.get_file_as_string(path))
		if all is Dictionary:
			for mv in all:
				if ResourceLoader.exists(DIR + o + "/%s_8_c.png" % mv):
					_packed[o + "/" + mv] = all[mv]
					ok = ok or mv == "idle"
	_outfits_read[o] = ok
	return ok


func _load(mv: String) -> void:
	if _tex.has(mv):
		return
	var p: Texture2D = null
	if ResourceLoader.exists(DIR + "%s_8_p.png" % mv):
		p = load(DIR + "%s_8_p.png" % mv)
	_tex[mv] = [load(DIR + "%s_8_c.png" % mv), load(DIR + "%s_8_n.png" % mv), p]
	var q := QuadMesh.new()
	q.size = Vector2(float(_sheet[mv]["cw"]), float(_sheet[mv]["ch"])) / float(_sheet[mv].get("pxm", PXM))
	_quads[mv] = q


## squad sheets are let go 20 s after they were last shown (each person has their own look now: seven full sets would
## not fit the phone's video memory; idle stays)
func _let_go(mv: String) -> void:
	var now := Time.get_ticks_msec() * 0.001
	_used[mv] = now
	if now - _sweep < 4.0:
		return
	_sweep = now
	for k in _tex.keys():
		if k != mv and not String(k).ends_with("idle") and now - float(_used.get(k, 0.0)) > 20.0:
			_tex.erase(k)
			_quads.erase(k)
			_used.erase(k)


## wound centres: where each body part sits, from the front-facing idle frame's part picture
func _learn() -> void:
	if _learned or not _sheet.has("idle") or not ResourceLoader.exists(DIR + "idle_8_p.png"):
		return
	var tex: Texture2D = load(DIR + "idle_8_p.png")
	var img := tex.get_image()
	if img == null:
		return
	if img.is_compressed():
		img.decompress()
	var sh: Dictionary = _sheet["idle"]
	coat.learn_parts(img, Rect2i(0, 0, int(sh["cw"]), int(sh["ch"])))
	_learned = true


## switch the looping move; moving moves keep their place in the stride
## held poses only some looks have (the squad's, Grigor 12-22 NOTE in the rover)
const HELD := ["sit", "gun"]


## this look has its own picture for a held pose
func has_held(mv: String) -> bool:
	var o := _outfit_now()
	return o != "" and _sheet.has(o + "/" + mv)


func play(mv: String) -> void:
	if not _sheet.has(mv) and not mv in HELD:
		mv = ("crouch" if mv == "crawl" else "walk") if STRIDE.has(mv) else ("kneel" if mv == "prone" else "idle")
	if _once != "" or mv == move:
		return
	var keep := STRIDE.has(mv) and STRIDE.has(move)
	var k := _t / float(_sheet[_name_of(move)]["n"]) if _sheet.has(_name_of(move)) else 0.0
	move = mv
	_t = k * float(_sheet[_name_of(mv)]["n"]) if keep else 0.0


## play a move once (jump, press, kneelin, crawlin, slip, flinch, faint, getup), then go back to the loop;
## backwards = play it in reverse (crawlin backwards = from prone back up to standing)
func play_once(mv: String, backwards := false) -> void:
	if _once == mv or not _sheet.has(mv):
		return
	_once = mv
	_rev = backwards
	_t = 0.0


func busy() -> bool:
	return _once != ""


func is_down() -> bool:
	return _down or _once == "faint" or _once == "getup" or _slide != &"" or _once in HOLD_ONCE


## one-shots that hold him where he is (no walking until they finish)
const HOLD_ONCE := ["slope_slip", "fall_fwd", "fall_back", "getup_fwd", "getup_back"]


## steep ground (SlopeGrip events): a slip he catches, or a fall into a slide that lasts until slope_get_up()
func slope_event(ev: StringName) -> void:
	if _down:
		return
	match ev:
		&"slip_up":
			if _once == "":
				play_once(MoveBook.resolve("slope_slip", has_move))
		&"slip_down":
			if _once == "":
				play_once("slip")
		&"fall_fwd", &"fall_back":
			var k := &"fwd" if ev == &"fall_fwd" else &"back"
			_slide = k
			_once = ""
			play_once(MoveBook.resolve(MoveBook.SLIDES[k][0], has_move))
			move = MoveBook.resolve(MoveBook.SLIDES[k][1], has_move)


func slope_get_up(kind: StringName) -> void:
	if _slide == &"":
		return
	_slide = &""
	_once = ""
	play_once(MoveBook.resolve(MoveBook.SLIDES[kind][2], has_move))
	move = "idle"


func sliding() -> bool:
	return _slide != &""


## thunder, a hail stone, a near miss: a short duck
func flinch() -> void:
	if _once == "" and not _down and _stance == 0:
		play_once("flinch")


## lose footing on ice (the slip is his to recover from)
func slip() -> void:
	if _once == "" and not _down and _stance == 0:
		play_once("slip")


## collapse: buckle, sit, fall back; he stays down until get_up()
func faint() -> void:
	if _down:
		return
	_down = true
	_once = ""
	play_once("faint")
	move = "down"


func get_up() -> void:
	if not _down:
		return
	_down = false
	_once = ""
	play_once("getup")
	move = "idle"


## the top speed this ground, weather and health allow, given his normal top speed
func top_speed(normal: float, stance := 0) -> float:
	if is_down():
		return 0.0
	var mv := _walk_move(stance, normal)
	var top := minf(normal, float(TOP.get(mv, normal)))
	return minf(top, 0.4) if _once == "dizzy_stumble" else top


func _state(stance: int, speed: float) -> Dictionary:
	return {"stance": stance, "speed": speed, "ground": ground, "weather": weather, "health": health, "slope": slope}


func _walk_move(stance: int, speed: float) -> String:
	return MoveBook.walk_move(_state(stance, speed), has_move)


func _idle_move(stance: int) -> String:
	return MoveBook.idle_move(_state(stance, 0.0), has_move)


## pick the move from speed, stance, ground, weather and health, and advance it
func drive(delta: float, speed: float, stance := 0) -> void:
	if cave_move != "" and _drive_cave(delta, speed, stance):
		return
	if _down or _once == "faint" or _once == "getup" or _slide != &"" or _once in HOLD_ONCE:
		advance(delta, 0.0)
		return
	# crawling: get down onto the belly first, and back up the same way
	if stance == 2 and _stance != 2:
		play_once("crawlin")
		move = "prone"
	elif stance != 2 and _stance == 2:
		play_once("crawlin", true)
		move = "idle" if stance == 0 else "kneel"
	_stance = stance
	var low := stance == 1
	if low and not _was_low and speed < 0.15:
		play_once("kneelin")
	_was_low = low
	var pick := speed
	var moving := speed > (0.06 if stance == 2 else 0.15)
	if steady_gait:
		# two thresholds and a short hold: someone keeping pace at about the walk/run line (or barely moving)
		# stays in one gait instead of flicking between run and walk, or walk and stand, every few frames
		_gait_t += delta
		var g := 0
		if _gait == 0:
			g = 1 if speed > 0.15 else 0
		else:
			g = 1 if speed > 0.04 else 0
		if g == 1:
			g = 2 if speed > (1.9 if _gait == 2 else 2.6) else 1
		if g != _gait and (_gait_t >= 0.3 or g == 0 and speed < 0.01):
			_gait = g
			_gait_t = 0.0
		moving = _gait > 0
		pick = 3.0 if _gait == 2 else minf(speed, 2.0)
	if moving:
		play(_walk_move(stance, pick))
	else:
		play(_idle_move(stance))
	# ice: hurrying or turning hard on it can take his feet away
	_slip_cool -= delta
	if ground == &"ice" and stance == 0 and speed > 0.6 and _slip_cool <= 0.0:
		_slip_cool = 1.0
		if randf() < 0.06 * speed:
			slip()
			_slip_cool = 6.0
	_dizzy(delta, speed, stance)
	advance(delta, speed)


## cave moves (Traverse): climbs, jumps and drops play their move scrubbed by how far through they are; ladders and
## ropes cycle with the height climbed; a squeeze shuffles sideways. Returns false to let the normal walk run.
## Moves not rendered yet fall back to the nearest one there is (jump for hops and drops, kneel-in for climbs).
func _drive_cave(delta: float, speed: float, stance: int) -> bool:
	var kv := cave_move.split(":")
	var kind := kv[1] if kv.size() > 1 else ""
	var mv := ""
	var scrub := -1.0
	if kv[0] == "act":
		var mvk := kv[2] if kv.size() > 2 else ""
		if mvk != "" and _sheet.has(mvk.trim_suffix("<")):
			# captain thread cave moves (hop_down, ledge_down, ladder_on, ladder_top), "<" = played backwards
			mv = mvk.trim_suffix("<")
			scrub = 1.0 - clampf(cave_t, 0.0, 1.0) if mvk.ends_with("<") else clampf(cave_t, 0.0, 1.0)
		elif kind in ["jump", "hop", "drop"]:
			mv = "jump"
			scrub = cave_t if kind == "jump" else 0.35 + 0.65 * cave_t
		elif kind in ["climb", "haul"]:
			mv = ("haul" if kind == "haul" and _sheet.has("haul") else "climb") if _sheet.has("climb") else "kneelin"
			scrub = cave_t
		elif kind in ["rig", "unrig"]:
			# kneel at the bolt, tie off, throw the coil; taking the rope back plays it backwards
			mv = "rig" if _sheet.has("rig") else "kneel"
			scrub = clampf(cave_t, 0.0, 1.0) if kind == "rig" else 1.0 - clampf(cave_t, 0.0, 1.0)
		else:
			return false
	elif kv[0] == "ladder":
		mv = ("ladder_rope" if kind == "ladder" else "rope")       # cave ladders are hand-made rope ladders (14:13Z 12-14)
		if not _sheet.has(mv):
			mv = "ladder" if _sheet.has("ladder") else "idle"     # MoveBook fallback: ladder_rope -> ladder
		if _sheet.has(mv) and mv != "idle":
			var n := float(_sheet[mv]["n"])
			scrub = fposmod(cave_t * cave_h / 0.6, 1.0)
	elif kind == "squeeze" and _sheet.has("squeeze"):
		_once = ""
		_stance = 1
		play("squeeze")
		if speed > 0.05:
			advance(delta, speed)                      # one shuffle per 0.5 m (STRIDE), prints at each foot set down
		else:
			show_frame()
		return true
	else:
		return false
	_once = ""
	_rev = false
	if not _sheet.has(mv):
		mv = "idle"
	move = mv
	_stance = 0 if kv[0] != "act" else _stance
	if scrub >= 0.0:
		var n2 := float(_sheet[_name_of(mv)]["n"])
		_t = clampf(scrub, 0.0, 0.999) * n2
		foot_side = 0
		show_frame()
	else:
		advance(delta, 0.0)
	return true


## dizzy: now and then a lurch and catch step while walking, or a hand to the forehead while standing (not every loop)
func _dizzy(delta: float, speed: float, stance: int) -> void:
	if _once == "flinch" and speed > 0.6:
		_once = ""                                      # (Grigor 2026-12-13) moving on cancels a flinch: it never fights a walk
	if _once == "dizzy_touch" and speed > 0.3:
		_once = ""                                      # walking off cancels the hand to the head
	if health != &"dizzy" or stance != 0 or _down:
		_dizzy_cool = maxf(_dizzy_cool, 3.0)
		return
	_dizzy_cool -= delta
	if _dizzy_cool > 0.0 or _once != "":
		return
	if speed > 0.4:
		play_once("dizzy_stumble")
		_dizzy_cool = randf_range(5.0, 11.0)
	else:
		if randf() < 0.45:
			play_once("dizzy_touch")
		_dizzy_cool = randf_range(7.0, 14.0)


## a small camera sway while he is dizzy (the camera rig adds it): offset in metres on the ground plane + roll (rad)
func cam_sway(delta: float) -> Vector4:
	_dizzy_amt = move_toward(_dizzy_amt, 1.0 if health == &"dizzy" and not _down else 0.0, delta * 0.5)
	_kick = move_toward(_kick, 1.0 if _once == "dizzy_stumble" else 0.0, delta * (3.0 if _once == "dizzy_stumble" else 1.2))
	if _dizzy_amt <= 0.0 and _kick <= 0.0:
		return Vector4.ZERO
	_sway_t += delta
	var t := _sway_t
	var a := _dizzy_amt
	var x := (0.10 * sin(t * 0.71) + 0.035 * sin(t * 1.93 + 1.0)) * a
	var z := (0.08 * cos(t * 0.53) + 0.03 * sin(t * 1.37)) * a
	# the stumble lurches to his right: push the view the same way for a moment
	var right := Vector2(-facing.y, facing.x).normalized()
	x += right.x * 0.18 * _kick
	z += right.y * 0.18 * _kick
	var roll := deg_to_rad(0.6 * sin(t * 0.61) * a + 0.8 * _kick)
	return Vector4(x, 0.0, z, roll)


func advance(delta: float, speed := 0.0) -> void:
	foot_side = 0
	var mv := _once if _once != "" else move
	var sh: Dictionary = _sheet[_name_of(mv)]
	var n := float(sh["n"])
	var before := _t
	if STRIDE.has(mv) and speed > 0.0 and _once == "":
		_t += delta * speed / float(STRIDE[mv]) * n          # feet match the ground: one loop per stride
	else:
		_t += delta * float(sh["fps"]) * (1.5 if _once == "flinch" else 1.0)    # a quick duck, less intrusive
	if _once != "" and _t >= n:
		var was := _once
		_once = ""
		_rev = false
		_t = 0.0
		if was == "faint":
			move = "down"
	elif STRIDE.has(mv) and _once == "":
		var a := fposmod(before / n, 1.0)
		var b := fposmod(_t / n, 1.0)
		for s in STRIKES.get(mv, [[0.0, 1], [0.5, -1]]):
			var ph: float = s[0]
			if (ph > a or ph <= b) if b < a else (a < ph and ph <= b):
				foot_side = s[1]
	show_frame()


## feed the clothes what he is in and doing (see CaptainCoat.update for ctx keys)
func wear(delta: float, ctx: Dictionary) -> void:
	coat.update(delta, ctx)


func show_frame() -> void:
	var mv := _name_of(_once if _once != "" else move)
	_load(mv)
	if has_meta("crew"):
		_let_go(mv)
	var sh: Dictionary = _sheet[mv]
	var n := int(sh["n"])
	var f := int(_t)
	if mv.begins_with("idle") or mv.begins_with("kneel") and not mv.begins_with("kneelin"):
		var k := f % (2 * n - 2)             # ping-pong: breathing
		f = k if k < n else 2 * n - 2 - k
	else:
		f = mini(f, n - 1) if _once != "" else f % n
	if _once != "" and _rev:
		f = n - 1 - f
	var cam_basis := Basis.IDENTITY
	if camera:
		cam_basis = camera.global_basis
	else:
		cam_basis = Basis(Vector3.UP, deg_to_rad(-45.0)) * Basis(Vector3.RIGHT, deg_to_rad(-35.0))
	var right := Vector3(cam_basis.x.x, 0, cam_basis.x.z).normalized()
	var fwd := Vector3(-cam_basis.z.x, 0, -cam_basis.z.z).normalized()
	var d3 := Vector3(facing.x, 0, facing.y)
	var row := posmod(roundi(atan2(-d3.dot(right), -d3.dot(fwd)) / (PI / 4.0)), 8)
	var tex: Array = _tex[mv]
	var cw := float(sh["cw"])
	var ch := float(sh["ch"])
	# sheet size in the sheet's own pixels (n frames across, 8 headings down), not the texture's: the colour sheets
	# are stored at half size since 12-21 (lean: a quarter of the video memory), like the normal and part sheets
	var tw := cw * float(sh["n"])
	var thh := ch * 8.0
	var fr := Vector4(f * cw / tw, row * ch / thh, cw / tw, ch / thh)
	var foot := global_position
	var pxm := float(sh.get("pxm", PXM))      # the squad's own sheets are drawn at a lower density
	var off := cam_basis.x * ((cw * 0.5 - float(sh["ax"])) / pxm) + cam_basis.y * ((float(sh["ay"]) - ch * 0.5) / pxm)
	for mi in [_sprite, _ghost]:
		mi.mesh = _quads[mv]
		mi.global_transform = Transform3D(cam_basis, foot + off)
		mi.visible = shown
	_ghost.visible = shown and ghost_on
	_place_shadow(mv, sh, tex[0], fr, foot, cam_basis)
	_mat.set_shader_parameter("col", tex[0])
	_mat.set_shader_parameter("nrm", tex[1])
	_mat.set_shader_parameter("prt", tex[2])
	_mat.set_shader_parameter("prt_lin", tex[2])
	_mat.set_shader_parameter("has_prt", 1.0 if tex[2] != null else 0.0)
	_mat.set_shader_parameter("frame", fr)
	_mat.set_shader_parameter("foot", foot)
	_mat.set_shader_parameter("indoor", 1.0 if indoor else 0.0)
	_mat.set_shader_parameter("sink", sink)
	_mat.set_shader_parameter("inj", PackedVector4Array(coat.inj))
	var cs := PackedVector4Array()
	for c in coat.centre:
		cs.append(Vector4(c.x, c.y, c.z, 0.0))
	_mat.set_shader_parameter("ctr", cs)
	_mat.set_shader_parameter("snow_top", coat.snow_top)
	_mat.set_shader_parameter("grime", coat.grime)
	var mc := coat.mud_col.srgb_to_linear()
	var dc := coat.dust_col.srgb_to_linear()
	_mat.set_shader_parameter("mud_col", Vector3(mc.r, mc.g, mc.b))
	_mat.set_shader_parameter("dust_col", Vector3(dc.r, dc.g, dc.b))
	_mat.set_shader_parameter("push", push)
	_umat.set_shader_parameter("col", tex[0])
	_umat.set_shader_parameter("nrm", tex[1])
	_umat.set_shader_parameter("frame", fr)
	_umat.set_shader_parameter("foot", foot)
	_umat.set_shader_parameter("sink", sink)
	_umat.set_shader_parameter("under", minf(water_sink, sink) if (not indoor or cave_move == "" and water_sink > 0.0) else 0.0)   # (cave pools too)
	_umat.set_shader_parameter("push", push)
	_gmat.set_shader_parameter("col", tex[0])
	_gmat.set_shader_parameter("nrm", tex[1])
	_gmat.set_shader_parameter("sink", sink)
	_gmat.set_shader_parameter("frame", fr)
	_gmat.set_shader_parameter("push", push)   # same as the sprite, or in deep snow (push up to 2+ m) his own body reads as "in front"


## the shadow card: the frame's picture height run out along the light over the ground (a standing picture seen from
## the camera's 35 degrees is cos(35) of the person's real height), tilted to the ground at its tip
func _place_shadow(mv: String, sh: Dictionary, col: Texture2D, fr: Vector4, foot: Vector3, cam_basis: Basis) -> void:
	if _shadow == null:
		return
	var L := sun
	var k := sun_k
	var sunlit := 1.0
	if k < 0.05 or L.y < 0.06 or indoor:
		# no sun on them: the brightest lamp near their feet casts it (fading out towards the lamp's reach)
		var best := 0.0
		for l in lamps:
			var lp: Vector3 = l[0]
			var dd := Vector2(lp.x - foot.x, lp.z - foot.z).length()
			var reach: float = l[1]
			if dd < 0.6 or dd > reach:
				continue
			var st: float = float(l[2]) * pow(1.0 - dd / reach, 2.0)
			if st > best:
				best = st
				L = (lp - foot).normalized()
		k = clampf(best * 0.9, 0.0, 0.7)
		sunlit = 0.0
	if not shown or not shadow_on or k < 0.03:
		_shadow.visible = false
		return
	var right := Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
	var cos_e := maxf(cam_basis.y.y, 0.3)
	var ly := maxf(L.y, 0.12)
	var run := Vector3(-L.x, 0.0, -L.z) / ly / cos_e          # ground run per metre of picture height
	var rl := run.length()
	if rl > 3.2:
		run *= 3.2 / rl
	var pxm := float(sh.get("pxm", PXM))
	var cw := float(sh["cw"]) / pxm
	var ch := float(sh["ch"]) / pxm
	var cx := cw * 0.5 - float(sh["ax"]) / pxm
	var cy := float(sh["ay"]) / pxm - ch * 0.5
	var tip := foot + run * float(sh["ay"]) / pxm
	if ground_at.is_valid():
		var gy: float = ground_at.call(tip.x, tip.z)
		if absf(gy - foot.y) < 3.0:
			run.y = (gy - foot.y) / maxf(float(sh["ay"]) / pxm, 0.1)
	# the picture's width lies across the light (a side light would otherwise squash it to a line)
	var side := right
	if rl > 0.05:
		var perp := Vector3(-run.z, 0.0, run.x).normalized()
		if perp.dot(right) < 0.0:
			perp = -perp
		side = right.lerp(perp, clampf((rl - 0.05) / 0.3, 0.0, 1.0)).normalized()
	right = side
	if pp_on and sunlit > 0.5:
		pp_cands.append([get_instance_id(), foot, col, fr, sh, k])
		if pp_slot.has(get_instance_id()):
			_shadow.visible = false
			return
	var b := Basis(right, run, Vector3.UP)
	_shadow.mesh = _quads[mv]
	_shadow.global_transform = Transform3D(b, foot + right * cx + run * cy + Vector3(0.0, 0.04, 0.0))
	_shadow.visible = true
	_smat.set_shader_parameter("col", col)
	_smat.set_shader_parameter("frame", fr)
	_smat.set_shader_parameter("k", k)
	_smat.set_shader_parameter("sunlit", sunlit)
	_smat.set_shader_parameter("fade_len", clampf(1.6 / maxf(rl, 0.01), 0.0, 1.0))

