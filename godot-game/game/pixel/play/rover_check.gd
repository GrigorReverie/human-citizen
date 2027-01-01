class_name RoverCheck
extends Node3D
## 1-1 (Grigor, first start of the iPhone app: "The rover is no in properly"): the Outrider is black blocks on the real phone and
## right everywhere we can test. This puts her next to the captain seven times, each drawn a little differently, with the numbers
## behind her, so one screenshot says which step goes wrong there. App only (YOU, "Rover check"); goes once it is fixed.

const WAYS := ["1 as in the game", "2 no depth of its own", "3 no light", "4 colours from its frame", "5 as the ship is drawn", "6 pictures made anew", "7 close pictures"]

var main
var _cars: Array = []
var _say: Label


static func toggle(m) -> void:
	var old = m.get_node_or_null("RoverCheck")
	if old:
		old.queue_free()
		return
	var c := RoverCheck.new()
	c.name = "RoverCheck"
	c.main = m
	m.add_child(c)


func _ready() -> void:
	top_level = true
	var him: Vector3 = main.captain.global_position
	var right := Vector3(0.70711, 0, 0.70711)
	var down := Vector3(-0.70711, 0, 0.70711)
	for i in WAYS.size():
		var o := OutriderSprite.new()
		o.pieces = main.pieces
		o.key = "check_%d" % i
		o.hd_pack = ""
		o.heading = 0.0
		o.lamps = 0.0
		add_child(o)
		o.global_position = him + right * (-5.0 if i % 2 == 0 else 5.0) + down * (float(i / 2) * 9.5 - 15.0)
		_change(o, i)
		_cars.append(o)
		var t := Label3D.new()
		t.text = WAYS[i]
		t.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		t.no_depth_test = true
		t.render_priority = 120
		t.pixel_size = 0.03
		t.font_size = 32
		t.outline_size = 10
		t.top_level = true
		add_child(t)
		t.global_position = o.global_position + down * 3.2 + Vector3(0, 0.5, 0)
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	_say = Label.new()
	_say.add_theme_font_size_override("font_size", int(10.0 * get_window().size.x / 393.0))
	_say.add_theme_color_override("font_outline_color", Color.BLACK)
	_say.add_theme_constant_override("outline_size", 6)
	_say.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 90)
	_say.grow_vertical = Control.GROW_DIRECTION_BEGIN
	layer.add_child(_say)


func _change(o: OutriderSprite, i: int) -> void:
	var inc: String = (load("res://pixel/piece_body.gdshaderinc") as ShaderInclude).code
	var head := "shader_type spatial;\nrender_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;\n#define RIG\n"
	match i:
		1:
			_shade(o, head + inc.replace("DEPTH = clamp(round(", "float no_depth = clamp(round("))
		2:
			_shade(o, head + "#define PLAIN\n" + inc)
		3:
			_shade(o, head + inc.left(inc.rfind("void fragment()")) + "void fragment() {\n\tALBEDO = vec3(rect.xy, 0.5 + 0.5 * texture(col, rect.xy + UV * rect.zw).a);\n}\n")
		4:
			o._mat.shader = preload("res://pixel/piece.gdshader")
		5:
			for k in ["col", "nh"]:
				var t: Texture2D = o._mat.get_shader_parameter(k)
				var im := t.get_image()
				im.generate_mipmaps()
				o._mat.set_shader_parameter(k, ImageTexture.create_from_image(im))
		6:
			if ResourceLoader.exists(o.pics + "_hd_col.png"):
				o._use(true)


func _shade(o: OutriderSprite, code: String) -> void:
	var s := Shader.new()
	s.code = code
	o._mat.shader = s


func _process(_delta: float) -> void:
	for i in _cars.size():
		var o: OutriderSprite = _cars[i]
		if i != 6:
			o.pose()
		else:                     # (pose() itself would put the small pictures back)
			var far := BraskSprite.view_m
			BraskSprite.view_m = 20.0
			o.pose()
			BraskSprite.view_m = far
	var real: OutriderSprite = main.rover.sprite if main.get("rover") != null and main.rover.sprite is OutriderSprite else null
	var lines := ["%s, %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()]]
	if real != null:
		var a := real._mm.get_instance_transform(0)
		var w := real._mm.get_instance_transform(1)
		lines.append("her: turned %.2f tilt %.2f %.2f low %.2f close %s n %d shown %s" % [real.heading, real.pitch, real.roll, real.low, real._hd, real._n, real.is_visible_in_tree()])
		lines.append("body %s %s %s" % [_v(a.basis.x), _v(a.basis.y), _v(a.basis.z)])
		lines.append("wheel %s %s %s" % [_v(w.basis.x), _v(w.basis.y), _v(w.basis.z)])
		lines.append("frame %s  colour %s" % [str(real._mm.get_instance_custom_data(0)), str(real._mm.get_instance_color(0))])
		for k in ["col", "nh", "fine"]:
			var t = real._mat.get_shader_parameter(k)
			lines.append("%s %s" % [k, str(t.get_size()) if t is Texture2D else "none"])
		lines.append("fine_k %s paint %s gain %s" % [str(real._mat.get_shader_parameter("fine_k")), str(real._mat.get_shader_parameter("paint_on")), str(real._mat.get_shader_parameter("gain"))])
	_say.text = "\n".join(lines)


func _v(v: Vector3) -> String:
	return "(%.2f %.2f %.2f)" % [v.x, v.y, v.z]
