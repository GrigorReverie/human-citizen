class_name V3Cargo
extends Node
## Cargo you carry (gameplay port round G8, 2026-12-21; Grigor 12-20 asked where "loading, unloading" was). The haul
## job's crates are real things now:
##   - they wait in a stack by the cargo netting on Halden pad's west apron;
##   - PICK UP one (14 kg in his arms: no running, a slower walk), carry it up the Brask's ramp, STOW IN HOLD;
##   - the rover's rear rack takes two (LOAD ON ROVER), so the rover saves trips at both ends;
##   - at the forest camp, HAND OVER each crate by the fire (or UNLOAD ROVER there); the camp signs for it;
##   - or pay: Senna's crew loads the lot at the pad, the camp's people unload at the clearing.
## Board the rover or the ship with a crate in his arms and it goes in with him (rack or hold). Crates in the hold are
## counted in the Brask's hold store, so her hold screen shows them.
## Team: Lili (the carry loop; the rover earns its keep), Sam (V2 crate weight 14 kg, x0.75 walk; fees under a tenth of
## the pay so carrying is a choice), Pip (only the nearest crate gets a ring; nothing stands in the ramp's path), Wren.

const PIECE := "crate"
const K := 0.55                       ## the crate picture at 0.55: 0.7 m a side, 0.74 m tall
const KG := 14.0                      ## V2's crate weight (systems/items.gd)
const STACK := Vector2(-38.6, 19.4)   ## by the cargo netting (-37, 15) on the pad's west apron, off the ramp's path
const REACH := 2.4
const ROVER_REACH := 5.0
const ROVER_CAP := 2
const DROP_R := 7.0
const HIRE_LOAD := 30
const HIRE_UNLOAD := 20
const WALK := 0.75
const SHOULDER := 1.84                ## the carried crate's bottom over his feet: up on his head, porter style
## rover-space spots on her rear deck (x forward, z right), above the rear pair
const RACK := [Vector2(-2.45, -0.4), Vector2(-2.45, 0.4)]
const RACK_Y := 2.3                  ## on her roof rack (the open rear seats sit lower inside the frame)

var main: Node3D
var play: Node
var crates: Array = []                ## [{s: stack/ground/hand/hold/rover/done, x, z, slot}]
var _hand: Node3D = null
var _in_arms := false
var _rack: Array = []                 ## two chunk nodes for the rover's rack
var _solids: Array = []
var _dirty := true


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	name = "Cargo"


## where this load goes: {} = the forest camp (its drop spot is just west of its fire), or {at: [x, z], name, who}: any
## other place (library jobs 12-30)
var to := {}


func drop_spot() -> Vector2:
	return Vector2(float(to["at"][0]), float(to["at"][1])) if not to.is_empty() else ValleyScatter.camp_fire() + Vector2(-5.0, -2.0)


func to_name() -> String:
	return String(to.get("name", "the forest camp"))


## the ship has set down close enough for the people there to unload her
func ship_there() -> bool:
	return _ship_near(ValleyMap.CLEARING if to.is_empty() else drop_spot(), V3Jobs.CAMP_NEAR)


# ------------------------------------------------------------------ the job's side
func start(n: int, dest := {}, stack := STACK) -> void:
	clear()
	to = dest
	for i in n:
		var c := stack + Vector2((i % 2) * 0.82, (i / 2) * 0.82)
		crates.append({"s": "stack", "x": c.x, "z": c.y})
	_redraw()


func clear() -> void:
	for c in crates:
		if c["s"] == "hold":
			play.kit.brask.hold.take("crate", 1)
	crates = []
	_dirty = true


## a crate in a hold is in the hold of the ship it was carried into
func _mine(c: Dictionary) -> bool:
	return c.get("ship", main.sk.id) == main.sk.id


func count(s: String) -> int:
	var n := 0
	for c in crates:
		if c["s"] == s and (s != "hold" or _mine(c)):
			n += 1
	return n


func carrying() -> bool:
	return count("hand") > 0


func all_done() -> bool:
	return not crates.is_empty() and count("done") == crates.size()


## a line for the job status
func progress() -> String:
	var n := crates.size()
	if n == 0:
		return ""
	var d := count("done")
	if d > 0:
		return "%d of %d handed over at %s" % [d, n, to_name()]
	var aboard := count("hold") + count("rover")
	if aboard == n:
		return "all %d aboard: take them to %s" % [n, to_name()]
	return "%d of %d aboard: crates by the pad's cargo netting" % [aboard, n]


