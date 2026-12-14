extends CharacterBody3D
## The captain (the man): pre-rendered sprites in 8 directions (idle, walk, run) on a quad that faces the
## fixed camera, lit live. 1.80 m, walks 1.6 m/s, jogs 3.6 m/s (the sprite cycles' real stride).
## On the ground he is a physics body. Aboard the Brask he moves in SHIP-LOCAL deck space (mode "ship"),
## and in the command chair he is "seat". He boards and leaves by the stern ramp.
## Where the hull hides him a soft cream ghost shows through (project rule).

const WALK := 1.6
const RUN := 3.6
const GRAVITY := 9.8
const PXM := 80.0
const STANCE_SPEED := [1.0, 0.45, 0.25]
## water (pond round 1): he swims where the bed is deeper than his chest, stands again a little shallower
const SWIM_IN := 1.3
const SWIM_OUT := 1.15
const FLOAT := 1.22             # swimming: the sprite's foot origin hangs this far under the surface: water at his shoulders (1.26-1.34), the whole head above (Grigor 2026-12-13: head not under, body a bit low in the water)
const FLOAT_TREAD := 1.36       # treading water: the tops of his shoulders (1.45) and head above the surface
const SWIM_TOP := 0.6
const STROKE := 0.9             # metres per stroke (a ring on the water each stroke)

var main: Node3D
var camera_rig: Node3D
var touch: Node
var mode := "world"             # world | ship | seat
var lp := Vector2.ZERO          # ship-local x, z while aboard
var facing := Vector2(1, 0)     # ground direction he looks (world x, z)
var stance := 0                 # 0 stand, 1 kneel, 2 crawl
# --- stance (Halden thread): sprite + cover logic for kneel and crawl go here
var crumbs := []                # trail for followers: {m: mode, p: Vector2}
var moving_speed := 0.0
var swimming := false
var water_depth := 0.0          # metres of water over the bed where he is (0 = dry)
var water_sink := 0.0           # metres of him under the surface (wading: the depth; swimming: about 1.3)
var _stroke := 0.0
var _tread := 0.0
var _speed := 0.0
var _shape: CollisionShape3D
var sprite: CaptainSprite
var auto_path := PackedVector2Array()   # TO CHAIR / LEAVE: deck points he walks by himself (any stick cancels)
var _auto_leave := false
# tap to move (round 1): a tapped spot becomes a route of {m: "world" | "ship", p: Vector2} steps he walks by himself;
# a hold-drag (the touch stick) or a key takes over at once. route_to = a person he walks up to (stops at TALK range).
var route := []
var route_run := false
var route_to: Node3D = null
var route_goal := {}            # {m, p}: where the tap was (for a re-plan)
var route_fail := ""            # why the last tap found no way (the HUD shows it once)
var _want := {}                 # a tap waiting for the next physics frame: {m, p, run, who}
var _stuck := 0.0
var _replans := 0
var _who_t := 0.0
var walker: WalkRoute
# round 3: the search runs a slice per physics frame (PLAN_USEC), so a long tap never stalls a phone frame.
# _plan_job = {kind: start | follow | stuck, pre: [], s: WalkRoute.Search or null, post: []}
var _plan_job := {}
var plan_frames := 0            # frames the last search took (tests read it)
var plan_peak_usec := 0         # the longest single slice of the last search (tests read it)
const PLAN_USEC := 2500
const ARRIVE := 0.18
const TALK_STOP := 1.7
const AVOID_AHEAD := 2.2        # people this close ahead on his route make him swing round them
const AVOID_SIDE := 0.8


func _ready() -> void:
	floor_max_angle = deg_to_rad(42.0)
	floor_snap_length = 0.45
	floor_stop_on_slope = true
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	_shape.shape = cap
	_shape.position.y = 0.9
	add_child(_shape)
	sprite = CaptainSprite.new()
	add_child(sprite)


func feet() -> Vector3:
	return global_position


func pos2() -> Vector2:
	return lp if mode != "world" else Vector2(global_position.x, global_position.z)


