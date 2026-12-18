class_name PlanetChartView
extends Control
## The chart of the 1,000 km map as a screen: paints in the background, drag to pan, pinch / wheel / double tap /
## + - buttons to zoom from the whole planet down to about 2 km (a close window repaints sharp, 10 m contours),
## tap = drop a pin (it snaps to a named town, camp, outpost or cave) and a small card opens beside it with
## TELEPORT, SET COURSE and a close button. Buttons: FOG on/off, WALK / RESEED (test charts), CLOSE.
## Greybox of the mobiGlas MAP app (the interface thread owns the final look).

const PX := 512
var map: PlanetMap
var travel_cb: Callable        # (map metres) -> land there (planet_main)
var way_cb: Callable           # (map metres or INF) -> set / clear the course arrow (planet_main)
var waypoint := Vector2.INF     # the course set now
var close_cb: Callable
var tap_gate: Callable            # embedded: a tap that only grows the chart (returns true = the tap is used up)
var visited: Array = []
var chart: PlanetChart
var rect := TextureRect.new()
var tex: ImageTexture
var card := Label.new()
var marker := Vector2.INF
var you := Vector2.ZERO
var zoom := 1.0
var pan_c := Vector2.ZERO        # the world point (metres) at the middle of the screen
var shown_kinds := {"town": true, "outpost": true, "enemy": true, "cave": true}   # the filter chips
var embedded := false            # inside the mobiGlas MAP app: sized by its parent, no CLOSE bar
var follow := false              # keep `you` in the middle (the live map)
var you_cb: Callable             # () -> Vector2: where you are now (map metres), called every frame
var facing := Vector2(0, -1)
var art := Control.new()         # draws the map pictures: only the part on screen, so no huge quads
var _fade := 0.0                 # how far the sharp window has faded in
var _zleft := 0.0                # log zoom still to animate
var _zpivot := Vector2.ZERO
var _revealed := Vector2.INF
var _pinch_mid := Vector2.ZERO
const ZOOM_MAX := 500.0          # 1,000 km / 500 = about 2 km across a phone
const DET := 224                 # the close window's pixels
const MINOR_ICON_ZOOM := 4.0     # the small outposts and caves get icons from here (below it the base picture keeps their dots)
const DET_ZOOM := 3.0            # from here a sharp window repaints under the view
var det: PlanetChart             # the finished close window (null = none yet)
var _det_new: PlanetChart        # the one being painted
var _det_rect := TextureRect.new()
var _det_tex: ImageTexture
var _det_wait := 0.0
var _touches := {}               # finger index -> screen position
var _pinch_d := 0.0
var _gesture := false            # a 2-finger gesture is (or was) on: no tap when the fingers lift
var _t_down := 0
var _last_tap := [Vector2.ZERO, 0]
var pins := Control.new()        # crisp overlay: places and their names, the pin, the course, you
var pop := PanelContainer.new()  # the card beside the pin
var _pop_title: Label
var _pop_info: Label
var _pop_way: Button
var pin_name := ""
var _dirty := true
var labels := Control.new()      # height numbers on the darker lines
var _lab_key := ""
var _drag_from := Vector2.ZERO
var _moved := 0.0


