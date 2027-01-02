class_name V3Body
extends Node
## G4 of the gameplay port: the captain's body (Version 2's Vitals + Lifeline rules): water, food, rest, the canteen,
## heat by the hour, injuries and the med kit, health that drains when he neglects himself, death and waking in the
## Brask's bunk. Also the outdoor life around it: pitching a camp (fire, sleep till morning), gathering where the
## ground offers it (creek water, wild roots in the forest, scrap on the debris trail, rock samples with a cutter),
## and trading in Halden (buy supplies from the traders, sell scrap to Kofi and samples to Ivo).
## Real-time rates are Sam's from Version 2: water ~40 min from full in the heat, food ~2 h, rest drains walking.

const CANTEEN_MAX := 3
## Grigor 12-24 05:27Z: "When I am at the river, I should be able to refill with water. Add new flasks or something
## like that." Each water flask he carries holds two more drinks; FILL WATER at the creek fills the canteen and them.
const FLASK_DRINKS := 2


func canteen_max() -> int:
	return CANTEEN_MAX + FLASK_DRINKS * (play.kit.pack.count("flask") if play != null and play.get("kit") != null and play.kit != null else 0)
const CAMP_MIN_FROM_TOWN := 120.0       # no camping inside Halden
const CELL := 24.0                      # gathering spots: one per 24 m square, each comes back after a while
const DEBRIS_A := Vector2(260, -60)
# same price list as Version 2's shop (copied, not read from ShipWear: that script types T20Ship, which preloads the T-20 meshes)
const PRICES := {"meal": 6, "water": 3, "flask": 10, "patch": 18, "coil": 60, "seal": 12, "filter": 25, "battery": 45, "coolant": 15, "clamp": 12, "fuse": 10, "tyre": 40, "belt": 14, "ammo": 15, "chalk": 2, "medkit": 30, "o2can": 22, "cell": 8}
const SELLS := {"scrap": ["kofi", 8], "sample": ["ivo", 20], "survey": ["ivo", 450], "tablet": ["ivo", 600]}

signal died(cause: String)

var main: Node3D
var play: Node
var water := 0.82
var food := 0.74
var rest := 0.9
var canteen := 3
var hp := 1.0
var wound := 0.0                        # 0..1, from cuts and fights; heals about 1 per 100 s
var injury: StringName = &""             # what the sprite shows: &"leg", &"arm", &"bleed", &"tired" ...
var resting := false
var dead := false
var deaths := 0
var last_cause := ""
var air_temp := 31.0
var bad := 0.0                          # how much bad water is in him, 0..1.5: he is sick until it is gone
var bad_wait := 0.0                     # seconds until he feels it
var _sniff := -99.0                     # when he last looked at dirty water (the second press drinks it)
var camp := {}                          # {x, z} when a camp is pitched
var used := {}                          # "kind:cx:cz" -> game hour gathered
var _fade: ColorRect
var _layer: CanvasLayer


## a real injury, to be patched up; the rest (tired, dizzy, headache, sick) only shows in how he stands and walks
const HURTS := [&"leg", &"arm", &"bleed"]


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p


func hours() -> float:
	return play.people.game_hours()


func _cap2() -> Vector2:
	return Vector2(main.captain.global_position.x, main.captain.global_position.z)


func on_foot() -> bool:
	return main.captain.visible


func indoors() -> bool:
	return main.walk_in != null and main.walk_in.cur >= 0


func _moving() -> float:
	var st = main.get("_stick")
	if not on_foot() or not (st is Vector2):
		return 0.0
	var v: float = (st as Vector2).length()
	return 0.0 if v < 0.08 else (1.0 if v > 0.85 else 0.45)