func aboard() -> bool:
	return mode != "world"


## past the ramp sill: the cutaway should be showing
func deep_inside() -> bool:
	return mode == "ship" and lp.x > -22.0


func sit() -> void:
	mode = "seat"
	lp = Interior.spot("chair")
	facing = Vector2(1, 0)
	_speed = 0.0


func stand() -> void:
	mode = "ship"
	lp = Interior.spot("chair_side")
	facing = Vector2(1, 0)


func place_world(p: Vector3) -> void:
	mode = "world"
	global_position = p
	velocity = Vector3.ZERO


func place_ship(p: Vector2) -> void:
	mode = "ship"
	lp = p


## walk by himself along the deck to a spot (aboard only); leave = step off the ramp foot at the end
func walk_to(p: Vector2, leave := false) -> void:
	if mode != "ship":
		return
	auto_path = main.interior.path(lp, p)
	_auto_leave = leave


## tap to move: walk (or run) to a spot in world or ship space; the way is found on the next physics frame
func go_to(m: String, p: Vector2, run := false, who: Node3D = null) -> void:
	_want = {"m": m, "p": p, "run": run, "who": who}


func stop_route() -> void:
	route.clear()
	route_to = null
	_want = {}
	_plan_job = {}
	_stuck = 0.0


func routing() -> bool:
	return not route.is_empty() or not _want.is_empty() or not _plan_job.is_empty()


## still working out the way to a fresh tap (he waits a frame or two before setting off)
func planning() -> bool:
	return not _plan_job.is_empty()


## start working out a route to (m, p). Sneaking (kneeling or crawling) favours cover. Returns false when there
## can be no way at all (the ramp is up between the two spaces).
func _plan(m: String, p: Vector2, kind: String) -> bool:
	if walker == null:
		walker = WalkRoute.new()
		walker.height_fn = main.ground_height
		walker.exclude = [get_rid()]
	walker.space = get_world_3d().direct_space_state
	var fxn: Fx = main.get("fx")
	walker.depth_fn = fxn.depth_at if fxn else Callable()
	walker.shelter_fn = main.shelter_at if main.has_method("shelter_at") else Callable()
	var sneak := stance != 0
	var here := "world" if mode == "world" else "ship"
	var a := pos2()
	var nav: PadNav = main.nav
	var flight: Flight = main.flight
	var job := {"kind": kind, "pre": [], "s": null, "post": [], "need": false, "a": a, "foot": Vector2.ZERO}
	if here == m:
		if m == "world":
			job["s"] = walker.begin(a, p, true, sneak)
		else:
			var pts: PackedVector2Array = main.interior.path(a, p)
			for i in range(1, pts.size()):
				job["post"].append({"m": "ship", "p": pts[i]})
	elif not flight.parked_ready():
		return false
	elif here == "world":
		var foot := nav.foot_world()
		job["s"] = walker.begin(a, foot, false, sneak)
		job["need"] = a.distance_to(foot) > 1.0      # no way to the foot = no way aboard
		job["post"].append({"m": "ship", "p": nav.foot_ship()})
		var pts2: PackedVector2Array = main.interior.path(nav.foot_ship(), p)
		for i in range(1, pts2.size()):
			job["post"].append({"m": "ship", "p": pts2[i]})
	else:
		var pts3: PackedVector2Array = main.interior.path(a, nav.foot_ship())
		for i in range(1, pts3.size()):
			job["pre"].append({"m": "ship", "p": pts3[i]})
		job["pre"].append({"m": "ship", "p": nav.foot_ship()})
		job["pre"].append({"m": "world", "p": nav.foot_world()})
		job["s"] = walker.begin(nav.foot_world(), p, true, sneak)
	_plan_job = job
	plan_frames = 0
	plan_peak_usec = 0
	if kind == "start" and not job["pre"].is_empty():
		route = job["pre"].duplicate()    # down the decks to the ramp while the outside way is worked out
	_plan_tick()
	return true


