extends Node3D
class_name OutriderSprite
## The Outrider as pixel pictures (12-30, Grigor's pick "I like it with 6 and animating"): not one picture per side like the
## Burro but the pieces she is made of, so she can settle on her arms, lower her ramp and turn her turret by herself.
## Body, six wheels, six arms, ramp, turret, drill arm and dome: 17 instances of one MultiMesh from one atlas, one draw.
## The pictures are made from the mock-up's own model by blender/outrider-bake (32 headings, 11.25 degrees apart). What is the
## same left and right is baked for one half and mirrored: a mirrored heading is 90 - h, seen from the corner camera.
## Every pixel knows its height, so pieces sort against each other and against people whatever way she faces
## (piece_rig.gdshader). Leaning is a flat shear of a piece's picture, worked out in _frame_of().

const DIR := "res://pixel/rover/"
const STEP := 11.25
const N := 19                       # instances (17, and the scanning mast's two while it is up)
const LIFT := 0.66                  # the body rides this high above its low seat
const LOW := 0.96                   # how far it comes down to board (0.66 + 0.30)
const HINGE := Vector3(-3.3, 0.72, 0)
const RAMP_L := 1.55
const TURRET := Vector3(0.45, 2.45, 0)
const MAST := Vector3(1.42, 2.36, -0.52)      # the roof hatch the scanning mast comes up through; her dome rides on it
const MAST_A := 2.0                 # how far its thick length comes out, then the thin one inside it
const MAST_B := 1.85
const HUB := 0.86                   # wheel radius
# arms: turns on the body here; the wheel hangs at the end. [x, z side, way along her, length]
const ARMS := [[1.3, -1.0, 1.0, 1.149], [1.3, 1.0, 1.0, 1.149], [1.3, -1.0, -1.0, 1.149], [1.3, 1.0, -1.0, 1.149], [-1.32, -1.0, -1.0, 1.098], [-1.32, 1.0, -1.0, 1.098]]
const ARM_Y := 0.8
const ARM_Z := 1.68
const WHEEL_Z := 2.1
const ARM_A := [-40.0, -14.0, 12.0] # the angles the arm is drawn at
const RAMP_N := 6
## Her paints (Grigor 12-30: "different paint schemes ... ones I can later earn or purchase"; "Default should be factory").
## main, acc: what the white panels and the orange details are multiplied by (rig_paint in piece_body.gdshaderinc); no new
## pictures. see: the two colours on the list
const PAINTS := {
	"factory": {"name": "Factory", "main": Color(1, 1, 1), "acc": Color(1, 1, 1), "see": [Color("e6e2d9"), Color("e0702a")]},
	"sand": {"name": "Sand", "main": Color(1.0, 0.84, 0.56), "acc": Color(0.86, 0.82, 0.72), "see": [Color("d9b67a"), Color("c9bfa6")]},
	"night": {"name": "Night grey", "main": Color(0.33, 0.38, 0.46), "acc": Color(0.93, 0.62, 0.2), "see": [Color("4b5768"), Color("dc9230")]},
	"canyon": {"name": "Canyon red", "main": Color(0.80, 0.43, 0.30), "acc": Color(0.95, 0.90, 0.80), "see": [Color("b5613f"), Color("e4d8c0")]},
	"moss": {"name": "Moss green", "main": Color(0.52, 0.58, 0.40), "acc": Color(0.93, 0.80, 0.42), "see": [Color("76835a"), Color("dcbd63")]},
}
const PAINT_S := 0.9                 # s a new paint takes to come over her

# what the rover says (set before pose())
var heading := 0.0
var pitch := 0.0                    # the land and her springs, nose up +
var roll := 0.0                     # right side up +
var low := 0.0                      # 0 riding .. 1 down on her belly
var mast := 0.0                     # 0 down in the roof .. 1 all the way up
var ramp := 0.0                     # 0 shut .. 1 on the ground
var bob := 0.0
var steer := 0.0
var spin := 0.0
var wheel_y := PackedFloat32Array([0, 0, 0, 0, 0, 0])      # the ground under each wheel, from her own ground height
var turret := 0.0                   # world heading of the gun
var tool := "gun"
var kick := 0.0
var lamps := 0.0
var hold := 0.0                     # 1 on a ship's ramp .. 2 in her hold: she belongs to the room he sees when the roof is off, instead of giving way to it
var paint := "factory"
var _pk := [0.0, Color.WHITE, Color.WHITE]          # the paint on her now: how much, panels, details
var _ptw: Tween
var pieces: PixelPieces
var pics := DIR + "outrider"         # her picture set (another vehicle made of pieces has its own, and its own pack)
var key := "outrider"
var ghost := false
var hd_pack := "rover_hd"
var body_xf := Transform3D.IDENTITY # her body now, in the world (seats, lamps, muzzle)
var _hd := false
var water := Vector4.ZERO            # in water (WaterRide): the surface's height, 1, how white it froths, the skirt that shows below it
var wet := Vector2.ZERO              # wet up to this height (world), how wet
var sunk := 0.0                      # m her wheels stand in the ground (mud, soft sand): that much of them is out of sight
var _cut := 0.0
var lift := 0.0                      # the turret rides up on its neck (the mining arm, V3MineFx)
var _js := {}
var _mat := ShaderMaterial.new()
var _gmat: ShaderMaterial
var _mm: MultiMesh
var _gm: MultiMesh
var _n := 0
var _sz := Vector2.ONE
var _mpp := 0.06
var _rv := Vector3(0.70711, 0, 0.70711)       # screen right, on the ground
var _hb := Vector3(-0.70711, 0, 0.70711)      # towards the camera, on the ground
const SP := 0.573576                          # sin, cos of the camera's 35 degrees
const CP := 0.819152
var _up := Vector3.UP


