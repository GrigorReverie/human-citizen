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
## Weapons (WeaponBook): cs.weapon = "kestrel" (carried: the holster shows on every move), cs.drawn, cs.aiming,
## cs.reload_k (0..1 through a reload, -1 = none); cs.gun_fire() kicks; cs.muzzle() = where the barrel ends in the world.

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
var snow_in := Vector3.ZERO    # in deep snow (V3Surface): metres of snow lying there, how far the soles are below its top, half the width he digs
var snow_line := Vector2.ZERO  # snow caked on everyone but the captain: up to x m, how thick 0..1
var push := 0.7                 # metres drawn towards the camera so the ground plane never cuts him; more when he stands down in a cleared path
var shown := true
var ghost_on := true
var foot_side := 0              # +1 left foot just landed, -1 right, 0 none this frame (for footprints)
var ground: StringName = &""    # &"snow", &"mud", &"ice", &"sand", &"wade", &"swim" or &"" (firm ground)
var weather: StringName = &""   # &"cold", &"wind", &"rain", &"dust", &"hail", &"heat" or &""
var slope: StringName = &""     # &"up" / &"down" on steep ground (SlopeGrip.way)
var health: StringName = &""    # &"leg", &"arm", &"bleed", &"dizzy", &"headache", &"tired", &"sick" or &""
var coat := CaptainCoat.new()   # what his clothes have been through (see captain_coat.gd)
var cave_move := ""              # set by the captain on a cave map: "walk:<posture>", "act:<kind>", "ladder:<ladder|steel|pitch>" ("" = off)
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
var _now := 0.0               # this sprite's own clock (game seconds)
var _sprite: MeshInstance3D
var _ghost: MeshInstance3D
var _mat: ShaderMaterial
var _gmat: ShaderMaterial
var _was_low := false
var steady_gait := false        # crew/townsfolk: hold a gait (stand/walk/run) through small speed wobbles, no flicker
var _gait := 0                  # steady_gait: 0 standing, 1 walking, 2 running
var _gait_t := 0.0              # steady_gait: seconds in the current gait
var weapon := ""                 # what he carries (WeaponBook.KINDS), "" = nothing: no holster either
var drawn := false              # he wants it in his hand (draws and puts it away by himself)
var aiming := false             # up at arm's length; otherwise held low and ready
var reload_k := -1.0            # 0..1 through a reload, -1 = not reloading
var _gun_out := false
var _kick_t := 0.0              # seconds left of the kick (or of a hit he takes)
var _warm: Array = []           # weapon moves still to load after the draw, one at a time (no hitch)
var _warm_t := 0.0
var _hol: MeshInstance3D        # the holster layer
var _hmat: ShaderMaterial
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
static var lamp_k := 0.9               # how dark a person's shadow under a lamp is
static var lamps: Array = []          # [position, reach m, power] (the glow lamps near the view)
static var ground_at: Callable         # (x, z) -> ground height, for shadows across slopes
var shadow_on := true
## people's shadows that bend over what they cross (PeopleShadows): sunlit people offer their frame each frame, the
## nearest 8 get a slot and their flat ground card is hidden (the lit surfaces draw their shadow instead)
static var pp_cands: Array = []
static var walkers := {}               # who walks right now: instance id -> [where, m/s, ms] (valley_main.picture_moving)
static var pp_slot := {}               # instance id -> slot this frame
static var pp_on := true
## what the ground and the water do to whoever is drawn (V3Surface, 12-29): asked by drive() for every person, so the
## squad, townsfolk and raiders wade, sink, get wet and shiver by the captain's own rules. null = no such rules (V2)
static var surface: Object = null
static var lava: Object = null           # V3Lava: whoever runs at a thin stream of it leaps over
## and every other move they share (V3Moves, 12-29): falls, slopes, ropes, wounds, talking, hands busy. null = none (V2)
static var moves: Object = null
var act := ""                            # what they do standing (or kneeling) there instead of just standing: "talk", "work", "rest", "pant_idle"
var load_up := false                     # a crate or someone in their arms: carry / carry_idle
## what the wind does to whoever this is (V3Storm.brace): the sandstorm and the gusts of a downpour bend everybody alike
static var storm: Object = null
static var storm_near := false         # a sandstorm or a downpour: fetch the squad's own leaning walks
static var low_near := false           # townsfolk are ducking (shots in town): fetch their crouch
static var water_near := false         # someone is close to water or cold: fetch the extra moves now
var _soak := Vector4.ZERO               # everyone but the captain: wet up to x m, how wet, muddy up to z m, how muddy
var _rain := 0.0                         # and how rained on, from the head down
## lean pictures (12-30, his "running on slower fps"): the materials are only told what changed, townsfolk (thin) are not
## drawn at all while out of the picture, and a new sheet for one of them comes in one picture a frame. false = as before
static var lean := true
var thin := false                        # townsfolk: a crowd, mostly out of the picture
var _told := {}                          # what the materials know already
var _shown_mv := ""                      # the sheet drawn last
var _coming := {}                        # sheet -> its pictures so far
static var _coming_f := -1
static var _view_f := -1                 # the picture's edges this frame, shared by everybody
static var _view_t := Transform3D()
static var _view_h := Vector2.ZERO
var _shadow: MeshInstance3D
var _smat: ShaderMaterial


## a live body instead of the drawn sheets (people/body, trial 2027-01-02): null = the sheets, as ever. Everything that picks
## his moves, wets, wounds, shades and hides him stays the same; only the picture is made on the spot
var live: LiveBody = null


func go_live(on: bool, look: Array = []) -> void:
	if on == (live != null):
		return
	if on:
		live = LiveBody.new()
		add_child(live)
		live.wear(look if not look.is_empty() else Wardrobe.LOOKS["own"])
		_quads["~live"] = QuadMesh.new()
	else:
		live.queue_free()
		live = null
	_told = {}
	for m in [_mat, _umat, _gmat]:
		m.set_shader_parameter("cells", live.cells if live != null else Vector4.ZERO)
	_mat.set_shader_parameter("lines", 1.0 if live != null else 0.0)


