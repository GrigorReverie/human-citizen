class_name V3IdeasWindow
extends RefCounted
## The crew's plans in the conversation window (V3TalkWindow): the same sheet as every talk, plus the five faces above
## the speaker. Tap one for their plan, two for a plan they make together. All it knows comes from V3Ideas.view().

const FACE := 48.0
const NAME := 18.0

var main
var ideas                      # V3Ideas, or V3Asks in the window that extends this one
var _faces: Array = []
var _rects: Array = []
var _you := ""


func _init(m, i) -> void:
	main = m
	ideas = i
	ideas.opened.connect(_open)
	ideas.changed.connect(_show)
	ideas.closed.connect(_close)


func _open() -> void:
	_you = ""
	var n := _node()
	var to: Vector3 = n.global_position - main.captain.global_position
	if Vector2(to.x, to.z).length() > 0.1:
		main.captain.facing = Vector2(to.x, to.z).normalized()
	_show()
	if not main.hud.talk.closed.is_connected(ideas.close):
		main.hud.talk.closed.connect(ideas.close)


## the view goes to the one with the problem; from further off (a crew member's ring) it stays with him
func _node() -> Node3D:
	var n: Node3D = ideas.play.people.node_of(ideas._giver(ideas.open))
	return n if n != null and n.global_position.distance_to(main.captain.global_position) < 6.0 else main.captain


func _show() -> void:
	var v: Dictionary = ideas.view()
	if v.is_empty():
		return
	_faces = v["faces"]
	var rows := []
	for r in v["rows"]:
		rows.append([r[0], r[1], r[2], String(r[0]).begins_with("with:"), r[0] == "end"])
	var o := {"pick": _pick}
	if not _faces.is_empty():
		o.merge({"quick": true, "top_h": _top_h(), "top_draw": _draw, "top_tap": _tap})
	elif _you != "":
		o["you"] = ["You", _you, false]
	o.merge(_more())
	main.hud.convo = {}
	main.hud.talk.open({"id": String(v["who"]).to_lower(), "name": v["name"], "role": v["role"], "node": _node(),
		"kind": "crew" if v["crew"] else "town"}, v["text"], rows, o)


## what a window built on this one adds to the strip's height and to the window's options
func _top_h() -> float:
	return _face() / V3Style.unit + NAME


func _more() -> Dictionary:
	return {}


func _pick(id: String, words: String) -> void:
	_you = words
	ideas.choose(id)


func _close() -> void:
	_faces = []
	if main.hud.talk != null and main.hud.talk.is_open():
		main.hud.close_convo()


func _face() -> float:
	var ph := maxf(V3Style.phys, 0.01)
	return 40.0 * maxf(1.0, round(V3Style.unit * FACE * ph / 40.0)) / ph       # whole screen pixels per art pixel


func _draw(c, r: Rect2) -> void:
	var pt := V3Style.unit
	var al: float = main.hud.talk.up
	var f := V3Style.font(600, 100.0, 0.0)
	var fs := int(round(V3Style.pt(12 * V3Style.text_scale)))
	var s := _face()
	var w := r.size.x / maxf(1.0, _faces.size())
	var ph := maxf(V3Style.phys, 0.01)
	_rects = []
	for k in _faces.size():
		var e: Dictionary = _faces[k]
		var cell := Rect2(r.position + Vector2(w * k, 0), Vector2(w, r.size.y))
		_rects.append(cell)
		var fr := Rect2(cell.position + Vector2((w - s) * 0.5, 0), Vector2(s, s))
		fr.position = (fr.position * ph).round() / ph
		var a := al * (1.0 if e["here"] else 0.3)
		c.draw_rect(fr, V3Style.a(V3Style.HAIRLINE if e["on"] else V3Style.GLASS, al))
		var fc := V3TalkWindow.face_of(String(e["name"]).to_lower(), "crew")
		if not fc.is_empty():
			c.draw_texture_rect_region(fc["tex"], fr, fc["src"], Color(1, 1, 1, a))
		c.draw_rect(fr, V3Style.a(V3Style.TEAL_LINE if e["on"] else V3Style.HAIRLINE, al), false, pt * (2.0 if e["on"] else 1.0))
		var tw: float = f.get_string_size(e["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		c.draw_string(f, Vector2(cell.get_center().x - tw * 0.5, fr.end.y + fs * 1.15), e["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			V3Style.a(V3Style.TEAL_LINE if e["on"] else V3Style.TEXT if e["here"] else V3Style.DIM_TEXT, al))


func _tap(p: Vector2) -> bool:
	for k in mini(_rects.size(), _faces.size()):
		if (_rects[k] as Rect2).has_point(p):
			ideas.pick(_faces[k]["name"])
			return true
	return false
