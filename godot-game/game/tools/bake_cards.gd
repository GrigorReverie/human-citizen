extends SceneTree
## Performance round 1 (2026-12-13): bakes every Halden plant into painted cards, seen from the game camera
## (35 deg down, turned 45 deg to a corner) at 8 turns, from the same lite kit meshes the game draws.
## Writes places/halden/kit/cards/: paint.png (vertex paint + coverage), form.png (normal + leafiness + height)
## and cards.json (per plant: cell size, where its base sits in the cell, height scale).
## Needs a GPU context: xvfb-run -a godot --rendering-driver opengl3 --path . -s res://tools/bake_cards.gd
const CELL := 80
const COLS := 16
const TURNS := 8
const PITCH := 35.0
const YAW := -45.0
const OUT := "res://places/halden/kit/cards/"

var vp: SubViewport
var cam: Camera3D
var mi: MeshInstance3D
var mat: ShaderMaterial
var names: Array = []
var lib: MeshLibrary


func _initialize() -> void:
	lib = load("res://places/halden/kit/halden_kit_lite.res")
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://places/halden/kit/halden_kit.json"))
	for key in meta:
		if String(key).begins_with("plant:"):
			for m in meta[key]:
				names.append(m["name"])
	vp = SubViewport.new()
	vp.size = Vector2i(CELL, CELL)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(vp)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 1.0
	cam.far = 200.0
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	cam.environment = env
	vp.add_child(cam)
	mi = MeshInstance3D.new()
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/card_bake.gdshader")
	mi.material_override = mat
	vp.add_child(mi)
	_run.call_deferred()


func _dirs() -> Array:
	var pitch := deg_to_rad(PITCH)
	var back := Vector3(0, sin(pitch), cos(pitch)).rotated(Vector3.UP, deg_to_rad(YAW))
	var fwd := -back.normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var up := right.cross(fwd).normalized()
	return [fwd, right, up]


func _shot() -> Image:
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()


