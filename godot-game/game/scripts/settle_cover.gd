class_name SettleCover
extends CanvasLayer
## Grigor 12-18: "the game needs some time to load fully, even after I can see the character". The ground round him (2.5 m
## chunks with their collision, plants and rocks) streams in over the first seconds, and shaders compile on first use, so the
## first moments hitched and popped. This cover stays up, and he cannot walk, until the ground near him is built, then it fades.
## Same look as the travel screen (TravelWait). Link option settle=0 skips it; test scripts skip it unless settle=1.

const MIN_S := 0.8           # never a flash
const CALM_S := 0.7          # the ground has to stay ready this long (shader compiles land in this window)
const MAX_S := 15.0          # a slow phone still gets in
const FADE_S := 0.5

var main: Node
var active := true
var _t := 0.0
var _calm := 0.0
var _fade := -1.0
var _bg: ColorRect
var _lb: Label
var _bar: ColorRect


func setup(m: Node, title := "LANDING") -> void:
	main = m
	layer = 90
	_bg = ColorRect.new()
	_bg.color = Color("17181a")
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bg)
	_lb = Label.new()
	_lb.text = title
	_lb.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lb.add_theme_color_override("font_color", Color("e0a43a"))
	_bg.add_child(_lb)
	_bar = ColorRect.new()
	_bar.color = Color("e0a43a")
	_bar.anchor_left = 0.5
	_bar.anchor_right = 0.5
	_bar.anchor_top = 0.5
	_bar.anchor_bottom = 0.5
	_bar.offset_top = 22.0
	_bar.offset_bottom = 24.0
	_bg.add_child(_bar)


## the ground under and round him is built (fine chunks with collision, nothing near still missing)
func ground_ready() -> bool:
	var pl = main.get("place")
	if pl == null:
		return true
	var c: Vector3 = main.captain.global_position
	if pl.has_method("solid_at") and not pl.solid_at(c.x, c.z):
		return false
	if pl.get("catching_up") == true:
		return false
	return true


func _process(delta: float) -> void:
	if _fade >= 0.0:
		_fade += delta
		_bg.modulate.a = 1.0 - clampf(_fade / FADE_S, 0.0, 1.0)
		if _fade >= FADE_S:
			queue_free()
		return
	_t += delta
	_calm = _calm + delta if ground_ready() else 0.0
	var k := clampf(maxf(_calm / CALM_S, _t / MAX_S), 0.0, 1.0)
	var w := 120.0 * (0.15 + 0.85 * k)
	_bar.offset_left = -w * 0.5
	_bar.offset_right = w * 0.5
	if (_t >= MIN_S and _calm >= CALM_S) or _t >= MAX_S:
		active = false
		_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade = 0.0
