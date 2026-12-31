class_name ShipKind
extends RefCounted
## Which ship he flies, and every number the valley, the crew and the gameplay need about her (Grigor 12-29: "Let's put
## the brisk aside for now. I have a small ship ... the mule"). main.sk holds the one in use: the Mule by default, link
## ship=brask = the Brask with the numbers she always had. A new ship = one more function here and her pictures.
## All spots are ship-local: x east (she always lands nose east), y up from the ground under her, z south.

var id := "mule"
var title := "Mule"
var look := ""                       # what he thinks when he looks at her
# --- pictures
var pic := "mule_landed"             # parked, ramp down
var pic_atlas := "mule_parked"
var decks: ShipDecks = null          # a ship with storeys and rooms to walk: her floor maps, lift, doors, ladders
var seat_dy := 0.0                   # the pilot's floor over floor_y
var ramp_layers := 0                 # her parked picture is a body with this many ramp poses ...
var pod_layers := 0                  # ... and this many pod poses laid on it
var ramp_pics: Array = []            # ramp shut from this share on: [k, picture]
var pod_pics: Array = []             # pods down from this share on (only with the ramp shut)
var fly := ""
var lean := ""
var fly_dy := 0.0                    # the flying picture's origin against her gear's ground contact
# --- size
var half := Rect2(-11, -7.2, 19.5, 14.4)   # what must be clear to land (x, z)
var step := 2.5                      # how finely the ground under her is looked at
var rock_h := 1.0                    # rocks over this height, or this radius, stop her
var rock_r := 1.5
var rise := 1.8                      # most the ground may differ under her
var mid := 2.0                       # height of her middle (rings, bubbles)
var tap_r := 48.0
var near := 18.0                     # m from her middle: FLY is offered
var view := 74.0                     # flight view at take-off, m of screen height
var speed_view := 1.7                # how much more she sees with speed
var plan := Vector2(9.0, 6.6)        # the plan map's box round her (half length, half width)
var shadow_pad := 9.0                # room for the blur round her shadow outline
var shadow_r := 16.0                 # her shadow never falls on her own picture within this
var shadow_mid := 2.6
var shadow_top := 10.0
var lamp_at := Vector3(5.2, 1.3, 0.9)      # landing lights (z mirrored)
# --- the way in
var floor_y := 1.4
var ramp_x := Vector2(-10.2, -7.0)   # foot .. hinge
var ramp_lap := 0.0                  # the hold's floor starts this much before the hinge
var ramp_z := Vector2(-1.5, 1.5)
var ramp_side := 0.22                # the raised edge you can't step over
var hold := Rect2(-7.0, -1.68, 5.38, 3.36)
var rooms: Array = []                # further rooms you can walk (Rect2)
var blocks: Array = []               # furniture and walls inside (Rect2)
var foot := Vector3(-11.3, 0, 0)     # where you step on and off the ramp
var ramp_top := Vector3(-6.6, 0, 0)
var ramp_s := 2.2                    # seconds up the ramp
var way: Array = []                  # from the ramp's top to the pilot's seat
var seat = null                      # Vector3 (y over her floor): he sits there in sight; null = he is hidden aboard
var rover_fits := false
## her systems (V3ShipSys, Grigor 12-29): {id, name, tag (short, under its mark), icon, pos (x, height over her floor or, out:
## true, over the ground, z), stand (where he works), where, spare, tool (ToolJobs), does}. Empty = she is cared for at the ramp.
var systems: Array = []
var spots: Array = []                # what else he can use in her: seat, bunk, galley, locker
var store := Vector3(-11.0, 1.0, 0)  # the ramp-foot spot jobs, stores and passengers use
var round := Vector3(12.0, 14.0, 9.5)     # walking round her: tail x, tail corner x, side z
## where each of the crew has their place aboard, by role: [storey, x, z, the way they face, how, in words], the first one is
## where they mostly are. how = stand / work / rest / talk or sit:<seat height> (play/ship_posts.gd; ships with rooms only)
var posts := {}
var crew_at: Array = []              # where the squad waits in the hold
var crew_foot := Vector3(-11.6, 0, 0)
# --- her room, seen when he is inside
var cut := ""
var cut_shut := ""
var room := Rect2()                  # her cutaway's walls
var enter := Rect2()                 # stepping in here opens it up
var room_zoom := 0.6
var lamps: Array = []
# --- what used to be asked as "is she the Brask?": a ship answers for herself (12-31, so a new one needs no new code)
var big := false                     # the crew stand in her hold unseen and walk in side by side; a small one files aboard, seat by seat, in sight
var pack := ""                       # her pictures come in this pack of their own ("" = they are in the game)
var handling := "light"              # which FlightCore profile she starts from
var hover_top := 55.0                # m/s in hover (light ones)
var top_acc := 8.5                   # how hard she pulls towards top speed, m/s2
var top_turn := 0.5                  # how fast she turns there, rad/s
var nimble := true                   # answers the stick at once
var pics_line_up := true             # her parked and flying pictures match, so one can stand whole under the other
var lands_open := true               # her ramp is down when she is set down without the landing steps
var off_at := Vector3(-11.3, 0, 0)   # where he steps off after leaving his seat
var ramp_top_y := 0.0                # height added to the ramp's top and middle when he is walked up it
var ramp_mid_y := 0.0
var round_tail := 9.5                # walking round her: how far out behind the tail
var crew_gap := 0.2                  # m between two of the crew on the ramp
var crew_out := -1.0                 # where they come down, from the ramp's foot
var crew_near := 14.0                # this near the ramp they are "at the ship"
var ring_r := 15.0                   # the flight ring, and the point it turns round
var pivot := Vector3(0, 3.6, 0)
# --- lights
var nav_r := 3.0                     # reach of one navigation light
var nav: Array = []                  # [spot, red (true) or green]
var ramp_glow := Vector3(-6.8, 1.6, 0)
var glow_r := 6.0


