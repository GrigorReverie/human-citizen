extends SceneTree
## True pixel game (Grigor 12-21 04:11Z: "try to not have anything 3d in the game and have it all true pixel game"):
## bakes the flying Brask into pre-rendered turns at the game's corner camera (35 deg down, yaw -45), so no live 3D
## ship (and no 245k-vertex model, no merge spike) is ever loaded on the phone.
## Two sets: "hover" (gear down, legs out, pods pointing down) and "cruise" (gear stowed, pods level).
## The ship is left-right symmetric, so only the headings from nose-away (45 deg) round to nose-towards (225 deg) are
## drawn (17 frames, 11.25 deg apart); the other 15 of the 32 are the same pictures mirrored (h' = 90 - h).
## Writes pixel/ships/brask_fly_col.png, brask_fly_nh.png (R,G view normal, B height / top, A cover) and
## brask_fly.json: {mpp, top_m, sets: {hover: [{h, rect, anchor}], cruise: [...]}}.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 280x240 --path . -s res://tools/bake_ship_turns.gd
## The Burro rover the same way: -- kind=burro (--resolution 200x160), sets "parked" (mast up) and "drive" (folded).
## MPP 0.26: in flight one art pixel is ~0.7 m (200 m view over ~280 art pixels), so 0.13 was four times the memory
## for nothing (2048x2240 -> ~1024x1100).
var MPP := 0.26
var KIND := "brask"
var OUT := "brask_fly"
var Y0 := -8.0
var RANGE := 32.0
const PITCH := 35.0
const YAW := -45.0
const N := 17
const STEP := 11.25
const NRM := "shader_type spatial;\nrender_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;\nvec3 to_lin(vec3 c){return mix(c/12.92,pow((c+0.055)/1.055,vec3(2.4)),step(0.04045,c));}\nvoid fragment(){vec3 n=FRONT_FACING?NORMAL:-NORMAL;ALBEDO=to_lin(n*0.5+0.5);}"
const HGT := "shader_type spatial;\nrender_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;\nuniform float y0=-8.0;\nuniform float range=32.0;\nvarying float h;\nvec3 to_lin(vec3 c){return mix(c/12.92,pow((c+0.055)/1.055,vec3(2.4)),step(0.04045,c));}\nvoid vertex(){h=(MODEL_MATRIX*vec4(VERTEX,1.0)).y;}\nvoid fragment(){float v=clamp((h-y0)/range,0.0,1.0);ALBEDO=to_lin(vec3(v));}"
var SETS := [["hover", 0.0, 1.0], ["cruise", 1.0, 0.12]]     # name, gear, pod tilt (burro: name, mast up, -)
## Grigor 12-25 23:40Z ("The 3D and the inertia the most" from V1's flying): -- set=lean bakes the Brask LEANING, so
## the push, the brakes and the bank of a turn show (FlightCore pitch / roll) without live 3D. Own atlas brask_lean
## (loaded only while she flies, so the pad and town never pay for it), 22.5 deg heading steps, MPP 0.36.
## Entries: name, gear, pod tilt, pitch deg (+ nose up), roll deg (+ right side down). Bank sets go all the way round
## (16 headings): a left bank is the right bank mirrored from the other side. Nose sets: 9 headings, mirrored as usual.
var LEAN := false
var STEP_L := 22.5
var heads := []
var _burro_parts := {}