# ------------------------------------------------------------------ hooks the valley asks (through PixelPlay)
func speed_factor() -> float:
	return WALK if carrying() else 1.0


func can_run() -> bool:
	return not carrying()


func _cap() -> Vector3:
	return main.captain.global_position


func _rover():
	var r = main.get("rover")
	return r if r != null and is_instance_valid(r) else null


func _ship_near(at: Vector2, r: float) -> bool:
	return main._parked and Vector2(main._ship_at.x, main._ship_at.z).distance_to(at) < r


func _cpos(c: Dictionary) -> Vector3:
	var x: float = c["x"]
	var z: float = c["z"]
	return Vector3(x, main.ground.height_at(x, z), z)


func _nearest(states: Array, r: float) -> int:
	var cp := _cap()
	var best := -1
	var bd := r
	for i in crates.size():
		if crates[i]["s"] in states:
			var d := Vector2(cp.x, cp.z).distance_to(Vector2(crates[i]["x"], crates[i]["z"]))
			if d < bd:
				bd = d
				best = i
	return best


func markers() -> Array:
	var out := []
	if crates.is_empty() or not main.captain.visible:
		return out
	var cp := _cap()
	var c2 := Vector2(cp.x, cp.z)
	# the nearest crate on the ground
	if not carrying():
		var i := _nearest(["stack", "ground"], 9.0)
		if i >= 0:
			var items := [["PICK UP", "cargo_pick:%d" % i, true]]
			if crates[i]["s"] == "stack" and _ship_near(ValleyMap.PAD, V3Jobs.PAD_NEAR) and count("stack") + count("ground") > 0:
				items.append(["HIRE HANDS · %d cr" % HIRE_LOAD, "job_load", false])
			out.append({"title": "Crate", "key": "cargo_crate", "pos": _cpos(crates[i]) + Vector3(0, 1.0, 0), "icon": "crate", "r": REACH, "items": items})
	# the rover's rack
	var rv = _rover()
	if rv != null and not rv.aboard and rv.visible and main.in_ship(rv.position) != "hold":
		var rp: Vector3 = rv.position
		if c2.distance_to(Vector2(rp.x, rp.z)) < ROVER_REACH + 3.0:
			var items := []
			if carrying() and count("rover") < ROVER_CAP:
				items.append(["LOAD ON ROVER", "cargo_rack", true])
			if count("rover") > 0 and Vector2(rp.x, rp.z).distance_to(drop_spot()) < DROP_R + 12.0:
				items.append(["UNLOAD ROVER HERE", "cargo_rack_drop", true])
			elif count("rover") > 0 and not carrying():
				items.append(["TAKE FROM ROVER", "cargo_unrack", false])
			if not items.is_empty():
				out.append({"title": ("Crates inside · %d/%d" if rv.turret_on else "Rover rack · %d/%d") % [count("rover"), ROVER_CAP], "key": "cargo_rover", "pos": rp + Vector3(0, 2.2, 0), "icon": "crate", "r": ROVER_REACH, "items": items})
	# the forest camp's drop spot
	var ds := drop_spot()
	if c2.distance_to(ds) < 30.0 and count("done") < crates.size():
		var items := []
		if carrying():
			items.append(["HAND OVER CRATE", "cargo_drop", true])
		if ship_there() and count("hold") > 0:
			items.append(["CAMP HANDS UNLOAD · %d cr" % HIRE_UNLOAD, "job_unload", not carrying()])
		if not items.is_empty():
			out.append({"title": "%s · %d/%d" % ["Forest camp" if to.is_empty() else String(to["title"]), count("done"), crates.size()], "key": "cargo_camp", "pos": Vector3(ds.x, main.ground.height_at(ds.x, ds.y) + 1.4, ds.y), "icon": "crate", "r": DROP_R, "items": items})
	return out


func self_items() -> Array:
	var out := []
	if crates.is_empty() or not main.captain.visible:
		return out
	var where: String = main.in_ship(_cap())
	if carrying():
		if where == "hold":
			out.append(["STOW IN HOLD", "cargo_stow", true])
		elif _cap2().distance_to(drop_spot()) < DROP_R:
			out.append(["HAND OVER CRATE", "cargo_drop", true])
		out.append(["PUT DOWN", "cargo_put", false])
	elif where == "hold" and count("hold") > 0:
		out.append(["TAKE A CRATE · %d in the hold" % count("hold"), "cargo_take", true])
	return out


func _cap2() -> Vector2:
	return Vector2(_cap().x, _cap().z)


