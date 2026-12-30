class_name PlaceWear
extends RefCounted
## How the ground of a generated place has been used: wheel ruts down its street, a foot path from every door, the
## trodden yard round the buildings and the landing field. The ground shader reads one such picture at a time
## (TownWear's: R = pressed ruts, G = packed earth); Halden and the outer places are kilometres apart, so whichever is
## near has it. Drawn a little each frame (step) while he is still far off, so nothing stutters.

var tex: ImageTexture = null          # there once every stroke is drawn
var rect := Vector4()
var _ctx := {}
var _todo := []                        # [from, to, radius, channel, strength]


## made: TownGen's recipe; doors: the place's doors (world); at: the place's middle
func setup(made: Dictionary, doors: Array, at: Vector2) -> void:
	var st: Vector2 = made["street"]
	var pad: Vector2 = made["pad"]
	var pr: float = made["pad_r"]
	var rz: float = made["road"]
	var site: Rect2 = made["site"]
	var box := site.merge(Rect2(pad - Vector2.ONE * pr, Vector2.ONE * pr * 2.0)).merge(Rect2(st.x, rz - 3.0, st.y - st.x, 6.0)).grow(6.0)
	box.position += at
	var M := TownWear.M
	var w := int(box.size.x / M)
	var h := int(box.size.y / M)
	_ctx = {"img": Image.create(w, h, false, Image.FORMAT_RG8), "rect": box, "w": w, "h": h}
	rect = Vector4(box.position.x, box.position.y, box.size.x, box.size.y)
	var n := FastNoiseLite.new()
	n.seed = 77
	n.frequency = 0.05
	var R := RandomNumberGenerator.new()
	R.seed = hash(made["pad"])
	# the street, fading out at both ends into the track
	var x := st.x
	while x < st.y:
		var end := smoothstep(0.0, 14.0, minf(x - st.x, st.y - x))
		# one pair of ruts everyone keeps to, wandering; a second pair that leaves it to pass, and comes back
		var main_z := n.get_noise_2d(x * 0.35, 5.0) * 2.4
		var pass_z := main_z + n.get_noise_2d(x * 0.5, 60.0) * 6.0
		var here := at + Vector2(x, rz)
		_todo.append([here + Vector2(0, main_z), here + Vector2(1.0, main_z), 2.9 + n.get_noise_2d(x * 2.0, 200.0), 1, 0.8 * end])
		_todo.append([here + Vector2(0, pass_z), here + Vector2(1.0, pass_z), 1.7, 1, 0.55 * end])
		for wheel in [-0.85, 0.85]:
			var a := here + Vector2(0, main_z + wheel)
			var b := here + Vector2(1.0, n.get_noise_2d((x + 1.0) * 0.35, 5.0) * 2.4 + wheel)
			_todo.append([a, b, 0.24, 0, clampf(0.62 + 0.5 * n.get_noise_2d(x * 3.0, wheel * 20.0), 0.0, 1.0) * end])
			var worn := clampf(n.get_noise_2d(x * 1.2, 300.0 + wheel) * 1.6 + 0.15, 0.0, 0.5)
			if worn > 0.05:
				_todo.append([here + Vector2(0, pass_z + wheel), here + Vector2(1.0, pass_z + wheel), 0.22, 0, worn * end])
		x += 1.0
	# the drive to the landing field, from the middle of the street, between the houses
	var gate: float = made.get("gate", pad.x)
	_way(at + Vector2(gate, rz), at + Vector2(gate, pad.y - pr * 0.9), 1.7, 0.75)
	# doors: a path to the street, a scuffed step
	for d in doors:
		var a := Vector2(d.x, d.z)
		var b := Vector2(a.x + R.randf_range(-3.0, 3.0), at.y + rz + signf(a.y - at.y - rz) * 2.0)
		var c := a.lerp(b, 0.5) + Vector2(R.randf_range(-1.5, 1.5), 0)
		_todo.append([a, c, 0.95, 1, 0.8])
		_todo.append([c, b, 0.95, 1, 0.8])
		_todo.append([a, b, 0.35, 0, 0.16])
		_todo.append([a, a, 2.0, 1, 0.85])
	# the yard: trodden thin in patches wherever people work
	for i in int(site.get_area() / 9.0):
		var q := Vector2(R.randf_range(site.position.x, site.end.x), R.randf_range(site.position.y, site.end.y))
		var k := n.get_noise_2d(q.x * 1.6 + 90.0, q.y * 1.6) + 0.08
		if k > 0.0:
			_todo.append([at + q, at + q + Vector2(R.randf_range(-3, 3), R.randf_range(-2, 2)), R.randf_range(1.6, 3.4), 1, minf(0.12 + k * 1.3, 0.6)])
	# the landing field: earth pressed hard and blown clean, thinner towards its edge, a scorched ring
	for i in int(pr * pr / 3.2):
		var q := Vector2.from_angle(R.randf() * TAU) * sqrt(R.randf()) * pr * 0.95
		_todo.append([at + pad + q, at + pad + q, R.randf_range(2.0, 4.0), 1, 0.9 - 0.62 * smoothstep(0.6, 1.0, q.length() / pr)])
	for i in 48:
		if i % 2 == 0:
			_todo.append([at + pad + Vector2.from_angle(i * TAU / 48.0) * 24.0, at + pad + Vector2.from_angle((i + 1) * TAU / 48.0) * 24.0, 0.35, 0, 0.55])


func _way(a: Vector2, b: Vector2, gauge: float, v: float) -> void:
	_todo.append([a, b, 2.2, 1, v])
	for s in [-0.5, 0.5]:
		_todo.append([a + Vector2(s * gauge, 0), b + Vector2(s * gauge, 0), 0.24, 0, 0.55])


## draw for about `ms` milliseconds; true once it is finished
func step(ms: float) -> bool:
	if tex != null:
		return true
	var t := Time.get_ticks_usec()
	while not _todo.is_empty():
		var s: Array = _todo.pop_back()
		TownWear._line(_ctx, s[0], s[1], s[2], s[3], s[4])
		if Time.get_ticks_usec() - t > ms * 1000.0:
			return false
	tex = ImageTexture.create_from_image(_ctx["img"])
	_ctx = {}
	return true
