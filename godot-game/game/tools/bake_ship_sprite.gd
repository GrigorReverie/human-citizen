extends SceneTree
## Pixel pivot: bakes the parked Brask (landed at heading 0, knelt, ramp down) into a flat library piece: colour
## (flat even light, so the game can relight it), view-space normals and height, at the game's own camera
## (35 degrees down, corner view). Also a wrecked variant for the crash site. Writes pixel/ships/<name>_col.png,
## _nh.png and pixel/ships/ships.json (merged into the pieces library at run time by PixelPieces).
## xvfb-run -a godot --rendering-driver opengl3 --path . -s res://tools/bake_ship_sprite.gd
const MPP := 0.06
const TOP_MPP := 0.08
const PITCH := 35.0
const YAW := -45.0
const NRM := "shader_type spatial;\nrender_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;\nvec3 to_lin(vec3 c){return mix(c/12.92,pow((c+0.055)/1.055,vec3(2.4)),step(0.04045,c));}\nvoid fragment(){vec3 n=FRONT_FACING?NORMAL:-NORMAL;ALBEDO=to_lin(n*0.5+0.5);}"
const HGT := "shader_type spatial;\nrender_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;\nuniform float y0=0.0;\nvarying float h;\nvec3 to_lin(vec3 c){return mix(c/12.92,pow((c+0.055)/1.055,vec3(2.4)),step(0.04045,c));}\nvoid vertex(){h=(MODEL_MATRIX*vec4(VERTEX,1.0)).y;}\nvoid fragment(){float v=clamp((h-y0)/24.0,0.0,1.0);ALBEDO=to_lin(vec3(v));}"

var vp: Node
var cam: Camera3D
var ship: Node3D
var step := 0
var variants := [["brask_landed", {}], ["brask_wreck", {"all": 3}]]
var vi := 0
var out := {}
var pass_i := 0
var imgs := {}
var wait := 0
var y_min := 0.0


func _initialize() -> void:
	RenderingServer.global_shader_parameter_set("hf_mode", 0.0)
	RenderingServer.global_shader_parameter_set("sun_dir", Vector3(0, 1, 0))
	RenderingServer.global_shader_parameter_set("sun_color", Color(0, 0, 0))
	RenderingServer.global_shader_parameter_set("sky_color", Color(1, 1, 1))
	RenderingServer.global_shader_parameter_set("shade_color", Color(1, 1, 1))
	RenderingServer.global_shader_parameter_set("bounce_color", Color(1, 1, 1))
	RenderingServer.global_shader_parameter_set("lamp_on", Vector4.ZERO)
	RenderingServer.global_shader_parameter_set("ss_on", Vector4.ZERO)
	root.transparent_bg = true
	vp = Node3D.new()     # only a holder node; the root window renders (run with --resolution 1100x760)
	root.add_child(vp)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 760 * MPP
	cam.near = 1.0
	cam.far = 400.0
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	cam.environment = env
	vp.add_child(cam)
	var pitch := deg_to_rad(PITCH)
	var yaw := deg_to_rad(YAW)
	_corner_cam()
	_make_ship()


func _corner_cam() -> void:
	var pitch := deg_to_rad(PITCH)
	var yaw := deg_to_rad(YAW)
	var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	cam.size = 760 * MPP
	cam.look_at_from_position(back * 150.0, Vector3.ZERO, Vector3.UP)


func _make_ship() -> void:
	if ship:
		ship.queue_free()
	ship = (load("res://scripts/brask.gd") as GDScript).new()
	vp.add_child(ship)


func _all_meshes(n: Node, acc: Array) -> void:
	if n is MeshInstance3D:
		acc.append(n)
	for c in n.get_children():
		_all_meshes(c, acc)


func _process(_d: float) -> bool:
	step += 1
	if step == 1:
		cam.current = true
	if step == 3:
		ship.kneel = 1.0
		ship.ramp_shut = 0.0
		ship.gear = 0.0
		ship.tilt_goal = 1.0
		ship.tilt = 1.0
		var v: Dictionary = variants[vi][1]
		if v.has("all"):
			# crashed: gear torn up, belly down, rolled and nose-down in the furrow
			ship.gear = 1.0
			ship.kneel = 0.0
			ship.ramp_shut = 1.0
			ship.rotation = Vector3(deg_to_rad(-6.0), deg_to_rad(18.0), deg_to_rad(-8.0))
		if v.has("all") and ship.get("model") and ship.model:
			var lv := {}
			for z in ship.model.data["zones"]:
				lv[z] = v["all"]
			ship.set_levels(lv)
	if step == 30:
		# put the lowest point of the ship on y = 0 (the ground), centre it in the frame
		var ms := []
		_all_meshes(ship, ms)
		var box := AABB()
		var first := true
		for mi in ms:
			if not mi.is_visible_in_tree():
				continue
			var a: AABB = mi.global_transform * mi.get_aabb()
			box = a if first else box.merge(a)
			first = false
		ship.position.y -= box.position.y
		ship.position.x -= box.get_center().x
		ship.position.z -= box.get_center().z
		print("ship box ", box)
		wait = step + 12
	if wait > 0 and step == wait:
		_capture()
		wait = step + 8 if pass_i <= 4 else 0
	return false