func _ready() -> void:
	if not embedded:
		size = get_viewport_rect().size            # under a CanvasLayer there is no parent Control to fill
		get_viewport().size_changed.connect(_on_viewport_resized)
	clip_contents = true
	if map == null:
		_new_map(7)
	else:
		chart = PlanetChart.new(map, PX)
		chart.fog = true
		for v: Vector2 in visited:
			chart.reveal(v, 40_000.0)
		chart.reveal(you, 40_000.0)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.04)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# `rect` and `_det_rect` only hold the geometry + picture; `art` draws the part that is on screen
	_det_rect.visible = false
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.draw.connect(_draw_art)
	add_child(art)
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	labels.draw.connect(_draw_labels)
	add_child(labels)
	pins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pins.draw.connect(_draw_pins)
	add_child(pins)
	card.position = Vector2(8, 8)
	card.add_theme_font_size_override("font_size", 14)
	card.add_theme_color_override("font_shadow_color", Color.BLACK)
	card.add_theme_constant_override("shadow_offset_x", 1)
	card.add_theme_constant_override("shadow_offset_y", 1)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -48
	var names := ["FOG", "CLOSE"] if map != null and travel_cb.is_valid() else ["FOG", "WALK", "RESEED"]
	if embedded:
		names = ["CENTRE", "FOG"]
	for t in names:
		var b := Button.new()
		b.text = t
		b.custom_minimum_size = Vector2(96, 40)
		b.pressed.connect(_on_button.bind(t))
		bar.add_child(b)
	add_child(bar)
	# filter chips: which kinds of places the chart shows
	var fb := HBoxContainer.new()
	fb.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	fb.offset_top = -90
	fb.offset_bottom = -52
	fb.add_theme_constant_override("separation", 4)
	fb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for t in [["TOWNS", "town"], ["OUTPOSTS", "outpost"], ["ENEMY", "enemy"], ["CAVES", "cave"]]:
		var cb := Button.new()
		cb.text = t[0]
		cb.toggle_mode = true
		cb.button_pressed = true
		cb.focus_mode = Control.FOCUS_NONE
		cb.custom_minimum_size = Vector2(70, 32)
		cb.add_theme_font_size_override("font_size", 11)
		var kk: String = t[1]
		cb.toggled.connect(func(on: bool):
			shown_kinds[kk] = on
			_dirty = true
			pins.queue_redraw())
		fb.add_child(cb)
	add_child(fb)
	# zoom buttons on the right edge
	var zb := VBoxContainer.new()
	zb.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	zb.offset_left = -56
	zb.offset_right = -8
	zb.offset_top = -52
	zb.offset_bottom = 52
	for t in ["+", "-"]:
		var b2 := Button.new()
		b2.text = t
		b2.custom_minimum_size = Vector2(48, 48)
		b2.add_theme_font_size_override("font_size", 22)
		b2.pressed.connect(func(): zoom_smooth(1.8 if t == "+" else 1.0 / 1.8, size * 0.5))
		zb.add_child(b2)
	add_child(zb)
	_build_pop()
	art.size = size
	resized.connect(_fit)
	_fit()


func _way_label() -> void:
	if _pop_way:
		_pop_way.text = "CLEAR COURSE" if _course_here() else "SET COURSE"


func _course_here() -> bool:
	return waypoint != Vector2.INF and marker != Vector2.INF and marker.distance_to(waypoint) < 1.0


func _on_viewport_resized() -> void:
	size = get_viewport_rect().size
	_fit()


func _new_map(s: int) -> void:
	map = PlanetMap.new(s)
	chart = PlanetChart.new(map, PX)
	chart.reveal(Vector2.ZERO, 40_000.0)
	you = Vector2.ZERO
	marker = Vector2.INF
	tex = null


func _fit() -> void:
	var s := minf(size.x, size.y) * zoom
	rect.size = Vector2(s, s)
	var cpx := (pan_c + Vector2(PlanetMap.HALF, PlanetMap.HALF)) / PlanetMap.SIZE
	rect.position = size * 0.5 - cpx * s
	labels.size = size
	pins.size = size
	art.size = size
	art.queue_redraw()
	labels.queue_redraw()
	pins.queue_redraw()
	_det_wait = 0.25
	_place_det()
	_place_pop()


## the world point under a screen point
func screen_to_world(p: Vector2) -> Vector2:
	return ((p - rect.position) / rect.size.x) * PlanetMap.SIZE - Vector2(PlanetMap.HALF, PlanetMap.HALF)


func world_to_screen(w: Vector2) -> Vector2:
	return rect.position + (w + Vector2(PlanetMap.HALF, PlanetMap.HALF)) / PlanetMap.SIZE * rect.size.x


## zoom by `f` keeping the world point under `pivot` where it is
func zoom_at(f: float, pivot: Vector2) -> void:
	var w := screen_to_world(pivot)
	zoom = clampf(zoom * f, 1.0, ZOOM_MAX)
	var s := minf(size.x, size.y) * zoom
	pan_c = w - (pivot - size * 0.5) / s * PlanetMap.SIZE
	_clamp_pan()
	_fit()


## zoom by `f` over a few frames (buttons, double tap, wheel): no jump
func zoom_smooth(f: float, pivot: Vector2) -> void:
	var want := clampf(zoom * exp(_zleft) * f, 1.0, ZOOM_MAX)
	_zleft = log(want / zoom)
	_zpivot = pivot