func _ready() -> void:
	top_level = true
	if pieces:
		_rv = pieces.right_axis
	_hb = _rv.cross(Vector3.UP).normalized()
	_up = Vector3.UP * CP - _hb * SP
	_mat.shader = preload("res://pixel/rover/piece_rig.gdshader")
	_mat.set_shader_parameter("mover", 1.0)
	var up := get_parent()        # (the Mule and the Outrider in the same paint: brask_sprite.gd ROVER_GAIN; link shipgain=0 = old)
	var gain_on := true
	while up != null:
		if up.get("opts") is Dictionary:
			gain_on = str(up.opts.get("shipgain", "1")) != "0"
			break
		up = up.get_parent()
	if gain_on:
		_mat.set_shader_parameter("gain", BraskSprite.ROVER_GAIN)
	if pieces:
		pieces.mats[key] = _mat            # night, lit ... follow the other pictures
	_mm = _multi(N, _mat)
	if ghost:
		_gmat = ShaderMaterial.new()
		_gmat.shader = preload("res://pixel/rover/piece_rig_ghost.gdshader")
		_gmat.render_priority = 107
		_gm = _multi(1, _gmat)
	_use(false)


func _exit_tree() -> void:
	if pieces and pieces.mats.get(key) == _mat:
		pieces.mats.erase(key)


