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
## Loop lengths match the real stride (STRIDE), so the feet keep to the ground.

const SPRITE := preload("res://shaders/sprite.gdshader")
const GHOST := preload("res://shaders/sprite_ghost.gdshader")
const UNDER := preload("res://shaders/sprite_under.gdshader")
const DIR := "res://people/captain/"
const PXM := 80.0
const ONCE := ["jump", "press", "kneelin", "crawlin", "slip", "flinch", "faint", "getup", "dizzy_touch", "dizzy_stumble"]
## metres covered by one loop of each moving move
const STRIDE := {"walk": 1.552, "run": 2.364, "crouch": 0.90, "snow": 1.10, "mud": 1.00, "ice": 0.80, "sand": 1.28,
		"wade": 1.02, "crawl": 0.30, "cold_walk": 1.25, "wind_walk": 1.28, "rain_walk": 1.55, "dust_walk": 1.30,
		"hail_walk": 1.45, "tired_walk": 1.12, "limp": 1.00, "arm_walk": 1.35, "dizzy_walk": 2.10, "bleed_walk": 1.12, "swim": 0.9, "squeeze": 0.5}
## heel strikes in each loop: [phase, foot] (+1 left, -1 right); crawl drags, no prints
const STRIKES := {"limp": [[0.0, 1], [0.60, -1]], "dizzy_walk": [[0.0, 1], [0.25, -1], [0.5, 1], [0.75, -1]], "crawl": [], "swim": [], "squeeze": [[0.42, 1], [0.92, -1]]}
## where the ankle lands at a heel strike: metres ahead of the body, metres to the side (for footprints)
const FOOT_AT := {"walk": Vector2(0.42, 0.085), "run": Vector2(0.27, 0.06), "crouch": Vector2(0.26, 0.10),
		"snow": Vector2(0.32, 0.105), "mud": Vector2(0.32, 0.10), "ice": Vector2(0.24, 0.12), "sand": Vector2(0.38, 0.09),
		"wade": Vector2(0.32, 0.10), "cold_walk": Vector2(0.36, 0.075), "wind_walk": Vector2(0.38, 0.085),
		"rain_walk": Vector2(0.42, 0.085), "dust_walk": Vector2(0.37, 0.085), "hail_walk": Vector2(0.38, 0.085),
		"tired_walk": Vector2(0.35, 0.085), "limp": Vector2(0.32, 0.09), "arm_walk": Vector2(0.38, 0.085),
		"dizzy_walk": Vector2(0.34, 0.11), "bleed_walk": Vector2(0.34, 0.085),
		"squeeze": Vector2(0.14, 0.02)}
## top walking speed (m/s) each move is made for; the game slows him to this
const TOP := {"snow": 0.72, "mud": 0.80, "ice": 1.05, "sand": 1.25, "wade": 0.85, "swim": 0.6, "crawl": 0.32, "crouch": 1.3,
		"limp": 0.95, "bleed_walk": 1.05, "dizzy_walk": 0.85, "tired_walk": 1.0, "arm_walk": 1.45, "cold_walk": 1.3,
		"wind_walk": 1.15, "hail_walk": 1.5, "dust_walk": 1.2}
## health states that stop him running
const NO_RUN := [&"leg", &"bleed", &"dizzy", &"tired", &"faint"]
const WALK_OF := {&"leg": "limp", &"arm": "arm_walk", &"bleed": "bleed_walk", &"dizzy": "dizzy_walk",
		&"tired": "tired_walk", &"sick": "tired_walk"}
const IDLE_OF := {&"arm": "arm_idle", &"bleed": "bleed_idle", &"dizzy": "dizzy_idle", &"headache": "headache_idle",
		&"tired": "pant_idle", &"sick": "nausea_idle"}
const WX_WALK := {&"cold": "cold_walk", &"wind": "wind_walk", &"rain": "rain_walk", &"dust": "dust_walk", &"hail": "hail_walk"}
const WX_IDLE := {&"cold": "cold_idle", &"wind": "wind_idle", &"dust": "wind_idle", &"heat": "heat_idle"}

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
var health: StringName = &""    # &"leg", &"arm", &"bleed", &"dizzy", &"headache", &"tired", &"sick" or &""
var coat := CaptainCoat.new()   # what his clothes have been through (see captain_coat.gd)
var cave_move := ""              # set by the captain on a cave map: "walk:<posture>", "act:<kind>", "ladder:<ladder|pitch>" ("" = off)
var cave_t := 0.0               # 0..1 through the current climb / jump, or up the ladder / rope
var cave_h := 4.0               # metres of ladder or rope (one hand-over-hand cycle per 0.6 m)
var _t := 0.0
var _once := ""
var _rev := false
var _down := false
var _stance := 0
var _sheet := {}
var _tex := {}
var _quads := {}
var _sprite: MeshInstance3D
var _ghost: MeshInstance3D
var _mat: ShaderMaterial
var _gmat: ShaderMaterial
var _was_low := false
var _learned := false
var _slip_cool := 3.0
var _dizzy_cool := 4.0
var _dizzy_amt := 0.0           # 0..1, eases in and out with the dizzy state (camera sway)
var _sway_t := 0.0
var _umat: ShaderMaterial        # the under-water pass (next_pass of _mat)
var _kick := 0.0                # extra camera lurch while a dizzy stumble plays


