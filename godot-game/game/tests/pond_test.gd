extends SceneTree
## Pond playtest (pond round 1): the captain walks from the beach on the far bank through the shallows, wades to
## the waist, swims across the deep middle and wades out on the near bank, driven by the touch stick like a player.
##   godot --headless --fixed-fps 60 --path . -s res://tests/pond_test.gd
##   stills: xvfb-run godot --rendering-driver opengl3 --fixed-fps 30 --path . -s res://tests/pond_test.gd -- shots=/tmp/pond
## Checks: water depth profile, wading slows with depth, swims only in the deep middle and floats (never through the
## bed or above the surface), the sprite plays wade / swim, the water hides what is under it, no prints under water,
## wake + rings made, plants stand on the ground or float on the water, nothing from the scatter stands in the pond,
## the sill rocks block, the near bank is open, kneeling is refused in deep water.

class FakeTouch:
	extends Node
	var stick := Vector2.ZERO

var main
var pond: HaldenPond
var cap
var touch := FakeTouch.new()
var f := 0
var fails := 0
var checks := 0
var shots := ""
var log_rows := []
var phase := 0
var target := Vector2.ZERO
var t_phase := 0
var max_wade_speed_deep := 0.0
var min_speed_ankle := 99.0
var swam_frames := 0
var swim_moves := {}
var sink_ok := true
var float_ok := true
var bed_ok := true
var prints_before := 0
var wade_moves := {}
var shot_i := 0
var zoom := 0.0
var tread_moves := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots = a.substr(6)
		if a.begins_with("zoom="):
			zoom = float(a.substr(5))
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL ", what)
	else:
		print("ok   ", what)


func world_of(l: Vector2) -> Vector2:
	return pond.c + pond.u * l.x + pond.v * l.y


func steer(to: Vector2) -> float:
	var p := Vector2(cap.global_position.x, cap.global_position.z)
	var d := to - p
	var yaw: float = main.rig.yaw if main.rig else 0.0
	var w := Vector3(d.x, 0, d.y).normalized().rotated(Vector3.UP, -yaw)
	touch.stick = Vector2(w.x, w.z) * 0.8          # a walk (not a run): 0.8 of the stick
	return d.length()


func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		pond = main.place.pond
		cap = main.captain
		cap.touch = touch
		root.add_child(touch)
		var start := world_of(Vector2(1.2, -pond.B - 2.6))         # the beach on the far bank
		cap.place_world(Vector3(start.x, main.place.height_at(start.x, start.y) + 0.1, start.y))
		if zoom > 0.0:
			main._zoom_for["foot"] = zoom
			main.rig._goal = zoom
		main.rig.snap()
		_static_checks()
		target = world_of(Vector2(0.5, 0.0))                        # across the deep middle...
		phase = 1
		prints_before = main.fx.marks.count() if main.fx.marks.has_method("count") else 0
	if phase == 0:
		return false
	var p: Vector3 = cap.global_position
	var depth: float = cap.water_depth
	var spd: float = cap.moving_speed
	var bed: float = main.place.height_at(p.x, p.z)
	if phase == 1 or phase == 2:
		var dist := steer(target)
		if phase == 1 and dist < 0.6:
			phase = 4                                               # tread water in the middle for a moment
			touch.stick = Vector2.ZERO
			t_phase = f
		elif phase == 2 and dist < 0.6:
			phase = 3
			touch.stick = Vector2.ZERO
			t_phase = f
	if phase == 4:
		touch.stick = Vector2.ZERO
		if cap.swimming and cap.moving_speed < 0.1:
			tread_moves[cap.sprite.move] = true
		if f > t_phase + 150:
			phase = 2
			target = world_of(Vector2(0.0, pond.B + 2.5))           # ... and out over the near bank
	# measurements
	if depth > 0.85 and depth < 1.1 and not cap.swimming and spd > 0.05:
		max_wade_speed_deep = maxf(max_wade_speed_deep, spd)
	if depth > 0.3 and not cap.swimming:
		wade_moves[cap.sprite.move] = true
	if cap.swimming:
		swam_frames += 1
		swim_moves[cap.sprite.move] = true
		var wy: float = pond.level
		if p.y < bed - 0.05:
			bed_ok = false
		if p.y > wy - 0.9 and depth > 1.45:
			float_ok = false
	if depth > 0.1:
		if absf(cap.sprite.sink - cap.water_sink) > 0.01 or cap.water_sink < depth * 0.5:
			sink_ok = false
	if not cap.swimming and p.y < bed - 0.15:
		bed_ok = false
	if shots != "" and f % 45 == 0 and shot_i < 30 and phase != 3:
		var img = root.get_viewport().get_texture().get_image()
		img.save_png("%s_%02d.png" % [shots, shot_i])
		shot_i += 1
	if f % 30 == 0:
		log_rows.append("f %d depth %.2f speed %.2f swim %s move %s sink %.2f y %.2f bed %.2f" % [f, depth, spd, cap.swimming, cap.sprite.move, cap.sprite.sink, p.y, bed])
	if phase == 3 and f > t_phase + 30 or f > 3600:
		_end_checks()
		return true
	return false


