class_name WorldMarks
extends Node3D
## What the scanner and the chalk leave on the ground, drawn in the world (not on the screen):
##  - a scan RIPPLE: a thin ring that runs out over the ground to the scan's range (amber surface, cream life, blue air),
##  - CHALK marks: a small cream cross on the ground, kept while they are alive (they fade after a day unless he returns),
##  - SCAN marks: a faint amber ring where a scan found something, gone in a day.
## Marks come from systems/marks.gd (the shared store the map reads too). Near ones only, so it stays cheap.

const NEAR := 70.0
const MAX_MARKS := 40
const RIPPLE_SECS := 2.4
const RING_W := 0.6

var main: Node3D
var sy                                    # GameSystems
var _items := {}                          # mark uid -> MeshInstance3D
var _chalk_tex: ImageTexture
var _ring_tex: ImageTexture
var _ripple: MeshInstance3D
var _rim := ImmediateMesh.new()
var _rt := -1.0
var _rr := 0.0
var _rc := Color.WHITE
var _origin := Vector2.ZERO
var _t := 0.0


func setup(m: Node3D, systems) -> void:
	main = m
	sy = systems
	name = "WorldMarks"
	_chalk_tex = _make_chalk()
	_ring_tex = _make_ring()
	_ripple = MeshInstance3D.new()
	_ripple.mesh = _rim
	_ripple.material_override = _mat(null, true)
	_ripple.visible = false
	_ripple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ripple)


func _mat(tex: Texture2D, vertex_col := false) -> StandardMaterial3D:
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mt.no_depth_test = false
	if tex:
		mt.albedo_texture = tex
	if vertex_col:
		mt.vertex_color_use_as_albedo = true
	mt.render_priority = 2
	return mt


func _make_chalk() -> ImageTexture:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var p := Vector2(x, y) - Vector2(n, n) * 0.5
			var d1 := absf(p.x - p.y) / 1.414
			var d2 := absf(p.x + p.y) / 1.414
			var d := minf(d1, d2)
			var edge := clampf(1.0 - (p.length() - 25.0) / 5.0, 0.0, 1.0)
			var a := clampf(1.0 - (d - 3.2) / 1.6, 0.0, 1.0) * edge
			var o := clampf(1.0 - (d - 5.4) / 1.6, 0.0, 1.0) * edge        # a thin dark-warm line round the chalk, so it reads on snow too
			# a little chalky grain
			a *= 0.80 + 0.20 * fposmod(sin(x * 12.9898 + y * 78.233) * 43758.5453, 1.0)
			var col := Color(0.95, 0.92, 0.85).lerp(Color(0.24, 0.17, 0.12), clampf(1.0 - a / maxf(o, 0.001), 0.0, 1.0))
			img.set_pixel(x, y, Color(col.r, col.g, col.b, maxf(a, o * 0.85)))
	return ImageTexture.create_from_image(img)


func _make_ring() -> ImageTexture:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var r := (Vector2(x, y) - Vector2(n, n) * 0.5).length()
			var a := clampf(1.0 - absf(r - 22.0) / 2.4, 0.0, 1.0)
			a = maxf(a, clampf(1.0 - r / 4.0, 0.0, 1.0) * 0.8)
			img.set_pixel(x, y, Color(0.88, 0.64, 0.23, a * 0.85))
	return ImageTexture.create_from_image(img)


## run a ripple out from `at` (world x z) to `rng` metres; mode picks the colour
func ripple(at: Vector2, rng: float, mode: String) -> void:
	_origin = at
	_rr = rng
	_rt = 0.0
	_rc = {"surface": Color(0.88, 0.64, 0.23), "life": Color(0.94, 0.90, 0.83), "air": Color(0.55, 0.70, 0.82)}.get(mode, Color(0.94, 0.90, 0.83))
	_ripple.visible = true


func _process(delta: float) -> void:
	if _rt >= 0.0:
		_rt += delta
		var k := _rt / RIPPLE_SECS
		if k >= 1.0:
			_rt = -1.0
			_ripple.visible = false
			_rim.clear_surfaces()
		else:
			_draw_ring(_rr * (1.0 - pow(1.0 - k, 1.5)), clampf((1.0 - k) * 1.6, 0.0, 1.0) * 0.6)
	_t += delta
	if _t > 0.5:
		_t = 0.0
		refresh()


func _draw_ring(r: float, alpha: float) -> void:
	_rim.clear_surfaces()
	if r < 1.0:
		return
	var seg := clampi(int(r * 0.9), 36, 120)
	var col := Color(_rc.r, _rc.g, _rc.b, alpha)
	_rim.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in seg + 1:
		var a := TAU * float(i) / float(seg)
		var d := Vector2(cos(a), sin(a))
		for rr in [r - RING_W * 0.5, r + RING_W * 0.5]:
			var p: Vector2 = _origin + d * rr
			_rim.surface_set_color(col)
			_rim.surface_add_vertex(Vector3(p.x, main.ground_height(p.x, p.y) + 0.12, p.y))
	_rim.surface_end()


## keep one little quad per live mark near him
func refresh() -> void:
	if sy == null or sy.marks == null or main.captain == null:
		return
	var c := Vector2(main.captain.global_position.x, main.captain.global_position.z)
	var now: float = sy.now_hours()
	var want := {}
	for m in sy.marks.live(now):
		if (m["pos"] as Vector2).distance_to(c) > NEAR:
			continue
		if m["kind"] != "chalk" and m["kind"] != "ping":
			continue
		want[m["uid"]] = m
		if want.size() >= MAX_MARKS:
			break
	for id in _items.keys():
		if not want.has(id):
			_items[id].queue_free()
			_items.erase(id)
	for id in want:
		var m: Dictionary = want[id]
		if _items.has(id):
			# marks fade over their last quarter of life
			var age: float = now - float(m["seen_t"])
			var fade := clampf((sy.marks.FADE_HOURS - age) / (sy.marks.FADE_HOURS * 0.25), 0.15, 1.0)
			(_items[id].material_override as StandardMaterial3D).albedo_color = Color(1, 1, 1, fade)
			continue
		var q := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(1.3, 1.3) if m["kind"] == "chalk" else Vector2(1.6, 1.6)
		q.mesh = pm
		q.material_override = _mat(_chalk_tex if m["kind"] == "chalk" else _ring_tex)
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pos: Vector2 = m["pos"]
		q.position = Vector3(pos.x, main.ground_height(pos.x, pos.y) + 0.07, pos.y)
		q.rotation.y = float(hash(str(pos))) * 0.001
		add_child(q)
		_items[id] = q