func _ready() -> void:
	_sheet = JSON.parse_string(FileAccess.get_file_as_string(DIR + "sprites.json"))
	_mat = ShaderMaterial.new()
	_mat.shader = SPRITE
	_mat.set_shader_parameter("coat", coat.tex)
	_umat = ShaderMaterial.new()
	_umat.shader = UNDER
	_mat.next_pass = _umat
	_gmat = ShaderMaterial.new()
	_gmat.shader = GHOST
	_gmat.render_priority = 50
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
	_learn()
	show_frame()


func has_move(mv: String) -> bool:
	return _sheet.has(mv)


func _name_of(mv: String) -> String:
	if not _sheet.has(mv):
		mv = "walk" if STRIDE.has(mv) and mv != "crouch" else "idle"      # a move not packed yet
	return mv + "_t" if torch and _sheet.has(mv + "_t") else mv


func _load(mv: String) -> void:
	if _tex.has(mv):
		return
	var p: Texture2D = null
	if ResourceLoader.exists(DIR + "%s_8_p.png" % mv):
		p = load(DIR + "%s_8_p.png" % mv)
	_tex[mv] = [load(DIR + "%s_8_c.png" % mv), load(DIR + "%s_8_n.png" % mv), p]
	var q := QuadMesh.new()
	q.size = Vector2(float(_sheet[mv]["cw"]), float(_sheet[mv]["ch"])) / PXM
	_quads[mv] = q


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
func play(mv: String) -> void:
	if not _sheet.has(mv):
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
	return _down or _once == "faint" or _once == "getup"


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


func _walk_move(stance: int, speed: float) -> String:
	if stance == 2:
		return "crawl"
	if stance == 1:
		return "crouch"
	if ground == &"swim":
		return "swim" if _sheet.has("swim") else "wade"     # (the swim atlases come from the captain renders)
	if ground in [&"snow", &"mud", &"wade"]:
		return String(ground)
	if ground == &"ice":
		return "ice"
	if WALK_OF.has(health):
		return WALK_OF[health]
	if speed > 2.4 and not health in NO_RUN:
		return "run"
	if WX_WALK.has(weather):
		return WX_WALK[weather]
	if ground == &"sand":
		return "sand"
	return "walk"


func _idle_move(stance: int) -> String:
	if stance == 2:
		return "prone"
	if stance == 1:
		return "kneel"
	if ground == &"swim":
		return "tread" if _sheet.has("tread") else "idle"
	if IDLE_OF.has(health):
		return IDLE_OF[health]
	if WX_IDLE.has(weather):
		return WX_IDLE[weather]
	return "idle"


## pick the move from speed, stance, ground, weather and health, and advance it
func drive(delta: float, speed: float, stance := 0) -> void:
	if cave_move != "" and _drive_cave(delta, speed, stance):
		return
	if _down or _once == "faint" or _once == "getup":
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
	if speed > (0.06 if stance == 2 else 0.15):
		play(_walk_move(stance, speed))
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
	var tw := float(tex[0].get_width())
	var thh := float(tex[0].get_height())
	var cw := float(sh["cw"])
	var ch := float(sh["ch"])
	var fr := Vector4(f * cw / tw, row * ch / thh, cw / tw, ch / thh)
	var foot := global_position
	var off := cam_basis.x * ((cw * 0.5 - float(sh["ax"])) / PXM) + cam_basis.y * ((float(sh["ay"]) - ch * 0.5) / PXM)
	for mi in [_sprite, _ghost]:
		mi.mesh = _quads[mv]
		mi.global_transform = Transform3D(cam_basis, foot + off)
		mi.visible = shown
	_ghost.visible = shown and ghost_on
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
	_umat.set_shader_parameter("under", minf(water_sink, sink) if not indoor else 0.0)
	_umat.set_shader_parameter("push", push)
	_gmat.set_shader_parameter("col", tex[0])
	_gmat.set_shader_parameter("nrm", tex[1])
	_gmat.set_shader_parameter("sink", sink)
	_gmat.set_shader_parameter("frame", fr)