func pan_by(d: Vector2) -> void:
	var s := minf(size.x, size.y) * zoom
	pan_c -= d / s * PlanetMap.SIZE
	if follow and d.length() > 0.0:
		follow = false
	_clamp_pan()
	_fit()


func _clamp_pan() -> void:
	pan_c = pan_c.clamp(Vector2(-PlanetMap.HALF, -PlanetMap.HALF), Vector2(PlanetMap.HALF, PlanetMap.HALF))


func _draw_labels() -> void:
	if chart == null or zoom >= 6.0:
		return
	var s := rect.size.x
	var k := float(PX) / s                         # chart px per screen px
	var every := 1000.0 if zoom < 2.5 else 500.0
	var gap := 150 if zoom < 2.5 else 90
	var font := ThemeDB.fallback_font
	var used := {}
	var y := 0.0
	while y < size.y:
		var x := 0.0
		while x < size.x:
			var cx := int((x - rect.position.x) * k)
			var cy := int((y - rect.position.y) * k)
			if cx >= 1 and cy >= 1 and cx < PX - 2 and cy < chart._row - 2:
				var h := chart._hg(cx, cy)
				var h2 := chart._hg(cx + 1, cy)
				var h3 := chart._hg(cx, cy + 1)
				var a := floorf(h / every)
				if h > 0.0 and (a != floorf(h2 / every) or a != floorf(h3 / every)):
					var wp := chart.px_to_world(Vector2(cx, cy))
					if not chart.fog or chart._is_known(wp):
						var key := Vector2i(int(x / gap), int(y / gap))
						if not used.has(key):
							used[key] = true
							var v := maxf(a, floorf(maxf(h2, h3) / every)) * every
							if v <= 0.0:
								continue
							var txt := _thousands(int(v)) + " m"
							var at := Vector2(x, y)
							labels.draw_string_outline(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0, 0, 0, 0.7))
							labels.draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.92, 0.8))
			x += 6.0
		y += 6.0


func _thousands(n: int) -> String:
	var t := str(n)
	return t if n < 1000 else t.substr(0, t.length() - 3) + "," + t.substr(t.length() - 3)


func _process(dt: float) -> void:
	if you_cb.is_valid():
		var y: Vector2 = you_cb.call()
		if y != you:
			if y.distance_to(you) > 0.3 and y.distance_to(you) < 400.0:
				facing = facing.lerp((y - you).normalized(), 0.35).normalized()
			you = y
			pins.queue_redraw()
		if _revealed == Vector2.INF or _revealed.distance_to(you) > 4000.0:
			_revealed = you
			chart.reveal(you, 40_000.0)
			if chart.done():
				chart.repaint()
			_dirty = true
	if follow and pan_c != you:
		pan_c = you
		_clamp_pan()
		_fit()
	if absf(_zleft) > 0.002:
		var stp := _zleft * minf(1.0, dt * 9.0)
		_zleft -= stp
		zoom_at(exp(stp), size * 0.5 if follow else _zpivot)
	else:
		_zleft = 0.0
	if not chart.done():
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 8 and chart.step(2):
			pass
		_dirty = true
	if _dirty:
		_dirty = false
		_refresh()
	_step_det(dt)
	var key := "%s/%s/%d" % [rect.size, rect.position, chart._row / 64]
	if key != _lab_key:
		_lab_key = key
		labels.queue_redraw()
		pins.queue_redraw()


func _refresh() -> void:
	var hide := {}
	for k in shown_kinds:
		if not shown_kinds[k]:
			hide[k] = true
	var im := chart.with_markers(Vector2.INF, Vector2.INF, hide, false)
	if tex == null:
		tex = ImageTexture.create_from_image(im)
	else:
		tex.update(im)
	rect.texture = tex
	art.queue_redraw()
	if not chart.done():
		card.text = "Charting... %d%%" % int(100.0 * chart._row / PX)
	elif card.text.begins_with("Charting"):
		card.text = ""


