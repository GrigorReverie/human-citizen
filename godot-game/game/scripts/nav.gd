extends RefCounted
class_name PadNav
## Where people can walk. Two spaces joined at the foot of the stern ramp:
##   "world": the pad and apron, a 1 m grid (props and the parked ship's footprint are solid)
##   "ship":  the Brask's decks, ship-local (interior.gd)
## route() returns a list of {m: space, p: Vector2} steps; a change of space happens at the ramp foot.
## Round 3 (tap to move): the world part now uses the captain's own pathfinder (WalkRoute), so crew and pad
## people go round Halden's rocks, trees, the cliff and the T-20 like he does, anywhere on the map. The old
## 1 m grid stays for the props and the parked-ship footprint (nearest_free, is_free), and its props + the
## ramp are forced solid for them (people cross the ramp in ship space).

const PEOPLE_EXPAND := 1500     # cells one person's search may look at (pad routes need ~50-300)
const FRAME_USEC := 4000        # once people's searches have used this much of a frame, the rest get short ones
const SHORT_EXPAND := 300

const HALF := 72
var main: Node3D
var grid: AStarGrid2D
var _static := {}               # Vector2i -> true (props)
var _ship_cells := {}
var ship_in := false
var walk: WalkRoute             # people's way across open ground (world space)
var _ramp := {}
var _frame := -1
var _spent := 0


func _init() -> void:
	grid = AStarGrid2D.new()
	grid.region = Rect2i(-HALF, -HALF, HALF * 2, HALF * 2)
	grid.cell_size = Vector2(1, 1)
	grid.offset = Vector2(0.5, 0.5)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	walk = WalkRoute.new()


func block_rect(r: Rect2) -> void:
	for z in range(int(floor(r.position.y)), int(ceil(r.end.y))):
		for x in range(int(floor(r.position.x)), int(ceil(r.end.x))):
			var c := Vector2i(x, z)
			if grid.is_in_boundsv(c):
				_static[c] = true
				grid.set_point_solid(c, true)
			if walk:
				walk.forced[c] = true


func cell(p: Vector2) -> Vector2i:
	return Vector2i(p.floor()).clamp(Vector2i(-HALF, -HALF), Vector2i(HALF - 1, HALF - 1))


func is_free(p: Vector2) -> bool:
	return not grid.is_point_solid(cell(p))


func nearest_free(p: Vector2) -> Vector2i:
	var c := cell(p)
	if not grid.is_point_solid(c):
		return c
	for r in range(1, 30):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dz) != r:
					continue
				var q := c + Vector2i(dx, dz)
				if grid.is_in_boundsv(q) and not grid.is_point_solid(q):
					return q
	return c


## The parked ship: every cell where something of it hangs below head height is solid. Call from
## _physics_process once the ship has stopped moving (kneeling done).
func add_ship(space: PhysicsDirectSpaceState3D) -> void:
	remove_ship()
	var ship: Node3D = main.ship
	var c0 := cell(Vector2(ship.global_position.x, ship.global_position.z))
	var q := PhysicsRayQueryParameters3D.new()
	q.hit_back_faces = true
	q.hit_from_inside = true
	for dz in range(-34, 35):
		for dx in range(-40, 41):
			var c := c0 + Vector2i(dx, dz)
			if not grid.is_in_boundsv(c) or _static.has(c):
				continue
			var hit := false
			for o in [Vector2(0.5, 0.5), Vector2(0.15, 0.15), Vector2(0.85, 0.85), Vector2(0.15, 0.85), Vector2(0.85, 0.15)]:
				q.from = Vector3(c.x + o.x, 2.0, c.y + o.y)
				q.to = Vector3(c.x + o.x, 0.06, c.y + o.y)
				if not space.intersect_ray(q).is_empty():
					hit = true
					break
			if hit:
				_ship_cells[c] = true
				grid.set_point_solid(c, true)
	# the ramp itself is not ground: people cross it in ship space
	var inter: Interior = main.interior
	for x in range(0, 16):
		for z in range(-10, 11):
			var w: Vector3 = ship.global_transform * Vector3(Interior.FOOT_X + 0.5 + x * 0.5, 0, z * 0.5)
			var c := cell(Vector2(w.x, w.z))
			if not _static.has(c):
				_ship_cells[c] = true
				grid.set_point_solid(c, true)
				_ramp[c] = true
				walk.forced[c] = true
	walk.clear()                # the ship is solid now where she stands
	_clear_captain()
	ship_in = true


func remove_ship() -> void:
	for c in _ship_cells:
		grid.set_point_solid(c, false)
	_ship_cells.clear()
	for c in _ramp:
		if not _static.has(c):
			walk.forced.erase(c)
	_ramp.clear()
	walk.clear()
	_clear_captain()
	ship_in = false


func _clear_captain() -> void:
	var cap = main.get("captain")
	if cap != null and cap.get("walker") != null:
		cap.walker.clear()


func foot_world() -> Vector2:
	var w: Vector3 = main.ship.global_transform * Vector3(Interior.FOOT_X - 1.2, 0, 0)
	return Vector2(w.x, w.z)


func foot_ship() -> Vector2:
	return Vector2(Interior.FOOT_X + 0.15, 0.0)


func world_path(a: Vector2, b: Vector2) -> Array:
	var space := (main.get_world_3d() as World3D).direct_space_state
	if walk.space != space or not walk.height_fn.is_valid():
		walk.space = space
		walk.height_fn = main.ground_height
		walk.max_depth = 0.6        # people wade a shallow edge at most; they don't swim (yet)
		if main.get("captain") != null:
			walk.exclude = [main.captain.get_rid()]
	var fxn = main.get("fx")
	walk.depth_fn = fxn.depth_at if fxn else Callable()
	# a frame's worth of people's searches is capped: the rest walk a short way and try again later
	var f := Engine.get_process_frames()
	if f != _frame:
		_frame = f
		_spent = 0
	var t0 := Time.get_ticks_usec()
	var pts := walk.find(a, b, true, false, PEOPLE_EXPAND if _spent < FRAME_USEC else SHORT_EXPAND)
	_spent += Time.get_ticks_usec() - t0
	var out := []
	for q in pts:
		out.append({"m": "world", "p": q})
	return out


func ship_path(a: Vector2, b: Vector2) -> Array:
	var out := []
	var pts: PackedVector2Array = main.interior.path(a, b)
	for i in pts.size():
		if i > 0:
			out.append({"m": "ship", "p": pts[i]})
	return out


func route(from_m: String, a: Vector2, to_m: String, b: Vector2) -> Array:
	if from_m == to_m:
		return world_path(a, b) if from_m == "world" else ship_path(a, b)
	if not main.flight.parked_ready():
		return []
	if from_m == "world":
		var r := world_path(a, foot_world())
		r.append({"m": "ship", "p": foot_ship()})
		r.append_array(ship_path(foot_ship(), b))
		return r
	var r2 := ship_path(a, foot_ship())
	r2.append({"m": "world", "p": foot_world()})
	r2.append_array(world_path(foot_world(), b))
	return r2