# ------------------------------------------------------------------ presses
func press(id: String) -> String:
	var t := _press(id)
	if _dirty:
		_redraw()
	return t


func _press(id: String) -> String:
	var parts := id.split(":")
	var cmd: String = parts[0]
	match cmd:
		"cargo_pick":
			var i := int(parts[1]) if parts.size() > 1 else _nearest(["stack", "ground"], REACH + 1.0)
			if carrying() or i < 0 or i >= crates.size() or not (crates[i]["s"] in ["stack", "ground"]):
				return ""
			if _cap2().distance_to(Vector2(crates[i]["x"], crates[i]["z"])) > REACH + 1.0:
				return "Too far."
			crates[i]["s"] = "hand"
			_dirty = true
			return "You heave the crate up."
		"cargo_put":
			var h := _held()
			if h < 0:
				return ""
			var at := _front()
			crates[h]["s"] = "ground"
			crates[h]["x"] = at.x
			crates[h]["z"] = at.y
			_dirty = true
			return "Crate down."
		"cargo_stow":
			var h2 := _held()
			if h2 < 0 or main.in_ship(_cap()) != "hold":
				return ""
			return _to_hold(h2)
		"cargo_take":
			if carrying() or main.in_ship(_cap()) != "hold":
				return ""
			for c in crates:
				if c["s"] == "hold" and _mine(c):
					c["s"] = "hand"
					play.kit.brask.hold.take("crate", 1)
					_dirty = true
					return "You lift a crate off the stack."
			return ""
		"cargo_drop":
			var h3 := _held()
			if h3 < 0 or _cap2().distance_to(drop_spot()) > DROP_R + 3.0:
				return ""
			return _deliver(h3)
		"cargo_rack":
			var h4 := _held()
			if h4 < 0 or count("rover") >= ROVER_CAP:
				return ""
			crates[h4]["s"] = "rover"
			_dirty = true
			return "Crate stowed in the back of the Outrider." if _rover().turret_on else "Crate strapped on the rover's rack."
		"cargo_unrack":
			if carrying():
				return ""
			for c in crates:
				if c["s"] == "rover":
					c["s"] = "hand"
					_dirty = true
					return "You take a crate out."
			return ""
		"cargo_rack_drop":
			var rv = _rover()
			if rv == null or Vector2(rv.position.x, rv.position.z).distance_to(drop_spot()) > DROP_R + 14.0:
				return ""
			var n := 0
			for i in crates.size():
				if crates[i]["s"] == "rover":
					_deliver(i, true)
					n += 1
			return ("The camp unloads %d from the rover." % n) if to.is_empty() else "%s takes %d off the rover." % [to["who"], n]
	return ""


func _held() -> int:
	for i in crates.size():
		if crates[i]["s"] == "hand":
			return i
	return -1


## the ground point a step in front of him
func _front() -> Vector2:
	var f: Vector2 = main.captain.facing
	return _cap2() + f * 0.75


func _to_hold(i: int) -> String:
	crates[i]["s"] = "hold"
	crates[i]["ship"] = main.sk.id
	play.kit.brask.hold.add("crate", 1)
	_dirty = true
	return "Stowed. %d in the hold." % count("hold")


## the camp signs for a crate: it joins their pile by the fire
func _deliver(i: int, from_rack := false) -> String:
	var d := count("done")
	var ds := drop_spot() + Vector2((d % 3) * 0.8 - 0.8, -(d / 3) * 0.8)
	crates[i]["s"] = "done"
	crates[i]["x"] = ds.x
	crates[i]["z"] = ds.y
	_dirty = true
	var left := crates.size() - count("done")
	if from_rack:
		return ""
	return "Signed for. %s" % ("That's all of them." if left == 0 else "%d to go." % left)


## Senna's crew: every crate still on the ground near the pad goes up into the hold
func hire_load() -> int:
	var n := 0
	for i in crates.size():
		if crates[i]["s"] in ["stack", "ground"] and Vector2(crates[i]["x"], crates[i]["z"]).distance_to(ValleyMap.PAD) < V3Jobs.PAD_NEAR:
			_to_hold(i)
			n += 1
	_redraw()
	return n


## the camp's people: everything in the hold comes down to their pile
func hire_unload() -> int:
	var n := 0
	for i in crates.size():
		if crates[i]["s"] == "hold" and _mine(crates[i]):
			play.kit.brask.hold.take("crate", 1)
			_deliver(i, true)
			n += 1
	_redraw()
	return n