func _live_frame(mv: String) -> void:
	var sh: Dictionary = _sheet.get(mv, _sheet["idle"])
	var n := float(sh["n"])
	var t := _t
	if mv.begins_with("idle") or mv.begins_with("kneel") and not mv.begins_with("kneelin"):
		t = fposmod(t, 2.0 * n - 2.0)
		t = t if t < n - 1.0 else 2.0 * n - 2.0 - t
	var ph := clampf(t / maxf(n - 1.0, 1.0), 0.0, 0.9999) if _once != "" else fposmod(t / n, 1.0)
	if _once != "" and _rev:
		ph = 0.9999 - ph
	var now := Engine.get_process_frames()
	if now != _live_f:
		var dt := get_process_delta_time()
		_live_f = now
		live.step(dt, global_position, facing, mv, ph, _speed)


var _live_f := -1
var _speed := 0.0


func _ready() -> void:
	_sheet = _packed_sheets()
	_mat = ShaderMaterial.new()
	_mat.shader = SPRITE
	_mat.set_shader_parameter("coat", coat.tex)
	_umat = ShaderMaterial.new()
	_umat.shader = UNDER
	if surface != null:              # Version 3's river and pool are bluer than the pond these colours came from
		_umat.set_shader_parameter("shallow", Vector3(0.20, 0.36, 0.45))
		_umat.set_shader_parameter("deep", Vector3(0.09, 0.22, 0.35))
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
	_hmat = ShaderMaterial.new()
	_hmat.shader = SPRITE
	_hol = MeshInstance3D.new()
	_hol.material_override = _hmat
	_hol.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hol.top_level = true
	_hol.visible = false
	add_child(_hol)
	_smat = ShaderMaterial.new()
	_smat.shader = SHADOW
	_shadow = MeshInstance3D.new()
	_shadow.material_override = _smat
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.top_level = true
	add_child(_shadow)
	_learn()
	show_frame()


func _process(delta: float) -> void:
	_now += delta
	_jolt_t = maxf(0.0, _jolt_t - delta)


## a round hits: the body rocks the way it went and comes back up (Grigor 12-24: a hit has to show)
const JOLT_S := 0.55
var _jolt_t := 0.0
var _jolt := 0.0
func jolt(dir: Vector2) -> void:
	var x := _cam_basis().x
	var side := Vector2(x.x, x.z).normalized().dot(dir.normalized()) if dir.length() > 0.01 else 1.0
	_jolt = -signf(side if absf(side) > 0.05 else 1.0) * lerpf(0.2, 0.36, absf(side))
	_jolt_t = JOLT_S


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
	if _sheet.has(mv):
		return true
	var o := _outfit_now()
	return o != "" and _sheet.has(o + "/" + mv)          # his own look has it before the shared set does


## there are pictures of THIS person doing it (their own look's, or the captain's for those who wear his body). The moves
## are picked by this (MoveBook), so a look without a move plays the nearest one it has
func draws(mv: String) -> bool:
	if mv.begins_with("g_"):
		return true
	var o := _outfit_now()
	return _sheet.has(mv if o == "" else o + "/" + mv)


func _name_of(mv: String) -> String:
	if mv.begins_with("g_"):
		var g := _gun_key(mv)
		if g != "":
			return g
		mv = WeaponBook.PLAIN.get(mv, "idle")
	var o0 := _outfit_now()
	if o0 != "" and _sheet.has(o0 + "/" + mv):
		return o0 + "/" + mv          # a look's own move (the squad's seated and gunner poses)
	if o0 != "" and LIKE.has(mv) and _sheet.has(o0 + "/" + String(LIKE[mv])):
		return o0 + "/" + String(LIKE[mv])          # leaning into the wind, drawn with or without the arm over the face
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


const LIKE := {"wind_walk": "dust_walk", "dust_walk": "wind_walk"}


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
	if o == "" and has_meta("folk"):
		# townsfolk in their own world's clothes (FolkLooks), one pack per wardrobe; until it is here: the recoloured body
		var w := String(get_meta("folk"))
		return w if _folk_here(w) else ""
	if o == "" or not OUTFITS.has(o):
		return ""
	if not OutfitPack.available(o) or not _outfit_packed(o):
		return ""
	return o


## is this look's pack here? asked by thirty people several times a frame, so the browser is only asked four times a second
static var _folk_in := {}
static var _folk_next := {}


static func _folk_here(w: String) -> bool:
	if _folk_in.has(w):
		return _folk_in[w]
	var pk := FolkLooks.pack_of(w)
	var now := Time.get_ticks_msec()
	if pk == "" or now < int(_folk_next.get(pk, 0)):
		return false
	if not OutfitPack.fetch(pk, DIR + w + "/idle_8_c.png"):
		if OutfitPack.state(pk) != "ok":          # (here, but without this one look: the others need not wait)
			_folk_next[pk] = now + 250
		return false
	_folk_in[w] = _outfit_packed(w)
	return _folk_in[w]


## the packs arrive in any order: a look's extra moves can be here before the pack that holds the look itself and its list
## of sheets (12-29: "Parse JSON failed" at the start, and those people then never got their extra moves). Wait for it
static func _list_here(at: String) -> bool:
	return FileAccess.file_exists(at + "sprites.json")


## what else townsfolk do in their own clothes (Grigor 12-29: whatever happens to him happens to them too): wade, swim,
## sink in mud, shiver, lean into wind and rain, run. One more small pack per look, fetched when any of it comes near
static func _folk_moves(w: String) -> void:
	var pk := FolkLooks.moves_pack(w)
	var now := Time.get_ticks_msec()
	if _water_in.has(w) or now < int(_folk_next.get(pk, 0)):
		return
	var at := DIR + w + "/"
	if not OutfitPack.fetch(pk, at + "wade_8_c.png"):
		if not OS.has_feature("web"):
			_water_in[w] = true
		elif OutfitPack.state(pk) != "ok":
			_folk_next[pk] = now + 1000
		return
	if not _list_here(at):
		_folk_next[pk] = now + 1000
		return
	_water_in[w] = true
	var all = JSON.parse_string(FileAccess.get_file_as_string(at + "sprites.json"))
	if all is Dictionary:
		for mv in all:
			if ResourceLoader.exists(at + "%s_8_c.png" % mv):
				_packed[w + "/" + mv] = all[mv]