## Halden's dry heat: cool at dawn, 31 in the afternoon, 12 at night; rooms, the rover cab and the Brask are kept at 20
func temp() -> float:
	if play.cave != null and play.cave.inside:
		return play.cave.air_temp()        # cave air: the same 14 C day and night (the cave is a walk-in, not a room)
	if not on_foot() or indoors():
		return 20.0
	if play.surface != null:
		return play.surface._air()
	var h: float = main.hour
	var day := clampf(sin((h - 6.0) / 14.0 * PI), 0.0, 1.0)
	return 12.0 + 19.0 * day


# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	if main == null or play.people == null or dead:
		return
	if not main.time_run:
		return                            # photo mode and frozen test scenes hold the body too
	air_temp = temp()
	var heat := clampf((air_temp - 22.0) / 12.0, 0.0, 1.2)
	var work := _moving()
	if play.kit.working != "":
		work = 0.5
	water = clampf(water - delta * (1.0 + heat * 0.8 + work * 0.9) / 2400.0, 0.0, 1.0)
	food = clampf(food - delta * (1.0 + work * 0.5) / 7200.0 * (_v3().hunger_k() if _v3() != null else 1.0), 0.0, 1.0)
	var chk: bool = play.get("care") != null and play.care.signed_off()       # seen by the medic today: heals faster, tires slower
	wound = maxf(0.0, wound - delta * (0.016 if chk else 0.01))
	if resting and (work > 0.0 or not on_foot() or rest >= 1.0):
		resting = false
		if rest >= 1.0:
			play.note("Rested.")
	if resting:
		rest = clampf(rest + delta / (120.0 if _by_fire() else 200.0), 0.0, 1.0)
	elif not on_foot() or work == 0.0:
		rest = clampf(rest + delta / 2400.0, 0.0, 1.0)
	else:
		rest = clampf(rest - delta * (0.6 + work) * (0.7 if chk else 1.0) / 3600.0, 0.0, 1.0)
	# the galley tap: standing at the Brask's ramp (or flying her) tops the canteen up
	if canteen < canteen_max() and play.kit.brask_near():
		canteen = canteen_max()
		play.note("Canteen filled at the ship's galley tap.")
	_sick(delta)
	_life(delta)
	_injury_tick()


# ------------------------------------------------------------------ bad water (01-01, Grigor: "if it is dirty water ... I
# shouldn't be able to drink it. And if I do, maybe I poison myself, so I should be careful about what I do")
const BAD_ONE := 0.75                   # what one belly full of it does; drinking more adds to it
const BAD_S := 260.0                    # seconds a whole 1.0 of it lasts; half that resting, and clean water helps
const BAD_ODDS := 0.8                   # how often it goes wrong
const BAD_FLOOR := 0.25                 # it makes him weak; by itself it doesn't kill him


func ill() -> bool:
	return bad > 0.0 and bad_wait <= 0.0


func poison(much := BAD_ONE, wait := 18.0) -> void:
	if play.testing.safe:
		return
	bad_wait = wait if bad <= 0.0 else minf(bad_wait, wait)
	bad = minf(bad + much, 1.5)


func _sick(dt: float) -> void:
	if bad <= 0.0:
		return
	if bad_wait > 0.0:
		bad_wait -= dt
		if bad_wait <= 0.0:
			play.note("Your stomach cramps. That water was bad. A med kit cures it; rest and clean water help.")
		return
	bad = maxf(0.0, bad - dt / BAD_S * (2.0 if resting else 1.0))
	water = maxf(0.0, water - dt / 900.0)
	rest = maxf(0.0, rest - dt / 1800.0)
	if hp > BAD_FLOOR:
		hp = maxf(BAD_FLOOR, hp - dt * 0.0040 * minf(bad, 1.0))
	if bad <= 0.0:
		play.note("Your stomach settles. You feel better.")


