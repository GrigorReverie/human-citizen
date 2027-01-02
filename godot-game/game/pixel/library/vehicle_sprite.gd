class_name VehicleSprite
extends OutriderSprite
## Any vehicle of the kit as pixel pictures: the parts of a VehicleKit recipe at 32 headings, leaning together, on wheels that turn, steer
## and sink in. Drawn by the Outrider's own rig (vehicle_piece.gdshader): one draw for each sheet it takes parts from, three or four.
## Paint, rust, dents and dirt are numbers on it, so they can change while she drives:
##
##   sprite.dust = 0.6         dust or mud on her, 0 .. 1, in the colour dirt
##   sprite.dent(Vector3(along, up, right), 0.6)
##   sprite.set_recipe(r)      other parts, other paint

var recipe: Dictionary
var frame: Dictionary
var rolls := PackedFloat32Array()     # how far each wheel has turned (rad), front left, front right, and so on back
var sinks := PackedFloat32Array()     # m each wheel stands in the ground: that much of it is out of sight
var dust := 0.3
var dirt := Color(0.78, 0.58, 0.36)
var brake := 0.0
var dents: Array = []                 # Vector4: where on her, how deep
var _set := []                        # one for each sheet: {id, mat, mm, js, hd, parts}
var _next := 0


func _init(r: Dictionary) -> void:
	key = "veh_%d" % get_instance_id()
	recipe = r
	frame = VehicleKind.FRAMES[r["frame"]]
	dust = r["dust"]
	dirt = r["dirt"]
	dents = r["dents"].duplicate()
	rolls.resize(frame["axles"].size() * 2)
	sinks.resize(rolls.size())


## true once the pictures of everything on her are here (the browser fetches them, a pack for each sheet)
static func here(r: Dictionary) -> bool:
	var ok := true
	for s in VehicleKit.sheets(r):
		var probe: String = VehicleKit.DIR + s + "_col.png"
		if not (ResourceLoader.exists(probe) or OutfitPack.fetch("veh_" + s, probe)):
			ok = false
	return ok


func _ready() -> void:
	top_level = true
	if pieces:
		_rv = pieces.right_axis
	_hb = _rv.cross(Vector3.UP).normalized()
	_up = Vector3.UP * CP - _hb * SP
	set_recipe(recipe)


func _exit_tree() -> void:
	_forget()


func _forget() -> void:
	for s in _set:
		if pieces and pieces.mats.get(s["key"]) == s["mat"]:
			pieces.mats.erase(s["key"])


func set_recipe(r: Dictionary) -> void:
	_forget()
	for s in _set:
		s["node"].queue_free()
	_set = []
	recipe = r
	var all: Array = r["parts"]
	for id in VehicleKit.sheets(r):
		var m := ShaderMaterial.new()
		m.shader = preload("res://pixel/library/vehicle_piece.gdshader")
		m.set_shader_parameter("mover", 1.0)
		m.set_shader_parameter("gain", BraskSprite.ROVER_GAIN)
		m.set_shader_parameter("kit_wheel", 1.0 if id.ends_with("_wheels") else 0.0)
		var k := "%s_%s" % [key, id]
		if pieces:
			pieces.mats[k] = m                # night, lit ... follow the other pictures
		var on := all.filter(func(p): return VehicleKit.sheet(p) == id)
		var mm := _multi(maxi(on.size(), 1) if not id.ends_with("_wheels") else frame["axles"].size() * 2, m)
		_set.append({"id": id, "key": k, "mat": m, "mm": mm, "node": get_child(get_child_count() - 1), "parts": on})
	_mm = _set[0]["mm"]
	if ghost and _gmat == null:
		_gmat = ShaderMaterial.new()
		_gmat.shader = preload("res://pixel/rover/piece_rig_ghost.gdshader")
		_gmat.render_priority = 107
		_gm = _multi(1, _gmat)
	_use(_hd)
	wear()


func _use(hd: bool) -> void:
	_hd = hd
	for s in _set:
		var b: String = VehicleKit.DIR + s["id"] + ("_hd" if hd else "")
		s["js"] = JSON.parse_string(FileAccess.get_file_as_string(b + ".json"))
		s["mat"].set_shader_parameter("col", load(b + "_col.png"))
		s["mat"].set_shader_parameter("nh", load(b + "_nh.png"))
	if _gmat != null:
		var b: String = VehicleKit.DIR + _set[0]["id"] + ("_hd" if hd else "")
		_gmat.set_shader_parameter("col", load(b + "_col.png"))
		_gmat.set_shader_parameter("nh", load(b + "_nh.png"))


## his own, while he drives her: a faint outline where trees or rocks hide her
func show_ghost(on: bool) -> void:
	ghost = on
	if on and _gm == null and is_inside_tree():
		set_recipe(recipe)
	if _gm != null:
		_gm.visible_instance_count = 1 if on else 0