## the hurt moves (limp, bad arm, bleeding, dizzy, tired, headache, sick) ride in a pack of their own on the phone
## (12-24: ~5.5 MB of the 30 MB game pack). It is fetched in the background a little after the start, and at once when
## he gets hurt; until it is here a hurt move plays his plain walk or idle. Desktop / tests read them from res://.
const HURT := ["limp", "arm_walk", "arm_idle", "bleed_walk", "bleed_idle", "dizzy_walk", "dizzy_idle", "dizzy_stumble",
		"dizzy_touch", "tired_walk", "pant_idle", "headache_idle", "nausea_idle"]
const HURT_AFTER_MS := 30000
static var _hurt_in := false
static var _hurt_next := 0


static func _hurt_check(urgent: bool) -> void:
	var now := Time.get_ticks_msec()
	if _hurt_in or now < _hurt_next or (not urgent and now < HURT_AFTER_MS):
		return
	_hurt_next = now + 1000
	if not OutfitPack.fetch("captain_hurt", DIR + "dizzy_walk_8_c.png"):
		return
	_hurt_in = true
	var all = JSON.parse_string(FileAccess.get_file_as_string(DIR + "sprites.json"))
	if all is Dictionary:
		for mv in HURT:
			if all.has(mv) and ResourceLoader.exists(DIR + "%s_8_c.png" % mv):
				_packed[mv] = all[mv]


## swimming, mud and shivering (12-29) ride in packs of their own too: the captain's (townsfolk and raiders use his body)
## and one for each of the squad. Fetched when anyone comes near water or gets cold; until then they walk and stand
const WATER := ["snow", "mud", "swim", "tread", "cold_walk", "cold_idle"]
## the walk in the rain (head down, collar up) is one more small pack, fetched when the first rain comes
const RAIN := ["rain_walk", "wind_walk"]
## the squad's own storm and rain walks (12-29), a pack each: fetched with the first storm or rain
const STORM := ["dust_walk", "wind_idle", "rain_walk"]
static var rain_near := false
static var _water_in := {}               # pack -> true once its moves are in the sheet table
static var _water_next := {}


static func _rain_check() -> void:
	var now := Time.get_ticks_msec()
	if _water_in.has("rain") or now < int(_water_next.get("rain", 0)):
		return
	_water_next["rain"] = now + 1000
	if not OutfitPack.fetch("captain_rain", DIR + "rain_walk_8_c.png"):
		return
	_water_in["rain"] = true
	var all = JSON.parse_string(FileAccess.get_file_as_string(DIR + "sprites.json"))
	if all is Dictionary:
		for mv in RAIN:
			if all.has(mv):
				_packed[mv] = all[mv]


## the earlier versions' other moves (12-29), in small packs by what they are for: fetched when V3Moves says they are
## likely soon (want_pack), one after the other. Each of the squad has all of theirs in one pack (moves_crew_<name>)
const PACKS := {
	"low": ["lowrun"],
	"falls": ["faint", "down", "getup", "slip", "slope_slip", "teeter"],
	"slides": ["fall_fwd", "slide_fwd", "getup_fwd", "fall_back", "slide_back", "getup_back"],
	"slopes": ["slope_up", "slope_down"],
	"climb": ["rope", "rig", "squeeze", "crawl", "crawlin", "prone", "hop_down"],
	"ship": ["ladder", "ladder_on", "ladder_side", "sit_down", "seated"],
	"acts": ["talk", "wave", "point", "pickup", "drink", "med", "press", "work", "rest", "carry", "carry_idle", "heat_idle"]}
## a crew look's own later moves (its first pack has idle, walk, run, crouch, kneel and the seated poses)
const CREW_EXTRA := ["lowrun", "limp", "arm_walk", "arm_idle", "pant_idle", "faint", "down", "getup", "slip", "flinch", "fall_fwd", "slide_fwd", "getup_fwd", "fall_back",
		"slide_back", "getup_back", "slope_up", "slope_down", "teeter", "rope", "squeeze", "crawl", "hop_down",
		"talk", "wave", "point", "pickup", "drink", "work", "rest", "carry", "carry_idle", "heat_idle",
		"ladder", "ladder_on", "ladder_side", "sit_down", "seated"]
## one gesture and back; walking off ends it
const SOFT := ["wave", "point", "pickup", "drink", "med", "press", "talk", "heat_idle", "rig"]
const EXTRA_AFTER_MS := 12000
static var want_pack := {}
static var _extra_in := {}
static var _extra_next := 0


static func is_extra(mv: String) -> bool:
	for k in PACKS:
		if mv in PACKS[k]:
			return true
	return false


func _extra_check() -> void:
	var now := Time.get_ticks_msec()
	if now < _extra_next:
		return
	_extra_next = now + 250
	if OS.has_feature("web") and (now < EXTRA_AFTER_MS or OutfitPack.busy() and _extra_in.size() > 0 and not _extra_in.values().has(false)):
		return
	for k in want_pack:
		if _extra_in.get(k, false):
			continue
		_extra_in[k] = _extra_take("captain_" + k, "", PACKS[k])
		if not _extra_in[k]:
			return                       # one at a time
	if has_meta("crew"):
		var o := _outfit_now()
		if o.begins_with("crew_") and not _extra_in.get(o, false):
			_extra_in[o] = _extra_take("moves_" + o, o + "/", CREW_EXTRA)


