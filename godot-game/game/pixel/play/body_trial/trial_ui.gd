class_name BodyTrialUi
extends Control
## The trial's own buttons, drawn with the game's style sheet (V3Style): five tabs at the bottom, each opens a row; a
## tap outside closes it. Drag anywhere to walk, pinch to come closer, hold on him for his clothes.

const TABS := [["push", "Bump", "combat"], ["ground", "Ground", "peak"], ["weather", "Weather", "weather"], ["clothes", "Clothes", ""], ["body", "Body", ""]]
const ROWS := {
	"push": [["nudge", "Nudge"], ["shove", "Shove"], ["knock", "Knock down"], ["blast", "Blast"]],
	"ground": [["steps", "Steps"], ["edge", "Drop"], ["gap", "Tight gap"], ["crates", "Crates"], ["mud", "Mud"], ["snow", "Snow"], ["ice", "Ice"], ["water", "Water"]],
	"weather": [["calm", "Calm"], ["wind", "Wind"], ["gale", "Gale"], ["sand", "Sand"], ["rain", "Rain"], ["cold", "Cold"]],
	"body": [["load", "Heavy pack"], ["tired", "Tired"], ["leg", "Hurt leg"], ["arm", "Hurt arm"], ["bleed", "Hurt side"], ["crowd", "Crowd"]]}
const LOOKS := [["own", "His own"], ["sand", "Desert"], ["cold", "Cold"], ["rain", "Rain"], ["space", "Space"], ["light", "Light"]]
const PIECES := ["bomber", "duster", "parka", "poncho", "harness", "scarf", "goggles", "furhood", "rainhood", "rucksack"]
const ART := "res://pixel/play/body_trial/art/"

var trial: BodyTrial
var open := ""
var _b: Array = []                         # [rect, id] this frame
var _touch := {}
var _stick_i := -1
var _from := Vector2.ZERO
var _hold := 0.0
var _hold_at := Vector2.INF
var _pinch := 0.0
var _down_id := ""
var _fps := 60.0
var _crowd := 0
var _edge := 0.0                           # game px kept free at the side where the phone has its cut-out


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(dt: float) -> void:
	_fps = lerpf(_fps, 1.0 / maxf(dt, 0.001), 0.04)
	if _hold_at != Vector2.INF:
		_hold += dt
		if _hold > 0.42:
			_hold_at = Vector2.INF
			open = "clothes"
			_end_stick()
	queue_redraw()


func _unit() -> void:
	var vs := get_viewport_rect().size
	V3Style.unit = minf(vs.x, vs.y) / 393.0
	_edge = 44.0 * V3Style.unit if vs.x > vs.y * 1.9 else 0.0


