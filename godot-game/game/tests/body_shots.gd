extends SceneTree
## Stills of the live body by itself, no world: godot --path game --script tests/body_shots.gd -- out=DIR [only=name]
## Each scene runs the body for a while and saves its three pictures at a few moments (blender/live_body/still.py lights them).
var body: LiveBody
var out := "/tmp/body"
var only := ""
var facing := Vector2(0.45, 0.9).normalized()
var at := Vector3.ZERO
var phase := 0.0
var cam := Basis(Vector3.RIGHT, deg_to_rad(-35.0))

const SCENES := {
	"looks": [], "walk": [], "run": [], "steps": [], "slope": [], "wind": [], "cold": [], "shove": [], "fall": [], "wall": [], "change": [], "load": [], "sand": [], "old": []}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var k := a.split("=")
		if k[0] == "out": out = k[1]
		if k[0] == "only": only = k[1]
	DirAccess.make_dir_recursive_absolute(out)
	run.call_deferred()


func fresh(look := "own") -> void:
	if body != null:
		body.queue_free()
	body = LiveBody.new()
	root.add_child(body)
	body.wear(Wardrobe.LOOKS[look])
	at = Vector3.ZERO
	phase = 0.0


func go(sec: float, mv := "idle", speed := 0.0, shots: Array = [], name_ := "", ev := Callable()) -> void:
	var t := 0.0
	var k := 0
	while t < sec:
		var dt := 1.0 / 30.0
		t += dt
		var m: Dictionary = BodyData.moves[mv]
		phase = fposmod(phase + (speed * dt / float(m["dist"]) if float(m["dist"]) > 0.0 else dt * 0.3), 1.0)
		if not body.down:
			at += Vector3(facing.x, 0, facing.y) * speed * dt + Vector3(body.drift.x, 0, body.drift.y) * dt
		at += body.carried
		body.carried = Vector3.ZERO
		at.y = move_toward(at.y, body.height(at.x, at.z), dt * 3.0)
		if ev.is_valid():
			ev.call(t, dt)
		body.step(dt, at, facing, mv, phase, speed)
		if k < shots.size() and t >= float(shots[k]):
			body.aim(cam, at, 1.0 / 60.0)
			await process_frame
			await RenderingServer.frame_post_draw
			body.picture().get_image().save_png("%s/%s_%02d.png" % [out, name_, k])
			k += 1


func run() -> void:
	await process_frame
	var t0 := Time.get_ticks_usec()
	BodyData.ready_up()
	print("load ms ", (Time.get_ticks_usec() - t0) / 1000.0)
	for s in (only.split(",") if only != "" else SCENES.keys()):
		await call("s_" + s)
	fresh()
	t0 = Time.get_ticks_usec()
	for i in 200:
		phase = fposmod(phase + 0.02, 1.0)
		at += Vector3(0.03, 0, 0)
		body.step(1.0 / 60.0, at, Vector2(1, 0), "walk", phase, 1.5)
	print("step ms ", (Time.get_ticks_usec() - t0) / 200000.0)
	quit()


func s_looks() -> void:
	for l in Wardrobe.LOOKS:
		fresh(l)
		body.wear(Wardrobe.LOOKS[l] + (["rucksack"] if l == "light" else []))
		facing = Vector2(0.45, 0.9)
		await go(0.5, "idle", 0.0, [0.45], "looks_%s_f" % l)
		facing = Vector2(-0.6, -0.8)
		await go(0.8, "idle", 0.0, [0.75], "looks_%s_b" % l)
	facing = Vector2(0.45, 0.9).normalized()


func s_walk() -> void:
	fresh("sand")
	facing = Vector2(1, 0.25).normalized()
	await go(2.0, "walk", 1.55, [1.0, 1.13, 1.26, 1.39, 1.52, 1.65], "walk")