## the pack's moves into the sheet table; true once they are there (or there are none in this build)
static func _extra_take(pack: String, dir: String, list: Array) -> bool:
	if not _list_here(DIR + dir):
		return not OS.has_feature("web")
	var all = JSON.parse_string(FileAccess.get_file_as_string(DIR + dir + "sprites.json"))
	if not (all is Dictionary):
		return true
	var probe := ""
	for mv in list:
		if all.has(mv):
			probe = mv
			break
	if probe == "":
		return true
	if not OutfitPack.fetch(pack, DIR + dir + probe + "_8_c.png"):
		return not OS.has_feature("web")
	for mv in list:
		if all.has(mv) and ResourceLoader.exists(DIR + dir + "%s_8_c.png" % mv):
			_packed[dir + mv] = all[mv]
	return true


static func _storm_check(o: String) -> void:
	var now := Time.get_ticks_msec()
	var key := "storm_" + o
	if _water_in.has(key) or now < int(_water_next.get(key, 0)):
		return
	_water_next[key] = now + 1000
	var at := DIR + o + "/"
	if not OutfitPack.fetch(key, at + "dust_walk_8_c.png"):
		if not OS.has_feature("web"):
			_water_in[key] = true               # not drawn for this look: don't ask again
		return
	if not _list_here(at):
		return
	_water_in[key] = true
	var all = JSON.parse_string(FileAccess.get_file_as_string(at + "sprites.json"))
	if all is Dictionary:
		for mv in STORM:
			if all.has(mv) and ResourceLoader.exists(at + "%s_8_c.png" % mv):
				_packed[o + "/" + mv] = all[mv]


static func _water_check(o: String) -> void:
	var now := Time.get_ticks_msec()
	if _water_in.has(o) or now < int(_water_next.get(o, 0)):
		return
	_water_next[o] = now + 1000
	var at := DIR if o == "" else DIR + o + "/"
	if not OutfitPack.fetch("captain_water" if o == "" else "water_" + o, at + "swim_8_c.png"):
		if not OS.has_feature("web"):
			_water_in[o] = true                 # not drawn for this look: don't ask again
		return
	if not _list_here(at):
		return
	_water_in[o] = true
	var all = JSON.parse_string(FileAccess.get_file_as_string(at + "sprites.json"))
	if all is Dictionary:
		for mv in WATER + ["wade"]:
			if all.has(mv) and ResourceLoader.exists(at + "%s_8_c.png" % mv):
				_packed[mv if o == "" else o + "/" + mv] = all[mv]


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


# ------------------------------------------------------------------ weapons
static var _guns_read := {}


## the sheets of this weapon on this look: "" when there are none in this build
func _gun_dir() -> String:
	if weapon == "" or not WeaponBook.has(weapon):
		return ""
	var o := _outfit_now()
	var d := WeaponBook.dir(weapon, "captain" if o == "" else o)
	if not _guns_read.has(d):
		_guns_read[d] = false
		if FileAccess.file_exists(DIR + d + "sprites.json"):
			var all = JSON.parse_string(FileAccess.get_file_as_string(DIR + d + "sprites.json"))
			if all is Dictionary:
				for mv in all:
					_packed[d + mv] = all[mv]
				_guns_read[d] = not all.is_empty()
	return d if _guns_read[d] else ""


## the in-hand sheets ride in a small pack of their own on the phone; asking for it fetches it
func gun_fetch() -> bool:
	var d := _gun_dir()
	if d == "":
		return false
	return OutfitPack.fetch("gun_%s_%s" % [weapon, d.get_slice("/", 2)], DIR + d + WeaponBook.move(weapon, "aim") + "_8_c.png")


func _gun_key(mv: String) -> String:
	if not gun_fetch():
		return ""
	var d := _gun_dir()
	for i in 3:
		if _sheet.has(d + mv):
			return d + mv
		if not WeaponBook.FALL.has(mv):
			return ""
		mv = WeaponBook.FALL[mv]
	return ""


func gun_out() -> bool:
	return _gun_out


## still drawing (or not drawn yet): nobody shoots before the weapon is up
func gun_busy() -> bool:
	return weapon != "" and drawn and (_once == "g_draw" or not _gun_out and gun_fetch())


## a shot leaves: the kick (the sound, light and streak are V3Combat's)
func gun_fire() -> void:
	_kick_t = WeaponBook.KICK_S


## where the barrel ends right now (or would, in another weapon move), exactly where the picture shows it; shot = in the
## picture of the kick, the one on screen while the flash burns
func muzzle(mv := "", shot := false) -> Vector3:
	var at := _once if _once != "" else move
	if mv == "" and at.begins_with("g_"):
		mv = at
	var k := _gun_key(mv) if mv.begins_with("g_") else ""
	if k == "" or not (_sheet[k] as Dictionary).has("muzzle"):
		return global_position + Vector3(facing.x * 0.4, 1.3, facing.y * 0.4)
	var ms: Array = _sheet[k]["muzzle"]
	var m: Array = ms[clampi(int(_t), 0, ms.size() - 1) if mv == at and not shot else mini(1, ms.size() - 1)]
	var fw := _drawn_facing()
	return global_position + Vector3(-fw.z, 0.0, fw.x) * float(m[0]) + fw * float(m[1]) + Vector3(0.0, float(m[2]) - sink, 0.0)


## the way the picture faces: one of eight, seen from the camera
func _drawn_facing() -> Vector3:
	var cb := _cam_basis()
	var right := Vector3(cb.x.x, 0, cb.x.z).normalized()
	var fwd := Vector3(-cb.z.x, 0, -cb.z.z).normalized()
	var a := _row(right, fwd) * PI / 4.0
	return -(right * sin(a) + fwd * cos(a))


func _cam_basis() -> Basis:
	if camera:
		return camera.global_basis
	return Basis(Vector3.UP, deg_to_rad(-45.0)) * Basis(Vector3.RIGHT, deg_to_rad(-35.0))