# ------------------------------------------------------------------ the frame: boarding with a crate, drawing
func _process(_delta: float) -> void:
	if main == null or crates.is_empty():
		_hide_moving()
		return
	var h := _held()
	var rv = _rover()
	if h >= 0 and not main.captain.visible:
		# he boarded something with the crate in his arms: it rides with him
		if rv != null and rv.aboard:
			if count("rover") < ROVER_CAP:
				crates[h]["s"] = "rover"
			else:
				var at := Vector2(rv.position.x, rv.position.z) + Vector2(-1.2, 2.2)
				crates[h]["s"] = "ground"
				crates[h]["x"] = at.x
				crates[h]["z"] = at.y
				play.note("No room in the rover: the crate stays on the ground.")
		elif not main._parked or main.in_ship(_cap()) != "":
			_to_hold(h)
		else:
			crates[h]["s"] = "ground"
			crates[h]["x"] = _cap().x + 0.6
			crates[h]["z"] = _cap().z
		_dirty = true
	if _dirty:
		_redraw()
	_place_moving(rv)


func _redraw() -> void:
	_dirty = false
	var pc = main.pieces
	pc.drop_chunk("cargo")
	var sl: Array = main.scatter.solids
	for r in _solids:
		sl.erase(r)
	_solids = []
	var any := false
	for c in crates:
		if c["s"] in ["stack", "ground", "done"]:
			if not any:
				pc.begin_chunk("cargo")
				any = true
			pc.add(PIECE, _cpos(c), K)
			var r := Rect2(float(c["x"]) - 0.36, float(c["z"]) - 0.36, 0.72, 0.72)
			_solids.append(r)
			sl.append(r)
	if any:
		pc.end_chunk()
	# the moving ones: one small chunk each (no shadow casters: they move every frame), built once
	if _hand == null:
		_hand = _one_crate("cargo_hand")
		for j in ROVER_CAP:
			_rack.append(_one_crate("cargo_rack_%d" % j))


func _one_crate(key: String) -> Node3D:
	var pc = main.pieces
	var was: bool = pc.shadows
	pc.shadows = false
	pc.begin_chunk(key)
	pc.add(PIECE, Vector3.ZERO, K)
	var n: Node3D = pc.end_chunk()
	pc.shadows = was
	n.visible = false
	return n


func _hide_moving() -> void:
	if _hand != null:
		_hand.visible = false
		for n in _rack:
			n.visible = false


func _place_moving(rv) -> void:
	if _hand == null:
		return
	# up on his head (Pip: held at the chest it hid behind him whenever he walked away from the camera; up here it
	# reads from every side, and clear of his head so the see-through outline never shows through it)
	_hand.visible = carrying() and main.captain.visible
	if main.cs != null and _hand.visible != _in_arms:
		_in_arms = _hand.visible
		main.cs._gmat.set_shader_parameter("slack", 2.4 if _in_arms else 0.08)      # the crate in his own arms draws no ghost of him
	if _hand.visible:
		_hand.position = _cap() + Vector3(-0.707, 0, 0.707) * 0.05 + Vector3(0, SHOULDER, 0)
		var cs: CaptainSprite = main.cs
		if cs != null and cs.draws("carry") and cs.load_up:
			# (12-29) his arms are drawn round it now (V3Moves): held at the belly, in front of him; hidden behind him only when
			# he walks away, where his arms still show it
			var f := cs.facing.normalized()
			var near: Vector3 = main.rig.camera.global_basis.z * (1.6 if f.dot(Vector2(-0.707, 0.707)) > -0.3 else -0.3)
			_hand.position = _cap() + Vector3(f.x, 0.0, f.y) * 0.42 + near + Vector3(0, 0.78, 0)
	var on := count("rover")
	var show_rack: bool = rv != null and rv.visible and not rv.turret_on and main.in_ship(rv.position) != "hold"
	for j in _rack.size():
		var n: Node3D = _rack[j]
		n.visible = show_rack and j < on
		if n.visible:
			var l: Vector2 = RACK[j]
			n.position = rv.global_transform * Vector3(l.x, RACK_Y, l.y)


# ------------------------------------------------------------------ the save
func save_state() -> Dictionary:
	return {"crates": crates.duplicate(true), "to": to}


func load_state(d) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	crates = Array(d.get("crates", [])).duplicate(true)
	to = Dictionary(d.get("to", {}))
	for c in crates:
		if c["s"] == "hand":
			c["s"] = "ground"       # he wakes with empty arms: the crate is where he stood
			c["x"] = main.captain.position.x + 0.8
			c["z"] = main.captain.position.z
	_dirty = true