func _multi(n: int, mat: ShaderMaterial) -> MultiMesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.center_offset = Vector3(0, 0.5, 0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true               # (the instances are placed in the world)
	mi.extra_cull_margin = 12.0
	add_child(mi)
	return mm


func _use(hd: bool) -> void:
	var b := pics + ("_hd" if hd else "")
	_js = JSON.parse_string(FileAccess.get_file_as_string(b + ".json"))
	_sz = Vector2(_js["size"][0], _js["size"][1])
	_mpp = float(_js["mpp"])
	_hd = hd
	for m in [_mat, _gmat]:
		if m != null:
			m.set_shader_parameter("col", load(b + "_col.png"))
			m.set_shader_parameter("nh", load(b + "_nh.png"))


## put a paint on; `now` = already on her (a loaded game)
func set_paint(id: String, now := false) -> void:
	if not PAINTS.has(id):
		id = "factory"
	paint = id
	var p: Dictionary = PAINTS[id]
	var from := _pk.duplicate()
	var to := [0.0 if id == "factory" else 1.0, p["main"], p["acc"]]
	if id == "factory":                               # (it leaves in its own colours)
		to = [0.0, from[1], from[2]]
	elif float(from[0]) <= 0.0:
		from = [0.0, to[1], to[2]]
	if _ptw != null:
		_ptw.kill()
	if now or not is_inside_tree():
		_paint_at(1.0, from, to)
		return
	_ptw = create_tween()
	_ptw.tween_method(_paint_at.bind(from, to), 0.0, 1.0, PAINT_S)


func _paint_at(k: float, from: Array, to: Array) -> void:
	k = smooth(k)
	_pk = [lerpf(from[0], to[0], k), (from[1] as Color).lerp(to[1], k), (from[2] as Color).lerp(to[2], k)]
	_mat.set_shader_parameter("paint_on", _pk[0])
	_mat.set_shader_parameter("paint_main", Vector3(_pk[1].r, _pk[1].g, _pk[1].b))
	_mat.set_shader_parameter("paint_acc", Vector3(_pk[2].r, _pk[2].g, _pk[2].b))


## the close-up pictures while he is near and zoomed in (as the Burro: BraskSprite.view_m / focus)
func _pick_set() -> void:
	var near := BraskSprite.view_m < (40.0 if _hd else 34.0) * (1.5 if AppBuild.on() else 1.0) and Vector2(global_position.x, global_position.z).distance_to(BraskSprite.focus) < BraskSprite.view_m * 1.3 + 12.0
	if near and not _hd and hd_pack != "":
		if ResourceLoader.exists(pics + "_hd_col.png") or OutfitPack.fetch(hd_pack, pics + "_hd_col.png"):
			_use(true)
	elif _hd and not near:
		_use(false)


static func smooth(k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


## how high the body rides above its low seat, and its tilt while it settles (the tail goes down first, then the nose)
func ride() -> Vector2:
	var a := smooth(low * 1.5)
	var b := smooth(low * 1.5 - 0.5)
	return Vector2(LIFT - (a + b) * 0.5 * LOW, (a - b) * LOW / 4.52)


## the ramp's angle from standing shut (0) to lying on the ground
func ramp_angle() -> float:
	return smooth(ramp) * (PI * 0.5 + asin(clampf((HINGE.y + LIFT - LOW - 0.05) / RAMP_L, 0.0, 1.0)))


## the water she stands in, for her pictures; what sorts her against the land is the water's top, not the bed she stands on
func _water(at: Vector3) -> Vector3:
	for m in [_mat, _gmat]:
		if m != null:
			m.set_shader_parameter("rig_water", water)
			m.set_shader_parameter("rig_wet", wet)
	return Vector3(at.x, maxf(at.y, water.x), at.z) if water.y > 0.5 else at


func pose() -> void:
	if not is_visible_in_tree() or _mm == null:
		return
	_pick_set()
	_n = 0
	var i32 := posmod(roundi((rad_to_deg(heading) - 45.0) / STEP), 32)
	var hq := deg_to_rad(45.0 + i32 * STEP)
	var at := global_position
	var rd := ride()
	var b0 := Basis(Vector3.UP, hq)
	var lean := b0 * Basis(Vector3(0, 0, 1), pitch + rd.y) * Basis(Vector3(1, 0, 0), -roll) * b0.inverse()
	var bb := lean * b0
	body_xf = Transform3D(bb, at + Vector3(0, rd.x + bob, 0))
	var on := _water(at)
	_mat.set_shader_parameter("rig_at", on)
	_mat.set_shader_parameter("lamp_k", lamps)
	_mat.set_shader_parameter("in_room", hold)
	if _gmat:
		_gmat.set_shader_parameter("rig_at", on)
	# the body
	_put("body", 0, i32, true, body_xf.origin, lean, false)
	if _gm:
		_gm.set_instance_transform(0, _mm.get_instance_transform(0))
		_gm.set_instance_color(0, _mm.get_instance_color(0))
		_gm.set_instance_custom_data(0, _mm.get_instance_custom_data(0))
	# wheels hang where their arms reach
	var sf := posmod(int(floor(spin / (TAU / 14.0) * 3.0)), 3)
	for k in 6:
		var a: Array = ARMS[k]
		var piv := body_xf * Vector3(a[0], ARM_Y, ARM_Z * a[1])
		var hub_y: float = at.y + wheel_y[k] + HUB
		var dy := clampf(hub_y - piv.y, -float(a[3]) * 0.98, float(a[3]) * 0.98)
		var dx: float = sqrt(float(a[3]) * float(a[3]) - dy * dy) * a[2]
		var fwd := b0.x
		var hub := piv + fwd * dx + b0.z * (WHEEL_Z - ARM_Z) * float(a[1])
		var st := steer if k < 2 else 0.0
		var wi := posmod(roundi((rad_to_deg(hq + st) - 45.0) / STEP), 32)
		# (a left wheel is the right one seen from the mirrored side, and rolls the other way round in the picture)
		var left: bool = float(a[1]) < 0.0
		_cut = sunk
		_put("wheel", sf, posmod(-wi, 32) if left else wi, false, Vector3(hub.x, at.y + wheel_y[k], hub.z), Basis.IDENTITY, left)
		_cut = 0.0
		# the arm: the nearest of its drawn angles, turned the rest of the way in its own plane
		var ang := rad_to_deg(atan2(dy, absf(dx)))
		var af := 0
		for q in 3:
			if absf(ARM_A[q] - ang) < absf(ARM_A[af] - ang):
				af = q
		var ai := i32 if float(a[2]) > 0.0 else i32 + 16
		var flip: bool = float(a[1]) * float(a[2]) < 0.0
		if flip:
			ai = -i32 if float(a[2]) > 0.0 else -i32 + 16
		_put("arm", af, posmod(ai, 32), false, piv, Basis(b0.z, deg_to_rad((ang - ARM_A[af]) * float(a[2]))), flip, b0.x)
	# what rides on the body
	var hinge := body_xf * HINGE
	_put("ramp", clampi(roundi(ramp_angle() / (PI * 0.5 + asin((0.72 - 0.35) / RAMP_L)) * (RAMP_N - 1)), 0, RAMP_N - 1), i32, true, hinge, lean, false)
	_put("drill", 0, i32, false, body_xf * Vector3(-3.46, 0, -1.24), lean, false)
	# the mast: both lengths wait inside the hull (her nearer side hides them) and slide out, the dome on top
	var ma := smooth(mast * 2.0) * MAST_A
	var mb := smooth(mast * 2.0 - 1.0) * MAST_B
	if mast > 0.0:
		_put("mast_a", 0, 0, false, body_xf * (MAST + Vector3(0, ma - MAST_A, 0)), lean, false)
		_put("mast_b", 0, 0, false, body_xf * (MAST + Vector3(0, ma - MAST_A + mb, 0)), lean, false)
	_put("dome", 0, 0, false, body_xf * (MAST + Vector3(0, 0.28 + ma + mb, 0)), lean, false)
	var ti := posmod(roundi((rad_to_deg(turret) - 45.0) / STEP), 32)
	var tq := Basis(Vector3.UP, deg_to_rad(45.0 + ti * STEP))
	_put("tur_" + tool, 0, ti, false, body_xf * TURRET - tq.x * kick * 0.12 + Vector3(0, lift, 0), lean, false)
	_mm.visible_instance_count = _n


## one piece: its picture f at heading i, its own origin o in the world, how it leans. half = baked for half the headings
func _put(part: String, f: int, i: int, half: bool, o: Vector3, lean: Basis, flip: bool, plane := Vector3.ZERO) -> void:
	var p: Dictionary = _js["parts"][part]
	var row: Array = p["f"][mini(f, p["f"].size() - 1)]
	if half and i > 16:
		i = 32 - i
		flip = true
	var r: Array = row[i % row.size()]
	var w: float = float(r[2]) * _mpp
	var h: float = float(r[3]) * _mpp
	var anchor: float = 1.0 - float(r[5]) / float(r[3])
	var cx: float = (0.5 - float(r[4]) / float(r[2])) * w * (-1.0 if flip else 1.0)      # the picture's middle, right of its origin
	var ex := _rv                       # where a step right and a step up the picture lie on the piece
	var eu := -_hb / SP
	var dx := 0.0
	var du := 0.0
	if lean != Basis.IDENTITY:
		if plane != Vector3.ZERO and absf(plane.dot(_rv)) > 0.3:          # a flat piece standing along her (an arm)
			var tr := (plane - Vector3.UP * (plane.dot(_up) / CP)) / plane.dot(_rv)
			var tu := Vector3.UP / CP
			ex = lean * tr
			eu = lean * tu
			dx = ex.y - tr.y
			du = eu.y - tu.y
		elif plane == Vector3.ZERO:
			ex = lean * _rv
			eu = lean * (-_hb / SP)
			dx = ex.y
			du = eu.y
			# (the shear is worked out at the piece's mid height, not at its foot)
			var mid: float = float(p["y0"]) + float(p["range"]) * 0.4
			var d0 := _hb * (mid * CP / SP) + Vector3.UP * mid
			o += lean * d0 - d0
	o += _at_screen(cx * ex.dot(_rv), cx * ex.dot(_up), cx * dx)
	var t := Transform3D(Basis(Vector3(w * ex.dot(_rv), w * ex.dot(_up), w * dx), Vector3(h * eu.dot(_rv), h * eu.dot(_up), h * du), Vector3(0, 0, (-1.0 if flip else 1.0) * (1.0 + _cut))), o)          # (its length: how much of its foot the ground hides)
	_mm.set_instance_transform(_n, t)
	_mm.set_instance_color(_n, Color(0.0, float(p["y0"]), anchor, float(p["range"]) / 64.0))
	_mm.set_instance_custom_data(_n, Color(float(r[0]) / _sz.x, float(r[1]) / _sz.y, float(r[2]) / _sz.x, float(r[3]) / _sz.y))
	_n += 1


## the step in the world that moves a point sx right and su up on the screen and y metres up in the world
func _at_screen(sx: float, su: float, y: float) -> Vector3:
	return _rv * sx + Vector3.UP * y + _hb * ((y * CP - su) / SP)


## where the gun's barrel ends
func muzzle() -> Vector3:
	var b := Basis(Vector3.UP, turret)
	return body_xf * TURRET + b.x * 1.55 + Vector3(0, 0.3, 0) - b.z * -0.1