## in the picture, or close enough to its edge that the shadow or a next step could be
func in_picture(room := 9.0) -> bool:
	if not is_visible_in_tree():
		return false
	var f := Engine.get_process_frames()
	if f != _view_f:
		_view_f = f
		var cam := get_viewport().get_camera_3d()
		_view_h = Vector2.ZERO
		if cam != null and cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
			var sz := get_viewport().get_visible_rect().size
			_view_h = Vector2(cam.size * sz.x / maxf(sz.y, 1.0), cam.size) * 0.5
			_view_t = cam.global_transform.affine_inverse()
	if _view_h == Vector2.ZERO:
		return true
	var q := _view_t * global_position
	return absf(q.x) < _view_h.x + room and absf(q.y) < _view_h.y + room


## the sheet to draw now: the one asked for once all its pictures are in, else the last one a moment longer (one picture a
## frame for the whole crowd: three at once was a visible hitch each time someone set off or stopped)
func _here(mv: String) -> String:
	if _tex.has(mv) or not lean or not thin or not _tex.has(_shown_mv):
		_load(mv)
		return mv
	var fr := Engine.get_process_frames()
	if _coming_f == fr:
		return _shown_mv
	_coming_f = fr
	var got: Array = _coming.get_or_add(mv, [])
	var at: String = DIR + mv + ["_8_c.png", "_8_n.png", "_8_p.png"][got.size()]
	got.append(load(at) if got.size() < 2 or ResourceLoader.exists(at) else null)
	if got.size() < 3:
		return _shown_mv
	_coming.erase(mv)
	_load(mv)                                # (all three are in the engine's own cache now)
	return mv


## one thing a material is told, if it does not know it yet
func _tell(m: ShaderMaterial, slot: StringName, n: StringName, v: Variant) -> void:
	if lean:
		if _told.has(slot) and _told[slot] == v:
			return
		_told[slot] = v
	m.set_shader_parameter(n, v)


func _row(right: Vector3, fwd: Vector3) -> int:
	var d3 := Vector3(facing.x, 0, facing.y)
	return posmod(roundi(atan2(-d3.dot(right), -d3.dot(fwd)) / (PI / 4.0)), 8)


## the weapon in hand: draws it, holds it ready or on target, walks, runs and kneels with it, reloads, puts it away.
## false = nothing in hand, the normal moves run
func _drive_gun(delta: float, speed: float, stance: int) -> bool:
	_kick_t = maxf(0.0, _kick_t - delta)
	var moving := speed > 0.15
	if moving and _once == "g_draw":
		_once = ""                                       # drawn (or put away) on the move
	var want := drawn and weapon != "" and stance != 2 and ground != &"swim" and slope == &"" and gun_fetch()
	if not want:
		if _gun_out:
			_gun_out = false
			_warm.clear()
			move = "kneel" if stance == 1 else "idle"
			_was_low = stance == 1
			_t = 0.0
			if not moving and stance == 0 and weapon != "" and _gun_key("g_draw") != "":
				play_once("g_draw", true)
		return false
	if not _gun_out:
		_gun_out = true
		_once = ""
		_warm = [] if has_meta("crew") else ["ready", "aim", "walk_aim"]
		if not moving and stance == 0:
			play_once("g_draw")
	_stance = stance
	_was_low = stance == 1
	_warm_t -= delta
	if not _warm.is_empty() and _warm_t <= 0.0:
		_warm_t = 0.08
		_load(_name_of(WeaponBook.move(weapon, _warm.pop_front())))
	if _once == "g_draw":
		advance(delta, 0.0)
		return true
	_once = ""
	var act := ""
	if moving:
		var gait := _steady(delta, speed, stance)
		act = _low_move(gait) if stance == 1 else "run" if _walk_move(stance, gait) == "run" else "walk_aim" if aiming or _kick_t > 0.0 else "walk"
		play(WeaponBook.move(weapon, act))
		advance(delta, speed)
		return true
	_steady(delta, speed, stance)
	if reload_k >= 0.0:
		play(WeaponBook.move(weapon, "kneel_reload" if stance == 1 else "reload"))
		_t = clampf(reload_k, 0.0, 0.999) * float(_sheet[_name_of(move)]["n"])
	elif stance == 1 or aiming or _kick_t > 0.0:
		play(WeaponBook.move(weapon, "kneel" if stance == 1 else "aim"))
		var gone := WeaponBook.KICK_S - _kick_t
		_t = 1.0 + minf(2.0, floorf(gone / WeaponBook.KICK_S * 3.0)) if _kick_t > 0.0 else 0.0
	else:
		play(WeaponBook.move(weapon, "ready"))
		advance(delta, 0.0)
		return true
	foot_side = 0
	show_frame()
	return true


## the holster on him, cut by his arms and legs like the rest of him: the layer that goes with the move being shown
func _show_holster(mv: String, f: int, row: int, cam_basis: Basis) -> void:
	_hol.visible = false
	if weapon == "" or not shown or mv.begins_with("guns/"):
		return
	var d := _gun_dir()
	if d == "":
		return
	var k := d + "h_" + mv.get_file().trim_suffix("_t")
	if not _sheet.has(k) or not (_tex.has(k) or ResourceLoader.exists(DIR + k + "_8_c.png")):
		return
	_load(k)
	_used[k] = _now
	var sh: Dictionary = _sheet[k]
	var n := float(sh["n"])
	f = clampi(int(f * n / float(_sheet[mv]["n"])), 0, int(n) - 1)      # a layer drawn with fewer frames follows along
	var pxm := float(sh.get("pxm", PXM))
	_hol.mesh = _quads[k]
	# the cells are cut down to the holster itself: "at" = where each one sits in the person's own cell
	var at: Array = sh.get("at", [])
	var ai := (row * int(sh["n"]) + f) * 2
	var o := Vector2(float(at[ai]), float(at[ai + 1])) if ai + 1 < at.size() else Vector2.ZERO
	_hol.global_transform = Transform3D(cam_basis, global_position + cam_basis.x * ((o.x + float(sh["cw"]) * 0.5 - float(sh["ax"])) / pxm)
			+ cam_basis.y * ((float(sh["ay"]) - o.y - float(sh["ch"]) * 0.5) / pxm))
	_hol.visible = true
	_hmat.set_shader_parameter("col", _tex[k][0])
	_hmat.set_shader_parameter("nrm", _tex[k][1])
	_hmat.set_shader_parameter("frame", Vector4(f / n, row / 8.0, 1.0 / n, 1.0 / 8.0))
	_hmat.set_shader_parameter("foot", global_position)
	_hmat.set_shader_parameter("indoor", 1.0 if indoor else 0.0)
	_hmat.set_shader_parameter("sink", sink)
	_hmat.set_shader_parameter("push", push + 0.03)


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
	_used[mv] = _now