## one slice of the search; when it is done the route is set (or the failure told). A fresh tap that needs a long
## think sets off after EARLY frames along the best way found so far and picks up the full way where he is.
const EARLY := 5
func _plan_tick() -> void:
	if _plan_job.is_empty():
		return
	var job := _plan_job
	var srch: WalkRoute.Search = job["s"]
	if srch != null:
		var t0 := Time.get_ticks_usec()
		var done := srch.step(PLAN_USEC)
		plan_peak_usec = maxi(plan_peak_usec, Time.get_ticks_usec() - t0)
		plan_frames += 1
		if not done:
			if job["kind"] == "start" and plan_frames == EARLY and job["pre"].is_empty() and not job["need"]:
				for q in srch.peek(pos2()):
					route.append({"m": "world", "p": q})
				job["early"] = not route.is_empty()
			return
	_plan_job = {}
	var res := PackedVector2Array()
	var ok := true
	if srch != null:
		res = srch.result
		if job.get("early", false) and not res.is_empty() and mode == "world":
			res = srch.path_from(pos2())
		if res.is_empty() and job["need"]:
			ok = false
	var out: Array = []
	if job["kind"] == "start" and not job["pre"].is_empty():
		out = route.duplicate()           # the deck part he has been walking while the search ran
	elif job["kind"] != "start":
		out = job["pre"].duplicate()
	for q in res:
		out.append({"m": "world", "p": q})
	out.append_array(job["post"])
	if not ok:
		out = []
	match job["kind"]:
		"start":
			route = out
			if route.is_empty() and pos2().distance_to(route_goal["p"]) > 0.5:
				route_fail = "No way there from here."
				route_to = null
		"follow":
			if not out.is_empty():
				route = out
		"stuck":
			route = out
			if route.is_empty():
				route_fail = "Can't get any closer."
				route_to = null


func _start_wanted() -> void:
	var w := _want
	_want = {}
	route_fail = ""
	route_goal = {"m": w["m"], "p": w["p"]}
	route_run = w["run"]
	route_to = w["who"]
	_replans = 0
	_stuck = 0.0
	auto_path = PackedVector2Array()
	route = []
	if not _plan(w["m"], w["p"], "start"):
		route_fail = "The ramp is up."
		route_to = null


## the direction to walk this frame along the route (world, flat), or zero when it is done
func _route_dir() -> Vector3:
	var interior: Interior = main.interior
	if route_to != null and is_instance_valid(route_to):
		var tp: Vector3 = route_to.world_pos() if route_to.has_method("world_pos") else route_to.global_position
		var dd := tp - global_position
		dd.y = 0.0
		if dd.length() < TALK_STOP:
			facing = Vector2(dd.x, dd.z).normalized()
			stop_route()
			return Vector3.ZERO
		_who_t -= get_physics_process_delta_time()
		if _who_t <= 0.0 and not route.is_empty():
			_who_t = 1.5
			var last: Dictionary = route[-1]
			var tm: String = route_to.get("mode") if route_to.get("mode") != null else "world"
			var tl: Vector2 = route_to.get("lp") if route_to.get("lp") != null else Vector2(tp.x, tp.z)
			if (last["m"] != tm or last["p"].distance_to(tl) > 2.0) and _plan_job.is_empty():
				_plan(tm, tl, "follow")
	while not route.is_empty():
		var nx: Dictionary = route[0]
		var here := "world" if mode == "world" else "ship"
		var tw: Vector3 = Vector3(nx["p"].x, 0.0, nx["p"].y) if nx["m"] == "world" else interior.to_world(nx["p"])
		var d := tw - global_position
		d.y = 0.0
		if nx["m"] == here and d.length() < (ARRIVE if route.size() == 1 else 0.35):
			route.pop_front()
			continue
		if nx["m"] == "world" and here == "ship" and lp.distance_to((main.nav as PadNav).foot_ship()) < 0.35:
			# off the ramp foot, as a walk off it does
			var w0 := interior.to_world(lp)
			place_world(Vector3(w0.x, main.ground_height(w0.x, w0.z) + 0.05, w0.z) + interior.ship.global_transform.basis * Vector3(-0.35, 0, 0))
			route.pop_front()
			return Vector3.ZERO
		return d
	return Vector3.ZERO


