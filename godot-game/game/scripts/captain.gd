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
const STANCE_SPEED := [1.0, 0.72, 0.40]      # kneel + crawl walking speed +60% (Grigor 2026-12-15)
## water, deep ground, weather, engine blast and clothes: the shared mechanics library (mechanics/README.md), the
## same rules as the effects walker and the NPCs. The water numbers (swim from 1.3 m, float 1.22 m under, 0.6 m/s
## ...) live in mechanics/water/water_mover.gd.
const SWIM_IN := WaterMover.SWIM_IN
const SWIM_OUT := WaterMover.SWIM_OUT
const FLOAT := WaterMover.FLOAT
const FLOAT_TREAD := WaterMover.FLOAT_TREAD
const SWIM_TOP := WaterMover.SWIM_TOP
const STROKE := WaterMover.STROKE

var main: Node3D
var camera_rig: Node3D
var touch: Node
var mode := "world"             # world | ship | seat | cave (on a generated cave's walk map, places/cave)
var cave: CavePlace            # the cave he is in (mode "cave")
var lp := Vector2.ZERO          # ship-local x, z while aboard
var facing := Vector2(1, 0)     # ground direction he looks (world x, z)
var stance := 0                 # 0 stand, 1 kneel, 2 crawl
# --- stance (Halden thread): sprite + cover logic for kneel and crawl go here
var crumbs := []                # trail for followers: {m: mode, p: Vector2}
var moving_speed := 0.0
var state := BodyState.new()    # what the world is doing to him (mechanics library)
var sky := {}                   # the place's sky events for the weather moves: {"dust": 0..1, "hail": bool}
var swimming := false
var water_depth := 0.0          # metres of water over the bed where he is (0 = dry)
var water_sink := 0.0           # metres of him under the surface (wading: the depth; swimming: about 1.3)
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


## streamed ground that has no collision yet (its fine chunk is still being built): stand on the ground height by hand, never fall
## through the map (Grigor 12-18, after stepping out of the T-20 far from the start)
func _hold_on_ground() -> void:
	var pl = main.get("place")
	if pl == null or not pl.has_method("solid_at") or swimming:
		return
	var p := global_position
	if pl.solid_at(p.x, p.z):
		return
	var g: float = main.ground_height(p.x, p.z)
	if p.y < g + 0.02:
		global_position.y = g + 0.02
		velocity.y = maxf(velocity.y, 0.0)


func place_ship(p: Vector2) -> void:
	mode = "ship"
	lp = p


## onto a cave's walk map (CavePlace.check_enter / start_inside put him there first)
func enter_cave(c: CavePlace) -> void:
	cave = c
	mode = "cave"
	velocity = Vector3.ZERO
	global_position = c.world_of_captain()
	stance = 0


## back out onto the open ground at the rock face
func leave_cave() -> void:
	var w: Vector3 = cave.world_of_captain()
	mode = "world"
	cave.inside = false
	cave = null
	place_world(Vector3(w.x, main.ground_height(w.x, w.z) + 0.05, w.z))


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
	_water_state(delta)
	var sg := state.slope
	if mode == "world" and sprite:
		# steep ground (mechanics/slope_grip.gd): slips he catches, falls into a slide, getting up when it stops
		if sg.event != &"":
			sprite.slope_event(sg.event)
		if sg.done:
			sprite.slope_get_up(sg.kind)
		sprite.slope = sg.way
	if stance != 0:
		running = false
	var pk: float = main.systems.speed_factor() if main.get("systems") else 1.0
	var target: float = (RUN if running else WALK) * amount * STANCE_SPEED[stance] * pk
	if sprite:
		target = minf(target, sprite.top_speed(RUN if running else WALK, stance) * amount)   # deep ground, limp, fainted ...
	if mode == "world":
		target = minf(target, state.top_speed(RUN if running else WALK) * amount)            # water, snow, mud
	_speed = move_toward(_speed, target, 12.0 * delta)
	var flat := move.normalized() * _speed if amount > 0.01 else Vector3.ZERO
	var interior: Interior = main.interior
	var flight: Flight = main.flight
	_shape.disabled = mode != "world"
	if mode == "cave":
		_cave_step(delta, dir2, move, amount)
		return
	if mode == "world" and main.get("cave") and main.cave.check_enter(self):
		enter_cave(main.cave)
		return
	if mode == "world":
		var drift := state.water.drift()        # a current carries him swimming, pushes him wading
		velocity.x = flat.x + drift.x
		velocity.z = flat.z + drift.z
		if sg.holding():
			var sv := sg.velocity()               # sliding down the fall line, or the step lost in a slip
			velocity.x = sv.x + flat.x
			velocity.z = sv.z + flat.z
			velocity.y = sv.y if is_on_floor() else velocity.y - GRAVITY * delta
		elif swimming:
			velocity.y = state.water.float_vy(main.fx, global_position, flat, moving_speed > 0.15)
		elif not is_on_floor():
			velocity.y -= GRAVITY * delta
		else:
			velocity.y = minf(velocity.y, 0.0)
		move_and_slide()
		_hold_on_ground()
		moving_speed = Vector2(velocity.x, velocity.z).length()
		if swimming:
			state.water.strokes(main.fx, global_position, facing, _speed, delta)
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
	if mode == "world" and sg.sliding and sg.down != Vector2.ZERO:
		facing = sg.slide_facing()               # the belly slide looks up the slope, the back slide down it
	if mode == "world" and touch and touch.look_active():
		# Action mode: the right stick turns him wherever he walks (the gun's cone and his view follow)
		var lk := Vector3(touch.stick_r.x, 0, touch.stick_r.y).rotated(Vector3.UP, yaw)
		facing = Vector2(lk.x, lk.z).normalized()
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


