class_name V3Moves
extends Node
## Every move the earlier versions had, for everyone (Grigor 12-29: "whatever happens to my character should be able to
## happen to other NPCs as well ... look at all the previous animations that we've done for the previous versions and
## find ways to integrate them into this new one. I want them to be used"). ONE set of rules, asked by
## CaptainSprite.drive() for whoever it draws: the captain, the squad, townsfolk, raiders, Kesh and anyone added later.
## (Water, mud, wet and cold: V3Surface. Storm and rain: V3Storm. This is all the rest.)
##
##   feel(cs, delta, speed, stance) -> stance   down and up again, wounds, slopes, slips and falls, ropes and tight
##                                              places, out of breath, the heat, hands busy, talking, sitting, carrying
##   hit(cs)            a round or a blow landed: they may limp, hold an arm or bleed until someone sees to them
##   knock(cs, s)       off their feet for s seconds, then up again
##   tumble(cs, belly)  feet gone on steep ground: down on their back (or belly), a slide, up again
##   hop(cs)            a jump down (off the rover, off a ledge)
##   once(cs, move)     one gesture now (wave, point, pickup, drink, med, press); walking off ends it
##   pace(cs) -> float  share of their speed a wound or the hill leaves them; slowed(cs, v) for whoever moves them
##   holds(cs)          they can't walk now (down, sliding, getting up)

const UP_ON := 20.0              # degrees: from here the legs work the hill (drawn on 30)
const UP_OFF := 15.0
const SLIP_FROM := 27.0          # moving on ground steeper than this, a foot can go
const FALL_FROM := 38.0          # ... and here they go down with it
const SLIDE_V := 2.6
const NEAR := 70.0               # slopes and chat are only looked at this close to the captain
const HOT := 26.0
const PACE_OF := {&"leg": 0.6, &"arm": 0.92, &"bleed": 0.75, &"dizzy": 0.7, &"tired": 0.85}
const POINT_S := 1.3
const ROPE_PUSH := 4.0           # metres towards the camera on a rope, or the rock face would hide him

var main: Node3D
var play: Node
var st := {}                     # CaptainSprite instance id -> state
var rng := RandomNumberGenerator.new()
var _falls := 0
var _hp := 1.0
var _scree_cd := 0.0
var _sat := 0                    # how many are sitting on the ground now
var _cap_still := 0.0
var _teeter_t := 0.0


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	rng.randomize()
	CaptainSprite.moves = self if p.on("moves") else null
	if p.on("moves"):
		p.said.connect(_on_said)
	_falls = p.cave.deep.falls if p.cave != null and p.cave.deep != null else 0


func _exit_tree() -> void:
	if CaptainSprite.moves == self:
		CaptainSprite.moves = null


func of(cs: Object) -> Dictionary:
	return st.get(cs.get_instance_id(), {})


func _new(cs: CaptainSprite) -> Dictionary:
	var s := {"wound": &"", "set_h": false, "ko": 0.0, "next": rng.randf() * 0.2, "deg": 0.0, "way": &"", "breath": 0.0,
			"still": 0.0, "heat": rng.randf_range(8.0, 40.0), "chat": rng.randf_range(3.0, 12.0), "talk": 0.0, "cave": false, "rd": 0.0,
			"slip": rng.randf_range(2.0, 6.0), "slide": 0.0, "sit": false, "sit_t": rng.randf_range(20.0, 45.0), "met": false,
			"point": Vector2.ZERO, "point_t": 0.0, "v": 0.0, "down": Vector2.ZERO, "rope": false, "tight": false, "kind": "folk",
			"who": "", "ref": null, "drank": rng.randf_range(60.0, 180.0)}
	st[cs.get_instance_id()] = s
	cs.tree_exiting.connect(_forget.bind(cs.get_instance_id()), CONNECT_ONE_SHOT)
	var up := cs.get_parent()
	if cs == main.cs:
		s["kind"] = "me"
	elif cs.has_meta("crew"):
		s["kind"] = "crew"
		s["who"] = String(cs.get_meta("crew"))
	elif up != null and String(up.name).begins_with("Raider"):
		s["kind"] = "raider"
		for r in play.combat.raiders:
			if r["cs"] == cs:
				s["ref"] = r
	elif play.jobs != null and not play.jobs.kesh.is_empty() and play.jobs.kesh.get("cs") == cs:
		s["kind"] = "kesh"
	elif main.get("folk") != null and "folk" in main.folk:
		for f in main.folk.folk:
			if f["cs"] == cs:
				s["ref"] = f
	return s


