class_name CaptainSprite
extends Node3D
## The captain (the man, remodel round 7) as pre-rendered sprites: 8 directions, colour + normal/height
## atlases, shown on a quad that faces the fixed camera and lit live. One node any scene can add:
##   var cs := CaptainSprite.new(); body.add_child(cs); cs.camera = rig.camera
##   each frame: cs.facing = ground direction; cs.drive(delta, speed, stance)   (or play() / play_once())
## Moves: idle, walk, run, jump, press, kneelin, kneel, crouch, and the same with a torch in the left
## hand (set torch = true). Loop lengths match the real stride: walk 1.55 m, run 2.36 m, crouch 0.90 m.

const SPRITE := preload("res://shaders/sprite.gdshader")
const GHOST := preload("res://shaders/sprite_ghost.gdshader")
const DIR := "res://people/captain/"
const PXM := 80.0
const ONCE := ["jump", "press", "kneelin"]
const STRIDE := {"walk": 1.552, "run": 2.364, "crouch": 0.90}

var camera: Camera3D
var facing := Vector2(1, 0)     # ground direction he looks (world x, z)
var move := "idle"
var torch := false
var indoor := false
var sink := 0.0                 # metres of leg hidden in deep snow / mud / water
var push := 0.7                 # metres drawn towards the camera so the ground plane never cuts him; more when he stands down in a cleared path
var shown := true
var ghost_on := true
var foot_side := 0              # +1 left foot just landed, -1 right, 0 none this frame (for footprints)
var _t := 0.0
var _once := ""
var _sheet := {}
var _tex := {}
var _quads := {}
var _sprite: MeshInstance3D
var _ghost: MeshInstance3D
var _mat: ShaderMaterial
var _gmat: ShaderMaterial
var _was_low := false


func _ready() -> void:
	_sheet = JSON.parse_string(FileAccess.get_file_as_string(DIR + "sprites.json"))
	_mat = ShaderMaterial.new()
	_mat.shader = SPRITE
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
	show_frame()


func has_move(mv: String) -> bool:
	return _sheet.has(mv)


func _name_of(mv: String) -> String:
	return mv + "_t" if torch and _sheet.has(mv + "_t") else mv


func _load(mv: String) -> void:
	if _tex.has(mv):
		return
	_tex[mv] = [load(DIR + "%s_8_c.png" % mv), load(DIR + "%s_8_n.png" % mv)]
	var q := QuadMesh.new()
	q.size = Vector2(float(_sheet[mv]["cw"]), float(_sheet[mv]["ch"])) / PXM
	_quads[mv] = q


## switch the looping move; walk and run keep their place in the stride
func play(mv: String) -> void:
	if _once != "" or mv == move:
		return
	var keep := (mv in ["walk", "run"]) and (move in ["walk", "run"])
	var k := _t / float(_sheet[_name_of(move)]["n"])
	move = mv
	_t = k * float(_sheet[_name_of(mv)]["n"]) if keep else 0.0


## play a move once (jump, press, kneelin), then go back to the looping move
func play_once(mv: String) -> void:
	if _once == mv:
		return
	_once = mv
	_t = 0.0


func busy() -> bool:
	return _once != ""


## pick the move from speed and stance (0 stand, 1 kneel / crouch-walk, 2 crawl: crouch for now) and advance it
func drive(delta: float, speed: float, stance := 0) -> void:
	var low := stance > 0
	if low and not _was_low and speed < 0.15:
		play_once("kneelin")
	_was_low = low
	if low:
		play("crouch" if speed > 0.12 else "kneel")
	elif speed > 2.4:
		play("run")
	elif speed > 0.15:
		play("walk")
	else:
		play("idle")
	advance(delta, speed)


func advance(delta: float, speed := 0.0) -> void:
	foot_side = 0
	var mv := _once if _once != "" else move
	var sh: Dictionary = _sheet[_name_of(mv)]
	var n := float(sh["n"])
	var before := _t
	if STRIDE.has(mv) and speed > 0.0:
		_t += delta * speed / float(STRIDE[mv]) * n          # feet match the ground: one loop per stride
	else:
		_t += delta * float(sh["fps"])
	if _once != "" and _t >= n:
		_once = ""
		_t = 0.0
	elif STRIDE.has(mv):
		# heel strikes: left at the start of the loop, right half way
		var a := fposmod(before / n, 1.0)
		var b := fposmod(_t / n, 1.0)
		if b < a:
			foot_side = 1
		elif a < 0.5 and b >= 0.5:
			foot_side = -1
	show_frame()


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
	_mat.set_shader_parameter("frame", fr)
	_mat.set_shader_parameter("foot", foot)
	_mat.set_shader_parameter("indoor", 1.0 if indoor else 0.0)
	_mat.set_shader_parameter("sink", sink)
	_mat.set_shader_parameter("push", push)
	_gmat.set_shader_parameter("col", tex[0])
	_gmat.set_shader_parameter("frame", fr)