func _on_button(t: String) -> void:
	match t:
		"FOG":
			chart.fog = not chart.fog
			chart.repaint()
			_dirty = true
			_det_wait = 0.05
			det = null
			_det_rect.visible = false
		"WALK":
			# step towards the marker (or east) 60 km, revealing as we go
			var to := marker if marker != Vector2.INF else you + Vector2(60_000, 0)
			var d := to - you
			var stepv := d.normalized() * minf(d.length(), 60_000.0)
			you += stepv
			you = you.clamp(Vector2(-499_000, -499_000), Vector2(499_000, 499_000))
			chart.reveal(you, 40_000.0)
			chart.repaint()
			_dirty = true
		"RESEED":
			_new_map(randi() % 90 + 1)
			_dirty = true
		"TRAVEL", "TELEPORT":
			# land there now (the scene restarts on that spot)
			if marker != Vector2.INF and travel_cb.is_valid():
				travel_cb.call(marker)
		"FLY THERE", "SET COURSE":
			# set a course: an arrow with the distance slides round the screen edge while he flies himself
			if _course_here():
				waypoint = Vector2.INF
				way_cb.call(Vector2.INF)
				_way_label()
				pins.queue_redraw()
			elif marker != Vector2.INF:
				waypoint = marker
				way_cb.call(marker)
				close_cb.call()
		"CENTRE":
			follow = true
		"CLOSE":
			close_cb.call()


# ------------------------------------------------------------------ input
func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		accept_event()
		if e.pressed:
			_touches[e.index] = e.position
			if _touches.size() == 1:
				_moved = 0.0
				_gesture = false
				_t_down = Time.get_ticks_msec()
			else:
				_gesture = true
				_pinch_d = _finger_gap()
				_pinch_mid = _finger_mid()
		else:
			var was_single := _touches.size() == 1 and not _gesture
			_touches.erase(e.index)
			if was_single and _moved < 10.0:
				_tap_or_double(e.position)
			if _touches.is_empty():
				_gesture = false
	elif e is InputEventScreenDrag:
		accept_event()
		if not _touches.has(e.index):
			return
		var old: Vector2 = _touches[e.index]
		_touches[e.index] = e.position
		if _touches.size() >= 2:
			var d := _finger_gap()
			var mid := _finger_mid()
			if _pinch_d > 8.0 and d > 8.0:
				_zleft = 0.0
				zoom_at(d / _pinch_d, _pinch_mid)          # about where the fingers were...
			_pinch_d = d
			pan_by(mid - _pinch_mid)                      # ...then follow where they went
			_pinch_mid = mid
		else:
			_moved += e.relative.length()
			pan_by(e.relative)
		_pop_follow()
	elif e is InputEventMouseButton:
		if e.device == InputEvent.DEVICE_ID_EMULATION:
			return             # a finger: the touch events above already handled it
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			zoom_smooth(1.25, e.position)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			zoom_smooth(0.8, e.position)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_drag_from = e.position
				_moved = 0.0
			elif _moved < 6.0:
				_tap_or_double(e.position)
	elif e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		if e.device == InputEvent.DEVICE_ID_EMULATION:
			return
		pan_by(e.relative)
		_moved += e.relative.length()
	elif e is InputEventMagnifyGesture:
		zoom_at(e.factor, e.position)


func _finger_gap() -> float:
	var v: Array = _touches.values()
	return (v[0] as Vector2).distance_to(v[1]) if v.size() >= 2 else 0.0


func _finger_mid() -> Vector2:
	var v: Array = _touches.values()
	return ((v[0] as Vector2) + (v[1] as Vector2)) * 0.5 if v.size() >= 2 else size * 0.5


## a second tap close by within 0.35 s zooms in on the spot; one tap drops the pin
func _tap_or_double(p: Vector2) -> void:
	if tap_gate.is_valid() and tap_gate.call():
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_tap[1]) < 350 and p.distance_to(_last_tap[0]) < 30.0 and zoom < ZOOM_MAX:
		_last_tap = [Vector2.ZERO, 0]
		zoom_smooth(3.0, p)
		return
	_last_tap = [p, now]
	_tap(p)


## the named place nearest a screen point, within `px` screen points (or {})
func snap_place(p: Vector2, px := 20.0) -> Dictionary:
	var w := screen_to_world(p)
	var lim := px / maxf(rect.size.x, 1.0) * PlanetMap.SIZE
	var best := {}
	var bd := lim
	for lst in [map.places(), map.minor_places()]:
		for pl in lst:
			var q: Vector2 = pl["pos"]
			if absf(q.x - w.x) > lim or absf(q.y - w.y) > lim:
				continue
			if pl["kind"] == "cave" and chart.fog and not chart._is_known(q):
				continue
			if chart.fog and not PlanetMap.shown(pl):      # fog off = everything on the map, enemy camps too
				continue
			var d := q.distance_to(w)
			if d < bd:
				bd = d
				best = pl
	return best