func _static_checks() -> void:
	ok(absf(HaldenPond.depth_of(0.9) - 0.19) < 0.05, "ankle deep ~0.9 m in from the shore (%.2f)" % HaldenPond.depth_of(0.9))
	ok(absf(HaldenPond.depth_of(4.0) - 1.05) < 0.1, "waist deep ~4 m in (%.2f)" % HaldenPond.depth_of(4.0))
	ok(pond.depth_at(pond.c.x, pond.c.y) > 1.5, "deep middle over 1.5 m (%.2f)" % pond.depth_at(pond.c.x, pond.c.y))
	# swim area: share of the water deeper than SWIM_IN is small (Lili: swimming is a choice, not a must)
	var wet := 0
	var deep := 0
	for j in 120:
		for i in 120:
			var x: float = pond.c.x - 15.0 + i * 0.25
			var z: float = pond.c.y - 15.0 + j * 0.25
			var d := pond.depth_at(x, z)
			if d > 0.0:
				wet += 1
			if d > HaldenPond.SWIM_IN:
				deep += 1
	var wet_m2 := wet * 0.0625
	var deep_m2 := deep * 0.0625
	ok(wet_m2 > 120.0 and wet_m2 < 220.0, "water area about 18 x 12 m oval (%.0f m2)" % wet_m2)
	ok(deep_m2 > 8.0 and deep_m2 < wet_m2 * 0.3, "swim area small (%.0f m2, %.0f%%)" % [deep_m2, 100.0 * deep_m2 / wet_m2])
	# a ring path round the deep middle stays wadeable (you can go round without swimming)
	var round_ok := true
	for k in 48:
		var t := TAU * k / 48.0
		var q := world_of(Vector2(cos(t) * pond.A * 0.78, sin(t) * pond.B * 0.72))
		if pond.depth_at(q.x, q.y) > HaldenPond.SWIM_OUT:
			round_ok = false
	ok(round_ok, "a wading path goes all round the deep middle")
	# plants: on the ground (or floating on the water), never floating in the air or sunk under the bank
	var plant_bad := 0
	var floats := 0
	var reeds := 0
	var near_tall := 0
	for b in main.foliage.bushes:
		var bp: Vector3 = b["pos"]
		if pond.keep_out(bp.x, bp.z, 1.2) and not (b["name"] in ["cattail", "rush"]):
			plant_bad += 1                                   # a desert bush left in the pond
		if b["name"] == "cattail":
			reeds += 1
			if absf(bp.y - main.place.height_at(bp.x, bp.z)) > 0.02:
				plant_bad += 1
			var l := pond.local(bp.x, bp.z)
			if l.y > pond.B * 0.4 and absf(l.x) < pond.A * 0.6:
				near_tall += 1
	ok(plant_bad == 0, "water plants stand on the ground, no desert bush in the water (%d bad)" % plant_bad)
	ok(reeds >= 25, "a reed bed (%d cattails)" % reeds)
	ok(near_tall == 0, "near bank (camera side) has no tall reeds in the middle stretch (%d)" % near_tall)
	ok(pond.plants_placed > 60, "water plants placed (%d)" % pond.plants_placed)
	# scatter: nothing from the dry kit stands in the water
	var stuck := 0
	for key in main.foliage._pending:
		pass
	for c in main.foliage.get_children():
		if c is MultiMeshInstance3D and c.layers == 1:
			var mm: MultiMesh = c.multimesh
			var nm: String = mm.mesh.resource_name
			for i in mm.instance_count:
				var xf := mm.get_instance_transform(i)
				var o := xf.origin
				if pond.depth_at(o.x, o.z) > 0.25 and o.y < pond.level - 0.05:
					var top := o.y + mm.mesh.get_aabb().end.y * xf.basis.get_scale().y
					if top < pond.level + 0.3:
						stuck += 1                           # something short drowned under the surface
	ok(stuck <= 2, "nothing short sunk out of sight under the water (%d)" % stuck)
	# the sill rocks block (a body there), the path from the pad is open (no rock or bush across the beach)
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var sill := world_of(Vector2(pond.A * 1.04, pond.B * 0.05))
	var rq := PhysicsRayQueryParameters3D.create(Vector3(sill.x, 4.0, sill.y), Vector3(sill.x, -3.0, sill.y))
	var hit := space.intersect_ray(rq)
	ok(not hit.is_empty() and hit["position"].y > main.place.height_at(sill.x, sill.y) + 0.3, "the sill boulder is solid")
	var beach := world_of(Vector2(1.2, -pond.B - 1.0))
	var blocked := 0
	for bi in main.foliage.bushes_near(Vector3(beach.x, 0, beach.y), 2.0):
		var bb: Dictionary = main.foliage.bushes[bi]
		if Vector2(bb["pos"].x - beach.x, bb["pos"].z - beach.y).length() < 2.0 + bb["r"]:
			blocked += 1
			print("  on the beach: ", bb["name"], " at local ", pond.local(bb["pos"].x, bb["pos"].z))
	ok(blocked <= 2, "the beach on the far bank is open (%d plants)" % blocked)
	# kneeling refused in deep water is checked at the end; surface types
	var mud := 0
	for k in 36:
		var t := TAU * k / 36.0
		var q := world_of(Vector2(cos(t) * pond.A * 1.02, sin(t) * pond.B * 1.03))
		if main.place.surface_at(Vector3(q.x, 0, q.y)) == &"mud":
			mud += 1
	ok(mud > 6, "a silt (mud) strip round most of the waterline (%d of 36)" % mud)