func _life(dt: float) -> void:
	if play.testing.safe:
		play.testing.well()
		return
	if not on_foot():
		return                             # in the seat or the rover cab nothing reaches him
	var drain := 0.0
	var why := ""
	if water <= 0.01:
		drain += 0.004
		why = "thirst"
	if food <= 0.01:
		drain += 0.0015
		why = why if why != "" else "hunger"
	if wound > 0.02:
		drain += wound * 0.05
		why = "wounds"
	if injury == &"bleed":
		drain += 0.002
		why = "bleeding"
	if drain > 0.0:
		hp -= drain * dt
		if hp <= 0.0:
			die(why)
	elif water > 0.2 and food > 0.2 and hp < 1.0 and not ill():
		hp = minf(1.0, hp + dt * 0.004)


func _injury_tick() -> void:
	# tiredness shows in his walk; a real injury wins over it
	var want: StringName = injury
	if not injury in HURTS:
		want = &"sick" if ill() else &"dizzy" if hp < 0.22 or water < 0.03 else &"tired" if rest < 0.2 else &"headache" if water < 0.12 else &"sick" if food < 0.03 else &""
	injury = want
	if main.cs and main.cs.health != injury:
		main.cs.health = injury


func damage(amount: float, why: String, kind: StringName = &"") -> void:
	if dead or play.testing.safe:
		return
	wound = clampf(wound + amount * 0.5, 0.0, 1.0)
	hp = clampf(hp - amount, 0.0, 1.0)
	if kind != &"":
		injury = kind
	if hp <= 0.0:
		die(why)


func health() -> float:
	var h := hp
	if injury in [&"leg", &"arm", &"bleed"]:
		h = minf(h, 0.75)
	return clampf(h - wound * 0.5, 0.0, 1.0)


## walking pace and running, from injury and tiredness (the kit's load factor multiplies this)
func speed_factor() -> float:
	match injury:
		&"leg":
			return 0.55
		&"tired":
			return 0.85
	return 0.8 if ill() else 1.0


func can_run() -> bool:
	return injury != &"leg" and rest > 0.08 and not ill()


## a short list of what is wrong right now, warn first ([name, warn])
func effects() -> Array:
	var out := []
	match injury:
		&"leg": out.append(["Sprained ankle", true])
		&"arm": out.append(["Hurt arm", true])
		&"bleed": out.append(["Bleeding", true])
	if wound > 0.05:
		out.append(["Cut", true])
	if ill():
		out.append(["Sick from bad water", true])
	if water < 0.35:
		out.append(["Thirsty", true])
	if food < 0.3:
		out.append(["Hungry", true])
	if rest < 0.3:
		out.append(["Tired", true])
	if hp < 0.35:
		out.append(["Weak", true])
	if _v3() != null and _v3().well_fed():
		out.append(["Well fed", false])
	if play.get("care") != null and play.care.signed_off():
		out.append(["Fit", false])
	if air_temp >= 30.0:
		out.append(["Hot", false])
	elif air_temp <= 13.0:
		out.append(["Cold", false])
	if play.on("surface"):
		out.append_array(play.surface.effects())
	return out


# ------------------------------------------------------------------ death: black, then the bunk
func die(why: String) -> void:
	if dead or play.testing.safe:
		return
	dead = true
	deaths += 1
	last_cause = why
	hp = 0.0
	play.kit.stop_work("")
	died.emit(why)
	play.note("You died: %s." % why)
	if _layer == null:
		_layer = CanvasLayer.new()
		_layer.layer = 60
		add_child(_layer)
		_fade = ColorRect.new()
		_fade.color = Color(0, 0, 0, 0)
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
		_layer.add_child(_fade)
	var tw := create_tween()
	if play.on("moves") and main.cs != null and main.cs.draws("faint") and main.captain.visible:
		tw.tween_interval(1.6)               # he goes down first
	tw.tween_property(_fade, "color:a", 1.0, 0.7)
	tw.tween_callback(respawn)
	tw.tween_interval(0.8)
	tw.tween_property(_fade, "color:a", 0.0, 1.2)