func _tap(p: Vector2) -> void:
	var q := (p - rect.position) / rect.size * PX
	if q.x < 0 or q.y < 0 or q.x >= PX or q.y >= PX:
		return
	var sn := snap_place(p)
	if not sn.is_empty():
		marker = sn["pos"]
		pin_name = String(sn.get("name", ""))
	else:
		marker = chart.px_to_world(q)
		pin_name = ""
	var h := map.height(marker.x, marker.y)
	var b := map.biome(marker.x, marker.y, h)
	var known := (not chart.fog) or chart._is_known(marker)
	var dist := marker.distance_to(you) / 1000.0
	card.text = ""
	if known:
		_pop_title.text = pin_name if pin_name != "" else String(PlanetMap.BIOMES[b]["label"])
		_pop_info.text = "%d m up  ·  %.0f C  ·  %s" % [h, map.temp(marker.x, marker.y, h), _km(dist)]
		if pin_name != "":
			_pop_info.text = "%s  ·  %s" % [PlanetMap.BIOMES[b]["label"], _pop_info.text]
	else:
		_pop_title.text = pin_name if pin_name != "" else "Uncharted"
		_pop_info.text = "Uncharted  ·  %s" % _km(dist)
	pop.visible = true
	_way_label()
	_dirty = true
	_place_pop()
	pins.queue_redraw()


func _km(d: float) -> String:
	return "%.0f km from you" % d if d >= 10.0 else "%.1f km from you" % d


# ------------------------------------------------------------------ the card beside the pin
func _build_pop() -> void:
	pop.visible = false
	pop.mouse_filter = Control.MOUSE_FILTER_STOP
	pop.add_theme_stylebox_override("panel", MgStyle.box(MgStyle.GLASS, MgStyle.a(MgStyle.CREAM, 0.4), 1, 8))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pop.add_child(v)
	var top := HBoxContainer.new()
	_pop_title = MgStyle.label("", 15, MgStyle.CREAM, 2, true)
	_pop_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_pop_title)
	var x := Button.new()
	x.text = "X"
	x.custom_minimum_size = Vector2(34, 30)
	x.pressed.connect(func():
		pop.visible = false
		marker = Vector2.INF
		_dirty = true
		pins.queue_redraw())
	top.add_child(x)
	v.add_child(top)
	_pop_info = MgStyle.label("", 12, MgStyle.a(MgStyle.CREAM, 0.8))
	v.add_child(_pop_info)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var tp := Button.new()
	tp.text = "TELEPORT"
	tp.custom_minimum_size = Vector2(0, 40)
	tp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tp.pressed.connect(_on_button.bind("TELEPORT"))
	row.add_child(tp)
	_pop_way = Button.new()
	_pop_way.text = "SET COURSE"
	_pop_way.custom_minimum_size = Vector2(0, 40)
	_pop_way.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pop_way.pressed.connect(_on_button.bind("SET COURSE"))
	row.add_child(_pop_way)
	v.add_child(row)
	pop.custom_minimum_size = Vector2(250, 0)
	add_child(pop)


## beside the pin, never off the screen, never under the bottom bar
func _place_pop() -> void:
	if not pop.visible or marker == Vector2.INF:
		return
	pop.reset_size()
	var sp := world_to_screen(marker)
	var ps := pop.get_combined_minimum_size()
	var x := sp.x + 22.0
	if x + ps.x > size.x - 8.0:
		x = sp.x - 22.0 - ps.x
	var y := sp.y - ps.y * 0.5
	pop.position = Vector2(clampf(x, 8.0, maxf(8.0, size.x - ps.x - 8.0)), clampf(y, 8.0, maxf(8.0, size.y - ps.y - 60.0)))


func _pop_follow() -> void:
	_place_pop()


# ------------------------------------------------------------------ the sharp close window
## the visible world rectangle
func view_rect() -> Rect2:
	var a := screen_to_world(Vector2.ZERO)
	var b := screen_to_world(size)
	return Rect2(a, b - a)


func _place_det() -> void:
	if det == null:
		_det_rect.visible = false
		return
	var a := world_to_screen(det.org)
	var sz := det.span / PlanetMap.SIZE * rect.size.x
	_det_rect.position = a
	_det_rect.size = Vector2(sz, sz)
	_det_rect.visible = zoom >= DET_ZOOM * 0.8 and view_rect().intersects(Rect2(det.org, Vector2(det.span, det.span)))
	art.queue_redraw()


