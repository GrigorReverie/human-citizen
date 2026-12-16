class_name TravelWait
extends Node
## The empty scene between two landings (Grigor 12-16: teleport crashed the phone's page, out of memory). A travel used to
## rebuild the world in the same frame the old one was freed, so the old ground, clouds and textures and the new ones were
## on the GPU at once. Now the old scene is freed first and this one waits a few frames, so the graphics memory is handed
## back before the new landing is built.

static var target := "res://planet_game.tscn"
const WAIT_FRAMES := 8
var _f := 0


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("17181a")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var cl := CanvasLayer.new()
	cl.add_child(bg)
	var lb := Label.new()
	lb.text = "TRAVELLING"
	lb.set_anchors_preset(Control.PRESET_FULL_RECT)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lb.add_theme_color_override("font_color", Color("e0a43a"))
	cl.add_child(lb)
	add_child(cl)


func _process(_dt: float) -> void:
	_f += 1
	if _f == WAIT_FRAMES:
		get_tree().change_scene_to_file(target)