## wake in the Brask's bunk and step out of her ramp (decks come with the world thread's phase 4)
func respawn() -> void:
	var at: Vector3
	if main.aloft.on:                        # she is in the air with him: he comes to on her deck
		at = main.captain.position
	elif main._parked:
		at = play.kit.ramp() + Vector3(-1.5, 0, 1.0)
	else:
		at = Vector3(-20, 0, 34)
	main.captain.position = Vector3(at.x, main.ground.height_at(at.x, at.z), at.z)
	main.captain.visible = true
	water = maxf(water, 0.6)
	food = maxf(food, 0.5)
	rest = maxf(rest, 0.8)
	wound = 0.0
	injury = &""
	bad = 0.0
	bad_wait = 0.0
	resting = false
	hp = 0.6
	dead = false
	main.hour = fmod(main.hour + 6.0, 24.0)
	play.note("You wake in your bunk aboard the ship. It is %s." % play.clock_text())
	play.save_now()


# ------------------------------------------------------------------ eat, drink, rest, heal
func drink() -> String:
	if canteen > 0:
		canteen -= 1
		water = minf(1.0, water + 0.34)
		if ill():
			bad = maxf(0.01, bad - 0.12)
		return "Drank from the canteen (%d left)." % canteen
	if play.kit.pack.take("water", 1) > 0:
		water = minf(1.0, water + 0.4)
		return "Drank a water bottle."
	return "Nothing to drink. Fill the canteen at the creek or the ship's tap."


func eat() -> String:
	if play.kit.pack.take("stew", 1) > 0:
		food = minf(1.0, food + 0.5)
		return "Ate a packed bowl from the camp fire. Still good."
	if play.kit.pack.take("meal", 1) > 0:
		food = minf(1.0, food + 0.4)
		return "Ate a ration pack."
	if play.kit.pack.take("forage", 1) > 0:
		food = minf(1.0, food + 0.18)
		water = minf(1.0, water + 0.04)
		return "Chewed some wild roots. Bitter, but filling."
	return "Nothing to eat in your pack."


func start_rest() -> String:
	if rest >= 0.97:
		return "Not tired."
	resting = true
	return "Resting by the fire. Move to stop." if _by_fire() else "Resting. Move to stop."


func heal() -> String:
	if wound < 0.02 and not injury in HURTS and bad <= 0.0:
		return "Nothing to patch up."
	if play.kit.pack.take("medkit", 1) <= 0:
		return "No med kit in your pack. There is one in the ship's gear locker."
	var belly := bad > 0.0 and wound < 0.02 and not injury in HURTS
	wound = 0.0
	bad = 0.0
	bad_wait = 0.0
	if injury in [&"leg", &"arm", &"bleed", &"sick"]:
		injury = &""
	hp = minf(1.0, hp + 0.25)
	return "The tablets work fast. Your stomach settles." if belly else "Cleaned and bound. Better."


## 1 = he kneels (resting, by the fire, at work): the valley asks this through play.stance()
func stance() -> int:
	return 1 if resting else 0


# ------------------------------------------------------------------ camp
func can_camp() -> bool:
	if not on_foot() or indoors() or not camp.is_empty() and (_v3() == null or _camp_pos().distance_to(main.captain.global_position) < 150.0):
		return false                           # one camp at a time; one left far behind is given up for the new one
	if _v3() != null and _v3().phase in ["look", "down"]:
		return false
	var p := _cap2()
	var town: Rect2 = ValleyMap.OUTPOST.grow(CAMP_MIN_FROM_TOWN)
	if town.has_point(p) or p.distance_to(ValleyMap.PAD) < 70.0:
		return false
	var k: Color = main.ground.kinds_at(p.x, p.y)
	return k.g < 0.05 and not main.ground.lava_near(p.x, p.y, 9.0)


## the camp itself (kit, crew at work, cooking, power) is V3Camp now; `camp` here stays the word that there is one
func _v3():
	return play.camp if play != null and play.get("camp") != null and play.on("camp") else null