## on a cave map: the shared Traverse mechanics move him (posture from the roof and walls, climb, hop, drop, jump,
## ladders, ropes); the sprite plays the matching move
func _cave_step(delta: float, dir2: Vector2, move: Vector3, amount: float) -> void:
	var t: Traverse = cave.trav
	var wish := cave.dir_to_cave(Vector2(move.x, move.z)) * amount if amount > 0.01 else Vector2.ZERO
	# cave water: the shared WaterMover (state.water) says wading or swimming and how fast; the walk map already
	# floats a swimmer at the shared 1.22 m under the surface
	t.wet = 2 if swimming else (1 if water_depth > WaterMover.WADE else 0)
	t.top = state.water.top_speed() if water_depth > 0.0 else 99.0
	t.step(delta, wish, -dir2.y if absf(dir2.y) > 0.2 else 0.0)
	if swimming and main.get("fx"):
		state.water.strokes(main.fx, global_position, facing, t.v if t.moved else 0.0, delta)
	if t.say != "" and main.get("ui") and main.ui.has_method("toast"):
		main.ui.toast(t.say)
	t.say = ""
	global_position = cave.world_of_captain()
	velocity = Vector3.ZERO
	facing = cave.dir_to_world(Vector2(cos(t.face_s), sin(t.face_s)))
	moving_speed = t.v if (t.moved or t.mode != "walk") else 0.0
	if cave.check_leave():
		leave_cave()
		return
	_crumb()
	_animate_cave(delta)


func _animate_cave(delta: float) -> void:
	var t: Traverse = cave.trav
	sprite.facing = facing
	sprite.camera = camera_rig.camera if camera_rig else null
	sprite.shown = true
	sprite.indoor = true
	sprite.torch = true
	sprite.ground = &""
	sprite.sink = 0.0
	sprite.water_sink = 0.0
	sprite.position.y = 0.0
	if t.mode == "walk" and (swimming or water_depth > WaterMover.WADE):
		# in a cave pool or a flooded passage: the shared water moves (wade, swim, tread), the water hides what is
		# under its surface and shows it faintly through, the clothes soak (BodyState, as at the Halden pond)
		var fxn: Fx = main.get("fx")
		sprite.ground = state.ground
		sprite.sink = water_sink
		sprite.water_sink = water_sink
		sprite.position.y = -state.water.look_drop
		sprite.cave_move = ""
		var ctx := state.wear_ctx(fxn, moving_speed, 0)
		ctx.merge({"indoor": true, "temp": 12.0, "rain": 0.0, "snow": 0.0, "wind": 0.0, "ground_wet": 0.0}, true)
		sprite.wear(delta, ctx)
		sprite.drive(delta, moving_speed, 0)
		return
	sprite.wear(delta, {"indoor": true, "temp": 14.0, "ground": &"dust", "stance": 2 if t.posture == "crawl" else 0, "speed": moving_speed,
		"water": state.water.coat_water() if water_depth > 0.0 else 0.0})
	var st := 0
	if t.mode == "walk":
		st = {"stand": 0, "stoop": 1, "crawl": 2, "squeeze": 1}[t.posture]
	sprite.cave_move = t.mode + ":" + (t.act.get("kind", "") if t.mode == "act" else (t.lad["f"]["type"] if t.mode == "ladder" else t.posture))
	if t.mode == "act" and t.act.has("mv"):
		sprite.cave_move += ":" + str(t.act["mv"]) + ("<" if t.act.get("back", false) else "")
	sprite.cave_t = t.act.get("t", 0.0) if t.mode == "act" else (t.lad.get("t", 0.0) if t.mode == "ladder" else 0.0)
	if t.mode == "ladder":
		sprite.cave_h = float(t.lad["f"].get("h", 4.0))
	sprite.drive(delta, moving_speed, st)


