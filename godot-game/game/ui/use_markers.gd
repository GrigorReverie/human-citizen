class_name UseMarkers
extends Control
## Floating icon buttons over the things he can use (ported from the old game's interaction markers, Grigor
## 2026-12-15: "floating buttons ... with icons and functions menu opening when I tap it"). A small cream line icon
## floats over the ramp, the crew door, the chair; it shows only when he is near (faint at the edge of its reach,
## clear up close, amber while its menu is open). Tap it and the usual action ring opens at the icon with that
## thing's functions. No new art: icons are drawn lines, the menu is the existing ActionRing.

const TAP := 40.0
const CREAM := Color(0.937, 0.902, 0.831)
const AMBER := Color(0.878, 0.643, 0.227)

var main: Node3D
var hud
var _marks := {}                 # key -> UseMark
var _open_key := ""


class UseMark extends Control:
	signal tapped
	var icon := "ring"
	var strength := 0.0          # 0..1: faint at the edge of reach, clear up close
	var lit := false
	var _down := false

	func _init() -> void:
		custom_minimum_size = Vector2(UseMarkers.TAP, UseMarkers.TAP)
		size = Vector2(UseMarkers.TAP, UseMarkers.TAP)
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE

	func _gui_input(ev: InputEvent) -> void:
		var pressed := false
		var is_touch := ev is InputEventScreenTouch
		if is_touch:
			pressed = ev.pressed
		elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.device != InputEvent.DEVICE_ID_EMULATION:
			is_touch = true
			pressed = ev.pressed
		if not is_touch:
			return
		accept_event()
		if pressed:
			_down = true
		elif _down:
			_down = false
			tapped.emit()
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var a := lerpf(0.55, 0.95, strength)
		var col := UseMarkers.AMBER if lit else UseMarkers.CREAM
		col.a = 1.0 if lit else a
		# every icon is fitted to the same size (a ramp is no bigger than a door), a little larger while it is open
		var fit := 17.0 if (lit or _down) else 14.0
		Glyphs.draw_on(self, icon, c, col, Glyphs.fit_scale(icon, fit))


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_d: float) -> void:
	var live := {}
	if _shown():
		var cp: Vector3 = main.captain.global_position
		for s in hud.marker_specs():
			if cp.distance_to(s["pos"]) <= float(s["r"]):      # only when he is near (the old rule)
				live[s["key"]] = s
	for k in _marks.keys():
		if not live.has(k):
			_marks[k].queue_free()
			_marks.erase(k)
	var cap = main.captain
	var cpos: Vector3 = cap.global_position
	for k in live:
		var s: Dictionary = live[k]
		var m: UseMark = _marks.get(k)
		if m == null:
			m = UseMark.new()
			m.tapped.connect(func(): _tap(k))
			add_child(m)
			_marks[k] = m
		m.icon = s["icon"]
		var d: float = cpos.distance_to(s["pos"])
		var r: float = s["r"]
		m.strength = clampf(1.0 - (d - r * 0.35) / (r * 0.65), 0.0, 1.0)
		m.lit = _open_key == k and hud.ring_menu.visible
		var sp: Vector2 = hud.screen_of(s["pos"])
		m.position = sp - m.size * 0.5
		m.visible = true
		m.queue_redraw()
		m.set_meta("items", s["items"])
	if _open_key != "" and not hud.ring_menu.visible:
		_open_key = ""


func _shown() -> bool:
	var cap = main.captain
	return cap != null and cap.mode != "seat" and not hud.card_open and not hud.device_open() and not hud.tactics_open() and not hud.status_menu.visible and not main.ui.open


func _tap(key: String) -> void:
	var m: UseMark = _marks.get(key)
	if m == null:
		return
	var items := []
	for it in m.get_meta("items"):
		var id: String = it[1]
		items.append([it[0], func(): hud.press(id), it[2]])
	_open_key = key
	hud.open_ring_with(items, m.position + m.size * 0.5)
