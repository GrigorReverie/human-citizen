extends Node
## Grigor 12-23: "a person's shadow is going flat in the floor but then goes up a wall if it crosses on top of it".
## Each frame the sunlit people offer their shown frame (CaptainSprite.pp_cands); the nearest 8 to the view's focus
## are drawn side by side into one small picture (pp_tex, 8 slots of 64 x 144 px) and their feet and frame sizes go to
## the shaders (ppN / pqN). Every lit surface then finds their shadow by sending its sun ray to the person's plane
## (light_common pp_shadow): flat on the ground, up a wall, over a crate or the rover, onto another person.
## People past the 8 keep their flat ground card.

const SLOTS := 8
const SW := 64
const SH := 144

var vp: SubViewport
var spr: Array[Sprite2D] = []
var focus := Vector3.ZERO           # the view's ground centre (valley_main sets it)
var camera: Camera3D
var on := true


func _ready() -> void:
	process_priority = 100          # after every person has offered this frame's picture
	vp = SubViewport.new()
	vp.size = Vector2i(SW * SLOTS, SH)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR      # the half-size sheets drawn up smooth
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	for i in SLOTS:
		var s := Sprite2D.new()
		s.centered = false
		s.region_enabled = true
		s.position = Vector2(i * SW, 0)
		s.visible = false
		vp.add_child(s)
		spr.append(s)
	RenderingServer.global_shader_parameter_set("pp_tex", vp.get_texture())


func _process(_delta: float) -> void:
	var cands: Array = CaptainSprite.pp_cands
	CaptainSprite.pp_cands = []
	var slot := {}
	if on and not cands.is_empty():
		cands.sort_custom(func(a, b): return Vector2(a[1].x - focus.x, a[1].z - focus.z).length_squared() < Vector2(b[1].x - focus.x, b[1].z - focus.z).length_squared())
	var n := mini(cands.size(), SLOTS) if on else 0
	for i in SLOTS:
		var name_a := "pp%d" % i
		if i >= n:
			spr[i].visible = false
			RenderingServer.global_shader_parameter_set(name_a, Vector4.ZERO)
			continue
		var c: Array = cands[i]
		var foot: Vector3 = c[1]
		var col: Texture2D = c[2]
		var fr: Vector4 = c[3]
		var sh: Dictionary = c[4]
		var ts := Vector2(col.get_width(), col.get_height())
		var rr := Rect2(fr.x * ts.x, fr.y * ts.y, fr.z * ts.x, fr.w * ts.y)
		spr[i].texture = col
		spr[i].region_rect = rr
		spr[i].scale = Vector2(float(SW) / rr.size.x, float(SH) / rr.size.y)
		spr[i].visible = true
		var pxm := float(sh.get("pxm", CaptainSprite.PXM))
		var cw := float(sh["cw"])
		var ch := float(sh["ch"])
		RenderingServer.global_shader_parameter_set(name_a, Vector4(foot.x, foot.y, foot.z, 1.0))
		RenderingServer.global_shader_parameter_set("pq%d" % i, Vector4(float(sh["ax"]) / cw, float(sh["ay"]) / ch, cw / pxm, ch / pxm))
		slot[c[0]] = i
	CaptainSprite.pp_slot = slot
	# the plane's across axis: square to the sun, turned to the camera's right (as the flat card did)
	var L := CaptainSprite.sun
	var side := Vector2(-L.z, L.x)
	if side.length() < 0.01:
		side = Vector2(1, 0)
	side = side.normalized()
	var cos_e := 0.82
	if camera:
		var r := Vector2(camera.global_basis.x.x, camera.global_basis.x.z)
		if side.dot(r) < 0.0:
			side = -side
		cos_e = maxf(camera.global_basis.y.y, 0.3)
	RenderingServer.global_shader_parameter_set("pp_side", Vector4(side.x, side.y, cos_e, 1.0 if n > 0 else 0.0))