func _forget(id: int) -> void:
	if st.has(id):
		if st[id]["sit"]:
			_sat = maxi(0, _sat - 1)
		st.erase(id)


func _node(cs: CaptainSprite) -> Node3D:
	return cs.get_parent() as Node3D


func _me() -> CaptainSprite:
	return main.cs


func _air_temp() -> float:
	return play.surface._air() if play.surface != null else 20.0


func _wet() -> float:
	return play.surface._storm_n("wet_ground") if play.surface != null else 0.0


func _peace() -> bool:
	return play.combat == null or not play.combat.in_fight() and String(play.combat.status) == "relaxed"


# ------------------------------------------------------------------ what others ask
func hit(cs) -> void:
	if not (cs is CaptainSprite) or cs == main.cs:
		return                                   # his own wounds are V3Body's
	var s: Dictionary = of(cs)
	if s.is_empty():
		s = _new(cs)
	var r := rng.randf()
	s["wound"] = &"leg" if r < 0.45 else &"arm" if r < 0.8 else &"bleed"


func heal(cs) -> void:
	if cs is CaptainSprite and st.has(cs.get_instance_id()):
		st[cs.get_instance_id()]["wound"] = &""


func knock(cs, sec := 1.6) -> void:
	if not (cs is CaptainSprite) or not cs.draws("faint"):
		return
	var s: Dictionary = of(cs)
	if s.is_empty():
		s = _new(cs)
	s["ko"] = maxf(float(s["ko"]), sec)


func hop(cs) -> void:
	if cs is CaptainSprite and not cs.is_down() and not cs.gun_out() and cs.draws("hop_down"):
		cs.play_once("hop_down")


func once(cs, mv: String) -> bool:
	if not (cs is CaptainSprite) or cs.is_down() or cs.gun_out() or cs.busy() and not cs._once in CaptainSprite.SOFT or cs.ground == &"swim" or not cs.draws(mv) or cs.load_up:
		return false
	cs.play_once(mv)
	return true


func holds(cs) -> bool:
	return cs is CaptainSprite and (cs.is_down() or float(of(cs).get("ko", 0.0)) > 0.0)


func pace(cs) -> float:
	if not (cs is CaptainSprite):
		return 1.0
	var s: Dictionary = of(cs)
	if s.is_empty():
		return 1.0
	var k: float = PACE_OF.get(s["wound"], 1.0)
	var d: float = absf(s["deg"])
	if s["way"] != &"" and d > 28.0:
		k *= 0.62
	if s["tight"]:
		k *= 0.4
	return k


## how fast they really go when whoever moves them wants v: nobody runs on a bad leg or up a bank
func slowed(cs, v: float) -> float:
	var k := pace(cs)
	if k > 0.98 or v <= 0.0:
		return v
	return minf(v, 1.9 if k < 0.9 else 3.2) * k


func tumble(cs: CaptainSprite, belly := false) -> void:
	var s: Dictionary = of(cs)
	if s.is_empty() or cs.is_down() or cs.busy():
		return
	var mv := "fall_fwd" if belly else "fall_back"
	if not cs.draws(mv) or (s["down"] as Vector2) == Vector2.ZERO:
		cs.slip()
		return
	cs.facing = lie(cs, s, s["down"] * (-1.0 if belly else 1.0), 52.0)       # on his belly facing up the hill, on his back facing down
	cs.slope_event(StringName(mv))
	s["slide"] = 0.0
	s["slip"] = 14.0


