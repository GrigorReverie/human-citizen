class_name V3AsksWindow
extends V3IdeasWindow
## What he can ask the squad for, in the conversation window: the five faces of the crew's plans, and under them the
## kinds of request (Town, Find, Fix, Camp, Talk, Lead). All it knows comes from V3Asks.view().

const TAB := 44.0

var _tabs: Array = []
var _trects: Array = []


func _node() -> Node3D:
	var n: Node3D = ideas.play.crew.node_of(ideas.who) if ideas.who != "" else null
	return n if n != null and n.is_visible_in_tree() and n.global_position.distance_to(main.captain.global_position) < 6.0 else main.captain


func _show() -> void:
	_tabs = ideas.view().get("tabs", [])
	super()


func _top_h() -> float:
	return super() + (TAB if not _tabs.is_empty() else 0.0)


func _more() -> Dictionary:
	return {"chips": ideas.chips}


func _draw(c, r: Rect2) -> void:
	var pt := V3Style.unit
	var th := pt * TAB if not _tabs.is_empty() else 0.0
	super(c, Rect2(r.position, r.size - Vector2(0, th)))
	_trects = []
	if _tabs.is_empty():
		return
	var al: float = main.hud.talk.up
	var fs := int(round(V3Style.pt(12 * V3Style.text_scale)))
	var w := r.size.x / _tabs.size()
	var y := r.end.y - th
	for k in _tabs.size():
		var e: Array = _tabs[k]
		var cell := Rect2(r.position.x + w * k, y, w, th)
		_trects.append(cell)
		var f := V3Style.font(600 if e[3] else 500, 100.0, 0.0)
		var tw: float = f.get_string_size(e[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var col: Color = V3Style.TEAL_LINE if e[3] else V3Style.TEXT if e[2] else V3Style.DIM_TEXT
		c.draw_string(f, Vector2(cell.get_center().x - tw * 0.5, cell.get_center().y + fs * 0.35), e[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, V3Style.a(col, al))
		var line_y := cell.end.y - pt * 6
		c.draw_line(Vector2(cell.position.x, line_y), Vector2(cell.end.x, line_y), V3Style.a(V3Style.TEAL_LINE if e[3] else V3Style.HAIRLINE, al), pt * (2.0 if e[3] else 1.0))


func _tap(p: Vector2) -> bool:
	for k in mini(_trects.size(), _tabs.size()):
		if (_trects[k] as Rect2).has_point(p):
			ideas.set_tab(_tabs[k][0])
			return true
	return super(p)