func s_run() -> void:
	fresh("own")
	facing = Vector2(1, 0.25).normalized()
	await go(2.0, "run", 4.2, [1.0, 1.1, 1.2, 1.3, 1.4, 1.5], "run")


func s_steps() -> void:
	fresh("own")
	facing = Vector2(1, 0.1).normalized()
	body.ground = func(x: float, _z: float) -> float: return clampf(floorf((x - 0.6) / 0.32) + 1.0, 0.0, 6.0) * 0.18
	await go(2.4, "walk", 1.0, [0.8, 1.05, 1.3, 1.55, 1.8, 2.05], "steps")


func s_slope() -> void:
	fresh("own")
	facing = Vector2(0.4, 0.9).normalized()
	body.ground = func(x: float, _z: float) -> float: return x * 0.42
	await go(1.0, "idle", 0.0, [0.9], "slope_a")
	facing = Vector2(1, 0.2).normalized()
	await go(1.0, "idle", 0.0, [0.9], "slope_b")


func s_wind() -> void:
	fresh("rain")
	facing = Vector2(1, 0.3).normalized()
	body.wind = Vector3(-17, 0, 0)
	await go(3.0, "idle", 0.0, [1.5, 2.2], "wind_a")
	fresh("sand")
	body.wind = Vector3(-13, 0, 6)
	await go(3.0, "walk", 1.1, [1.5, 1.9, 2.4], "wind_b")


func s_sand() -> void:
	fresh("own")
	facing = Vector2(1, 0.6).normalized()
	body.wind = Vector3(-14, 0, -3)
	body.sand = 1.0
	await go(3.0, "walk", 1.1, [1.5, 1.9, 2.4], "sand")


func s_cold() -> void:
	fresh("light")
	body.cold = 1.0
	await go(4.0, "idle", 0.0, [2.5, 3.0], "cold")


func s_shove() -> void:
	fresh("own")
	facing = Vector2(0.3, 0.95).normalized()
	await go(0.5)
	body.shove(Vector2(2.2, 0.0))
	await go(1.4, "idle", 0.0, [0.08, 0.2, 0.33, 0.47, 0.65, 1.2], "shove")


func s_fall() -> void:
	fresh("own")
	facing = Vector2(0.9, 0.5).normalized()
	body.ground = func(x: float, _z: float) -> float: return 0.35 if x > 0.9 and x < 2.0 else 0.0
	await go(0.5)
	body.shove(Vector2(4.2, 0.6))
	await go(4.6, "idle", 0.0, [0.1, 0.3, 0.5, 0.8, 1.4, 1.9, 2.3, 2.7, 3.1, 3.5, 4.0, 4.5], "fall")


func s_wall() -> void:
	fresh("own")
	facing = Vector2(1, 0).normalized()
	body.near = func(p: Vector2, r: float) -> Array: return [[Vector2(p.x, 0.45), 2.0]] if absf(0.45 - p.y) < r else []
	await go(1.5, "walk", 1.0, [0.9, 1.3], "wall_a")
	body.near = func(p: Vector2, _r: float) -> Array: return [[Vector2(p.x, 0.30), 2.0], [Vector2(p.x, -0.30), 2.0]]
	await go(1.5, "walk", 0.8, [0.9, 1.3], "wall_b")


func s_change() -> void:
	fresh("own")
	facing = Vector2(0.3, 0.95).normalized()
	await go(0.3)
	print("change s ", body.change(Wardrobe.LOOKS["cold"]))
	await go(8.0, "idle", 0.0, [0.4, 0.9, 1.4, 1.9, 2.5, 3.0, 3.5, 4.0, 4.6, 5.2, 5.9, 7.0], "change")


func s_load() -> void:
	fresh("light")
	body.wear(["cargo", "shirt", "rucksack"])
	body.load_k = 1.0
	body.tired = 0.8
	await go(1.5, "walk", 1.0, [0.9, 1.3], "load")


func s_old() -> void:
	pass
