extends Control
## Comms, round 1: the radio log (Tim: the radio pill opens here, so it is not a dead end). Channels, calls and
## replies come in the Comms round. Lines heard in person are listed too, quieter.

var mg: MobiGlas
var main: Node3D
var _scroll: ScrollContainer
var _list: VBoxContainer
var _n := -1


func build() -> void:
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	var c: Array = MgStyle.card("Radio log")
	_list = c[1]
	_scroll.add_child(c[0])


func opened() -> void:
	mg.header("COMMS")
	main.hud.speech.unread_radio = 0
	_n = -1
	tick(0.0)


func relayout(sz: Vector2) -> void:
	_scroll.position = Vector2.ZERO
	_scroll.size = sz
	_scroll.get_child(0).custom_minimum_size = Vector2(sz.x - 2.0, 0)


func tick(_dt: float) -> void:
	var heard: Array = main.hud.speech.heard
	if heard.size() == _n:
		return
	_n = heard.size()
	main.hud.speech.unread_radio = 0
	while _list.get_child_count() > 1:
		var ch := _list.get_child(_list.get_child_count() - 1)
		_list.remove_child(ch)
		ch.queue_free()
	if heard.is_empty():
		_list.add_child(MgStyle.label("Quiet so far.", 15, MgStyle.a(MgStyle.CREAM, 0.6), 0))
		return
	for i in range(heard.size() - 1, maxi(-1, heard.size() - 15), -1):
		var h: Dictionary = heard[i]
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 1)
		var tag := ("RADIO · " if h["radio"] else "HEARD · ") + String(h["who"]).to_upper()
		row.add_child(MgStyle.head(tag, MgStyle.a(MgStyle.AMBER, 0.9) if h["radio"] else MgStyle.a(MgStyle.CREAM, 0.5)))
		var l := MgStyle.label(h["line"], 15, MgStyle.CREAM if h["radio"] else MgStyle.a(MgStyle.CREAM, 0.7), 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(l)
		_list.add_child(row)