## round 3: a person standing on his way makes him swing round them (a sideways lean that grows as he closes
## in), so a route never walks through a body. The person he is walking up to is not in the way.
func _avoid(dir: Vector3) -> Vector3:
	var ppl = main.get("people")
	if ppl == null:
		return Vector3.ZERO
	var f := Vector3(dir.x, 0.0, dir.z).normalized()
	var side := Vector3(-f.z, 0.0, f.x)
	var push := Vector3.ZERO
	var here := global_position
	var left := 0.0
	if not route.is_empty():
		var nx: Dictionary = route[-1]
		var tw: Vector3 = Vector3(nx["p"].x, 0.0, nx["p"].y) if nx["m"] == "world" else main.interior.to_world(nx["p"])
		left = Vector2(tw.x - here.x, tw.z - here.z).length()
	for p in ppl.everyone:
		if p == route_to or not p.visible:
			continue
		var rel: Vector3 = p.world_pos() - here
		if absf(rel.y) > 1.5:
			continue
		rel.y = 0.0
		var along := rel.dot(f)
		if along <= 0.05 or along > AVOID_AHEAD or along > left + 0.4:
			continue
		var lat := rel.dot(side)
		if absf(lat) > AVOID_SIDE:
			continue
		var k := (1.0 - absf(lat) / AVOID_SIDE) * (1.0 - along / AVOID_AHEAD) * 2.2
		push -= side * (signf(lat) if absf(lat) > 0.02 else 1.0) * k
	return push


func _input_dir() -> Vector2:
	var d := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if main and main.blocks_walk():
		d = Vector2.ZERO
	if touch and touch.stick.length() > 0.05:
		d = touch.stick
	return d