## squad sheets are let go 20 s after they were last shown (each person has their own look now: seven full sets would
## not fit the phone's video memory; idle stays). With a weapon out, everyone's normal moves go after 3 s and weapon
## moves after 8: the weapon's pictures take the place of the others instead of adding to them
func _let_go(mv: String) -> void:
	var now := _now
	_used[mv] = now
	if now - _sweep < (1.0 if _gun_out else 4.0):
		return
	_sweep = now
	for k in _tex.keys():
		var gun := String(k).begins_with("guns/")
		var own := String(k).begins_with("folk_")
		if not has_meta("crew") and not own and not gun and not _gun_out and not k in WATER and not k in RAIN and not is_extra(k):
			# the captain's everyday sheets stay; his weapon and water ones go once it is over. 12-30 (the phone read 30 to
			# 50 MB more video memory than a fresh start here): every fall, ladder and slip he ever did stayed too, 3 to 19 MB
			# each, 370 in all. They go half a minute after he last did them, the big ones after ten seconds
			if AppBuild.on() or not lean or String(k).get_file() in DAILY or now - float(_used.get(k, 0.0)) < (10.0 if _big(k) else 30.0):
				continue
		var keep := 120.0 if AppBuild.on() else 8.0 if gun else 3.0 if _gun_out else 20.0
		if k != mv and not String(k).ends_with("/idle") and k != "idle" and now - float(_used.get(k, 0.0)) > keep:
			_tex.erase(k)
			_quads.erase(k)
			_used.erase(k)


const DAILY := ["idle", "walk", "run", "idle_t", "walk_t", "run_t"]


func _big(k: String) -> bool:
	var t = _tex[k][0]
	return t is Texture2D and t.get_width() * t.get_height() > 400000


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
	if not has_move(mv) and not mv in HELD and not mv.begins_with("g_"):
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
	if _once == mv or not draws(mv):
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
				play_once(MoveBook.resolve("slope_slip", draws))
		&"slip_down":
			if _once == "":
				play_once("slip")
		&"fall_fwd", &"fall_back":
			var k := &"fwd" if ev == &"fall_fwd" else &"back"
			_slide = k
			_once = ""
			play_once(MoveBook.resolve(MoveBook.SLIDES[k][0], draws))
			move = MoveBook.resolve(MoveBook.SLIDES[k][1], draws)


func slope_get_up(kind: StringName) -> void:
	if _slide == &"":
		return
	_slide = &""
	_once = ""
	play_once(MoveBook.resolve(MoveBook.SLIDES[kind][2], draws))
	move = "idle"


func sliding() -> bool:
	return _slide != &""


## thunder, a hail stone, a near miss: a short duck
func flinch() -> void:
	if _gun_out:
		_kick_t = WeaponBook.KICK_S      # weapon in hand: a jolt, he keeps hold of it
		return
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
	return MoveBook.walk_move(_state(stance, speed), draws)


func _idle_move(stance: int) -> String:
	return MoveBook.idle_move(_state(stance, 0.0), draws)


## for everyone but the captain (his coat keeps each splash where it landed): wet up to line (m), muddy up to dirt_h,
## rained on; drawn by the sprite shader over whatever sheet they wear
func soak_line(line: float, wet: float, dirt_h: float, dirt: float, rain := 0.0) -> void:
	_soak = Vector4(line, wet, dirt_h, dirt)
	_rain = rain


## pick the move from speed, stance, ground, weather and health, and advance it
func drive(delta: float, speed: float, stance := 0) -> void:
	_speed = speed
	if speed > 0.4 and shown and is_inside_tree():
		walkers[get_instance_id()] = [global_position, speed, Time.get_ticks_msec()]
	elif not walkers.is_empty():
		walkers.erase(get_instance_id())
	if not _hurt_in:
		_hurt_check(health != &"")
	# crouched and going faster than anyone goes bent over: up and running, and down again as they slow (MoveBook.LOW_UP)
	low_up = stance == 1 and speed > (MoveBook.LOW_DOWN if low_up else MoveBook.LOW_UP)
	if low_up:
		stance = 0
	if storm != null:
		storm.brace(self, delta)
		if (storm_near or rain_near) and has_meta("crew"):
			var lk2 := _outfit_now()
			if lk2.begins_with("crew_"):
				_storm_check(lk2)
	_extra_check()
	if moves != null:
		if _once in SOFT and speed > 0.4:
			_once = ""                   # walking off ends a gesture
		stance = moves.feel(self, delta, speed, stance)
	if surface != null:
		if rain_near:
			_rain_check()
		if (water_near or rain_near or low_near or weather != &"") and has_meta("folk") and _folk_in.get(String(get_meta("folk")), false):
			_folk_moves(String(get_meta("folk")))
		if water_near:
			_water_check("")
			if has_meta("crew"):
				var lk := _outfit_now()
				if lk.begins_with("crew_"):
					_water_check(lk)
		if cave_move == "" and not _down:
			stance = surface.feel(self, delta, speed, stance)
	if lava != null and lava.near:
		lava.feel(self, delta, speed, stance)
	if cave_move != "" and _drive_cave(delta, speed, stance):
		return
	if _down or _once == "faint" or _once == "getup" or _slide != &"" or _once in HOLD_ONCE:
		advance(delta, 0.0)
		return
	if weapon != "" and _drive_gun(delta, speed, stance):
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
	var moving := speed > (0.06 if stance == 2 else 0.15)
	var pick := _steady(delta, speed, stance)
	if steady_gait:
		moving = _gait > 0
	if moving:
		var wm := _walk_move(stance, pick)
		play("carry" if load_up and wm in ["walk", "run", "sand"] and draws("carry") else wm)
	elif act != "" and stance != 2 and ground != &"swim" and draws(act):
		play(act)
	elif load_up and stance == 0 and ground != &"swim" and draws("carry_idle"):
		play("carry_idle")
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