static func by_id(n: String) -> ShipKind:
	return brask() if n == "brask" else mule()


static func mule() -> ShipKind:
	var s := ShipKind.new()
	s.look = "Seventeen metres of borrowed Aurel. She'll fly rings round anything on this pad."
	s.ramp_pics = [[0.15, "mule_ramp1"], [0.5, "mule_ramp2"], [0.85, "mule_shut"]]
	s.pod_pics = [[0.2, "mule_pods1"], [0.7, "mule_pods2"]]
	s.fly = "res://pixel/ships/mule_fly.json"
	s.lean = "res://pixel/ships/mule_lean.json"
	s.rooms = [Rect2(-1.62, -1.68, 3.34, 3.36), Rect2(1.72, -1.2, 1.6, 2.4), Rect2(3.32, -0.95, 1.1, 1.9)]
	s.way = [Vector3(-1.7, 0, 0), Vector3(1.55, 0, 0), Vector3(1.95, 0, -0.6), Vector3(3.3, 0, -0.68)]
	s.seat = Vector3(3.82, 0.30, 0)
	s.crew_at = [Vector3(-6.2, 0, -0.95), Vector3(-5.25, 0, -0.95), Vector3(-4.3, 0, -0.95), Vector3(-3.35, 0, -0.95), Vector3(-3.2, 0, 0.55), Vector3(0.0, 0, 0.35), Vector3(-2.4, 0, -0.2)]
	var ins: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/ships/mule_pieces.json"))["inside"]
	for b in ins["blocks"]:           # local y north there
		s.blocks.append(Rect2(b[0], -float(b[3]), float(b[2]) - float(b[0]), float(b[3]) - float(b[1])).grow(0.08))
	for x in [-1.62, 1.72]:           # the two door frames
		s.blocks.append(Rect2(x - 0.12, -2.2, 0.24, 1.65))
		s.blocks.append(Rect2(x - 0.12, 0.55, 0.24, 1.65))
	s.lamps = ins["lamps"]
	# where blender/pixel_ships/mule.py machines() put them
	s.systems = [
		{"id": "airlock", "name": "Ramp motor", "tag": "RAMP", "icon": "ramp", "pos": Vector3(-6.74, 1.2, -1.5), "stand": Vector3(-6.62, 0, -0.95),
			"where": "in the hold, beside the ramp", "spare": "fuse", "tool": "fuse", "does": "It raises and lowers the ramp. Worn, the ramp crawls."},
		{"id": "cooler", "name": "Cooler", "tag": "COOLER", "icon": "fan", "pos": Vector3(-5.45, 1.75, -1.35), "stand": Vector3(-5.45, 0, -0.95),
			"where": "in the hold, on the wall over the first seats", "spare": "coolant", "tool": "bolt", "does": "It keeps the engines from running hot. Worn, she loses speed on a long run."},
		{"id": "engines", "name": "Pod drives", "tag": "PODS", "icon": "pod", "pos": Vector3(-3.62, 1.72, -1.35), "stand": Vector3(-3.6, 0, -0.95),
			"where": "in the hold, on the wall over the last seats", "spare": "coil", "tool": "bolt", "does": "They swing and drive the engine pods. Worn, she is slower and heavier."},
		{"id": "tank", "name": "Fuel tank", "tag": "FUEL", "icon": "fuel", "pos": Vector3(-4.75, 0.35, -0.25), "stand": Vector3(-4.2, 0, 0.0),
			"where": "in the hold, the round hatch in the floor", "spare": "clamp", "tool": "seal", "does": "A bad seal leaks and costs you range."},
		{"id": "battery", "name": "Batteries", "tag": "BATTERY", "icon": "battery", "pos": Vector3(-3.8, 0.95, 1.40), "stand": Vector3(-3.8, 0, 0.75),
			"where": "in the hold, beside the crates", "spare": "battery", "tool": "bolt", "does": "They carry her if the power plant trips. Worn, only for moments."},
		{"id": "coils", "name": "Power plant", "tag": "POWER", "icon": "bolt", "pos": Vector3(-2.35, 1.15, 1.40), "stand": Vector3(-2.35, 0, 0.85),
			"where": "in the hold, by the cabin door", "spare": "coil", "tool": "fuse", "does": "It feeds everything aboard. Worn, the lights flicker and it can trip."},
		{"id": "filter", "name": "Life support", "tag": "AIR", "icon": "oxygen", "pos": Vector3(1.30, 1.45, -1.25), "stand": Vector3(1.25, 0, -0.8),
			"where": "in the cabin, past the bunk", "spare": "filter", "tool": "bolt", "does": "It keeps the air fresh. Worn, it goes stale."},
		{"id": "computer", "name": "Flight computer", "tag": "COMPUTER", "icon": "chip", "pos": Vector3(3.05, 1.05, -1.15), "stand": Vector3(2.85, 0, -0.68),
			"where": "in the cockpit, on the side shelf", "spare": "fuse", "tool": "fuse", "does": "It draws your path ahead and lets the crew fly her. Worn, the path blinks out."},
		{"id": "gear", "name": "Landing legs", "tag": "LEGS", "icon": "legs", "out": true, "pos": Vector3(5.0, 1.0, 0.4), "stand": Vector3(4.9, 0, 1.75),
			"where": "outside, under her nose", "spare": "clamp", "tool": "bolt", "does": "They take the landing. Worn, a hard one hurts the hull more."},
		{"id": "hull", "name": "Hull", "tag": "HULL", "icon": "plate", "out": true, "pos": Vector3(0.4, 3.3, 1.7), "stand": Vector3(0.9, 0, 2.7),
			"where": "outside, on her side ahead of the wing", "spare": "patch", "tool": "seal", "does": "Dents and cracks let the air out."},
	]
	s.spots = [
		{"id": "locker", "name": "Lockers", "tag": "LOCKER", "icon": "cargo", "pos": Vector3(-2.24, 1.45, -1.15), "stand": Vector3(-2.3, 0, -0.75), "where": "in the hold, by the cabin door"},
		{"id": "bunk", "name": "Bunk", "tag": "BUNK", "icon": "rest", "pos": Vector3(-0.25, 0.95, -1.3), "stand": Vector3(-0.25, 0, -0.6), "where": "in the cabin"},
		{"id": "galley", "name": "Galley", "tag": "GALLEY", "icon": "eat", "pos": Vector3(-0.45, 1.25, 1.40), "stand": Vector3(-0.45, 0, 0.8), "where": "in the cabin"},
		{"id": "seat", "name": "Pilot's seat", "tag": "FLY", "icon": "fly", "pos": Vector3(3.85, 1.5, 0), "stand": Vector3(3.3, 0, -0.68), "where": "in the cockpit"},
	]
	s.cut = "mule_landed_cut"
	s.cut_shut = "mule_shut_cut"
	s.room_zoom = 0.43                 # one of her rooms across the phone: its marks and their names have air round them
	s.room = Rect2(-7.3, -2.2, 13.4, 4.4)
	s.enter = Rect2(-8.6, -1.7, 14.0, 3.4)
	s.nav = [[Vector3(-3.15, 2.1, -5.45), true], [Vector3(-3.15, 2.1, 5.45), false], [Vector3(-8.4, 6.4, 1.6), true]]
	return s