# ------------------------------------------------------------------ one person, every frame
func feel(cs: CaptainSprite, delta: float, speed: float, stance: int) -> int:
	var s: Dictionary = st.get(cs.get_instance_id(), {})
	if s.is_empty():
		s = _new(cs)
	var kind: String = s["kind"]
	s["v"] = speed
	if bool(s["cave"]):
		s["cave"] = false
		cs.cave_move = ""
		if cs.push == ROPE_PUSH:
			cs.push = 0.7
	cs.act = ""
	cs.load_up = false
	# --- down, and up again
	if _floored(cs, s, kind, delta):
		return stance
	_wounds(cs, s, kind)
	var out: bool = not cs.indoor
	var p := cs.global_position - Vector3(0.0, cs.position.y, 0.0)
	var cp: Vector3 = main.captain.global_position
	var d_cap := Vector2(p.x - cp.x, p.z - cp.z).length()
	var close := d_cap < NEAR
	s["next"] = float(s["next"]) - delta
	if float(s["next"]) <= 0.0:
		s["next"] = 0.12 if kind == "me" else 0.2
		_look(cs, s, kind, p, out and close or kind == "me")
	# --- ropes and tight places
	if _rope(cs, s, kind, p, delta, speed):
		return stance
	if bool(s["tight"]) and cs.draws("squeeze") and cs.ground != &"swim":
		cs.cave_move = "walk:squeeze"
		s["cave"] = true
		return 1
	if kind == "me" and play.cave != null and play.cave.in_crawl and play.cave.doing == "" and cs.draws("crawl"):
		stance = 2                                # the low passage in Lowhollow: on his belly
	elif kind == "crew" and close and play.cave != null and play.cave.inside and cs.draws("crawl") and play.cave.crawl_at(Vector2(p.x, p.z)):
		stance = 2
	# --- the hill
	cs.slope = s["way"] if stance == 0 and not cs.drawn else &""
	s["slip"] = float(s["slip"]) - delta
	if s["way"] != &"" and speed > 0.4 and stance == 0 and float(s["slip"]) <= 0.0 and close:
		_footing(cs, s, delta)
	# --- standing about
	s["still"] = 0.0 if speed > 0.15 or stance == 2 else float(s["still"]) + delta
	s["breath"] = clampf(float(s["breath"]) + (delta / 20.0 if speed > 2.9 else -delta / 9.0), 0.0, 1.0)
	s["talk"] = maxf(0.0, float(s["talk"]) - delta)
	if float(s["point_t"]) > 0.0:
		s["point_t"] = float(s["point_t"]) - delta
		if speed < 0.15:
			cs.facing = s["point"]
	_busy(cs, s, kind, stance)
	if cs.act == "" and speed <= 0.15 and stance == 0 and not cs.busy() and not cs.gun_out() and cs.ground == &"":
		_idle(cs, s, kind, delta, p, close)
	elif bool(s["sit"]):
		_stand(s)
	return stance


## off their feet: he has died, a crew member is down, or a blow knocked them over; and the slide down a hill
func _floored(cs: CaptainSprite, s: Dictionary, kind: String, delta: float) -> bool:
	s["ko"] = maxf(0.0, float(s["ko"]) - delta)
	if cs.sliding():
		_slide(cs, s, delta)
		return true
	var want: bool = float(s["ko"]) > 0.0
	if kind == "me":
		want = want or play.body.dead
		if play.cave != null and play.cave.deep != null:        # a fall in Lowhollow
			var fell: int = play.cave.deep.falls
			if fell != _falls:
				_falls = fell
				if play.body.hp < _hp - 0.01:
					knock(cs, 1.4)
				else:
					hop(cs)
			if play.cave.deep._slip_cd > _scree_cd + 1.0:
				cs.slip()
			_scree_cd = play.cave.deep._slip_cd
		_hp = play.body.hp
	elif kind == "crew":
		want = want or play.combat.crew_down.has(s["who"])
	if want:
		if not cs._down and cs.draws("faint") and cs.draws("down"):
			if bool(s["sit"]):
				_stand(s)
			cs.slope = &""
			cs.facing = lie(cs, s, cs.facing, 85.0)
			cs.faint()
		return cs._down
	if cs._down:
		cs.get_up()
		return true
	return cs.is_down()