## the camp kit round the fire: [piece, x, z] from the fire (camera side is south-west: the kit stands north-east)
const CAMP_KIT := [["cmp_tent", 2.6, -2.6], ["cmp_lantern", -1.0, -2.2], ["cmp_chair", 1.6, 0.4], ["cmp_case", 3.4, -0.4]]


func pitch_camp() -> String:
	if not can_camp():
		return "Not here." if camp.is_empty() else "You already have a camp."
	if _v3() != null:
		return _v3().pitch()
	var p: Vector2 = _cap2() + main.captain.facing * 2.6
	camp = {"x": p.x, "z": p.y, "t": hours(), "s": 1.0}
	# the kit goes to whichever side keeps the tent clear of where he stands
	var me := _cap2() - p
	if me.distance_to(Vector2(CAMP_KIT[0][1], CAMP_KIT[0][2])) < 3.4:
		camp["s"] = -1.0
	_show_camp()
	return "Camp pitched: a ring of stones and a small fire, the tent up behind it, a lantern on its pole."


func strike_camp() -> String:
	if camp.is_empty():
		return ""
	if _v3() != null:
		return _v3().strike()
	camp = {}
	main.pieces.drop_chunk("camp")
	_tent_solid(false)
	return "Camp struck. Fire out, tent rolled, stones scattered."


func _show_camp() -> void:
	if _v3() != null:
		_v3().restore()
		return
	main.pieces.drop_chunk("camp")
	if camp.is_empty():
		return
	var x: float = camp["x"]
	var z: float = camp["z"]
	main.pieces.begin_chunk("camp")
	main.pieces.add("camp_fire", Vector3(x, main.ground.height_at(x, z), z), 0.8)
	# the camp kit (world round 10 pieces): set away from the camera side so nothing stands between him and the view
	for e in CAMP_KIT:
		if not main.pieces.has(e[0]):
			continue
		var o := _kit_off(e)
		var ex: float = x + o.x
		var ez: float = z + o.y
		main.pieces.add(e[0], Vector3(ex, main.ground.height_at(ex, ez), ez), 1.0)
	main.pieces.end_chunk()
	_tent_solid(true)


## a kit piece's offset from the fire (mirrored east-west when the camp's side "s" is -1)
func _kit_off(e: Array) -> Vector2:
	return Vector2(float(e[1]) * float(camp.get("s", 1.0)), float(e[2]))


## the tent stands where nobody walks through it
var _tent_rect = null
func _tent_solid(on: bool) -> void:
	var sl: Array = main.scatter.solids
	if _tent_rect != null:
		sl.erase(_tent_rect)
		_tent_rect = null
	if on and not camp.is_empty() and main.pieces.has("cmp_tent"):
		var t := Vector2(float(camp["x"]), float(camp["z"])) + _kit_off(CAMP_KIT[0])
		_tent_rect = Rect2(t.x - 1.2, t.y - 1.2, 2.4, 2.4)
		sl.append(_tent_rect)


func _camp_pos() -> Vector3:
	var x: float = camp["x"]
	var z: float = camp["z"]
	return Vector3(x, main.ground.height_at(x, z), z)


func _by_fire() -> bool:
	if _v3() != null and not _v3().lit():
		return false
	return not camp.is_empty() and on_foot() and _camp_pos().distance_to(main.captain.global_position) < 5.0


## sleep at the camp (or aboard): at night, till 06:30; by day, a two-hour nap. Water and food dip a little.
func sleep() -> String:
	var h: float = main.hour
	var night := h >= 19.0 or h < 5.0
	var add: float = (fmod(30.5 - h, 24.0)) if night else 2.0
	main.hour = fmod(h + add, 24.0)
	if night and h >= 19.0:
		play.day += 1
	rest = 1.0
	resting = false
	water = maxf(0.0, water - 0.08 * add / 8.0)
	food = maxf(0.0, food - 0.1 * add / 8.0)
	wound = maxf(0.0, wound - 0.3)
	play.save_now()
	return ("You sleep till morning. %s." if night else "A short nap. %s.") % play.clock_text()