## does the finished window cover the view, sharply enough?
func _det_ok() -> bool:
	if det == null:
		return false
	var vr := view_rect()
	var dr := Rect2(det.org, Vector2(det.span, det.span))
	var need := maxf(vr.size.x, vr.size.y) / float(DET)        # metres per px the view wants
	return dr.encloses(vr) and det.metres_per_px() <= need * 2.2


func _step_det(dt: float) -> void:
	if zoom < DET_ZOOM or not chart.done():
		return
	if _det_new != null:
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 8 and _det_new.step(3):
			pass
		if _det_new.done():
			det = _det_new
			_det_new = null
			_det_tex = ImageTexture.create_from_image(det.image)
			_det_rect.texture = _det_tex
			_place_det()
		return
	if _det_ok():
		return
	_det_wait -= dt
	if _det_wait > 0.0:
		return
	# a new window: the view with a margin, square, 10 m / 50 m contours once it is close
	var vr := view_rect()
	var span := maxf(vr.size.x, vr.size.y) * 1.7
	span = clampf(span, 1000.0, PlanetMap.SIZE)
	var c := vr.get_center()
	var n := PlanetChart.new(map, DET)
	n.span = span
	n.org = c - Vector2(span, span) * 0.5
	if span < 30_000.0:
		n.minor = 10.0
		n.major = 50.0
	elif span < 150_000.0:
		n.minor = 50.0
		n.major = 250.0
	n.fog = chart.fog
	n.seen = chart.seen
	n.now_pos = chart.now_pos
	n.now_r = chart.now_r
	_det_new = n


# ------------------------------------------------------------------ the pictures
## draw only the part of a texture that is on screen (a 500x zoom would be a 200,000 px quad otherwise = jitter)
func _draw_part(tex: Texture2D, top_left: Vector2, side: float, alpha: float) -> void:
	if tex == null or side <= 0.0:
		return
	var vis := Rect2(top_left, Vector2(side, side)).intersection(Rect2(Vector2.ZERO, size))
	if vis.size.x <= 0.0 or vis.size.y <= 0.0:
		return
	var ts := tex.get_size()
	var src := Rect2((vis.position - top_left) / side * ts, vis.size / side * ts)
	art.draw_texture_rect_region(tex, vis, src, Color(1, 1, 1, alpha))


func _draw_art() -> void:
	_draw_part(rect.texture, rect.position, rect.size.x, 1.0)
	if _det_rect.visible and _det_rect.texture != null:
		_fade = minf(_fade + 0.12, 1.0)
		_draw_part(_det_rect.texture, _det_rect.position, _det_rect.size.x, _fade)
		if _fade < 1.0:
			art.queue_redraw.call_deferred()
	else:
		_fade = 0.0


# ------------------------------------------------------------------ the crisp overlay
## one small icon per kind of place (a different shape each, so the chart reads at a glance); returns its half width
func _icon(c: Vector2, k: String, dark: Color) -> float:
	var polys: Array = []          # [points, colour]
	var cream := Color("f2ede0")
	var r := 7.0
	match k:
		"home":                    # a house
			polys.append([PackedVector2Array([Vector2(-6, -1), Vector2(0, -7), Vector2(6, -1), Vector2(6, 6), Vector2(-6, 6)]), Color("f5c451")])
		"town":                    # a cluster of buildings
			polys.append([PackedVector2Array([Vector2(-7, 6), Vector2(-7, 0), Vector2(-3, 0), Vector2(-3, -6), Vector2(2, -6), Vector2(2, -2), Vector2(7, -2), Vector2(7, 6)]), cream])
		"outpost":                 # a tent
			polys.append([PackedVector2Array([Vector2(-6, 5), Vector2(0, -6), Vector2(6, 5)]), Color("e8c28a")])
			r = 6.0
		"enemy":                   # a red diamond with a cross
			polys.append([PackedVector2Array([Vector2(0, -8), Vector2(8, 0), Vector2(0, 8), Vector2(-8, 0)]), Color("d84a38")])
			r = 8.0
		"cave":                    # an arch
			var arch := PackedVector2Array([Vector2(-6, 6)])
			for i in range(0, 9):
				var a := PI - PI * float(i) / 8.0
				arch.append(Vector2(cos(a) * 6.0, 1.0 - sin(a) * 7.0))
			arch.append(Vector2(6, 6))
			polys.append([arch, Color("7a5c3e")])
			r = 6.0
		_:
			pins.draw_circle(c, 4.0, cream)
			return 4.0
	for pr in polys:
		var pts: PackedVector2Array = pr[0]
		var big := PackedVector2Array()
		var out := PackedVector2Array()
		for v in pts:
			big.append(c + v * 1.3)
			out.append(c + v)
		pins.draw_colored_polygon(big, dark)
		pins.draw_colored_polygon(out, pr[1])
	if k == "enemy":
		pins.draw_line(c + Vector2(-3, -3), c + Vector2(3, 3), dark, 1.8)
		pins.draw_line(c + Vector2(3, -3), c + Vector2(-3, 3), dark, 1.8)
	elif k == "cave":
		pins.draw_colored_polygon(PackedVector2Array([c + Vector2(-2.5, 6), c + Vector2(-2.5, 1.5), c + Vector2(0, -0.5), c + Vector2(2.5, 1.5), c + Vector2(2.5, 6)]), Color("1a130d"))
	return r


