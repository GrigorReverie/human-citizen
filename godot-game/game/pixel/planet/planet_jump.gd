class_name PlanetJump
extends CanvasLayer
## The jump of the testing menu (Grigor 12-31: "for me to be able to test different places and move around the globe ... a
## way for me to teleport to different spots on the map", "The teleport is just for testing purposes"). Not part of the
## game's world. main.jump_to(latitude, longitude) and main.jump_spots() are what a menu calls.
##
## Flying he keeps his height and comes out over the spot. On the ground his ship, the rover, the squad and he are set
## down on dry, open ground there. What is already near the spot stays where it stands.

const FADE := 0.3
const NEAR := 400.0             # m: nearer than this the ship, the rover and the squad are left as they are
const DRY_REACH := 9000.0       # m round the spot that are searched for ground to stand on

var main
var busy := false
var last := Vector2.ZERO        # where the last jump put him (tests)
var _dark: ColorRect


func _init(m) -> void:
	main = m
	name = "PlanetJump"
	layer = 90
	_dark = ColorRect.new()
	_dark.color = Color(0, 0, 0, 0)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_dark)


## the places a menu can offer: {name, group, ll (latitude, longitude), id}
func spots() -> Array:
	var out := []
	var pl: Planet = main.ground.planet
	if pl == null:
		return out
	for e in pl.cities():
		out.append({"id": e["id"], "name": e["name"], "group": "Large cities", "ll": e["at"]})
	var looks: Dictionary = PlanetRecipe.WORLDS[pl.id].get("looks", {})
	for l in PlanetRecipe.LANDS:
		var ll: Vector2 = looks[l["id"]] if looks.has(l["id"]) else pl.heart(l["id"])
		if ll.x != INF:
			out.append({"id": l["id"], "name": l["name"] if l["id"] != "coast" else "Seashore", "group": "Lands", "ll": ll})
	for w in pl.sights.wonders:
		var at: Vector2 = pl.here_of(w["at"], here()) + w.get("stand", Vector2.ZERO) * float(w["size"])
		out.append({"id": "wonder_" + w["id"], "name": w["name"], "group": "Great natural wonders", "ll": pl.lat_lon(at.x, at.y)})
	var c := here()
	var close: Array = pl.sights.near(c)
	close.sort_custom(func(a, b): return a["at"].distance_squared_to(c) < b["at"].distance_squared_to(c))
	for e in close.slice(0, 12):
		out.append({"id": "sight_" + e["id"], "name": e["name"], "group": "Natural sights near you", "ll": pl.lat_lon(e["at"].x, e["at"].y)})
	if main.play != null and main.play.world != null:
		var ps: Dictionary = main.play.world.PLACES
		for k in ps:
			var at: Vector2 = ps[k]["at"]
			out.append({"id": k, "name": ps[k]["name"], "group": "Halden and the valley" if Rect2(ValleyMap.X0, ValleyMap.Z0, ValleyMap.W, ValleyMap.D).has_point(at - pl.home_at()) else "Round the valley", "ll": pl.lat_lon(at.x, at.y)})
	return out


## "" = he is on his way, else why not
func to(ll: Vector2) -> String:
	var m = main
	var pl: Planet = m.ground.planet
	if pl == null:
		return "The planet is switched off here."
	if busy:
		return "Already jumping."
	if m.play != null and m.play.body != null and m.play.body.dead:
		return "Not while you're down."
	if m._landing or m.aloft.busy() or m.auto_busy() or m._ramp_move > 0.0 or m._hand != null:
		return "Wait till you're standing still."
	ll = Vector2(clampf(ll.x, -88.0, 88.0), wrapf(ll.y, -180.0, 180.0))
	var him := here()
	var at := pl.here_of(ll, him)
	if m.landed():
		var q = dry(at)
		if q == null:
			return "Open water there. Jump while flying, or pick a spot nearer the shore."
		at = q
	_go(at)
	return ""


func here() -> Vector2:
	var m = main
	if m.core != null:
		return m.core.pos
	var p: Vector3 = m.rover.position if m.rover != null and m.rover.aboard else m.captain.position
	return Vector2(p.x, p.z)