func lamps() -> Array:
	if camp.is_empty() or _v3() != null:
		return []
	var flick := 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.011) * sin(Time.get_ticks_msec() * 0.0037)
	var out := [[_camp_pos() + Vector3(0, 0.6, 0), Color(1.0, 0.55, 0.22) * 1.4 * flick, 11.0, 0.35]]     # matched to the clearing camp fire (12-20)
	if main.pieces.has("cmp_lantern"):
		var lo := _kit_off(CAMP_KIT[1])
		var lp := _camp_pos() + Vector3(lo.x + 0.4 * float(camp.get("s", 1.0)), 1.7, lo.y)     # the lamp hangs off the pole's arm (as at the survey camp)
		out.append([lp, Color(1.0, 0.72, 0.40) * 0.9, 7.0, 0.0])
	return out


# ------------------------------------------------------------------ gathering (context actions on his own ring)
func _cell(kind: String) -> String:
	var p := _cap2()
	return "%s:%d:%d" % [kind, int(floor(p.x / CELL)), int(floor(p.y / CELL))]


func _cell_ready(kind: String, again: float) -> bool:
	var k := _cell(kind)
	return not used.has(k) or hours() - float(used[k]) >= again


func _near_debris() -> bool:
	var p := _cap2()
	var b := ValleyMap.WRECK - Vector2(48, 14)
	var t := clampf((p - DEBRIS_A).dot(b - DEBRIS_A) / (b - DEBRIS_A).length_squared(), 0.0, 1.0)
	return p.distance_to(DEBRIS_A.lerp(b, t)) < 22.0 and t > 0.3


func near_water(r := 3.0) -> bool:
	var p := _cap2()
	if main.ground.kinds_at(p.x, p.y).g > 0.06:
		return true
	for i in 8:
		var q := p + Vector2.from_angle(TAU * i / 8.0) * r
		if main.ground.kinds_at(q.x, q.y).g > 0.06:
			return true
	return false


## the water within reach: WaterKind.CLEAN, DIRTY, NONE or "". Halden's well is clean
func drink_here() -> String:
	var p := _cap2()
	if play.ideas != null and play.ideas.well_near(p):
		return WaterKind.CLEAN
	if play.cave != null and play.cave.inside:
		return ""
	return WaterKind.reach(main, p)["what"]


func sniffed() -> bool:
	return Time.get_ticks_msec() * 0.001 - _sniff < 12.0


func gather_options() -> Array:
	var out := []
	if not on_foot() or indoors():
		return out
	var p := _cap2()
	var k: Color = main.ground.kinds_at(p.x, p.y)
	# Grigor NOTE 12-24 15:08Z "I'm at the river, I don't see an action to gather water": it hid while the canteen was
	# full, and showed only standing in the water. Now on the bank too (3 m), and full = drink here.
	# 01-01: only water that can be drunk. Dirty water says so, takes two presses, and never goes into the canteen
	var w := drink_here()
	if w == WaterKind.DIRTY:
		out.append(["DRINK ANYWAY" if sniffed() else "MURKY WATER", "murk", false])
	elif w == WaterKind.CLEAN:
		if canteen < canteen_max():
			out.append(["FILL WATER %d/%d" % [canteen, canteen_max()], "fill", true])
		else:
			out.append(["DRINK HERE", "fill", water < 0.9])
	if k.r > 0.5 and _cell_ready("forage", 24.0):
		out.append(["FORAGE ROOTS", "forage", false])
	if _near_debris() and _cell_ready("scrap", 48.0):
		out.append(["GATHER SCRAP", "scrap", false])
	if k.b > 0.5 and _cell_ready("sample", 72.0):
		out.append(["CHIP A SAMPLE", "sample", false])
	return out