func _draw() -> void:
	_unit()
	_b = []
	var vs := get_viewport_rect().size
	var pt := V3Style.unit
	var land := vs.x > vs.y
	var bw := minf(vs.x / TABS.size(), 78.0 * pt)
	var x0 := (vs.x - bw * TABS.size()) * 0.5
	var y := vs.y - (22.0 if land else 34.0) * pt - 52.0 * pt
	for i in TABS.size():
		var r := Rect2(x0 + bw * i + 3 * pt, y, bw - 6 * pt, 52 * pt)
		var on: bool = open == TABS[i][0]
		V3Style.panel(self, r, V3Style.a(V3Style.SMOKE, V3Style.GLASS_OVER), V3Style.AMBER if on else V3Style.a(V3Style.HAIRLINE, 0.9), 6)
		V3Style.caps_fit(self, Vector2(r.position.x + 4 * pt, r.position.y + 31 * pt), TABS[i][1], 12, V3Style.AMBER if on else V3Style.TEXT, r.size.x - 8 * pt)
		_b.append([r, "tab:" + TABS[i][0]])
	if open == "clothes":
		_clothes(vs, y, pt)
	elif open != "":
		var row: Array = ROWS[open]
		var per := 4 if not land else 8
		var w := minf(88.0 * pt, (vs.x - 20 * pt) / per)
		var lines := ceili(float(row.size()) / per)
		var box := Rect2((vs.x - w * mini(per, row.size())) * 0.5 - 6 * pt, y - lines * 50 * pt - 14 * pt, w * mini(per, row.size()) + 12 * pt, lines * 50 * pt + 6 * pt)
		V3Style.panel(self, box, V3Style.a(V3Style.SMOKE, V3Style.GLASS_OVER), V3Style.a(V3Style.HAIRLINE, 0.9), 14)
		_b.append([box, "none"])
		for i in row.size():
			var r := Rect2(box.position.x + 6 * pt + (i % per) * w + 2 * pt, box.position.y + 5 * pt + (i / per) * 50 * pt, w - 4 * pt, 46 * pt)
			var on := _is_on(row[i][0])
			V3Style.panel(self, r, V3Style.a(V3Style.GLASS, 0.95), V3Style.TEAL_LINE if on else V3Style.a(V3Style.HAIRLINE, 0.7), 6)
			var s: String = row[i][1]
			if row[i][0] == "crowd" and _crowd > 0:
				s = "Crowd %d" % _crowd
			V3Style.caps_fit(self, Vector2(r.position.x + 4 * pt, r.position.y + 27 * pt), s, 12, V3Style.TEXT, r.size.x - 8 * pt)
			_b.append([r, row[i][0]])
	# old beside new
	var top := 58.0 * pt if not land else 14.0 * pt
	var r2 := Rect2(vs.x - 100 * pt - _edge, top, 88 * pt, 40 * pt)
	V3Style.panel(self, r2, V3Style.a(V3Style.SMOKE, V3Style.GLASS_OVER), V3Style.TEAL_LINE if trial.old_on else V3Style.a(V3Style.HAIRLINE, 0.9), 6)
	V3Style.caps_fit(self, Vector2(r2.position.x + 4 * pt, r2.position.y + 25 * pt), "Old beside", 12, V3Style.TEXT, r2.size.x - 8 * pt)
	_b.append([r2, "old"])
	V3Style.caps_fit(self, Vector2(r2.position.x + 4 * pt, r2.end.y + 18 * pt), "%d fps" % roundi(_fps), 12, V3Style.SMOKE, r2.size.x - 8 * pt)
	if _stick_i >= 0 and _touch.has(_stick_i):
		var d: Vector2 = (_touch[_stick_i] - _from).limit_length(52 * pt)
		draw_arc(_from, 52 * pt, 0, TAU, 40, V3Style.a(V3Style.TEXT, 0.35), 1.5 * pt)
		draw_circle(_from + d, 17 * pt, V3Style.a(V3Style.TEXT, 0.35))


func _clothes(vs: Vector2, y: float, pt: float) -> void:
	var land := vs.x > vs.y
	# upright: along the bottom; lying: down the left side, so he stays in view
	var n := 4 if land else LOOKS.size()
	var w := minf(62.0 * pt, (vs.x - 20 * pt) / n)
	var h := (76.0 if land else 92.0) * pt
	var ph := (46.0 if land else 54.0) * pt
	var per := n
	var lh := h * ceili(float(LOOKS.size()) / n)
	var lines := ceili(float(PIECES.size()) / per)
	var box := Rect2((10 * pt + _edge) if land else (vs.x - w * n) * 0.5 - 6 * pt, y - lh - lines * ph - (14.0 if land else 18.0) * pt, w * n + 12 * pt, lh + lines * ph + 10 * pt)
	V3Style.panel(self, box, V3Style.a(V3Style.SMOKE, 0.93), V3Style.a(V3Style.HAIRLINE, 0.9), 14)
	_b.append([box, "none"])
	var worn: Array = trial.cs.live._dress["to"] if trial.cs.live.dressing() else trial.cs.live.worn
	for i in LOOKS.size():
		var r := Rect2(box.position.x + 6 * pt + (i % n) * w + 2 * pt, box.position.y + 5 * pt + (i / n) * h, w - 4 * pt, h - 4 * pt)
		var l: Array = Wardrobe.LOOKS[LOOKS[i][0]]
		var on: bool = l.size() == worn.size() and l.all(func(p): return worn.has(p))
		_card(r, "look_" + LOOKS[i][0], on)
		_b.append([r, "look:" + LOOKS[i][0]])
	for i in PIECES.size():
		var r := Rect2(box.position.x + 6 * pt + (i % per) * w + 2 * pt, box.position.y + 5 * pt + lh + (i / per) * ph, w - 4 * pt, ph - 4 * pt)
		_card(r, "piece_" + PIECES[i], worn.has(PIECES[i]))
		_b.append([r, "piece:" + PIECES[i]])


