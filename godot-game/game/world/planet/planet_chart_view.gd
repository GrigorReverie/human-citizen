class_name PlanetChartView
extends Control
## The chart of the 1,000 km map as a screen: paints in the background, drag to pan, pinch / wheel to zoom,
## tap = drop a marker (card: biome, distance, assets that dress it), buttons: FOG on/off, WALK (fake travel that
## reveals ground) and RESEED. Greybox of the mobiGlas MAP app (the interface thread owns the final look).

const PX := 512
var map: PlanetMap
var travel_cb: Callable        # (map metres) -> land there (planet_main)
var close_cb: Callable
var visited: Array = []
var chart: PlanetChart
var rect := TextureRect.new()
var tex: ImageTexture
var card := Label.new()
var marker := Vector2.INF
var you := Vector2.ZERO
var zoom := 1.0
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
	var names := ["FOG", "TRAVEL", "CLOSE"] if map != null and travel_cb.is_valid() else ["FOG", "WALK", "RESEED"]
	for t in names:
		var b := Button.new()
		b.text = t
		b.custom_minimum_size = Vector2(96, 40)
		b.pressed.connect(_on_button.bind(t))
		bar.add_child(b)
	add_child(bar)
	resized.connect(_fit)
	_fit()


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


func _process(_dt: float) -> void:
	if not chart.done():
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 8 and chart.step(2):
			pass
	_refresh()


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
	var h := map.height(marker.x, marker.y)
	var b := map.biome(marker.x, marker.y, h)
	var known := (not chart.fog) or chart._is_known(marker)
	var dist := marker.distance_to(you) / 1000.0
	if known:
		card.text = "%s  |  %d m  |  %.0f C  |  %.0f km from you\n%s" % [PlanetMap.BIOMES[b]["label"], h, map.temp(marker.x, marker.y, h), dist, map.assets(b)]
	else:
		card.text = "Uncharted  |  %.0f km from you" % dist
