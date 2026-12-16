class_name PlanetChartView
extends Control
## The chart of the 1,000 km map as a screen: paints in the background, drag to pan, pinch / wheel to zoom,
## tap = drop a marker (card: biome, distance, assets that dress it), buttons: FOG on/off, WALK (fake travel that
## reveals ground) and RESEED. Greybox of the mobiGlas MAP app (the interface thread owns the final look).

const PX := 512
var map: PlanetMap
var travel_cb: Callable        # (map metres) -> land there (planet_main)
var way_cb: Callable           # (map metres or INF) -> set / clear the course arrow (planet_main)
var waypoint := Vector2.INF     # the course set now
var close_cb: Callable
var visited: Array = []
var chart: PlanetChart
var rect := TextureRect.new()
var tex: ImageTexture
var card := Label.new()
var marker := Vector2.INF
var you := Vector2.ZERO
var zoom := 1.0
var labels := Control.new()      # height numbers on the darker lines
var _lab_key := ""
var _drag_from := Vector2.ZERO
var _moved := 0.0


func _ready() -> void:
	size = get_viewport_rect().size            # under a CanvasLayer there is no parent Control to fill
	get_viewport().size_changed.connect(_on_viewport_resized)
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
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	labels.draw.connect(_draw_labels)
	add_child(labels)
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
	var names := ["FOG", "TRAVEL", "FLY THERE", "CLOSE"] if map != null and travel_cb.is_valid() else ["FOG", "WALK", "RESEED"]
	for t in names:
		var b := Button.new()
		b.text = t
		b.custom_minimum_size = Vector2(84, 40)
		if t == "FLY THERE":
			_way_btn = b
			_way_label()
		b.pressed.connect(_on_button.bind(t))
		bar.add_child(b)
	add_child(bar)
	resized.connect(_fit)
	_fit()


var _way_btn: Button


func _way_label() -> void:
	if _way_btn:
		_way_btn.text = "CLEAR COURSE" if waypoint != Vector2.INF and (marker == Vector2.INF or marker.distance_to(waypoint) < 1.0) else "FLY THERE"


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
	rect.position = (size - rect.size) * 0.5 + rect.position * 0.0
	labels.size = size
	labels.queue_redraw()


## "1,500 m" on the darker (every 500 m) lines, spaced out so they never crowd: zoomed out only every 1,000 m
## and about every 150 screen px, zoomed in every 500 m and about every 90 px
func _draw_labels() -> void:
	if chart == null:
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


func _process(_dt: float) -> void:
	if not chart.done():
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 8 and chart.step(2):
			pass
	_refresh()
	var key := "%s/%s/%d" % [rect.size, rect.position, chart._row / 64]
	if key != _lab_key:
		_lab_key = key
		labels.queue_redraw()


func _refresh() -> void:
	var im := chart.with_markers(marker, you)
	if tex == null:
		tex = ImageTexture.create_from_image(im)
	else:
		tex.update(im)
	rect.texture = tex
	if not chart.done():
		card.text = "Charting... %d%%" % int(100.0 * chart._row / PX)


func _on_button(t: String) -> void:
	match t:
		"FOG":
			chart.fog = not chart.fog
			chart.repaint()
		"WALK":
			# step towards the marker (or east) 60 km, revealing as we go
			var to := marker if marker != Vector2.INF else you + Vector2(60_000, 0)
			var d := to - you
			var stepv := d.normalized() * minf(d.length(), 60_000.0)
			you += stepv
			you = you.clamp(Vector2(-499_000, -499_000), Vector2(499_000, 499_000))
			chart.reveal(you, 40_000.0)
			chart.repaint()
		"RESEED":
			_new_map(randi() % 90 + 1)
		"TRAVEL":
			if marker != Vector2.INF:
				travel_cb.call(marker)
		"FLY THERE":
			# set a course: an arrow with the distance slides round the screen edge while he flies himself
			if waypoint != Vector2.INF and (marker == Vector2.INF or marker.distance_to(waypoint) < 1.0):
				waypoint = Vector2.INF
				way_cb.call(Vector2.INF)
				_way_label()
			elif marker != Vector2.INF:
				waypoint = marker
				way_cb.call(marker)
				close_cb.call()
		"CLOSE":
			close_cb.call()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			zoom = minf(zoom * 1.15, 6.0); _fit()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			zoom = maxf(zoom / 1.15, 1.0); _fit()
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_drag_from = e.position
				_moved = 0.0
			elif _moved < 6.0:
				_tap(e.position)
	elif e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		rect.position += e.relative
		_moved += e.relative.length()
	elif e is InputEventMagnifyGesture:
		zoom = clampf(zoom * e.factor, 1.0, 6.0); _fit()


func _tap(p: Vector2) -> void:
	var q := (p - rect.position) / rect.size * PX
	if q.x < 0 or q.y < 0 or q.x >= PX or q.y >= PX:
		return
	marker = chart.px_to_world(q)
	_way_label()
	var h := map.height(marker.x, marker.y)
	var b := map.biome(marker.x, marker.y, h)
	var known := (not chart.fog) or chart._is_known(marker)
	var dist := marker.distance_to(you) / 1000.0
	if known:
		card.text = "%s  |  %d m  |  %.0f C  |  %.0f km from you\n%s" % [PlanetMap.BIOMES[b]["label"], h, map.temp(marker.x, marker.y, h), dist, map.assets(b)]
	else:
		card.text = "Uncharted  |  %.0f km from you" % dist