## redrawn 12-31 from her full model (blender/pixel_ships/brask.py) with two storeys to walk (brask_decks.py)
static func brask() -> ShipKind:
	var s := ShipKind.new()
	s.id = "brask"
	s.big = true
	s.pack = "ship_brask"
	s.handling = "brask"
	s.top_acc = 5.6
	s.top_turn = 0.34
	s.nimble = false
	s.lands_open = false
	s.title = "Brask"
	s.look = "Fifty-eight metres of tired Brask. She'll fly."
	s.pic = "brask_landed"
	s.pic_atlas = "brask_landed"
	s.ramp_layers = 9
	s.pod_layers = 4
	s.fly = "res://pixel/ships/brask_fly.json"
	s.lean = "res://pixel/ships/brask_lean.json"
	# --- size
	s.half = Rect2(-30, -19, 60, 38)
	s.step = 5.0
	s.rock_h = 2.0
	s.rock_r = 2.5
	s.rise = 6.0
	s.mid = 4.0
	s.tap_r = 70.0
	s.near = 40.0
	s.view = 200.0
	s.speed_view = 2.5
	s.plan = Vector2(32.0, 19.0)
	s.shadow_pad = 24.0
	s.shadow_r = 50.0
	s.shadow_mid = 6.0
	s.shadow_top = 24.0
	s.ring_r = 34.0
	s.pivot = Vector3(0, 5, 0)
	s.lamp_at = Vector3(13.0, 2.6, 2.4)
	# --- the way in
	s.floor_y = 2.8
	s.seat_dy = 3.0
	s.ramp_x = Vector2(-28.9, -22.0)
	s.ramp_lap = 0.65
	s.ramp_z = Vector2(-4.2, 4.2)
	s.ramp_side = 0.5
	s.hold = Rect2(-22.0, -5.3, 17.5, 10.6)
	s.foot = Vector3(-30.6, 0, 0)
	s.ramp_top = Vector3(-20.8, 0, 0)
	s.ramp_top_y = 0.0
	s.ramp_mid_y = 0.0
	s.ramp_s = 5.0
	s.off_at = Vector3(-31.0, 0.0, 0.0)
	s.round = Vector3(29.0, 33.0, 23.0)
	s.round_tail = 21.0
	s.rover_fits = true
	s.store = Vector3(-28.0, 1.0, 5.4)
	s.crew_foot = Vector3(-31.6, 0, 0)
	s.crew_gap = 0.5
	s.crew_out = -1.0
	s.crew_near = 25.0
	s.crew_at = [Vector3(-8.0, 0, 3.9), Vector3(-9.4, 0, 3.9), Vector3(-10.8, 0, 3.9), Vector3(-12.2, 0, 3.9), Vector3(-13.6, 0, 3.9), Vector3(-15.0, 0, 3.9), Vector3(-16.4, 0, 3.9)]
	s.posts = {
		"Pilot": [["up", 25.25, 0.85, Vector2(1, 0), "sit:6.0", "in the second seat on the flight deck"], ["up", 21.0, 3.0, Vector2(0, 1), "work", "at the flight deck's side console"]],
		"Engineer": [["main", 9.0, -0.6, Vector2(0, 1), "work", "in the power room"], ["main", 12.1, 0.6, Vector2(1, 0), "work", "in life support"]],
		"Medic": [["main", -2.2, 0.4, Vector2(0, 1), "work", "in the med bay"], ["main", 0.9, 2.6, Vector2(1, 0), "stand", "at the med bay's shelves"]],
		"Loadmaster": [["main", -7.4, -4.4, Vector2(0, -1), "work", "in the cargo hold"], ["main", -2.6, -3.7, Vector2(0, -1), "stand", "in the stores"]],
		"Field specialist": [["up", 0.1, 1.2, Vector2(-1, 0), "work", "in the grow room"], ["up", -1.6, -7.05, Vector2(0, -1), "work", "in the survey bay"]],
		"Driver-mechanic": [["main", 3.6, 1.2, Vector2(1, 0), "work", "in the workshop"], ["main", 5.4, 3.2, Vector2(0, 1), "work", "at the fabricator"]],
		"Surveyor": [["up", -8.2, -5.6, Vector2(1, 0), "work", "by the drone in the survey bay"], ["up", -6.8, 0.2, Vector2(0, 1), "stand", "in the galley"]],
	}
	# --- inside
	s.decks = ShipDecks.from("res://pixel/ships/brask_inside.json", "brask")
	var p: Array = s.decks.js["seats"]["pilot"]
	s.seat = Vector3(float(p[0]) + 0.12, 0.22, p[2])
	var by := s.decks.nearest("up", p[0], p[2])
	s.way = [Vector3(by.x, 0, by.y)]
	s.cut = "brask_main_cut"
	s.room = Rect2(-27.0, -9.5, 56.0, 19.0)
	s.enter = s.room
	s.room_zoom = 0.5
	# --- lights
	s.nav_r = 7.0
	s.nav = [[Vector3(20, 9, 13), true], [Vector3(20, 9, -13), true], [Vector3(-16, 9, 13), true], [Vector3(-16, 9, -13), true]]
	s.ramp_glow = Vector3(-23.5, 3.0, 0)
	s.glow_r = 14.0
	return s


