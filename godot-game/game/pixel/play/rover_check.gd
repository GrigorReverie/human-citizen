class_name RoverCheck
extends Node3D
## 1-1 (Grigor, first start of the iPhone app: "The rover is no in properly"): the iPhone refuses the vehicles' drawing program
## (pixel/rover/piece_rig.gdshader) and Godot draws its plain black stand-in; Apple's check on a computer (app/glcheck.m) takes it.
## This gives the phone that program with one thing after another taken out, listens to what it says, and writes it on the
## screen: one screenshot names the part. App only (YOU, "Rover check"); goes once the vehicles use the real program again.

const STEP := 30                       # frames each one is shown
const WAYS := ["whole", "fewer values handed on", "its own place left out", "its own size left out", "its depth left out", "only its settings", "as the ship is drawn"]

var main
var _o: OutriderSprite
var _ears: AppHealth.Ears
var _say: Label
var _at := -1
var _f := 0
var _lines: Array = []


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
	_ears = AppHealth.Ears.new()
	OS.add_logger(_ears)
	var layer := CanvasLayer.new()
	layer.layer = 130
	add_child(layer)
	var back := ColorRect.new()
	back.color = Color(0.05, 0.06, 0.07, 0.86)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(back)
	_say = Label.new()
	_say.add_theme_font_size_override("font_size", int(V3Style.pt(9)))
	_say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layer.add_child(_say)
	var vs: Vector2 = main.get_viewport().get_visible_rect().size
	_say.position = Vector2(V3Style.pt(12), vs.y * 0.45)
	_say.size = Vector2(vs.x - V3Style.pt(24), vs.y * 0.5)
	back.position = Vector2(0, vs.y * 0.45 - V3Style.pt(8))
	back.size = Vector2(vs.x, vs.y * 0.55 + V3Style.pt(8))


func _exit_tree() -> void:
	OS.remove_logger(_ears)


## the program with one part taken out
static func code(i: int) -> String:
	var inc: String = (load("res://pixel/piece_body.gdshaderinc") as ShaderInclude).code
	var head := "shader_type spatial;\nrender_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;\n// %d\n" % i
	match i:
		1:                                 # two values fewer from corner to pixel: they ride in half_w, which a vehicle has no use for
			inc = inc.replace("varying float rig_dh;\nvarying float rig_y0;", "").replace("rig_dh", "half_w.x").replace("rig_y0", "half_w.y")
		2:
			inc = inc.replace("wv = base + R * (VERTEX.x * MODEL_MATRIX[0].x + ry * MODEL_MATRIX[1].x) + U * (VERTEX.x * MODEL_MATRIX[0].y + ry * MODEL_MATRIX[1].y) + B * 0.25;", "")
		3:
			inc = inc.replace("w = length(MODEL_MATRIX[0].xy);", "").replace("hp = length(MODEL_MATRIX[1].xy);", "")
		4:
			inc = inc.replace("DEPTH = clamp(round(", "float no_depth = clamp(round(")
		5:                                 # the plain program with the vehicles' settings beside it
			var a := inc.find("uniform vec3 rig_at")
			var b := inc.find("varying float rig_dh;")
			return head + inc.replace("#ifdef RIG\n// 12-30", inc.substr(a, b - a) + "#ifdef RIG\n// 12-30")
	return head + "#define RIG\n" + inc


func _process(_delta: float) -> void:
	_f += 1
	if _o != null:
		_o.pose()
	if _at >= WAYS.size() or _at >= 0 and _f < STEP:
		return
	if _at >= 0:
		var said := ""
		for g in _ears.take():
			if String(g[1]).containsn("shader") or String(g[1]).containsn("program"):
				said += String(g[1]).strip_edges() + " "
		_lines.append("%d %s: %s" % [_at + 1, WAYS[_at], "fine" if said == "" else "REFUSED " + said.left(260)])
		_o.queue_free()
		_o = null
	_at += 1
	_f = 0
	if _at < WAYS.size():
		_show(_at)
	else:
		BugReports.tell("rover check", "\n".join(_lines))
	_say.text = "%s\n%s\n%s" % [RenderingServer.get_video_adapter_name() + ", " + RenderingServer.get_video_adapter_api_version(), "\n".join(_lines),
		"Done. Please take a screenshot now." if _at >= WAYS.size() else "Trying %d of %d ..." % [_at + 1, WAYS.size()]]


func _show(i: int) -> void:
	_ears.take()
	_o = OutriderSprite.new()
	_o.pieces = main.pieces
	_o.key = "check_%d" % i
	_o.hd_pack = ""
	_o.heading = 0.0
	_o.lamps = 0.0
	add_child(_o)
	_o.global_position = main.captain.global_position + Vector3(0.70711, 0, -0.70711) * 7.0
	if i == WAYS.size() - 1:
		_o._mat.shader = preload("res://pixel/piece.gdshader")
		return
	var s := Shader.new()
	s.code = code(i)
	_o._mat.shader = s