## crouched up on their feet for a run just now
var low_up := false


## the crouched walk for this pace, weapon in hand
func _low_move(speed: float) -> String:
	return "lowrun" if speed > MoveBook.LOW_FAST else "crouch"


## the speed to pick a move by: a crew member's gait is held through small wobbles
func _steady(delta: float, speed: float, _st: int) -> float:
	if not steady_gait:
		return speed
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
	return 3.0 if _gait == 2 else minf(speed, 2.0)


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
		if mvk != "" and draws(mvk.trim_suffix("<")):
			# captain thread cave moves (hop_down, ledge_down, ladder_on, ladder_top), "<" = played backwards
			mv = mvk.trim_suffix("<")
			scrub = 1.0 - clampf(cave_t, 0.0, 1.0) if mvk.ends_with("<") else clampf(cave_t, 0.0, 1.0)
		elif kind == "ladder":                          # on or off a ladder, no picture of this look doing it: on the rungs already
			mv = _rungs()
			scrub = 0.0
		elif kind == "seat":
			mv = "sit" if has_held("sit") else "kneel"
			scrub = 0.0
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
		if kind == "steel":                                # a ship's or a building's
			mv = _rungs()
		if not _sheet.has(mv) and not draws(mv):
			mv = "ladder" if _sheet.has("ladder") else "idle"     # MoveBook fallback: ladder_rope -> ladder
		if mv != "idle":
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
	if not _sheet.has(mv) and not draws(mv):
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


## the nearest this look has to going up a ladder
func _rungs() -> String:
	for m in ["ladder", "ladder_rope", "rope"]:
		if draws(m):
			return m
	return "walk"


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
	# in water he is drawn lower: bring the picture forward as much, or the water's face would count as in front of him
	# (his see-through ghost drew over his own back while swimming)
	var pu := push + water_sink * 0.6 + (1.0 if water_sink > 1.0 else 0.0) + snow_in.y * 1.75
	var mv := _name_of(_once if _once != "" else move)
	if thin and lean and _shown_mv != "" and not in_picture():
		return
	if live != null:
		_shown_mv = mv
		_live_frame(mv)
		_show_live(mv)
		return
	mv = _here(mv)
	_shown_mv = mv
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
	var cam_basis := _cam_basis()
	var right := Vector3(cam_basis.x.x, 0, cam_basis.x.z).normalized()
	var fwd := Vector3(-cam_basis.z.x, 0, -cam_basis.z.z).normalized()
	var row := _row(right, fwd)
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
	if _jolt_t > 0.0:                        # tipped about the feet, fast over and slower back
		var jk := 1.0 - _jolt_t / JOLT_S
		var tip := _jolt * (smoothstep(0.0, 0.18, jk) - smoothstep(0.3, 1.0, jk))
		cam_basis = cam_basis.rotated(cam_basis.z.normalized(), tip)
		off = cam_basis.x * ((cw * 0.5 - float(sh["ax"])) / pxm) + cam_basis.y * ((float(sh["ay"]) - ch * 0.5) / pxm)
	var at := Transform3D(cam_basis, foot + off)
	var seen: bool = shown and ghost_on
	for mi in [_sprite, _ghost]:
		var q: QuadMesh = _quads[mv]
		if mi.mesh != q:
			mi.mesh = q
		if mi.global_transform != at:
			mi.global_transform = at
	if _sprite.visible != shown:
		_sprite.visible = shown
	if _ghost.visible != seen:
		_ghost.visible = seen
	_show_holster(mv, f, row, cam_basis)
	_place_shadow(mv, sh, tex[0], fr, foot, cam_basis)
	if position.y < -0.02 and _shadow.visible:
		# standing in water or mud: the shadow lies on top of it, and a swimmer's is lost in the water
		_shadow.global_position.y -= position.y
		_shadow.visible = sink < 0.8
	_tell_all(mv, tex, fr, foot, pu)


## the live body's own small picture, laid on the game's pixel grid one to one
func _show_live(mv: String) -> void:
	var pu := push + water_sink * 0.6 + (1.0 if water_sink > 1.0 else 0.0) + snow_in.y * 1.75
	var cam_basis := _cam_basis()
	var foot := global_position
	var low := Vector2(get_viewport().get_visible_rect().size) if not is_inside_tree() else Vector2(get_viewport().size) * get_viewport().scaling_3d_scale
	low = low.floor()
	var texel := (camera.size if camera != null and is_instance_valid(camera) else 12.0) / maxf(low.y, 1.0)
	var off2 := live.aim(cam_basis, foot, texel, fmod(low.x, 2.0) * 0.5, fmod(low.y, 2.0) * 0.5)
	var q: QuadMesh = _quads["~live"]
	var size := Vector2.ONE * live.cell * texel
	if q.size != size:
		q.size = size
	var at := Transform3D(cam_basis, foot + cam_basis.x * off2.x + cam_basis.y * off2.y)
	for mi in [_sprite, _ghost]:
		if mi.mesh != q:
			mi.mesh = q
		mi.global_transform = at
	_sprite.visible = shown
	_ghost.visible = shown and ghost_on
	_hol.visible = false
	var tex := [live.picture(), live.picture(), live.picture()]
	_place_shadow("~live", live.shade_sheet(), tex[0], Vector4(0.5, 0.5, 0.5, 0.5), foot + live.under, cam_basis)
	if position.y < -0.02 and _shadow.visible:
		_shadow.global_position.y -= position.y
		_shadow.visible = sink < 0.8
	_tell_all("~live", tex, live.frame, foot, pu + live.front)