var holder: Node3D
var cam: Camera3D
var ship: Node3D
var step := 0
var si := 0
var k := 0
var pass_i := 0
var wait := 0
var imgs := {}
var frames := {}           # set -> [{h, img_col, img_nh, anchor}]
var mats := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2 and kv[0] == "kind":
			KIND = kv[1]
		if kv.size() == 2 and kv[0] == "mpp":
			MPP = float(kv[1])
	if KIND == "burro":
		OUT = "burro_turns"
		Y0 = 0.0
		RANGE = 8.0
		if not " ".join(OS.get_cmdline_user_args()).contains("mpp="):
			MPP = 0.06
		SETS = [["parked", 1.0, 0.0], ["drive", 0.0, 0.0]]
	if " ".join(OS.get_cmdline_user_args()).contains("set=lean") and KIND == "brask":
		LEAN = true
		OUT = "brask_lean"
		if not " ".join(OS.get_cmdline_user_args()).contains("mpp="):
			MPP = 0.36
		SETS = [["hover_nd", 0.0, 1.0, -12.0, 0.0], ["hover_nu", 0.0, 1.0, 12.0, 0.0], ["hover_bank", 0.0, 1.0, 0.0, 15.0],
			["cruise_nd", 1.0, 0.12, -15.0, 0.0], ["cruise_nu", 1.0, 0.12, 15.0, 0.0], ["cruise_bank", 1.0, 0.12, 0.0, 20.0]]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			OUT = a.substr(4)           # (12-23: burro_turns_hd, mpp=0.03, --resolution 400x320: the close-up set)
	RenderingServer.global_shader_parameter_set("hf_mode", 0.0)
	RenderingServer.global_shader_parameter_set("sun_dir", Vector3(0, 1, 0))
	RenderingServer.global_shader_parameter_set("sun_color", Color(0, 0, 0))
	RenderingServer.global_shader_parameter_set("sky_color", Color(1, 1, 1))
	RenderingServer.global_shader_parameter_set("shade_color", Color(1, 1, 1))
	RenderingServer.global_shader_parameter_set("bounce_color", Color(1, 1, 1))
	RenderingServer.global_shader_parameter_set("lamp_on", Vector4.ZERO)
	RenderingServer.global_shader_parameter_set("ss_on", Vector4.ZERO)
	root.transparent_bg = true
	holder = Node3D.new()
	root.add_child(holder)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 1.0
	cam.far = 400.0
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	cam.environment = env
	holder.add_child(cam)
	var pitch := deg_to_rad(PITCH)
	var yaw := deg_to_rad(YAW)
	var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	cam.look_at_from_position(back * 150.0, Vector3.ZERO, Vector3.UP)
	if KIND == "burro":
		ship = Node3D.new()
		var model: Node3D = (load("res://pixel/burro/burro.glb") as PackedScene).instantiate()
		ship.add_child(model)
		var painter = (load("res://pixel/burro/burro_rover.gd") as GDScript).new()   # (not in the tree: only its _paint)
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			painter._paint(mi)
			_burro_parts[mi.name] = [mi, mi.basis]
			if String(mi.name).begins_with("rider_"):
				mi.visible = false
	else:
		ship = (load("res://scripts/brask.gd") as GDScript).new()
	holder.add_child(ship)
	var n := ShaderMaterial.new()
	n.shader = Shader.new()
	n.shader.code = NRM
	var hm := ShaderMaterial.new()
	hm.shader = Shader.new()
	hm.shader.code = HGT
	hm.set_shader_parameter("y0", Y0)
	hm.set_shader_parameter("range", RANGE)
	mats = {"nrm": n, "hgt": hm}
	for s in SETS:
		frames[s[0]] = []


func _meshes(nd: Node, acc: Array) -> void:
	if nd is MeshInstance3D:
		acc.append(nd)
	for c in nd.get_children():
		_meshes(c, acc)


func _set_mats(m) -> void:
	var ms := []
	_meshes(ship, ms)
	for mi in ms:
		mi.material_override = m


func _process(_d: float) -> bool:
	step += 1
	if step == 1:
		cam.current = true
		cam.size = root.size.y * MPP
	if step == 2:
		_pose_set()
		wait = step + 40          # gear and pods move into place
	if wait > 0 and step == wait:
		_capture()
	return false


func _pose_set() -> void:
	var s: Array = SETS[si]
	heads = []
	if LEAN:
		var n := 16 if float(s[4]) != 0.0 else 9
		for i in n:
			heads.append(45.0 + i * STEP_L)
	else:
		for i in N:
			heads.append(45.0 + i * STEP)
	if KIND == "burro":
		if _burro_parts.has("scanner"):      # parked: mast up; driving: folded forward over the rack (as burro_rover)
			var sc: Array = _burro_parts["scanner"]
			sc[0].basis = Basis(Vector3(0, 0, 1), -lerpf(1.1, 0.0, float(s[1]))) * sc[1]
		return
	ship.kneel = 0.0
	ship.ramp_shut = 1.0
	ship.hang = 3.0
	ship.gear = float(s[1])
	ship.tilt_goal = float(s[2])
	ship.tilt = float(s[2])
	if LEAN:
		_turn()


func _heading() -> float:
	return deg_to_rad(heads[k])


## the heading, then the lean the way the valley turns her (valley_main: rotation y = h, local Z = pitch, local X = roll)
func _turn() -> void:
	ship.rotation = Vector3(0, _heading(), 0)
	if LEAN:
		var s: Array = SETS[si]
		ship.rotate_object_local(Vector3(0, 0, 1), deg_to_rad(float(s[3])))
		ship.rotate_object_local(Vector3(1, 0, 0), deg_to_rad(float(s[4])))