## someone lying straight towards or away from the camera reads as standing with their arms out: they lie across the picture instead
func lie(cs: CaptainSprite, s: Dictionary, v: Vector2, deg: float) -> Vector2:
	if main.rig == null or v.length() < 0.01:
		return v
	var cb: Basis = main.rig.camera.global_basis
	var fw := Vector2(-cb.z.x, -cb.z.z).normalized()
	var ax := fw if v.dot(fw) > 0.0 else -fw
	var a := rad_to_deg(ax.angle_to(v))
	if absf(a) >= deg:
		return v.normalized()
	if not cs.is_down():
		s["lie"] = 1.0 if a > 4.0 else -1.0 if a < -4.0 else (1.0 if rng.randf() < 0.5 else -1.0)
	return ax.rotated(deg_to_rad(deg) * float(s.get("lie", 1.0)))


func _slide(cs: CaptainSprite, s: Dictionary, delta: float) -> void:
	var nd := _node(cs)
	s["slide"] = float(s["slide"]) + delta
	var p := nd.global_position
	var g := _grad(p)
	var t: float = s["slide"]
	if t > 0.5:                                    # (the feet go first; then the slope takes him)
		var stop: bool = g.length() < tan(deg_to_rad(16.0)) or t > 2.4
		if not stop:
			var d := -g.normalized()
			var np := p + Vector3(d.x, 0.0, d.y) * SLIDE_V * delta
			np.y = main.ground.height_at(np.x, np.z)
			if main._solid(np) or main.ground.kinds_at(np.x, np.z).g > 0.1 or rad_to_deg(atan(_grad(np).length())) > V3Ground.DOWN_MAX - 3.0:   # (never over the edge of a drop)
				stop = true
			else:
				nd.global_position = np
				cs.facing = lie(cs, s, -d if cs._slide == &"fwd" else d, 52.0)
		if stop:
			cs.slope_get_up(cs._slide)


## the ground's rise there (metres a metre, world x z)
func _grad(p: Vector3) -> Vector2:
	var e := 0.7
	var h: Object = main.ground
	return Vector2(h.height_at(p.x + e, p.z) - h.height_at(p.x - e, p.z), h.height_at(p.x, p.z + e) - h.height_at(p.x, p.z - e)) / (2.0 * e)


func _wounds(cs: CaptainSprite, s: Dictionary, kind: String) -> void:
	if kind == "me" or kind == "kesh":
		return
	var w: StringName = s["wound"]
	if kind == "crew" and w != &"" and int(play.combat.crew_hits.get(s["who"], 0)) <= 0 and not play.combat.crew_down.has(s["who"]):
		w = &""                                  # patched up
		s["wound"] = w
	if w != &"":
		cs.health = w
		s["set_h"] = true
	elif bool(s["set_h"]):
		cs.health = &""
		s["set_h"] = false


## a few times a second: the hill under them, a rope, a tight place
func _look(cs: CaptainSprite, s: Dictionary, kind: String, p: Vector3, hills: bool) -> void:
	s["tight"] = false
	s["rope"] = false
	if hills and cs.has_meta("folk") and cs.has_method("_folk_moves"):
		cs.call("_folk_moves", cs.get_meta("folk"))      # a Halden look's own talking, waving, carrying: fetched when he is near
	var cave: Object = play.cave
	var incave: bool = cave != null and cave.inside and cs.global_position.distance_to(main.captain.global_position) < 40.0 \
			and main.scatter.in_cave(p.x, p.z)
	if incave:
		s["way"] = &""
		s["deg"] = 0.0
		var w2 := Vector2(p.x, p.z)
		s["tight"] = cave.deep._in("squeeze", w2, -0.1)
		s["rope"] = kind == "me" and cave.deep.climbing
		return
	if not hills or cs.indoor or main.in_ship(p) != "" or not is_nan(main.scatter.deck_y(p.x, p.z)):
		s["way"] = &""
		s["deg"] = 0.0
		return
	var g := _grad(p)
	s["down"] = -g.normalized() if g.length() > 0.05 else Vector2.ZERO
	var deg := rad_to_deg(atan(g.dot(cs.facing.normalized()))) if cs.facing.length() > 0.1 else 0.0
	s["deg"] = deg
	var on := UP_OFF if s["way"] != &"" else UP_ON
	s["way"] = &"up" if deg > on else &"down" if deg < -on else &""
	if not play.ground.ropes.is_empty() and rad_to_deg(atan(g.length())) > 32.0:
		s["rope"] = not play.ground.rope_near(p).is_empty()