## a knock at a spot on her (along, up, to her right); near an old dent it only gets deeper
func dent(at: Vector3, deep: float) -> void:
	for i in dents.size():
		var o: Vector4 = dents[i]
		if Vector3(o.x, o.y, o.z).distance_to(at) < 0.45:
			dents[i] = Vector4(o.x, o.y, o.z, minf(1.0, o.w + deep * 0.5))
			wear()
			return
	if dents.size() < 6:
		dents.append(Vector4(at.x, at.y, at.z, clampf(deep, 0.15, 1.0)))
	else:
		dents[_next] = Vector4(at.x, at.y, at.z, clampf(deep, 0.15, 1.0))
		_next = (_next + 1) % 6
	wear()


## hands her paint, rust and dents to the pictures
func wear() -> void:
	var c := VehicleKit.colours(recipe).map(func(k): return Vector3(k.r, k.g, k.b))
	var d := dents.duplicate()
	while d.size() < 6:
		d.append(Vector4.ZERO)
	for s in _set:
		s["mat"].set_shader_parameter("kit_paint", c)
		s["mat"].set_shader_parameter("kit_dent", d)


func pose() -> void:
	if not is_visible_in_tree() or _set.is_empty():
		return
	_pick()
	var at := global_position
	var i32 := posmod(roundi((rad_to_deg(heading) - 45.0) / STEP), 32)
	var hq := deg_to_rad(45.0 + i32 * STEP)
	# what is left of her heading between two drawn sides is in the lean too, so she turns smoothly
	var bb := Basis(Vector3.UP, heading) * Basis(Vector3(0, 0, 1), pitch) * Basis(Vector3(1, 0, 0), -roll)
	var lean := bb * Basis(Vector3.UP, -hq)
	body_xf = Transform3D(bb, at + Vector3(0, bob, 0))
	var w := Vector4(recipe["rust"], dust, recipe["seed"], brake)
	var hd := Vector2(cos(heading), sin(heading))
	var on := Vector3(at.x, maxf(at.y, water.x), at.z) if water.y > 0.5 else at          # (in water its top sorts her against the land)
	for s in _set:
		var m: ShaderMaterial = s["mat"]
		m.set_shader_parameter("rig_at", on)
		m.set_shader_parameter("rig_water", water)
		m.set_shader_parameter("rig_wet", wet)
		m.set_shader_parameter("kit_at", at)
		m.set_shader_parameter("lamp_k", lamps)
		m.set_shader_parameter("kit_wear", w)
		m.set_shader_parameter("kit_head", hd)
		m.set_shader_parameter("kit_dirt", Vector3(dirt.r, dirt.g, dirt.b))
		_js = s["js"]
		_sz = Vector2(_js["size"][0], _js["size"][1])
		_mpp = float(_js["mpp"])
		_mm = s["mm"]
		_n = 0
		for p in s["parts"]:
			_put(p, 0, i32, false, body_xf.origin, lean, false)
			if int(_js["parts"][p]["bit"]) == 1:
				_before(0.005)
		if s["id"].ends_with("_wheels"):
			_wheels(i32, at)
		_mm.visible_instance_count = _n
	if ghost and _gm != null:
		var m0: MultiMesh = _set[0]["mm"]
		_gmat.set_shader_parameter("rig_at", on)
		_gmat.set_shader_parameter("rig_water", water)
		_gm.set_instance_transform(0, m0.get_instance_transform(0))
		_gm.set_instance_color(0, m0.get_instance_color(0))
		_gm.set_instance_custom_data(0, m0.get_instance_custom_data(0))


func _wheels(_i32: int, at: Vector3) -> void:
	var id: String = recipe["wheel"]
	var n: int = _js["parts"][id]["n"]
	var b := Basis(Vector3.UP, heading)
	var ax: Array = frame["axles"]
	var tr: float = frame["track"]
	for k in ax.size() * 2:
		var left := k % 2 == 0
		var st := steer if k < 2 else 0.0
		var wi := posmod(roundi((rad_to_deg(heading + st) - 45.0) / STEP), 32)
		var hub := at + b * Vector3(ax[k / 2], 0, -tr if left else tr)
		var f := posmod(int(floor(rolls[k] / (TAU / n) * 3.0)), 3)
		_cut = sinks[k]
		_put(id, f, posmod(-wi, 32) if left else wi, false, Vector3(hub.x, at.y + wheel_y[k], hub.z), Basis.IDENTITY, left)
		_cut = 0.0
		_before(-0.003)


## the piece just put: this much (x 10 m) before the others at the same spot (piece_body.gdshaderinc KIT)
func _before(k: float) -> void:
	var c := _mm.get_instance_color(_n - 1)
	c.r = k
	_mm.set_instance_color(_n - 1, c)


func _pick() -> void:
	var near := BraskSprite.view_m < (40.0 if _hd else 34.0) * (1.5 if AppBuild.on() else 1.0) and Vector2(global_position.x, global_position.z).distance_to(BraskSprite.focus) < BraskSprite.view_m * (1.3 if _hd else 1.0) + 12.0
	if near != _hd:
		_use(near)