func _physics_process(delta: float) -> void:
	var dir2 := _input_dir() if mode != "seat" else Vector2.ZERO
	var running := Input.is_action_pressed("run") or dir2.length() > 0.85
	var amount := minf(dir2.length(), 1.0)
	var yaw: float = camera_rig.yaw if camera_rig else 0.0
	var move := Vector3(dir2.x, 0, dir2.y).rotated(Vector3.UP, yaw)
	if move.length() > 1.0:
		move = move.normalized()
	# tap to move: the stick or a key takes over at once; otherwise walk the route
	if mode == "seat" or amount > 0.05:
		if routing():
			stop_route()
	else:
		if not _want.is_empty():
			_start_wanted()
		elif not _plan_job.is_empty():
			_plan_tick()
		if not route.is_empty() and not (main and main.blocks_walk()):
			var rd := _route_dir()
			if rd.length() > 0.001:
				move = (rd.normalized() + _avoid(rd)).normalized()
				var last := route.size() == 1 and route_to == null
				amount = clampf(rd.length() / 0.5, 0.35, 1.0) if last else 1.0
				running = route_run
				_route_stuck(delta)
	_water_state()
	if stance != 0:
		running = false
	var target: float = (RUN if running else WALK) * amount * STANCE_SPEED[stance]
	if sprite:
		target = minf(target, sprite.top_speed(RUN if running else WALK, stance) * amount)   # deep ground, limp, fainted ...
	target = minf(target, _water_top() * amount)
	_speed = move_toward(_speed, target, 12.0 * delta)
	var flat := move.normalized() * _speed if amount > 0.01 else Vector3.ZERO
	var interior: Interior = main.interior
	var flight: Flight = main.flight
	_shape.disabled = mode != "world"
	if mode == "world":
		velocity.x = flat.x
		velocity.z = flat.z
		if swimming:
			velocity.y = _float_vy(flat)
		elif not is_on_floor():
			velocity.y -= GRAVITY * delta
		else:
			velocity.y = minf(velocity.y, 0.0)
		move_and_slide()
		moving_speed = Vector2(velocity.x, velocity.z).length()
		if swimming:
			_swim(delta)
		# step onto the ramp foot
		# (not while a tapped route still has ground to cover: a way along the ramp's edge stays on the ground)
		var on_ground_route: bool = not route.is_empty() and route[0]["m"] == "world"
		if flight.parked_ready() and amount > 0.01 and not on_ground_route:
			var l := interior.ship_local(global_position)
			var lv := interior.ship.global_transform.basis.inverse() * flat
			if l.x > Interior.FOOT_X - 1.0 and l.x < Interior.FOOT_X + 0.4 and absf(l.y) < 3.85 and lv.x > 0.05:
				mode = "ship"
				lp = Vector2(Interior.FOOT_X + 0.08, l.y)
	elif mode == "ship":
		var before := lp
		if amount > 0.01:
			auto_path = PackedVector2Array()
			var lv := interior.ship.global_transform.basis.inverse() * flat
			lp = interior.slide(lp, Vector2(lv.x, lv.z) * delta)
		elif not auto_path.is_empty():
			var to := auto_path[0] - lp
			if to.length() < 0.12:
				auto_path.remove_at(0)
				if auto_path.is_empty() and _auto_leave and flight.parked_ready():
					var w0 := interior.to_world(lp)
					place_world(Vector3(w0.x, main.ground_height(w0.x, w0.z) + 0.05, w0.z) + interior.ship.global_transform.basis * Vector3(-1.2, 0, 0))
					return
			else:
				var stepv := to.normalized() * minf(WALK * delta, to.length())
				lp = interior.slide(lp, stepv)
				var wd := interior.ship.global_transform.basis * Vector3(stepv.x, 0, stepv.y)
				facing = Vector2(wd.x, wd.z).normalized()
		moving_speed = lp.distance_to(before) / maxf(delta, 0.001)
		global_position = interior.to_world(lp)
		velocity = Vector3.ZERO
		# walk off the ramp foot
		if lp.x < Interior.FOOT_X - 0.02 and flat.length() > 0.0:
			var w := interior.to_world(lp)
			place_world(Vector3(w.x, main.ground_height(w.x, w.z) + 0.05, w.z) + interior.ship.global_transform.basis * Vector3(-0.35, 0, 0))
	else:
		moving_speed = 0.0
		global_position = interior.to_world(lp) if interior.walkable(lp) else interior.ship.global_transform * Vector3(lp.x, Interior.F2, lp.y)
	if amount > 0.01 and mode != "seat":
		facing = Vector2(move.x, move.z).normalized()
	_crumb()
	_animate(delta)


## a route that makes no headway for a second is planned again once (fresh look at the ground), then given up
func _route_stuck(delta: float) -> void:
	if moving_speed > 0.25 or swimming or water_depth > 0.3:
		_stuck = maxf(0.0, _stuck - delta)
		return
	_stuck += delta
	if _stuck < 1.0:
		return
	_stuck = 0.0
	_replans += 1
	if _replans > 2 or route_goal.is_empty():
		stop_route()
		route_fail = "Can't get any closer."
		return
	if walker:
		walker.clear()
	if not _plan(route_goal["m"], route_goal["p"], "stuck"):
		stop_route()
		route_fail = "Can't get any closer."


func _crumb() -> void:
	var m := "world" if mode == "world" else "ship"
	var p := pos2()
	if crumbs.is_empty() or crumbs[-1]["m"] != m or crumbs[-1]["p"].distance_to(p) > 0.5:
		crumbs.append({"m": m, "p": p})


func _animate(delta: float) -> void:
	sprite.facing = facing
	sprite.camera = camera_rig.camera if camera_rig else null
	var hidden_aboard: bool = main != null and main.get("flight") != null and mode != "world" and lp.x > -22.0 and main.flight.inside < 0.999
	sprite.shown = not (hidden_aboard and (main.flight.airborne() or main.flight.phase == "prep" or main.flight.inside > 0.0))
	sprite.indoor = mode != "world" and lp.x > -22.0
	_wear(delta)
	sprite.drive(delta, moving_speed if mode != "seat" else 0.0, stance)