## on a rope they climb hand over hand, face to the rock, up or down
func _rope(cs: CaptainSprite, s: Dictionary, kind: String, p: Vector3, delta: float, speed: float) -> bool:
	var cave: Object = play.cave
	if kind == "me" and cave != null and cave.doing != "":
		if cave.doing == "rig" and cs.draws("rig"):
			cs.cave_move = "act:rig"
			cs.cave_t = clampf(cave._do_t / cave.rig_s, 0.0, 1.0)
			s["cave"] = true
			return true
		if cave.doing == "climb" and cs.draws("rope"):
			# over the lip and down the rope into the pit, and back up (V3Cave.climb moves him)
			var t: float = cave._do_t / V3Cave.CLIMB_S
			cs.cave_move = "ladder:pitch"
			cs.cave_h = 1.0
			cs.cave_t = (t if t < 0.5 else 1.0 - t) * 9.0
			s["cave"] = true
			return true
	if not bool(s["rope"]) or not cs.draws("rope") or cs.ground == &"swim":
		return false
	s["rd"] = fposmod(float(s["rd"]) + speed * delta * 1.6, 600.0)
	cs.cave_move = "ladder:pitch"
	cs.cave_h = 1.0
	cs.cave_t = s["rd"]
	if not play.cave.inside:
		cs.push = ROPE_PUSH                            # on the face, not in it
	if (s["down"] as Vector2) != Vector2.ZERO and not play.cave.inside:
		cs.facing = -(s["down"] as Vector2)
	s["cave"] = true
	return true


## moving on a bank: now and then a foot goes; steeper and wetter ground takes them with it
func _footing(cs: CaptainSprite, s: Dictionary, delta: float) -> void:
	var a: float = absf(s["deg"])
	if a < SLIP_FROM:
		return
	var risk := lerpf(0.03, 0.09, clampf((a - SLIP_FROM) / 16.0, 0.0, 1.0)) * (1.0 + 2.0 * _wet()) * (1.5 if float(s["v"]) > 1.9 else 1.0)
	if rng.randf() > risk * delta:
		return
	s["slip"] = 12.0
	if s["way"] == &"down":
		if a > FALL_FROM and a < V3Ground.DOWN_MAX - 5.0 or rng.randf() < _wet() * 0.5:
			tumble(cs)
		else:
			cs.slope_event(&"slip_down")
	elif a > 33.0 and rng.randf() < 0.35:
		tumble(cs, true)
	else:
		cs.slope_event(&"slip_up")


## hands busy: the work ring, someone's wound, a crate, resting
func _busy(cs: CaptainSprite, s: Dictionary, kind: String, _stance: int) -> void:
	match kind:
		"me":
			cs.load_up = play.cargo != null and play.cargo.carrying()
			if play.kit.working != "":
				cs.act = "work"
			elif play.mine != null and play.mine.hands_busy():
				cs.act = "work"
			elif play.wear is V3ShipSys and play.wear.bench.working() or play.breaks != null and play.breaks.bench.working():
				cs.act = "work"
			elif play.body.resting:
				cs.act = "rest"
		"crew":
			var n: String = s["who"]
			cs.load_up = cs.has_meta("carrying") and String(cs.get_meta("carrying")) != ""
			if play.roles != null and play.on("roles") and play.roles.kneeling(n):
				cs.act = String(play.roles.task[n].get("act", "work"))
			elif cs.has_meta("camp_act"):                 # what they are at round the camp (V3Camp)
				cs.act = String(cs.get_meta("camp_act"))
			elif play.crew.act.get(n, "") in ["planting the beacon", "scanning from the beacon"]:
				cs.act = "work"
		"raider":
			var r = s["ref"]
			if r != null and r["state"] == "calm" and _stance == 1:
				cs.act = "work" if r["job"] == "haul" else "rest" if r["job"] == "sit" else ""
		"kesh":
			if _stance == 1:
				cs.act = "rest"
		_:
			var f = s["ref"]
			if f != null and f["role"] == "kneel" and _stance == 1:
				cs.act = "work"
			elif f != null and f["role"] == "sit" and _stance == 1:
				cs.act = "rest"