func gather(kind: String) -> String:
	match kind:
		"murk":
			if not sniffed():
				_sniff = Time.get_ticks_msec() * 0.001
				return "Brown, still and it smells. Drinking this could make you sick."
			_sniff = -99.0
			water = minf(1.0, water + 0.25)
			if randf() < BAD_ODDS:
				poison()
			return "You drink. It tastes of mud and rot."
		"fill":
			if drink_here() != WaterKind.CLEAN:
				return "No clean water here."
			if ill():
				bad = maxf(0.01, bad - 0.12)
			if canteen >= canteen_max():
				water = minf(1.0, water + 0.25)
				return "You drink from the %s. Cold, and good." % ("creek" if near_water() else "well")
			canteen = canteen_max()
			water = minf(1.0, water + 0.15)
			var fl: int = play.kit.pack.count("flask")
			return ("Canteen and %s filled at the %s (%d drinks). You drink deep while you're here." % ["flask" if fl == 1 else "%d flasks" % fl, "creek" if near_water() else "well", canteen]) if fl > 0 \
				else "Canteen filled at the %s (%d drinks). You drink deep while you're here." % ["creek" if near_water() else "well", canteen]
		"forage":
			if not _cell_ready("forage", 24.0):
				return "Picked clean."
			var n := 1 + int(fmod(abs(hash(_cell("forage"))), 2.0))
			var got: int = play.kit.pack.add("forage", n)
			if got <= 0:
				return "Your pack is full."
			used[_cell("forage")] = hours()
			return "You dig up %d bunch%s of wild roots." % [got, "" if got == 1 else "es"]
		"scrap":
			if not _cell_ready("scrap", 48.0):
				return "Nothing worth carrying left here."
			if play.kit.pack.add("scrap", 1) <= 0:
				return "Your pack is full."
			used[_cell("scrap")] = hours()
			return "A good piece of scrap metal. Kofi at the garage buys these."
		"sample":
			if not _cell_ready("sample", 72.0):
				return "You already chipped here."
			var key := _cell("sample")
			return play.kit.start_job("cut", "sample", func():
				if play.kit.pack.add("sample", 1) > 0:
					used[key] = hours()
					play.note("Sample case filled with banded rock. Ivo at the office pays for these.")
				else:
					play.note("Your pack is full."))
	return ""


# ------------------------------------------------------------------ trading
func trade_items(pr: Dictionary) -> Array:
	var out := []
	var id: String = pr.get("id", "")
	if pr.get("role", "") == "Trader":
		for it in ["meal", "water", "flask", "medkit", "chalk", "cell", "patch", "seal", "filter", "coil", "battery", "coolant", "clamp", "fuse", "tyre", "belt", "o2can"]:
			out.append(["BUY %s · %d cr" % [Items.name_of(it).to_upper(), price(it)], "buy:%s:%s" % [it, id], false])
	for it in SELLS:
		if SELLS[it][0] == id and play.kit.pack.count(it) > 0:
			out.append(["SELL %d %s · %d cr" % [play.kit.pack.count(it), Items.name_of(it).to_upper(), int(SELLS[it][1]) * play.kit.pack.count(it)], "sell:%s:%s" % [it, id], true])
	return out


## what it costs him today: Halden's traders remember what his crew did (V3Ideas.price_k)
func price(it: String) -> int:
	return int(round(float(PRICES[it]) * (play.ideas.price_k() if play.ideas != null else 1.0)))


func buy(it: String) -> String:
	if not PRICES.has(it):
		return "Not sold here."
	var cost := price(it)
	if play.jobs.credits < cost:
		return "Not enough credits (%d needed, you have %d)." % [cost, play.jobs.credits]
	if play.kit.pack.add(it, 1) <= 0:
		if play.kit.brask.supplies.add(it, 1) <= 0:
			return "No room in your pack or aboard."
		play.jobs.credits -= cost
		return "Bought %s for %d cr. Your pack is full, so it goes to the ship's shelf." % [Items.name_of(it), cost]
	play.jobs.credits -= cost
	return "Bought %s for %d cr (%d left)." % [Items.name_of(it), cost, play.jobs.credits]