func _capture() -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var ms := []
	_all_meshes(ship, ms)
	if pass_i == 0:
		imgs["col"] = img
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = NRM
		for mi in ms:
			mi.set_meta("keep", mi.material_override)
			mi.material_override = m
	elif pass_i == 1:
		imgs["nrm"] = img
		var m2 := ShaderMaterial.new()
		m2.shader = Shader.new()
		m2.shader.code = HGT
		for mi in ms:
			mi.material_override = m2
	elif pass_i == 2:
		imgs["hgt"] = img
		# top-down: the highest surface per cell (the ship's real outline for the shadow buffer)
		cam.size = 760 * TOP_MPP
		cam.look_at_from_position(Vector3(0, 150, 0), Vector3.ZERO, Vector3(0, 0, -1))
	elif pass_i == 3:
		imgs["top"] = img
		# from below: the lowest surface per cell (the belly, so shade falls under it, not inside)
		cam.look_at_from_position(Vector3(0, -150, 0), Vector3.ZERO, Vector3(0, 0, -1))
	elif pass_i == 4:
		imgs["bot"] = img
		_corner_cam()
		_save(variants[vi][0])
		vi += 1
		if vi < variants.size():
			pass_i = -1
			_make_ship()
			step = 0
		else:
			var f := FileAccess.open("res://pixel/ships/ships.json", FileAccess.WRITE)
			f.store_string(JSON.stringify(out, " "))
			quit()
	pass_i += 1


func _save(name: String) -> void:
	var col: Image = imgs["col"]
	var nrm: Image = imgs["nrm"]
	var hgt: Image = imgs["hgt"]
	var w := col.get_width()
	var h := col.get_height()
	# crop to the opaque area
	var x0 := w
	var y0 := h
	var x1 := 0
	var y1 := 0
	for j in h:
		for i in w:
			if col.get_pixel(i, j).a > 0.5:
				x0 = mini(x0, i)
				x1 = maxi(x1, i)
				y0 = mini(y0, j)
				y1 = maxi(y1, j)
	x0 = maxi(0, x0 - 2)
	y0 = maxi(0, y0 - 2)
	x1 = mini(w - 1, x1 + 2)
	y1 = mini(h - 1, y1 + 2)
	var r := Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)
	var c := col.get_region(r)
	var nh := Image.create(r.size.x, r.size.y, false, Image.FORMAT_RGBA8)
	var top_h := 0.0
	for j in r.size.y:
		for i in r.size.x:
			var a := c.get_pixel(i, j).a
			var cc := c.get_pixel(i, j)
			# undo the flat capture light (sky fill 0.62)
			c.set_pixel(i, j, Color(minf(cc.r / 0.62, 1.0), minf(cc.g / 0.62, 1.0), minf(cc.b / 0.62, 1.0), 1.0 if a > 0.5 else 0.0))
			var n := nrm.get_pixel(x0 + i, y0 + j)
			var hv := hgt.get_pixel(x0 + i, y0 + j).r
			top_h = maxf(top_h, hv * 24.0)
			nh.set_pixel(i, j, Color(n.r, n.g, hv, 1.0 if a > 0.5 else 0.0))
	# height channel as a fraction of the top
	for j in r.size.y:
		for i in r.size.x:
			var p := nh.get_pixel(i, j)
			nh.set_pixel(i, j, Color(p.r, p.g, clampf(p.b * 24.0 / maxf(top_h, 0.1), 0.0, 1.0), p.a))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://pixel/ships"))
	c.save_png(ProjectSettings.globalize_path("res://pixel/ships/%s_col.png" % name))
	nh.save_png(ProjectSettings.globalize_path("res://pixel/ships/%s_nh.png" % name))
	# the ground point under the ship's centre (world 0,0,0) in the cropped picture
	var sp := cam.unproject_position(Vector3.ZERO)
	out[name] = {"kind": "ship", "biomes": ["any"], "tech": "industrial", "wear": "wrecked" if name.ends_with("wreck") else "worn",
		"mechanics": ["board", "cover"], "sway": 0.0, "height_m": snappedf(top_h, 0.01), "footprint_r": 0.0, "tint_slots": ["faction"],
		"states": {}, "m_per_px": MPP, "anchor": [sp.x - x0, sp.y - y0], "rect": [0, 0, r.size.x, r.size.y],
		"atlas": name, "source": "godot bake of ships/brask/brask.glb (tools/bake_ship_sprite.gd)"}
	# top/bottom heights (m / 24 in 8 bits): R top, G bottom, A cover; image x = world +x, image y = world +z
	var ti: Image = imgs["top"]
	var bi: Image = imgs["bot"]
	var hb := Image.create(ti.get_width(), ti.get_height(), false, Image.FORMAT_RGBA8)
	var bw := bi.get_width()
	for j in ti.get_height():
		for i in ti.get_width():
			var t := ti.get_pixel(i, j)
			var b := bi.get_pixel(bw - 1 - i, j)      # the camera from below sees the world mirrored in x
			if t.a > 0.5:
				hb.set_pixel(i, j, Color(t.r, b.r if b.a > 0.5 else t.r, 0.0, 1.0))
	hb.save_png(ProjectSettings.globalize_path("res://pixel/ships/%s_hb.png" % name))
	out[name]["top"] = {"img": "res://pixel/ships/%s_hb.png" % name, "size": [ti.get_width() * TOP_MPP, ti.get_height() * TOP_MPP], "range": 24.0}
	print(name, " ", r, " top ", top_h)