## the materials learn what changed
func _tell_all(mv: String, tex: Array, fr: Vector4, foot: Vector3, pu: float) -> void:
	# only what changed is told (12-30): each word to a material sends its whole block to the graphics card again
	var fresh: bool = not lean or _told.get("mv", "") != mv or _told.get("tex") != tex[0]
	if fresh:
		_told["mv"] = mv
		_told["tex"] = tex[0]
		for m in [_mat, _umat, _gmat]:
			m.set_shader_parameter("col", tex[0])
			m.set_shader_parameter("nrm", tex[1])
		_mat.set_shader_parameter("prt", tex[2])
		_mat.set_shader_parameter("prt_lin", tex[2])
		_mat.set_shader_parameter("has_prt", 1.0 if tex[2] != null else 0.0)
	if not lean or _told.get("fr") != fr:
		_told["fr"] = fr
		_mat.set_shader_parameter("frame", fr)
		_umat.set_shader_parameter("frame", fr)
		_gmat.set_shader_parameter("frame", fr)
	if not lean or _told.get("foot") != foot:
		_told["foot"] = foot
		_mat.set_shader_parameter("foot", foot)
		_umat.set_shader_parameter("foot", foot)
	if not lean or _told.get("sink") != sink:
		_told["sink"] = sink
		_mat.set_shader_parameter("sink", sink)
		_umat.set_shader_parameter("sink", sink)
	_tell(_gmat, &"gsink", &"sink", maxf(sink, snow_in.y))
	_tell(_mat, &"snow_in", &"snow_in", snow_in)
	_tell(_mat, &"snow_line", &"snow_line", snow_line)
	if not lean or _told.get("pu") != pu:
		_told["pu"] = pu
		_mat.set_shader_parameter("push", pu)
		_umat.set_shader_parameter("push", pu)
		_gmat.set_shader_parameter("push", pu)   # same as the sprite, or in deep snow (push up to 2+ m) his own body reads as "in front"
	_tell(_umat, &"under", &"under", minf(water_sink, sink) if (not indoor or cave_move == "" and water_sink > 0.0) else 0.0)   # (cave pools too)
	_tell(_mat, &"indoor", &"indoor", 1.0 if indoor else 0.0)
	_tell(_mat, &"soak", &"soak", _soak)
	_tell(_mat, &"rained", &"rained", _rain)
	_tell(_mat, &"snow_top", &"snow_top", coat.snow_top)
	_tell(_mat, &"grime", &"grime", coat.grime)
	if not lean or _told.get("inj") != coat.inj:
		_told["inj"] = coat.inj.duplicate()
		_mat.set_shader_parameter("inj", PackedVector4Array(coat.inj))
	if not lean or _told.get("ctr") != coat.centre:
		_told["ctr"] = coat.centre.duplicate()
		var cs := PackedVector4Array()
		for c in coat.centre:
			cs.append(Vector4(c.x, c.y, c.z, 0.0))
		_mat.set_shader_parameter("ctr", cs)
	if not lean or _told.get("mud") != coat.mud_col or _told.get("dust") != coat.dust_col:
		_told["mud"] = coat.mud_col
		_told["dust"] = coat.dust_col
		var mc := coat.mud_col.srgb_to_linear()
		var dc := coat.dust_col.srgb_to_linear()
		_mat.set_shader_parameter("mud_col", Vector3(mc.r, mc.g, mc.b))
		_mat.set_shader_parameter("dust_col", Vector3(dc.r, dc.g, dc.b))


## the shadow card: the frame's picture height run out along the light over the ground (a standing picture seen from
## the camera's 35 degrees is cos(35) of the person's real height), tilted to the ground at its tip
func _place_shadow(mv: String, sh: Dictionary, col: Texture2D, fr: Vector4, foot: Vector3, cam_basis: Basis) -> void:
	if _shadow == null:
		return
	var L := sun
	var k := sun_k
	var sunlit := 1.0
	var unlit := k < 0.05 or L.y < 0.06 or indoor
	if unlit or (lamp_k > 1.0 and k < 0.35):
		# no sun on them: the brightest lamp near their feet casts it (fading out towards the lamp's reach)
		var best := 0.0
		var to := L
		for l in lamps:
			var lp: Vector3 = l[0]
			var dd := Vector2(lp.x - foot.x, lp.z - foot.z).length()
			var reach: float = l[1]
			if dd < 0.6 or dd > reach:
				continue
			var st: float = float(l[2]) * pow(1.0 - dd / reach, 2.0)
			if st > best:
				best = st
				to = (lp - foot).normalized()
		var lk := clampf(best * lamp_k, 0.0, 0.7)
		if unlit or lk > k:                 # (by moonlight too, where the lamp is the stronger of the two)
			k = lk
			L = to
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
	if live != null:
		live.shade(right, run, cos_e)
	if pp_on and sunlit > 0.5 and is_visible_in_tree():      # (Grigor 12-23 NOTE: a shadow and no npc = someone hidden indoors still offered his outline)
		pp_cands.append([get_instance_id(), foot, col, fr, sh, k])
		if pp_slot.has(get_instance_id()):
			_shadow.visible = false
			return
	var b := Basis(right, run, Vector3.UP)
	_shadow.mesh = _quads[mv]
	_shadow.global_transform = Transform3D(b, foot + right * cx + run * cy + Vector3(0.0, 0.04, 0.0))
	_shadow.visible = true
	_tell(_smat, &"s_col", &"col", col)
	_tell(_smat, &"s_frame", &"frame", fr)
	_tell(_smat, &"s_k", &"k", k)
	_tell(_smat, &"s_sunlit", &"sunlit", sunlit)
	_tell(_smat, &"s_fade", &"fade_len", clampf(1.6 / maxf(rl, 0.01), 0.0, 1.0))