func sell(it: String, who: String) -> String:
	if not SELLS.has(it) or SELLS[it][0] != who:
		return ""
	var n: int = play.kit.pack.take(it, 99)
	if n <= 0:
		return ""
	var pay: int = int(SELLS[it][1]) * n
	play.jobs.credits += pay
	play.people.bump(play.people.by_id[who], 2.0)
	return "Sold %d %s for %d cr." % [n, Items.name_of(it), pay]


# ------------------------------------------------------------------ for the interface
func self_items() -> Array:
	var out := []
	if not on_foot():
		return out
	out.append_array(gather_options())
	if canteen > 0 or play.kit.pack.count("water") > 0:
		out.append(["DRINK", "drink", water < 0.35])
	if play.kit.pack.count("meal") > 0 or play.kit.pack.count("forage") > 0 or play.kit.pack.count("stew") > 0:
		out.append(["EAT", "eat", food < 0.3])
	if wound > 0.02 or injury in [&"leg", &"arm", &"bleed"]:
		out.append(["USE MED KIT", "heal", true])
	if rest < 0.97 and not resting:
		out.append(["REST", "rest", false])
	if can_camp():
		out.append(["PITCH CAMP", "camp", false])
	return out


func markers() -> Array:
	if camp.is_empty() or not on_foot() or _v3() != null:
		return []
	var cp := _camp_pos()
	if cp.distance_to(main.captain.global_position) > 6.0:
		return []
	return [{"title": "Camp", "key": "camp", "pos": cp + Vector3(0, 1.4, 0), "icon": "fire", "r": 6.0,
		"items": [["SLEEP", "sleep", true], ["REST BY THE FIRE", "rest", false], ["STRIKE CAMP", "camp_strike", false]]}]


## extra items on the Brask's ramp marker: sleep aboard
func ship_items() -> Array:
	return [["SLEEP ABOARD", "sleep", false]]


func status() -> Dictionary:
	return {"water": water, "food": food, "rest": rest, "health": health(), "canteen": canteen, "canteen_max": canteen_max(),
		"temp": air_temp, "injury": String(injury) if injury in HURTS else "", "effects": effects(), "resting": resting, "camp": not camp.is_empty(),
		"deaths": deaths}


func press(id: String) -> String:
	var a := id.split(":")
	match a[0]:
		"drink": return drink()
		"eat": return eat()
		"rest": return start_rest()
		"heal": return heal()
		"camp": return pitch_camp()
		"camp_strike": return strike_camp()
		"sleep": return sleep()
		"fill", "murk", "forage", "scrap", "sample": return gather(a[0])
		"buy": return buy(a[1])
		"sell": return sell(a[1], a[2] if a.size() > 2 else "")
	return ""


# ------------------------------------------------------------------ save
func save_state() -> Dictionary:
	return {"water": water, "food": food, "rest": rest, "canteen": canteen, "hp": hp, "wound": wound,
		"injury": String(injury), "deaths": deaths, "camp": camp.duplicate(), "used": used.duplicate(),
		"bad": bad, "bad_wait": bad_wait}


func load_state(d) -> void:
	if not (d is Dictionary):
		return
	water = float(d.get("water", water))
	food = float(d.get("food", food))
	rest = float(d.get("rest", rest))
	canteen = int(d.get("canteen", canteen))
	hp = float(d.get("hp", hp))
	wound = float(d.get("wound", 0.0))
	injury = StringName(String(d.get("injury", "")))
	deaths = int(d.get("deaths", 0))
	bad = float(d.get("bad", 0.0))
	bad_wait = float(d.get("bad_wait", 0.0))
	camp = (d.get("camp", {}) as Dictionary).duplicate()
	used = (d.get("used", {}) as Dictionary).duplicate()
	if not camp.is_empty():
		_show_camp.call_deferred()