func _draw_pins() -> void:
	if map == null or chart == null or rect.size.x <= 0.0:
		return
	var font := ThemeDB.fallback_font
	var vr := view_rect().grow(2000.0)
	var s := rect.size.x
	var lists := [map.places(), map.minor_places()]
	var dark := Color(0.05, 0.05, 0.06, 0.85)
	for li in 2:
		for pl in lists[li]:
			var q: Vector2 = pl["pos"]
			if not vr.has_point(q):
				continue
			var k: String = pl["kind"]
			var raid: bool = pl.get("hostile", false)
			var fk := "enemy" if raid else k
			if shown_kinds.has(fk) and not shown_kinds[fk]:
				continue
			if k == "cave" and chart.fog and not chart._is_known(q):
				continue
			if chart.fog and not PlanetMap.shown(pl):      # fog off = everything on the map, enemy camps too
				continue
			if li == 1 and zoom < MINOR_ICON_ZOOM and not raid:
				continue                       # the small outposts and caves come up as you zoom in (the base picture keeps their dots)
			# names: the big places from the start, camps / outposts / caves once close
			var named: bool = (k == "home" or k == "town") and zoom >= 1.5 or zoom >= 12.0
			var sp := world_to_screen(q)
			var r := _icon(sp, fk, dark)
			if raid:
				named = named or zoom >= 3.0
			if named:
				var nm := String(pl.get("name", ""))
				if nm != "":
					pins.draw_string_outline(font, sp + Vector2(r + 5.0, 5.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, dark)
					pins.draw_string(font, sp + Vector2(r + 5.0, 5.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("efe6d4"))
	# the course
	if waypoint != Vector2.INF:
		var wp := world_to_screen(waypoint)
		var d := PackedVector2Array([wp + Vector2(0, -10), wp + Vector2(8, 0), wp + Vector2(0, 10), wp + Vector2(-8, 0)])
		pins.draw_colored_polygon(d, Color("e0a43a"))
		var cl := d.duplicate()
		cl.append(d[0])
		pins.draw_polyline(cl, dark, 1.6, true)
	# you
	var ys := world_to_screen(you)
	pins.draw_circle(ys, 6.0, dark)
	pins.draw_circle(ys, 4.0, Color("5ec8e8"))
	if you_cb.is_valid():
		var tip := ys + facing * 13.0
		pins.draw_colored_polygon(PackedVector2Array([tip, ys + facing.rotated(2.5) * 7.0, ys + facing.rotated(-2.5) * 7.0]), Color("5ec8e8"))
	# the pin
	if marker != Vector2.INF:
		var ms := world_to_screen(marker)
		pins.draw_arc(ms, 11.0, 0, TAU, 28, dark, 4.0, true)
		pins.draw_arc(ms, 11.0, 0, TAU, 28, Color("e8603c"), 2.2, true)
		pins.draw_line(ms + Vector2(-5, 0), ms + Vector2(5, 0), Color("e8603c"), 1.6)
		pins.draw_line(ms + Vector2(0, -5), ms + Vector2(0, 5), Color("e8603c"), 1.6)