func _run() -> void:
	var d := _dirs()
	var fwd: Vector3 = d[0]
	var right: Vector3 = d[1]
	var up: Vector3 = d[2]
	var by_name := {}
	for id in lib.get_item_list():
		by_name[lib.get_item_name(id)] = lib.get_item_mesh(id)
	# colour check: does a raw 0.5 come back as 128 (no sRGB step)?
	var qm := QuadMesh.new()
	mi.mesh = qm
	mat.set_shader_parameter("mode", 3)
	cam.size = 1.2
	cam.global_position = Vector3(0, 0, 50)
	cam.look_at(Vector3.ZERO, Vector3.UP)
	vp.msaa_3d = Viewport.MSAA_DISABLED
	var chk: Image = await _shot()
	var c := chk.get_pixel(CELL / 2, CELL / 2)
	print("colour check (expect 0.5 0.25 0.75): ", c)
	var srgb := absf(c.g - 0.25) > 0.06
	vp.msaa_3d = Viewport.MSAA_4X
	var rows := int(ceil(names.size() * TURNS / float(COLS)))
	var paint := Image.create(COLS * CELL, rows * CELL, false, Image.FORMAT_RGBA8)
	var form := Image.create(COLS * CELL, rows * CELL, false, Image.FORMAT_RGBA8)
	var info := []
	for ni in names.size():
		var nm: String = names[ni]
		var mesh: Mesh = by_name[nm]
		mi.mesh = mesh
		var pv: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		# bounds in the camera plane over all turns (base at the origin)
		var r0 := 1e9
		var r1 := -1e9
		var u0 := 1e9
		var u1 := -1e9
		var hmax := 0.01
		for k in TURNS:
			var b := Basis(Vector3.UP, k * TAU / TURNS)
			for v in pv:
				var w := b * v
				r0 = minf(r0, w.dot(right))
				r1 = maxf(r1, w.dot(right))
				u0 = minf(u0, w.dot(up))
				u1 = maxf(u1, w.dot(up))
				hmax = maxf(hmax, w.y)
		var size := maxf(r1 - r0, u1 - u0) * 1.06 + 0.04
		var cr := (r0 + r1) * 0.5
		var cu := (u0 + u1) * 0.5
		hmax *= 1.02
		info.append({"name": nm, "size": size, "off_r": cr, "off_u": cu, "hscale": hmax})
		cam.size = size
		var center := right * cr + up * cu
		cam.global_position = center - fwd * 60.0
		cam.look_at(center, Vector3.UP)
		mat.set_shader_parameter("hscale", hmax)
		for k in TURNS:
			mi.transform = Transform3D(Basis(Vector3.UP, k * TAU / TURNS), Vector3.ZERO)
			var shots := []
			for mode in 3:
				mat.set_shader_parameter("mode", mode)
				shots.append(await _shot())
			var cell := ni * TURNS + k
			var ox := (cell % COLS) * CELL
			var oy := (cell / COLS) * CELL
			for y in CELL:
				for x in CELL:
					var a: Color = shots[0].get_pixel(x, y)
					var nrm: Color = shots[1].get_pixel(x, y)
					var hh: Color = shots[2].get_pixel(x, y)
					var cov := a.a
					var col := Color(a.r, a.g, a.b)
					if srgb:
						col = col.srgb_to_linear()
						nrm = nrm.srgb_to_linear()
						hh = hh.srgb_to_linear()
					if cov > 0.0:
						# MSAA edges come back pre-multiplied: undo it so the paint keeps its colour
						col = Color(col.r / cov, col.g / cov, col.b / cov)
						nrm = Color(nrm.r / cov, nrm.g / cov, nrm.b / cov)
						hh = Color(hh.r / cov, hh.g / cov, hh.b / cov)
					paint.set_pixel(ox + x, oy + y, Color(col.r, col.g, col.b, cov))
					form.set_pixel(ox + x, oy + y, Color(nrm.r, nrm.g, nrm.b, hh.r))
		print("baked ", nm, "  size %.2f m" % size)
	_dilate(paint, form, rows)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	paint.save_png(OUT + "paint.png")
	form.save_png(OUT + "form.png")
	var f := FileAccess.open(OUT + "cards.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"cell": CELL, "cols": COLS, "turns": TURNS, "rows": rows, "pitch": PITCH, "yaw": YAW, "plants": info}, "\t"))
	f.close()
	print("cards: ", names.size(), " plants x ", TURNS, " turns -> ", paint.get_size())
	quit()


## spreads each card's edge colours into the empty texels around it, so smaller copies of the picture (mipmaps)
## don't pull black into the leaf edges
func _dilate(paint: Image, form: Image, rows: int) -> void:
	var w := paint.get_width()
	var h := paint.get_height()
	for it in 4:
		var src := paint.duplicate()
		var srcf := form.duplicate()
		for y in h:
			for x in w:
				if src.get_pixel(x, y).a > 0.0:
					continue
				var acc := Color(0, 0, 0, 0)
				var accf := Color(0, 0, 0, 0)
				var n := 0
				for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var px: int = x + o.x
					var py: int = y + o.y
					if px < 0 or py < 0 or px >= w or py >= h:
						continue
					if px / CELL != x / CELL or py / CELL != y / CELL:
						continue
					var s: Color = src.get_pixel(px, py)
					if s.a > 0.0 or (it > 0 and (s.r + s.g + s.b) > 0.0):
						acc += Color(s.r, s.g, s.b, 0)
						accf += srcf.get_pixel(px, py)
						n += 1
				if n > 0:
					paint.set_pixel(x, y, Color(acc.r / n, acc.g / n, acc.b / n, 0.0))
					var fc := accf / float(n)
					form.set_pixel(x, y, Color(fc.r, fc.g, fc.b, 0.0))