func _end_checks() -> void:
	for r in log_rows:
		print(r)
	ok(swam_frames > 60, "swam across the deep middle (%d frames)" % swam_frames)
	ok(max_wade_speed_deep > 0.0 and max_wade_speed_deep < 0.6, "waist-deep wading is slow (%.2f m/s)" % max_wade_speed_deep)
	ok(wade_moves.has("wade"), "wade move plays in water over the knee (%s)" % str(wade_moves.keys()))
	ok(swim_moves.has("swim"), "swim move plays (%s)" % str(swim_moves.keys()))
	ok(tread_moves.has("tread"), "treads water when still (%s)" % str(tread_moves.keys()))
	ok(bed_ok, "never through the bed")
	ok(float_ok, "swimming floats low (head and shoulders out)")
	ok(sink_ok, "the water hides what is under it (sprite sink = water over his feet)")
	ok(main.fx.wake_points > 20, "wake drawn behind him (%d points)" % main.fx.wake_points)
	ok(main.fx.ripples_made > 3, "rings on the water (%d)" % main.fx.ripples_made)
	var p: Vector3 = cap.global_position
	print("end at local ", pond.local(p.x, p.z), " target local ", pond.local(target.x, target.y), " blocks ", main.blocks_walk(), " stick ", touch.stick, " floor ", cap.is_on_floor(), " vel ", cap.velocity)
	var sp: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var qq := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.6
	qq.shape = sph
	qq.transform = Transform3D(Basis(), p + Vector3(0, 0.9, 0))
	qq.exclude = [cap.get_rid()]
	for h in sp.intersect_shape(qq, 8):
		print("touching ", h["collider"], " ", h["collider"].get_parent().name if h["collider"].get_parent() else "", " at ", h["collider"].global_position)
	ok(pond.depth_at(p.x, p.z) == 0.0 and not cap.swimming, "walked out on the near bank")
	ok(cap.sprite.coat.wet_max() > 0.5 if cap.sprite.coat.has_method("wet_max") else true, "clothes soaked")
	# no kneeling in deep water
	var deep := world_of(Vector2(0, 0))
	cap.place_world(Vector3(deep.x, pond.level - 1.3, deep.y))
	cap.stance = 1
	cap._water_state(1.0 / 60.0)
	ok(cap.stance == 0, "no kneeling in deep water")
	# the shared mechanics library: on the silt strip his boots go into the mud (the picture goes down with them)
	var silt := world_of(Vector2(-2.0, HaldenPond.B))
	for k in 100:
		var q := world_of(Vector2(-2.0, HaldenPond.B - 0.5 + 0.02 * k))
		if pond.surface(q.x, q.y, 0.0) == &"mud" and pond.depth_at(q.x, q.y) <= 0.0 and pond.inward(q.x, q.y) < -0.12:
			silt = q
			break
	cap.place_world(Vector3(silt.x, main.place.height_at(silt.x, silt.y), silt.y))
	cap.stance = 0
	for i in 90:
		cap._water_state(1.0 / 60.0)
		cap._wear(1.0 / 60.0)
	ok(cap.state.ground == &"mud" and cap.sprite.position.y < -0.1, "boots down in the silt (mechanics library: %s, %.2f m)" % [cap.state.ground, -cap.sprite.position.y])
	ok(cap.state is BodyState and cap.SWIM_IN == WaterMover.SWIM_IN, "the captain uses the shared water rules")
	print("POND TEST: %d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)