## the water where he is: how deep, whether he swims; no kneeling or crawling in more than shin-deep water
func _water_state() -> void:
	var fxn: Fx = main.get("fx") if main else null
	if fxn == null or mode != "world":
		water_depth = 0.0
		water_sink = 0.0
		swimming = false
		return
	var p := global_position
	water_depth = fxn.depth_at(p)
	if swimming and water_depth < SWIM_OUT:
		swimming = false
	elif not swimming and water_depth > SWIM_IN:
		swimming = true
	var wy: float = fxn.ground_y(p) + water_depth
	water_sink = maxf(wy - p.y, 0.0) if water_depth > 0.0 else 0.0
	if water_depth > 0.35 and stance != 0:
		stance = 0


## top speed the water allows: a splashing run in the shallows, slower and slower wading to the waist, a slow swim
func _water_top() -> float:
	if swimming:
		return SWIM_TOP
	var d := water_depth
	if d < 0.08:
		return 99.0
	if d < 0.3:
		return lerpf(3.0, 1.6, d / 0.3)
	return lerpf(0.85, 0.4, smoothstep(0.3, 1.05, d))


## swimming: he floats with his feet FLOAT under the surface; where the bed comes up (here or just ahead) his
## feet ride up over it, so he swims into the shallows and stands up there instead of sticking on the slope
func _float_vy(flat: Vector3) -> float:
	var fxn: Fx = main.get("fx")
	var p := global_position
	var wy: float = fxn.ground_y(p) + fxn.depth_at(p)
	var ahead := p + (flat.normalized() * 0.45 if flat.length() > 0.01 else Vector3.ZERO)
	var fl := FLOAT if moving_speed > 0.15 else FLOAT_TREAD
	var fy := maxf(maxf(fxn.ground_y(p), fxn.ground_y(ahead) + 0.03), wy - fl)
	return clampf((fy - p.y) * 5.0, -1.2, 1.5)


## a ring off each stroke, a small ring now and then while he treads water
func _swim(delta: float) -> void:
	var fxn: Fx = main.get("fx")
	var p := global_position
	var wy: float = fxn.ground_y(p) + fxn.depth_at(p)
	var fwd := Vector3(facing.x, 0, facing.y)
	if moving_speed > 0.1:
		_stroke += moving_speed * delta
		if _stroke >= STROKE:
			_stroke = 0.0
			fxn.ripple(Vector3(p.x, wy, p.z) + fwd * 0.55, 0.9)
			fxn.splash(Vector3(p.x, wy, p.z) + fwd * 0.45, 0.18)
	else:
		_tread -= delta
		if _tread <= 0.0:
			_tread = randf_range(1.3, 2.2)
			fxn.ripple(Vector3(p.x, wy, p.z) + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2)), 0.35)


## the ground under him picks his walk (wade, snow, mud, sand), and his clothes take on what he is in
func _wear(delta: float) -> void:
	var fxn: Fx = main.get("fx") if main else null
	if fxn == null or mode != "world":
		sprite.ground = &""
		sprite.sink = 0.0
		sprite.wear(delta, {"indoor": true, "temp": 20.0, "stance": stance, "speed": moving_speed})
		return
	var p := global_position
	var key: StringName = fxn.surface_at(p)
	var depth: float = fxn.depth_at(p)
	var g: StringName = &""
	if swimming:
		g = &"swim"
	elif depth > 0.3:
		g = &"wade"
	elif key in [&"snow", &"mud", &"sand"]:
		g = key
	sprite.ground = g
	sprite.sink = water_sink                 # the water hides what is under the surface (sprite + ghost)
	sprite.water_sink = water_sink           # ... and shows it faintly through the water
	sprite.wear(delta, {"water": water_sink + (0.35 if swimming else 0.0), "ground": &"paving" if key == &"hard" else key, "speed": moving_speed,
			"stance": stance, "rain": fxn.rain, "snow": fxn.snow, "wind": fxn.wind.length(), "temp": fxn.temp,
			"indoor": fxn.is_indoor(p), "age": fxn.age_speed, "ground_wet": fxn.wet})


func _show_frame() -> void:
	sprite.show_frame()