## the nearest dry and fairly level ground
func dry(at: Vector2):
	var g = main.ground
	var best = null
	var worst := INF
	var r := 0.0
	while r <= DRY_REACH:
		var n := maxi(1, mini(int(TAU * r / 30.0), 28))
		for i in n:
			var q := at + Vector2(r, 0).rotated(TAU * i / n + r)
			if g.kinds_at(q.x, q.y).g > 0.02 or g.lava_near(q.x, q.y, 20.0):
				continue
			if r < 1500.0 and g.planet != null and g.planet_w(q.x, q.y) >= 1.0 and _woods(g.planet, q) > (0.2 if r < 500.0 else 0.4):
				continue                   # (a glade rather than under the trees)
			var lo := INF
			var hi := -INF
			var wet := false
			for k in 8:
				var e := q + Vector2(26, 0).rotated(TAU * k / 8.0)
				var y: float = g.height_at(e.x, e.y)
				lo = minf(lo, y)
				hi = maxf(hi, y)
				wet = wet or g.kinds_at(e.x, e.y).g > 0.02 or g.lava_near(e.x, e.y, 6.0) or g.lava_near((e.x + q.x) * 0.5, (e.y + q.y) * 0.5, 8.0)
			if wet:
				continue
			if hi - lo < 1.6:
				return q
			if hi - lo + r * 0.004 < worst:
				worst = hi - lo + r * 0.004
				best = q
		if best != null and r > 900.0:
			break
		r += 24.0 if r < 240.0 else r * 0.14
	return best


## how far into the trees the ship would stand: the most of her middle, both ends and the side towards the camera
static func _woods(pl: Planet, q: Vector2) -> float:
	var k := pl.grove(q.x, q.y).x
	for o in [Vector2(16, 0), Vector2(-16, 0), Vector2(0, 16), Vector2(0, -16), Vector2(-20, 20), Vector2(-31, 31), Vector2(-14, 32), Vector2(-32, 14)]:
		k = maxf(k, pl.grove(q.x + o.x, q.y + o.y).x)
	return k


## are the pictures of what grows here in? (a browser fetches each land's the first time; a slow line is not waited for)
const WAIT_MS := 6000

func _grown() -> bool:
	var w = main.get("land")
	return w == null or w.growth == null or w.growth.late.is_empty()


func _go(at: Vector2) -> void:
	busy = true
	var tw := create_tween()
	tw.tween_property(_dark, "color:a", 1.0, FADE)
	await tw.finished
	_move(at)
	# the new ground is dressed behind the dark
	var t0 := Time.get_ticks_msec()
	var i0 := 0
	while i0 < 90 or not _grown() and Time.get_ticks_msec() - t0 < WAIT_MS:
		main.pieces.hurry()
		await get_tree().process_frame
		i0 += 1
		if i0 > 6 and main.dressed() and _grown():
			break
	_settle()
	main.rig.snap()
	for i in 4:
		await get_tree().process_frame
	tw = create_tween()
	tw.tween_property(_dark, "color:a", 0.0, FADE * 1.4)
	await tw.finished
	busy = false


var _bring := {}                # what comes along on this jump


func _move(at: Vector2) -> void:
	var m = main
	var pl: Planet = m.ground.planet
	var up := 0.0
	if m.core != null:
		up = m.core.y - m.ground.height_at(m.core.pos.x, m.core.pos.y)
	# the planet's numbers first: everything steps along, then he goes
	m.scatter.finish()
	var d := pl.jump(at)
	if d != Vector2.ZERO:
		m.numbers_shift(d)
		at += d
	last = at
	if m.core != null:
		if not m.aloft.on:
			m.pilot_off(false)
		m.core.dest = null
		m.core.pos = at
		m.core.y = m.ground.height_at(at.x, at.y) + up
		m.core.vel = Vector2.ZERO
		m.core.thr = 0.0
		m.core.hold_pos = null
		m.core.hold_y = NAN
		if m.ctl:
			m.ctl.alt_set = null
			m.ctl.clear_goto()
		if m.ship != null:                   # (on his feet inside her he notices nothing)
			m._fly_focus.position = Vector3(at.x, m.core.y, at.y)
			m.ship.position = Vector3(at.x, m.core.y, at.y)
			m.captain.position = Vector3(at.x, m.captain.position.y, at.y)
		_bring = {}
		_after()
		return
	var in_her: bool = m.aboard_parked or m.in_ship(m.captain.position) != "" and m.captain.visible
	if m.riding() != null:
		m.play.rides.leave_now()
	var drives: bool = m.rover != null and m.rover.aboard
	_bring = {"at": at, "in_her": in_her and not drives, "drives": drives,
		"ship": Vector2(m._ship_at.x, m._ship_at.z).distance_to(at) > NEAR,
		"rover": m.rover != null and (drives or Vector2(m.rover.position.x, m.rover.position.z).distance_to(at) > NEAR)}
	if not _bring["in_her"]:
		_him_to(at)
		_after()
	else:
		# he goes with her: she is moved now, and once more to open ground when the land is dressed
		_ship_to(at)
		_after()


func _after() -> void:
	var m = main
	m._foot_last = Vector3.INF
	m.fleet.shift(Vector3.ZERO)
	if m.play != null and m.play.world != null:
		m.play.world._place_cities()
	m.hf.mark_dirty()
	m.rig.snap()