func _capture() -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	if pass_i == 0:
		imgs["col"] = img
		_set_mats(mats["nrm"])
		pass_i = 1
		wait = step + 3
	elif pass_i == 1:
		imgs["nrm"] = img
		_set_mats(mats["hgt"])
		pass_i = 2
		wait = step + 3
	else:
		imgs["hgt"] = img
		_set_mats(null)
		_keep()
		pass_i = 0
		k += 1
		if k >= heads.size():
			k = 0
			si += 1
			if si >= SETS.size():
				_write()
				quit()
				return
			_pose_set()
			wait = step + 40
			return
		_turn()
		wait = step + 4


func _keep() -> void:
	var col: Image = imgs["col"]
	var nrm: Image = imgs["nrm"]
	var hgt: Image = imgs["hgt"]
	var w := col.get_width()
	var h := col.get_height()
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
	x0 = maxi(0, x0 - 1)
	y0 = maxi(0, y0 - 1)
	x1 = mini(w - 1, x1 + 1)
	y1 = mini(h - 1, y1 + 1)
	if x1 <= x0 or y1 <= y0:
		push_error("empty frame %s %d" % [SETS[si][0], k])
		return
	var r := Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)
	var c := Image.create(r.size.x, r.size.y, false, Image.FORMAT_RGBA8)
	var nh := Image.create(r.size.x, r.size.y, false, Image.FORMAT_RGBA8)
	for j in r.size.y:
		for i in r.size.x:
			var cc := col.get_pixel(x0 + i, y0 + j)
			var on := cc.a > 0.5
			# undo the flat capture light (sky fill 0.62, as the parked bake)
			c.set_pixel(i, j, Color(minf(cc.r / 0.62, 1.0), minf(cc.g / 0.62, 1.0), minf(cc.b / 0.62, 1.0), 1.0 if on else 0.0))
			var n := nrm.get_pixel(x0 + i, y0 + j)
			nh.set_pixel(i, j, Color(n.r, n.g, hgt.get_pixel(x0 + i, y0 + j).r, 1.0 if on else 0.0))
	# the ship's own origin (world 0,0,0) sits in the middle of the orthographic picture
	frames[SETS[si][0]].append({"h": heads[k], "col": c, "nh": nh, "anchor": [w * 0.5 - x0, h * 0.5 - y0]})
	print("%s %d %s" % [SETS[si][0], k, r])


func _write() -> void:
	# shelf packing, tallest first, 2048 wide
	var all := []
	for s in frames:
		for fr in frames[s]:
			all.append([s, fr])
	all.sort_custom(func(a, b): return a[1]["col"].get_height() > b[1]["col"].get_height())
	var W := 512 if KIND == "burro" else 1024
	var x := 0
	var y := 0
	var row_h := 0
	for e in all:
		var im: Image = e[1]["col"]
		if x + im.get_width() + 2 > W:
			x = 0
			y += row_h + 2
			row_h = 0
		e[1]["rect"] = [x, y, im.get_width(), im.get_height()]
		x += im.get_width() + 2
		row_h = maxi(row_h, im.get_height())
	var H := y + row_h
	H = int(ceil(H / 64.0) * 64)
	var ac := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var an := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var js := {"mpp": MPP, "top_m": RANGE, "y0_m": Y0, "pitch": PITCH, "yaw": YAW, "step": STEP_L if LEAN else STEP, "size": [W, H], "sets": {}}
	if LEAN:
		var lean := {}
		for s in SETS:
			lean[s[0]] = [s[3], s[4]]
		js["lean"] = lean
	for e in all:
		var r: Array = e[1]["rect"]
		ac.blit_rect(e[1]["col"], Rect2i(0, 0, r[2], r[3]), Vector2i(r[0], r[1]))
		an.blit_rect(e[1]["nh"], Rect2i(0, 0, r[2], r[3]), Vector2i(r[0], r[1]))
	for s in frames:
		var lst := []
		for fr in frames[s]:
			lst.append({"h": fr["h"], "rect": fr["rect"], "anchor": fr["anchor"]})
		js["sets"][s] = lst
	ac.save_png(ProjectSettings.globalize_path("res://pixel/ships/%s_col.png" % OUT))
	an.save_png(ProjectSettings.globalize_path("res://pixel/ships/%s_nh.png" % OUT))
	var f := FileAccess.open("res://pixel/ships/%s.json" % OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(js, " "))
	print("atlas %dx%d" % [W, H])