var _art := {}
func _card(r: Rect2, art: String, on: bool) -> void:
	V3Style.panel(self, r, V3Style.a(V3Style.GLASS, 0.95), V3Style.TEAL_LINE if on else V3Style.a(V3Style.HAIRLINE, 0.7), 6)
	if not _art.has(art):
		_art[art] = load(ART + art + ".png") if ResourceLoader.exists(ART + art + ".png") else null
	var t: Texture2D = _art[art]
	if t == null:
		V3Style.caps_fit(self, r.position + Vector2(4, r.size.y * 0.6), art.get_slice("_", 1), 10, V3Style.TEXT, r.size.x - 8)
		return
	var px := V3Style.pt(1)
	var k := minf((r.size.x - 4 * px) / t.get_width(), (r.size.y - 4 * px) / t.get_height())
	var s := Vector2(t.get_width(), t.get_height()) * k
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	draw_texture_rect(t, Rect2(r.get_center() - s * 0.5, s), false)


func _is_on(id: String) -> bool:
	if open == "weather":
		return trial.wx == id
	match id:
		"load": return trial.load_on
		"tired": return trial.tired_on
		"leg", "arm", "bleed": return trial.wound == StringName(id)
		"crowd": return _crowd > 0
	return false


func press(id: String) -> void:
	if id.begins_with("tab:"):
		var t := id.substr(4)
		open = "" if open == t else t
		return
	if id.begins_with("look:"):
		trial.wear(Wardrobe.LOOKS[id.substr(5)])
		return
	if id.begins_with("piece:"):
		var p := id.substr(6)
		var b: LiveBody = trial.cs.live
		var worn: Array = b._dress["to"] if b.dressing() else b.worn
		if worn.has("suit"):
			trial.wear(Wardrobe.LOOKS["light"] + [p])
		else:
			b.swap(Wardrobe.SLOT[p], "" if worn.has(p) else p)
		return
	match id:
		"none": pass
		"old": trial.old_on = not trial.old_on
		"nudge": trial.shove(1.5)
		"shove": trial.shove(2.5)
		"knock": trial.shove(4.4)
		"blast": trial.blast()
		"calm", "wind", "gale", "sand", "rain", "cold": trial.weather(id)
		"load":
			trial.load_on = not trial.load_on
			trial.cs.live.swap("pack", "rucksack" if trial.load_on and not trial.cs.live.worn.has("suit") else "")
		"tired": trial.tired_on = not trial.tired_on
		"leg", "arm", "bleed": trial.wound = &"" if trial.wound == StringName(id) else StringName(id)
		"crowd":
			_crowd = {0: 6, 6: 12, 12: 24, 24: 0}[_crowd]
			trial.set_crowd(_crowd)
		_: trial.go(id)


func _end_stick() -> void:
	_stick_i = -1
	trial.main._stick_id = -1
	trial.main._stick = Vector2.ZERO


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		var i: int = e.index
		if e.pressed:
			_touch[i] = e.position
			_down_id = ""
			for k in range(_b.size() - 1, -1, -1):
				if (_b[k][0] as Rect2).has_point(e.position):
					_down_id = _b[k][1]
					break
			if _down_id != "":
				press(_down_id)
			else:
				open = ""
				if _touch.size() == 1:
					_stick_i = i
					_from = e.position
					var c: Vector2 = trial.main.rig.camera.unproject_position(trial.main.captain.global_position + Vector3(0, 0.9, 0))
					if c.distance_to(e.position) < V3Style.pt(46):
						_hold = 0.0
						_hold_at = e.position
				else:
					_end_stick()
					_hold_at = Vector2.INF
					_pinch = _spread()
		else:
			_touch.erase(i)
			_hold_at = Vector2.INF
			if i == _stick_i:
				_end_stick()
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag:
		_touch[e.index] = e.position
		if _touch.size() >= 2 and _pinch > 0.0:
			var s := _spread()
			trial.main.rig._goal = clampf(trial.main.rig._goal * _pinch / maxf(s, 1.0), 5.5, 26.0)
			_pinch = s
		elif e.index == _stick_i:
			var d: Vector2 = e.position - _from
			if d.length() > V3Style.pt(9):
				_hold_at = Vector2.INF
			trial.main._stick_id = 90
			trial.main._stick = Vector2(d.x, -d.y).limit_length(V3Style.pt(52)) / V3Style.pt(52)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:
		trial.main.rig._goal = clampf(trial.main.rig._goal * (0.9 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1), 5.5, 26.0)


func _spread() -> float:
	var v := _touch.values()
	return (v[0] as Vector2).distance_to(v[1]) if v.size() >= 2 else 0.0