func _crumb() -> void:
	var m := "world" if mode in ["world", "cave"] else "ship"
	var p := pos2()
	if crumbs.is_empty() or crumbs[-1]["m"] != m or crumbs[-1]["p"].distance_to(p) > 0.5:
		crumbs.append({"m": m, "p": p})


func _animate(delta: float) -> void:
	sprite.facing = facing
	sprite.camera = camera_rig.camera if camera_rig else null
	var hidden_aboard: bool = main != null and main.get("flight") != null and mode != "world" and lp.x > -22.0 and main.flight.inside < 0.999
	sprite.shown = not (hidden_aboard and (main.flight.airborne() or main.flight.phase == "prep" or main.flight.inside > 0.0))
	sprite.indoor = mode != "world" and lp.x > -22.0
	sprite.torch = false
	sprite.cave_move = ""
	_wear(delta)
	sprite.drive(delta, moving_speed if mode != "seat" else 0.0, stance)


## the world on him (shared BodyState): water depth, swimming, current, deep ground, weather, blast; no kneeling or
## crawling in more than shin-deep water
func _water_state(delta: float) -> void:
	var fxn: Fx = main.get("fx") if main else null
	if fxn == null or not (mode == "world" or (mode == "cave" and cave and cave.has_water())):
		state.water.depth = 0.0
		state.water.swimming = false
		water_depth = 0.0
		water_sink = 0.0
		swimming = false
		return
	state.update(delta, fxn, global_position, facing, _speed, stance, sky)
	water_depth = state.water.depth
	swimming = state.water.swimming
	water_sink = state.water.update_sink(fxn, global_position)
	stance = state.stance_ok(stance)


## the ground under him picks his walk (wade, swim, snow, mud, ice, sand), the weather and the engine blast his
## stance, and his clothes take on what he is in: all from the shared BodyState
func _wear(delta: float) -> void:
	var fxn: Fx = main.get("fx") if main else null
	if fxn == null or mode != "world":
		sprite.ground = &""
		sprite.sink = 0.0
		sprite.position.y = 0.0
		sprite.wear(delta, {"indoor": true, "temp": 20.0, "stance": stance, "speed": moving_speed})
		return
	sprite.ground = state.ground
	sprite.weather = state.weather
	if state.flinched:
		sprite.flinch()                          # the engine blast arrives: a duck, then he braces into it
	# deep snow and mud: he stands down in it (the body keeps to the ground mesh, the picture goes down), and only
	# what lies between him and the camera hides him; water hides what is under its surface
	var down := state.sink if water_depth <= 0.0 else state.water.look_drop
	sprite.position.y = -down
	sprite.sink = water_sink if water_depth > 0.0 else down
	sprite.push = 0.7
	if down > 0.0 and fxn.snow_depth(global_position) > 0.02:
		var cam_back: Vector3 = camera_rig.camera.global_basis.z if camera_rig and camera_rig.camera else Vector3(0, 0.57, 0.82)
		sprite.sink = BodyState.snow_hide(fxn, global_position - Vector3(0, down, 0), cam_back)
		sprite.push = 0.7 + down * 1.8
	sprite.water_sink = water_sink           # ... the water shows it faintly through
	sprite.wear(delta, state.wear_ctx(fxn, moving_speed, stance))


func _show_frame() -> void:
	sprite.show_frame()