## the land is there now, trees and rocks and all: everybody to open ground
func _settle() -> void:
	var m = main
	if _bring.is_empty():
		return
	var at: Vector2 = _bring["at"]
	if _bring["ship"]:
		var q = null
		var home := ValleyMap.PAD
		if m.ground.planet.origin == Vector2i.ZERO and at.distance_to(home) < 260.0:
			q = home if m.fleet.in_way(home) == "" else m.fleet.spot_beside(home)
		if q == null:
			var rv: bool = m.rover != null and m.rover.visible and not _bring["in_her"]
			if rv:
				m.rover.visible = false            # (she isn't kept off by the rover, that comes after her)
			q = m.play.land_near(at, 420.0)
			if rv:
				m.rover.visible = true
		if q == null:
			q = at
		_ship_to(q)
	var by: Vector3 = m._ship_at + m.sk.off_at
	var foot := Vector2(by.x, by.z)
	if not _bring["in_her"]:
		# at a named place he stands at the place itself, out in the land beside his ship
		# (in the wild one glade is as good as the next: there he stands by her wherever she found room)
		var wild: bool = m.ground.planet_w(at.x, at.y) >= 1.0 and not m.ground.planet.cities().any(func(e): return m.ground.planet.here_of(e["at"], at).distance_to(at) < 1500.0)
		var spot := foot if wild or at.distance_to(Vector2(m._ship_at.x, m._ship_at.z)) < 60.0 else at
		if _bring["drives"]:
			_rover_to(_free(spot + Vector2(-6, 6), 3.2))
		else:
			_him_to(spot)
			m._unstick()
	if _bring["rover"] and not _bring["drives"]:
		_rover_to(_free(foot + Vector2(-7, 8), 3.2))
	_squad()
	_bring = {}
	_after()


func _him_to(at: Vector2) -> void:
	var m = main
	var c = m.captain
	c.position = Vector3(at.x, m.ground.height_at(at.x, at.y), at.y)
	if m.sk.decks != null:
		m.sk.decks.level = ""
	if m.play != null and m.play.body != null:
		m.play.body.resting = false
	if m.ctl:
		m.ctl.clear_goto()


## his ship, with whoever and whatever is in her
func _ship_to(at: Vector2) -> void:
	var m = main
	var was: Vector3 = m._ship_at
	var to := Vector3(at.x, m.ground.height_at(at.x, at.y), at.y)
	var d := to - was
	var riders := []
	var lv: String = m.sk.decks.level if m.sk.decks != null else ""
	if _bring.get("in_her", false):
		riders.append(m.captain)
	var cr = m.play.crew if m.play != null else null
	if cr != null:
		for n in cr.home:
			riders.append(cr.home[n]["node"])
		for n in cr.members():
			if m.in_ship(cr.node_of(n).global_position) != "" and not (cr.members()[n]["state"] in ["in"]):
				riders.append(cr.node_of(n))
	if m.rover != null and not m.rover.aboard and m.rover_zone() == "hold":
		riders.append(m.rover)
		_bring["rover"] = false
	m._ship_at = to
	m._set_parked_picture_at(to)
	for n in riders:
		n.position += d
	if m._seat != null and is_instance_valid(m._seat):
		m._seat.position += d
	if m.sk.decks != null:
		m.sk.decks.level = lv


func _rover_to(at: Vector2) -> void:
	var m = main
	m.rover.position = Vector3(at.x, m.ground.height_at(at.x, at.y), at.y)
	if "speed" in m.rover:
		m.rover.speed = 0.0
	if m.rover.aboard:
		m.captain.position = m.rover.position


## open ground for something this wide, nearest to a spot
func _free(at: Vector2, r: float) -> Vector2:
	var m = main
	for k in 60:
		var q := at + Vector2(sqrt(float(k)) * 2.2, 0).rotated(k * 2.4)
		var ok: bool = m.ground.kinds_at(q.x, q.y).g < 0.05 and not m.ground.lava_near(q.x, q.y, r + 1.0)
		for i in 9:
			var e := q + (Vector2(r, 0).rotated(TAU * i / 8.0) if i < 8 else Vector2.ZERO)
			if not ok:
				break
			var p := Vector3(e.x, m.ground.height_at(e.x, e.y), e.y)
			ok = m.in_ship(p) == "" and not m._solid_still(p)
		if ok:
			return q
	return at


func _squad() -> void:
	var m = main
	var cr = m.play.crew if m.play != null else null
	if cr == null:
		return
	var c := here()
	var k := 0
	for n in cr.members():
		var e: Dictionary = cr.members()[n]
		var nd: Node3D = cr.node_of(n)
		if e["state"] in ["in"] or cr.flown.has(n) or Vector2(nd.global_position.x, nd.global_position.z).distance_to(c) < NEAR:
			continue
		var q := _free(c + Vector2(2.4, 0).rotated(0.9 + k * 0.7), 0.5)
		k += 1
		nd.global_position = Vector3(q.x, m.ground.height_at(q.x, q.y), q.y)
		cr.order(n, "follow")
	cr._cap_prev = Vector3.INF
