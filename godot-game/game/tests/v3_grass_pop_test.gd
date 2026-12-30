extends SceneTree
## Grigor's game note 12-30 (driving the rover, view 51 m): "The grass is loading within the screen view. It should load
## outside the screen so it is ready by the time I get there." The long grass is left out over bare sand; this checks that
## it is switched on before any grass comes into the picture, along drives across the whole valley, upright and sideways.

var fails := 0


func _ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


## true when some grass grows inside the picture's footprint on the ground (the truth the look-around must catch)
func _in_picture(m: Image, f: Vector2, view: float, aspect: float) -> bool:
	var hw := view * aspect * 0.5
	var hd := view / 0.5736 * 0.5
	var R := Vector2(0.70711, 0.70711)
	var U := Vector2(0.70711, -0.70711)
	var a := -hw
	while a <= hw:
		var b := -hd
		while b <= hd:
			var p := f + R * a + U * b
			var c := Vector2i(((p - Vector2(ValleyMap.X0, ValleyMap.Z0)) / 4.0).floor())
			if c.x >= 0 and c.y >= 0 and c.x < m.get_width() and c.y < m.get_height() and m.get_pixelv(c).r > 0.05:
				return true
			b += 2.0
		a += 2.0
	return false


func _init() -> void:
	var g := LongGrass.new()
	g._mask = (load("res://pixel/plants/grass_mask.png") as Texture2D).get_image()
	if g._mask.is_compressed():
		g._mask.decompress()
	g._build_any()
	var m: Image = g._mask
	for setup in [[51.0, 393.0 / 852.0, "rover view, upright"], [30.0, 393.0 / 852.0, "on foot, upright"], [51.0, 852.0 / 393.0, "rover view, sideways"]]:
		var view: float = setup[0]
		var aspect: float = setup[1]
		var miss_new := 0
		var miss_old := 0
		var seen := 0
		var steps := 0
		var t0 := Time.get_ticks_usec()
		var z := ValleyMap.Z0 + 30.0
		while z < ValleyMap.Z0 + ValleyMap.D - 30.0:
			var x := ValleyMap.X0 + 30.0
			while x < ValleyMap.X0 + ValleyMap.W - 30.0:
				var f := Vector2(x, z)
				steps += 1
				if _in_picture(m, f, view, aspect):
					seen += 1
					if not g._any_near(f, view, aspect):
						miss_new += 1
					if not g._any_near_old(f, view):
						miss_old += 1
				x += 3.0
			z += 37.0
		print("  %s: %d spots with grass in the picture, look-around missed %d (old way %d), %d spots" % [setup[2], seen, miss_new, miss_old, steps])
		_ok(seen > 100 and miss_new == 0, "%s: grass is on before it comes into the picture" % setup[2])
	# the look-around is cheap once the blocks are known
	var t := Time.get_ticks_usec()
	for i in 2000:
		g._any_near(Vector2(ValleyMap.X0 + 200.0 + i * 0.5, ValleyMap.Z0 + 300.0), 51.0, 0.46)
	var us := float(Time.get_ticks_usec() - t) / 2000.0
	print("  look-around %.1f us a frame" % us)
	_ok(us < 200.0, "look-around stays cheap")
	# the rover's view breathing 55..90 m in a meadow: the grass in the picture never thins, and it never ends inside
	# the picture sideways (upright)
	var mead := Vector2.ZERO
	var best := 0.0
	for j in range(10, m.get_height() - 10, 4):
		for i in range(10, m.get_width() - 10, 4):
			var v := m.get_pixel(i, j).r
			if v > best:
				best = v
				mead = Vector2(ValleyMap.X0, ValleyMap.Z0) + Vector2(i, j) * 4.0
	g.multimesh = MultiMesh.new()
	g.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	g.multimesh.instance_count = LongGrass.MOST
	g.mat = ShaderMaterial.new()
	g._near = QuadMesh.new()
	g._wide = QuadMesh.new()
	g.multimesh.mesh = g._near
	var low := 1.0
	var cut := 0
	for k in 600:
		var v := 72.0 + 18.0 * sin(k * 0.05)
		g.follow(mead + Vector2(k * 0.2, 0.0), v, 393.0 / 852.0, false)
		low = minf(low, g.mat.get_shader_parameter("show"))
		if float(g.mat.get_shader_parameter("reach")) < 1.0e5:
			cut += 1
	print("  meadow, view 54..90 m: least grass drawn %.2f, frames cut sideways %d" % [low, cut])
	_ok(low > 0.99, "the grass in the picture never thins while the view breathes")
	_ok(cut == 0, "the grass never ends inside the picture sideways")
	# out of the grass and back: the wide view's fade happens where no grass is near
	g.follow(Vector2(ValleyMap.X0 + 5.0, ValleyMap.Z0 + 5.0) - Vector2(400, 400), 90.0, 0.46, false)
	print("  away from grass at 90 m: %.2f" % g._show)
	_ok(g._show < 0.3, "away from the grass the wide view thins it, out of sight")
	g.multimesh = null
	g.free()
	print("DONE fails=%d" % fails)
	quit()