## nothing to do: out of breath, telling someone something, wiping the sweat off, a drink, a seat on the ground
func _idle(cs: CaptainSprite, s: Dictionary, kind: String, delta: float, p: Vector3, close: bool) -> void:
	if cs.load_up:
		return
	if float(s["breath"]) > (0.2 if bool(s.get("pant", false)) else 0.5):
		s["pant"] = true
		cs.act = "pant_idle"
		return
	s["pant"] = false
	if float(s["talk"]) > 0.0:
		cs.act = "talk"
		return
	if kind == "raider" and play.combat.in_fight():
		return
	if not close or cs.health != &"" or cs.weather != &"":
		if bool(s["sit"]):
			_stand(s)
		return
	var still: float = s["still"]
	# the first time he comes near, some of the town raise a hand
	if kind == "folk" and not bool(s["met"]) and main.captain.visible and p.distance_to(main.captain.global_position) < 6.5:
		s["met"] = true
		if rng.randf() < 0.4 and once(cs, "wave"):
			return
	# two people standing together talk with their hands, in turns
	s["chat"] = float(s["chat"]) - delta
	if float(s["chat"]) <= 0.0:
		s["chat"] = rng.randf_range(6.0, 15.0)
		if kind != "me" and still > 2.0 and _peace() and _company(cs, p):
			s["talk"] = rng.randf_range(1.7, 3.6)
	if not cs.indoor and still > 6.0:
		s["heat"] = float(s["heat"]) - delta
		s["drank"] = float(s["drank"]) - delta
		if float(s["heat"]) <= 0.0 and _air_temp() > HOT and main.in_ship(p) == "":
			s["heat"] = rng.randf_range(35.0, 110.0)
			if once(cs, "heat_idle"):
				return
		if float(s["drank"]) <= 0.0 and kind != "me" and _peace():
			s["drank"] = rng.randf_range(120.0, 300.0)
			if once(cs, "drink"):
				return
	# the squad take the weight off when he has stood about a good while (never more than two of them, never in a fight)
	if kind == "crew":
		if bool(s["sit"]):
			if _cap_still < 1.0 or not _peace():
				_stand(s)
			else:
				cs.act = "rest"
		elif still > float(s["sit_t"]) and _cap_still > float(s["sit_t"]) and _sat < 2 and _peace() and cs.draws("rest") and main.in_ship(p) == "" and play.crew.act.get(s["who"], "") in ["", "following you", "holding position", "keeping their place round you"]:
			s["sit"] = true
			_sat += 1


func _stand(s: Dictionary) -> void:
	s["sit"] = false
	s["sit_t"] = rng.randf_range(25.0, 60.0)
	_sat = maxi(0, _sat - 1)


func _company(cs: CaptainSprite, p: Vector3) -> bool:
	for id in st:
		var o = instance_from_id(id)
		if o == cs or not (o is CaptainSprite) or not o.is_visible_in_tree():
			continue
		var q: Vector3 = o.global_position
		if absf(q.x - p.x) < 2.6 and absf(q.z - p.z) < 2.6 and float(st[id]["v"]) < 0.15 and float(st[id]["talk"]) <= 0.0:
			if o == main.cs and rng.randf() < 0.5:
				continue
			cs.facing = Vector2(q.x - p.x, q.z - p.z).normalized() if cs.facing.dot(Vector2(q.x - p.x, q.z - p.z)) > 0.0 else cs.facing
			return true
	return false


# ------------------------------------------------------------------ words and buttons
const WAYS := {"north-east": Vector2(1, 1), "north-west": Vector2(-1, 1), "south-east": Vector2(1, -1), "south-west": Vector2(-1, -1),
		"north": Vector2(0, 1), "south": Vector2(0, -1), "east": Vector2(1, 0), "west": Vector2(-1, 0)}


