class_name TruckSprite
extends OutriderSprite
## A work truck as pixel pictures: one body at 32 headings and four or six wheels on plain axles, drawn by the Outrider's own rig.
## Made by blender/trucks from a chassis, a cab, a back and a coat. Which trucks there are, and what each is for: Truck.KINDS

var axles: Array                      # along her, as in blender/trucks/trucks.js
var wheel_at := 1.42


func _init(id: String, body: Dictionary) -> void:
	axles = body["axles"]
	wheel_at = body["track"]
	pics = "res://pixel/trucks/" + id
	key = "truck_%s_%d" % [id, get_instance_id()]
	hd_pack = "truck_" + id


func pose() -> void:
	if not is_visible_in_tree() or _mm == null:
		return
	_pick_set()
	_n = 0
	var i32 := posmod(roundi((rad_to_deg(heading) - 45.0) / STEP), 32)
	var b0 := Basis(Vector3.UP, deg_to_rad(45.0 + i32 * STEP))
	var lean := b0 * Basis(Vector3(0, 0, 1), pitch) * Basis(Vector3(1, 0, 0), -roll) * b0.inverse()
	var at := global_position
	body_xf = Transform3D(lean * b0, at + Vector3(0, bob, 0))
	var on := _water(at)
	_mat.set_shader_parameter("rig_at", on)
	_mat.set_shader_parameter("lamp_k", lamps)
	_put("body", 0, i32, false, body_xf.origin, lean, false)
	if _gm:
		_gmat.set_shader_parameter("rig_at", on)
		_gm.set_instance_transform(0, _mm.get_instance_transform(0))
		_gm.set_instance_color(0, _mm.get_instance_color(0))
		_gm.set_instance_custom_data(0, _mm.get_instance_custom_data(0))
	var sf := posmod(int(floor(spin / (TAU / 14.0) * 3.0)), 3)
	for k in axles.size() * 2:
		var left := k % 2 == 0
		var st := steer if k < 2 else 0.0
		var wi := posmod(roundi((rad_to_deg(b0.get_euler().y + st) - 45.0) / STEP), 32)
		var hub := at + b0 * Vector3(axles[k / 2], 0, -wheel_at if left else wheel_at)
		_put("wheel", sf, posmod(-wi, 32) if left else wi, false, Vector3(hub.x, at.y + wheel_y[k], hub.z), Basis.IDENTITY, left)
	_mm.visible_instance_count = _n