## are her pictures loaded? The Brask's (all but her wreck) are a pack of their own on the phone (outfit_ship_brask,
## tools/pack_outfits.gd): the game pack is at its 30 MB limit and she stands aside for now
static var stall := false            # tests: her pictures are still on the way, as on the phone
func here() -> bool:
	if stall and pack != "":
		return false
	return pack == "" or OutfitPack.fetch(pack, "res://pixel/ships/%s_col.png" % pic)


## the picture for how far the ramp is shut and the pods are down (0..1 each)
func pose(shut: float, pods: float) -> String:
	if ramp_layers > 0:
		var i := roundi(shut * (ramp_layers - 1))
		var j := roundi(pods * (pod_layers - 1))
		var o := "%s+%s_ramp%d" % [pic, id, i]
		for n in ["fp", "rp", "rs", "fs"]:
			o += "+%s_pod%s%d" % [id, n, j]
		return o
	var p := pic
	for e in ramp_pics:
		if shut >= float(e[0]):
			p = e[1]
	if shut >= 0.99:
		for e in pod_pics:
			if pods >= float(e[0]):
				p = e[1]
	return p


func pods_swing() -> bool:
	return pod_layers > 0 or not pod_pics.is_empty()


## "ramp", "hold", "cabin" or "" for a ship-local point (lv: as someone on that storey counts it, "?" = the captain's)
func zone(lx: float, lz: float, lv := "?") -> String:
	if decks != null:
		var z := decks.zone(lx, lz, lv)
		if z != "":
			return z
		return "ramp" if lx >= ramp_x.x - 0.4 and lx < ramp_x.y and lz >= ramp_z.x and lz <= ramp_z.y else ""
	if hold.has_point(Vector2(lx, lz)):
		return "hold"
	for r in rooms:
		if (r as Rect2).has_point(Vector2(lx, lz)):
			return "cabin"
	if lx >= ramp_x.x - 0.4 and lx < ramp_x.y and lz >= ramp_z.x and lz <= ramp_z.y:
		return "ramp"
	return ""


## her ramp and floor height over the ground under her, or NAN (low: the land at the ramp's foot lies this much lower)
func floor_at(lx: float, lz: float, low := 0.0) -> float:
	match zone(lx, lz):
		"hold", "cabin":
			return floor_y if decks == null else decks.floor_at(lx, lz)
		"ramp":
			return lerpf(low, floor_y, clampf((lx - ramp_x.x) / (ramp_x.y - ramp_lap - ramp_x.x), 0.0, 1.0))
	return NAN


func ramp_edge(lx: float, lz: float) -> bool:
	if zone(lx, lz) != "ramp":
		return false
	return floor_at(lx, lz) > 0.6 and (lz - ramp_z.x < ramp_side or ramp_z.y - lz < ramp_side)


func blocked(lx: float, lz: float) -> bool:
	for r in blocks:
		if (r as Rect2).has_point(Vector2(lx, lz)):
			return true
	return false


## how she handles
func profile() -> FlightCore.Profile:
	if handling == "brask":
		return FlightCore.brask()
	var p := FlightCore.light(title)
	p.hover_top = hover_top
	p.invert = true                   # the same nose stick he has flown V3 with
	return p