## whoever says something says it with their hands; naming a way, they point there
func _on_said(who, _name, text) -> void:
	if not (who is Node3D) or not is_instance_valid(who):
		return
	var cs: CaptainSprite = null
	for c in who.get_children():
		if c is CaptainSprite:
			cs = c
	if cs == null or not cs.is_visible_in_tree():
		return
	var s: Dictionary = of(cs)
	if s.is_empty():
		s = _new(cs)
	s["talk"] = clampf(String(text).length() / 24.0, 1.2, 4.5)
	if float(s["v"]) > 0.15 or cs.is_down():
		return
	var low := String(text).to_lower().replace("northeast", "north-east").replace("northwest", "north-west").replace("southeast", "south-east").replace("southwest", "south-west")
	for w in WAYS:
		var at := low.find(w)
		if at < 0 or low.substr(at + w.length(), 1).is_valid_identifier():
			continue
		if once(cs, "point"):
			var v: Vector2 = WAYS[w]
			s["point"] = (ValleyMap.EAST * v.x + ValleyMap.NORTH * v.y).normalized()
			s["point_t"] = POINT_S
		return


## his own hands, when a button did something (PixelPlay.press)
func pressed(id: String, answer: String) -> void:
	var cs := _me()
	if cs == null or not main.captain.visible:
		return
	var a := id.split(":")
	var no: bool = answer.begins_with("No") or answer.begins_with("Your pack is full") or answer.begins_with("Too far") \
			or answer.begins_with("Picked clean") or answer.begins_with("You already") or answer.begins_with("The pack")
	if no:
		return
	match a[0]:
		"drink", "eat", "buy": once(cs, "drink")
		"murk": once(cs, "drink" if answer.begins_with("You drink") else "pickup")
		"heal": once(cs, "med")
		"fill", "forage", "scrap", "scan_dig", "find", "search", "beacon", "beacon_take", "lamp_set", "lamp_take", "cave_rope", "cargo_pick", "cargo_take", "cargo_unrack":
			if cs.load_up or a[0].begins_with("cargo"):
				cs.load_up = false
			once(cs, "pickup")
		"repair", "clean", "ship_lights", "chalk", "cave_cell": once(cs, "press")
		"rope_rig", "cave_tie": once(cs, "rig")
		"cave_untie", "cave_rope_take", "cave_pack_off", "cave_pack_on", "cave_shaft": once(cs, "pickup")
		"say", "ask":
			var s := of(cs)
			if not s.is_empty():
				s["talk"] = 1.4
	if a[0] in ["crew_send", "crew_goto", "crew_hold", "crew_station", "crew_ship"] or a[0] == "crew" and a.size() > 2 and a[2] in ["hold", "goto", "station", "ship"]:
		once(cs, "point")
	elif a[0] == "crew_all" and a.size() > 1:
		once(cs, "wave" if a[1] in ["follow", "come", "keep", "ring"] else "point")


# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	if main == null or main.cs == null:
		return
	var stick = main.get("_stick")
	var going: bool = stick is Vector2 and (stick as Vector2).length() > 0.08
	_cap_still = 0.0 if going or not main.captain.visible else _cap_still + delta
	# the edge of a long drop: he catches himself
	_teeter_t = maxf(0.0, _teeter_t - delta)
	if going and _teeter_t <= 0.0 and main.captain.visible and play.on("ground") and play.ground.slope_ahead < -V3Ground.DOWN_MAX and not play.ground.on_rope:
		if once(main.cs, "teeter"):
			_teeter_t = 12.0
	# the pictures: what is likely soon is fetched first (CaptainSprite.PACKS)
	var p: Vector3 = main.captain.global_position
	var s := of(main.cs)
	if absf(float(s.get("deg", 0.0))) > 14.0:
		CaptainSprite.want_pack["slopes"] = true
	if play.body.hp < 0.6 or play.combat.in_fight() or absf(float(s.get("deg", 0.0))) > 26.0:
		CaptainSprite.want_pack["falls"] = true
	if absf(float(s.get("deg", 0.0))) > 26.0:
		CaptainSprite.want_pack["slides"] = true
	if not play.ground.ropes.is_empty() or Vector2(p.x, p.z).distance_to(CaveSite.mouth()) < 90.0 or play.kit.pack.count("rope") > 0:
		CaptainSprite.want_pack["climb"] = true
		CaptainSprite.want_pack["falls"] = true
	CaptainSprite.want_pack["low"] = true
	CaptainSprite.want_pack["acts"] = true
	if main.get("_parked") and main.sk != null and main.sk.seat != null and Vector2(p.x - main._ship_at.x, p.z - main._ship_at.z).length() < 60.0:
		CaptainSprite.want_pack["ship"] = true          # her ladders and her pilot's chair
