extends Node
class_name V3Roles
## The Brask's crew of seven and what each of them is for (Grigor 12-21 23:21-23:26Z): every one has a PRIMARY role
## at full strength and a SECONDARY role as a backup at about half strength, shown by one item they carry tabbed in
## that department's colour (lose the item, lose the backup). The away team is Odile and Mira (the general hands, who
## keep their ship jobs), Sefu (medic), Rook (driver-mechanic) and Kaia (surveyor); Ines and Tomas stay with the Brask.
## Rook and Kaia are military specialists, Sefu is a trained combat medic.
##
## Slice abilities (the Halden job + Lowhollow): the team decided small things happen on their own and big ones wait
## for his order.
##   ON THEIR OWN  Sefu (or Mira, first aid at half strength) sees to his wounds and sprains when he stands still, and
##                 gets downed crew back up (Sefu under fire too: combat medic; he also steadies the others, so a man
##                 going down doesn't shake their aim). Kaia reads tracks (Kesh's prints on the find job), spots Scour
##                 ground before they see him, and calls the way on in the cave. Odile rigs a rope with him at the pit
##                 or the ledge, in half the time, with her own line if he has none.
##   ON HIS ORDER  Odile carries a downed crewmate back to the Brask (her ring: CARRY <NAME> TO THE SHIP). Rook brings
##                 the rover to him, under fire if need be (his ring, or the captain's own ring in a fight).
##   MILITARY      Rook and Kaia shoot straighter and quicker and are harder to hit (they use the ground).
## Outfits by situation (sprites: world thread): outfit_of(name) -> "clothes" | "suit" | "hazmat".

const ROSTER := {
	"Ines": {"full": "Ines Varga", "role": "Pilot", "skill": "pilot", "dept": "Flight",
		"does": "Flies the ship, flies her to your marker, picks safe landing spots, reads the weather.",
		"backup": "Navigator", "backup_skill": "navigator", "backup_does": "Plots routes, keeps the charts, reads the ship's scan.",
		"item": "map case", "away": false, "field": "orbital mechanics"},
	"Tomas": {"full": "Tomas Brell", "role": "Engineer", "skill": "engineer", "dept": "Engineering",
		"does": "Keeps the burners, pods, power and hull running and fixes ship wear.",
		"backup": "Mechanic", "backup_skill": "mechanic", "backup_does": "Repairs the rover and small machines when Rook is out.",
		"item": "driving gloves", "away": false, "field": "plasma and power"},
	"Odile": {"full": "Odile Marr", "role": "Loadmaster", "skill": "loadmaster", "dept": "Cargo",
		"does": "Loads and unloads cargo, works the ramp and tie-downs, carries heavy loads, rigs ropes in the field.",
		"backup": "Relief pilot", "backup_skill": "pilot", "backup_does": "Flies the ship if Ines is down or off watch.",
		"item": "flight helmet", "away": true, "field": "materials"},
	"Mira": {"full": "Mira Castell", "role": "Field specialist", "skill": "field", "dept": "Expedition",
		"does": "Checks suits and air, reads hazards like bad air and spores, knows what's safe to touch or eat.",
		"backup": "First aid", "backup_skill": "medic", "backup_does": "Patches wounds and sprains when Sefu is busy or down.",
		"item": "med pouch", "away": true, "field": "chemistry and ecology"},
	"Sefu": {"full": "Sefu Achterberg", "role": "Medic", "skill": "medic", "dept": "Medical", "combat_medic": true,
		"does": "Treats injuries, revives downed crew (under fire too: combat medic), keeps the med stores.",
		"backup": "Field scientist", "backup_skill": "field", "backup_does": "Takes samples and identifies life and finds.",
		"item": "sample satchel", "away": true, "field": "physiology"},
	"Rook": {"full": "Rook Osei", "role": "Driver-mechanic", "skill": "mechanic", "dept": "Expedition", "military": true,
		"does": "Drives the rover (under fire too) and fixes it, the landing gear and field machines.",
		"backup": "Engineer's helper", "backup_skill": "engineer", "backup_does": "A second pair of hands on ship repairs.",
		"item": "tool roll", "away": true, "field": "control maths"},
	"Kaia": {"full": "Kaia Lund", "role": "Surveyor", "skill": "surveyor", "dept": "Expedition", "military": true,
		"does": "Scans and maps the ground, finds minerals and ruins, reaches further with the scanner.",
		"backup": "Scout", "backup_skill": "scout", "backup_does": "Goes ahead, reads tracks, finds a way through rough ground and caves.",
		"item": "binoculars", "away": true, "field": "geophysics"},
}
const AWAY := ["Odile", "Mira", "Sefu", "Rook", "Kaia"]
const SHIP := ["Ines", "Tomas"]
## department tab colours (V2 crew design), for the backup items and the interface
const DEPT := {"Flight": Color(0.42, 0.52, 0.66), "Engineering": Color(0.66, 0.36, 0.24), "Cargo": Color(0.78, 0.6, 0.24),
	"Medical": Color(0.24, 0.6, 0.58), "Expedition": Color(0.5, 0.56, 0.3)}
## the department each backup item's tab shows (its secondary role's department)
const BACKUP_DEPT := {"Ines": "Expedition", "Tomas": "Expedition", "Odile": "Flight", "Mira": "Medical", "Sefu": "Expedition",
	"Rook": "Engineering", "Kaia": "Expedition"}

const TREAT_S := 5.0          # Sefu patching him up; first aid (half strength) takes twice as long and does half
const REVIVE_S := 4.0
const REACH_FIGHT := 4.0       # in a fight a medic only helps who is this close, unless ordered (m)
const TREAT_R := 25.0         # a medic this close comes over on their own
const TOUCH := 1.4
const CARRY_SPEED := 1.4
const SCOUT_CAMP_R := 80.0    # Kaia reads Scour ground this far out (half strength: half as far)
const SHAKEN_S := 6.0

var main: Node3D
var play: Node
var has_item := {}            ## name -> false once the backup item is lost (absent = carried)
var task := {}                ## name -> {kind: treat|revive|carry|rover, who, t, stage}
var shaken := {}              ## name -> seconds their aim is shaken (a crewmate went down, no Sefu to steady them)
var outfit := {}              ## name -> clothes | suit | hazmat
var said := {}                ## line key -> game clock it was said (once-only lines and cooldowns)
var _clock := 0.0
var _look_t := 0.0
var _still_t := 0.0
var rope_by := {}             ## "pit" | "ledge" -> "Odile" when her line hangs there
var odile_load := Items.Store.new("Odile's pack", 12)   ## what Odile carries for him (TAKE SOME WEIGHT)
const SCOUT_AHEAD := 30.0     # Kaia goes this far ahead, looks, reports, comes back
const SCOUT_EYE := 3.0        # m: she finds herself a spot to look over the low things
const SCOUT_S := 30.0         # gives up and reports from where she is after this long
signal outfit_changed(n: String, o: String)


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	name = "Roles"


# ------------------------------------------------------------------ who does what
func info(n: String) -> Dictionary:
	var r: Dictionary = ROSTER.get(n, {})
	if r.is_empty():
		return {}
	return {"name": n, "full": r["full"], "role": r["role"], "does": r["does"], "backup": r["backup"],
		"backup_does": r["backup_does"], "item": r["item"], "has_item": has_item.get(n, true), "dept": r["dept"],
		"tab": DEPT[BACKUP_DEPT[n]], "colour": DEPT[r["dept"]], "away": r["away"], "military": r.get("military", false),
		"combat_medic": r.get("combat_medic", false), "field": r["field"], "outfit": outfit_of(n)}


func role_of(n: String) -> String:
	return ROSTER.get(n, {}).get("role", "")


## how good they are at a skill: 1 their primary, 0.5 their backup (while they carry its item), else 0.
## Rook and Kaia are military: they read ground and tracks like scouts.
func skill(n: String, sk: String) -> float:
	var r: Dictionary = ROSTER.get(n, {})
	if r.is_empty():
		return 0.0
	if r["skill"] == sk:
		return 1.0
	if sk == "scout" and r.get("military", false):
		return 1.0 if n == "Kaia" else 0.5
	if r["backup_skill"] == sk and has_item.get(n, true):
		return 0.5
	return 0.0


func military(n: String) -> bool:
	return ROSTER.get(n, {}).get("military", false)


## out with him (on an order, on foot, not down, not busy with a task of their own unless it is this one)
func _free(n: String) -> bool:
	if play.crew == null or not play.crew.orders.has(n):
		return false
	var c: Dictionary = play.crew.members().get(n, {})
	if c.is_empty() or c["state"] != "order" or not (c["node"] as Node3D).visible or play.crew.flown.has(n):
		return false
	return not _down(n)


func _down(n: String) -> bool:
	return play.combat != null and play.combat.crew_down.has(n)


func _dist(n: String) -> float:
	var nd: Node3D = play.crew.node_of(n)
	return INF if nd == null else Vector2(nd.global_position.x, nd.global_position.z).distance_to(_cap2())


func _cap2() -> Vector2:
	var p: Vector3 = main.captain.global_position
	return Vector2(p.x, p.z)


## the best one out there for a skill, within reach of him: [name, strength] or ["", 0]
func best(sk: String, reach := TREAT_R, busy_ok := false) -> Array:
	var bn := ""
	var bs := 0.0
	for n in AWAY:
		var s := skill(n, sk)
		if s <= bs or not _free(n) or _dist(n) > reach or (task.has(n) and not busy_ok):
			continue
		bn = n
		bs = s
	return [bn, bs]


func _say(n: String, t: String) -> void:
	play.crew._say(n, t)


func _once(key: String, cool := 1e9) -> bool:
	if _clock - float(said.get(key, -1e9)) < cool:
		return false
	said[key] = _clock
	return true


## where something lies as he sees it on screen ("up and to the left")
func way(d: Vector2) -> String:
	return play.screen_way(d)


# ------------------------------------------------------------------ the frame
func _process(delta: float) -> void:
	if play == null or play.crew == null:
		return
	delta = minf(delta, 0.1)
	_clock += delta
	for n in task.keys():
		_run(n, delta)
	for n in shaken.keys():
		shaken[n] = float(shaken[n]) - delta
		if float(shaken[n]) <= 0.0:
			shaken.erase(n)
	_still_t = _still_t + delta if play.crew.cap_spd < 0.3 else 0.0
	_look_t -= delta
	if _look_t > 0.0:
		return
	_look_t = 0.4
	_outfits()
	if not main.captain.visible or (play.body != null and play.body.dead):
		return
	_medic_look()
	_scout_look()


# ------------------------------------------------------------------ the medic (small: on their own)
func _hurt() -> bool:
	var b = play.body
	return b != null and (b.wound > 0.02 or b.injury in [&"leg", &"arm", &"bleed"])


## the plan map has them on a spot: they don't leave it for a job of their own (Grigor 12-25: "holding their spot ... and
## wait there for next phase"); a job he gives them himself still goes
func _posted(n: String) -> bool:
	return play.combat != null and play.combat.plan_has(n)


func _medic_look() -> void:
	# while a plan runs, waiting for his signal counts as a fight: nobody walks across the camp to patch a scratch
	var fight: bool = play.combat != null and (play.combat.in_fight() or play.combat.plan != null)
	# downed crew first. In a fight nobody goes on their own: Sefu stays back and says who is down (Grigor 12-24: "does not
	# go into combat to save anybody ... unless I tell them so"); whoever is within reach of Sefu is still patched up
	if play.combat != null:
		for dn in play.combat.crew_down:
			if _task_on(dn):
				continue
			var m := ["", 0.0]
			for n in AWAY:
				if n == dn or not _free(n) or task.has(n) or _posted(n) or _dist(n) > 60.0:
					continue
				var s := skill(n, "medic")
				if s <= 0.0 or (fight and not ROSTER[n].get("combat_medic", false)):
					continue
				if fight and play.crew.node_of(n).global_position.distance_to(play.crew.node_of(dn).global_position) > REACH_FIGHT:
					if _once("down_" + dn, 25.0):
						_say(n, "%s's down! Say the word and I'll go." % dn)
					continue
				if s > float(m[1]):
					m = [n, s]
			if m[0] != "":
				task[m[0]] = {"kind": "revive", "who": dn, "t": 0.0, "k": m[1]}
				_say(m[0], "Hang on, %s, I'm coming!" % dn if fight else "I've got you, %s." % dn)
	# Grigor NOTE 12-24 04:47Z: the medic can heal himself. Once the shooting stops, whoever took hits (still on their
	# feet) gets patched: Sefu sees to the others, and to himself when it's him (first aid, Mira, if he's busy).
	if not fight and play.combat != null:
		for hn in AWAY:
			if int(play.combat.crew_hits.get(hn, 0)) <= 0 or _down(hn) or _task_on(hn) or play.crew.node_of(hn) == null:
				continue
			var med := ["", 0.0]
			for n2 in AWAY:
				if not _free(n2) or task.has(n2) or _dist(n2) > 60.0:
					continue
				var s2 := skill(n2, "medic")
				if s2 > float(med[1]):
					med = [n2, s2]
			if med[0] == "" or not _once("patch_" + hn, 15.0):
				continue
			task[med[0]] = {"kind": "patch", "who": hn, "t": 0.0, "k": med[1]}
			_say(med[0], "Hold still, %s. Let me see that." % hn if med[0] != hn else "Give me a second. Patching myself up.")
	if not _hurt() or _task_on("captain"):
		return
	var b2 := best("medic")
	if b2[0] == "" or _posted(b2[0]):
		return
	if fight and (not ROSTER[b2[0]].get("combat_medic", false) or _dist(b2[0]) > REACH_FIGHT):
		return                                     # in a fight he comes to Sefu, or tells Sefu to come
	if not _once("treat_" + b2[0], 20.0):
		return
	task[b2[0]] = {"kind": "treat", "who": "captain", "t": 0.0, "k": b2[1]}
	var what: String = {&"leg": "that ankle", &"arm": "that arm", &"bleed": "that bleeding"}.get(play.body.injury, "those cuts")
	_say(b2[0], ("Stand still a moment, Captain. Let me see %s." if b2[1] >= 1.0 else "I'm no Sefu, but let me look at %s.") % what)


func _task_on(who: String) -> bool:
	for n in task:
		if task[n].get("who", "") == who:
			return true
	return false


## a role task's goal for the crew step (null: their own order). V3Crew asks every frame.
func goal(n: String) -> Variant:
	var t: Dictionary = task.get(n, {})
	if t.is_empty():
		return null
	match t["kind"]:
		"treat":
			return main.captain.global_position
		"revive", "patch":
			if t["who"] == n:
				return (play.crew.node_of(n) as Node3D).global_position    # his own: right where he stands
			var nd: Node3D = play.crew.node_of(t["who"])
			return nd.global_position if nd != null else null
		"carry":
			if t.get("stage", "") == "carry":
				return play.crew._ramp(t["who"])
			var nd2: Node3D = play.crew.node_of(t["who"])
			return nd2.global_position if nd2 != null else null
		"rover":
			return _rover_door(n)
		"scout":
			return t["at"] if t.get("stage", "") == "go" else main.captain.global_position
		"check":
			return _rover_door(n)
		"do", "dress", "idea", "ask", "rope":
			return t["at"]
	return null


## the speed limit a task puts on them (carrying someone: a heavy walk), 0 = none
func pace_limit(n: String) -> float:
	var t: Dictionary = task.get(n, {})
	if t.get("kind", "") == "ask" and (t["who"] == "ask_lead" or _dist(n) < 12.0):
		return 3.0 if t["who"] == "ask_lead" else 2.3      # an errand starts and ends at a walk; leading, he has to keep up
	return CARRY_SPEED if t.get("kind", "") == "carry" and t.get("stage", "") == "carry" else 0.0


## kneeling at work (treating, reviving, lifting)
func kneeling(n: String) -> bool:
	var t: Dictionary = task.get(n, {})
	return not t.is_empty() and float(t.get("t", 0.0)) > 0.0 and t.get("stage", "") != "carry"


func _near(n: String, p: Vector3, r := TOUCH) -> bool:
	var nd: Node3D = play.crew.node_of(n)
	return nd != null and Vector2(nd.global_position.x - p.x, nd.global_position.z - p.z).length() <= r


func _run(n: String, delta: float) -> void:
	var t: Dictionary = task[n]
	if _down(n) or (not play.crew.orders.has(n) and not t.get("stage", "") in ["drive", "board"]):
		_drop(n)
		return
	var k := float(t.get("k", 1.0))
	match t["kind"]:
		"treat":
			if not _hurt():
				_drop(n)
				return
			# he has to stand still for it; walking off, they keep after him and pick up where they left off
			if _near(n, main.captain.global_position, TOUCH + 0.4) and play.crew.cap_spd < 0.3:
				t["t"] = float(t["t"]) + delta
				var nd: Node3D = play.crew.node_of(n)
				var cs: CaptainSprite = play.crew.members()[n]["cs"]
				cs.facing = (_cap2() - Vector2(nd.global_position.x, nd.global_position.z)).normalized()
			if float(t["t"]) >= TREAT_S / k:
				var b = play.body
				if k >= 1.0:
					b.wound = 0.0
					b.injury = &""
					b.hp = minf(1.0, b.hp + 0.2)
					_say(n, "There. Strapped and clean. Go easy on it for a while.")
				else:
					b.wound *= 0.5
					if b.injury in [&"leg", &"arm", &"bleed"]:
						b.injury = &""
					b.hp = minf(1.0, b.hp + 0.1)
					_say(n, "That'll hold. Sefu should look at it properly.")
				play.note("%s patched you up." % n)
				_drop(n)
		"revive":
			var dn: String = t["who"]
			if not _down(dn):
				_drop(n)
				return
			var dnd: Node3D = play.crew.node_of(dn)
			if dnd != null and _near(n, dnd.global_position):
				t["t"] = float(t["t"]) + delta
			if float(t["t"]) >= REVIVE_S / k:
				play.combat.crew_down.erase(dn)
				play.combat.crew_hits[dn] = 0
				play.crew.orders[dn] = "follow"
				_say(n, "You're all right. Up you get.")
				_say(dn, "Thanks. I'm with you.")
				_drop(n)
		"dress":
			t["t"] = float(t["t"]) + delta
			if float(t["t"]) >= SUIT_STEP * 3.0 + 0.3:
				task.erase(n)
		"patch":
			var pn: String = t["who"]
			if int(play.combat.crew_hits.get(pn, 0)) <= 0 or _down(pn):
				_drop(n)
				return
			var pnd: Node3D = play.crew.node_of(pn)
			if pn == n or (pnd != null and _near(n, pnd.global_position)):
				t["t"] = float(t["t"]) + delta
			if float(t["t"]) >= TREAT_S / k:
				play.combat.crew_hits[pn] = maxi(0, int(play.combat.crew_hits[pn]) - (4 if k >= 1.0 else 2))
				_say(n, "There. You'll do." if pn != n else "That'll hold.")
				_drop(n)
		"carry":
			_carry(n, t, delta)
		"rover":
			_rover(n, t, delta)
		"check":
			var door = _rover_door(n)
			if door != null and _near(n, door, 1.8):
				t["t"] = float(t["t"]) + delta
			if float(t["t"]) > float(t.get("need", 4.0)):
				_say(n, play.breaks.mate_done(t["mend"]) if t.has("mend") else _rover_report())
				task.erase(n)
				play.crew.orders[n] = "follow"
		"do":
			if _near(n, t["at"], 1.6):
				t["t"] = float(t["t"]) + delta
			if float(t["t"]) >= float(t["need"]):
				var sp: Dictionary = play.kit.job_spot(t["id"])
				play.kit.complete(t["id"], n)
				_say(n, "Done: %s." % String(sp.get("title", "that")).to_lower())
				task.erase(n)
				play.crew.orders[n] = "follow"
		"rope":
			t["left"] = float(t["left"]) - delta
			if _near(n, t["at"], 1.2):
				t["t"] = float(t["t"]) + delta
			if float(t["t"]) >= 1.8 or float(t["left"]) <= 0.0:
				task.erase(n)
				play.crew.orders[n] = "follow"
		"scout":
			t["t"] = float(t["t"]) + delta
			if t["stage"] == "go" and (_near(n, t["at"], 3.0) or float(t["t"]) > SCOUT_S):
				t["stage"] = "look"
				t["t"] = 0.0
			elif t["stage"] == "look" and float(t["t"]) > 2.5:
				_say(n, _scout_report(n))
				task.erase(n)
				play.crew.orders[n] = "follow"


func _drop(n: String) -> void:
	var t: Dictionary = task.get(n, {})
	if t.get("kind", "") == "carry" and t.get("stage", "") == "carry":
		var dnd: Node3D = play.crew.node_of(t["who"])
		if dnd != null:
			dnd.visible = true                    # set down where she stands
	task.erase(n)
	var cs = play.crew.members().get(n, {}).get("cs")
	if cs != null:
		cs.set_meta("carrying", "")


# ------------------------------------------------------------------ Odile (her rope: small; carrying: on his order)
## Odile is with him at a rope job: half the time, and her own line if he has none
func odile_near() -> bool:
	return _free("Odile") and _dist("Odile") < 10.0 and not task.has("Odile")


## Odile comes to the rope and kneels to it with him: her hands on it, not a word from across the room (12-30)
func help_rope(at: Vector3) -> void:
	if _ready_for("Odile"):
		task["Odile"] = {"kind": "rope", "who": "rope", "at": at, "t": 0.0, "stage": "", "left": 9.0}


func carry(dn: String) -> String:
	if not _down(dn):
		return ""
	if not _free("Odile"):
		return "Odile isn't out here to carry anyone."
	task["Odile"] = {"kind": "carry", "who": dn, "t": 0.0, "stage": "go"}
	_say("Odile", "I've got %s. Taking them to the ship." % dn)
	return ""


func _carry(n: String, t: Dictionary, delta: float) -> void:
	var dn: String = t["who"]
	var dnd: Node3D = play.crew.node_of(dn)
	if dnd == null or not _down(dn):
		_drop(n)
		return
	var cs: CaptainSprite = play.crew.members()[n]["cs"]
	if t["stage"] == "go":
		if _near(n, dnd.global_position):
			t["t"] = float(t["t"]) + delta
			if float(t["t"]) >= 2.5:
				t["stage"] = "carry"
				t["t"] = 0.0
				dnd.visible = false               # over her shoulders (the carry sprite: world thread)
				cs.set_meta("carrying", dn)
	else:
		var nd: Node3D = play.crew.node_of(n)
		dnd.global_position = nd.global_position
		if _near(n, play.crew._ramp(dn), 2.0):
			dnd.global_position = play.crew._ramp(dn)
			dnd.visible = true
			cs.set_meta("carrying", "")
			play.combat.crew_down.erase(dn)
			play.combat.crew_hits[dn] = 0
			play.crew.orders[dn] = "ship"
			task.erase(n)
			play.crew.orders[n] = "come"
			_say(n, "%s is aboard and resting. Coming back to you." % dn)
			play.note("Odile got %s back to the ship." % dn)


# ------------------------------------------------------------------ Rook brings the rover (on his order)
func can_fetch_rover() -> bool:
	var rv = play.crew.rover()
	if rv == null or rv.aboard or rv.driving or not _free("Rook") or task.has("Rook"):
		return false
	return Vector2(rv.position.x, rv.position.z).distance_to(_cap2()) > 15.0


func fetch_rover() -> String:
	if not can_fetch_rover():
		return "" if _free("Rook") else "Rook isn't out here to drive. You'll have to fetch it yourself."
	task["Rook"] = {"kind": "rover", "who": "rover", "t": 0.0, "stage": "go"}
	_say("Rook", "On it. Bringing the rover round!" if play.combat != null and play.combat.in_fight() else "I'll bring the rover.")
	return ""


## Rook parks the rover in the Brask's hold ("in") or takes it out and parks it about 20 m behind her ("out"), told on
## the watch whether he's in the squad or not (Grigor 12-31). He walks to her, drives, gets out; from the ship he goes
## back to her afterwards. `to` is where she stops; heading = the way her nose points there
func park_rover(kind: String, to: Vector2) -> String:
	var rv = play.crew.rover()
	if rv == null:
		return ""
	if rv.aboard:
		return "Rook: Hop out and I'll take her %s, Captain." % ("in" if kind == "in" else "out")
	if task.has("Rook") and task["Rook"].get("kind", "") == "rover" and task["Rook"].get("park", "") == kind:
		return "Rook: On it already."
	var borrowed := false
	if play.crew.home.has("Rook"):
		if not play.crew.borrow("Rook"):
			return "Rook: Not while she's in the air."
		borrowed = true
	elif not play.crew.members().has("Rook"):
		return ""
	if _down("Rook"):
		return "Rook's hurt. He can't drive."
	var c: Dictionary = play.crew.members()["Rook"]
	_drop("Rook")
	var t := {"kind": "rover", "who": "rover", "t": 0.0, "stage": "go", "to": to, "park": kind, "borrowed": borrowed or play.crew.errand.has("Rook")}
	task["Rook"] = t
	if c["state"] == "in":
		# riding in her already: over to the wheel
		var s: int = int(c.get("seat", -1))
		if s != 0:
			if rv.seats[0] != "":
				return "Rook: Someone's at the wheel."
			if s >= 0:
				rv.seats[s] = ""
				rv._rider(s, false)
			rv.seats[0] = "Rook"
			c["seat"] = 0
			rv._rider(0, true)
		t["stage"] = "drive"
		t["tries"] = 0
		_park_go(rv, t)
	elif not play.crew.orders.has("Rook"):
		play.crew.orders["Rook"] = "errand"
		c["state"] = "order"
	_say("Rook", "I'll put her in the hold." if kind == "in" else "Taking her out. I'll park her behind the ship.")
	return ""


func _park_go(rv, t: Dictionary) -> void:
	rv.picking = false
	if t["park"] == "out" and main.rover_zone() != "" and not t.has("backed"):
		# nose in, in her hold: back straight down the ramp first, then on to the spot
		t["backed"] = true
		var f: Vector3 = main._ship_at + main.sk.foot
		rv.back_to = Vector2(f.x - 7.0, f.z)
		return
	rv.drive_to(t["to"])


## parked: out of her, and back to what he was doing (from the ship: back to her; with him: on his heels)
func _park_done(n: String, rv, t: Dictionary) -> void:
	var c: Dictionary = play.crew.members()[n]
	rv.seats[0] = ""
	rv._rider(0, false)
	rv.driving = false
	c["seat"] = -1
	c["state"] = "out"
	var nd: Node3D = c["node"]
	var d: Vector3 = rv._door(0)
	nd.global_position = Vector3(d.x, main.ground.height_at(d.x, d.z) if t["park"] == "out" else rv.position.y, d.z)    # (in the hold: her floor)
	nd.visible = true
	task.erase(n)
	if t.get("borrowed", false):
		if t["park"] == "in":
			_say(n, "She's in the hold, Captain. Strapping her down.")
			if play.crew.posts.on():
				play.crew.posts.take(n, nd)     # in her hold already: on to his post from here
			play.crew.leave(n)
		else:
			_say(n, "Parked behind the ship. Heading back.")
			play.crew.leave(n)                  # back to the others at the ship on his own feet
	else:
		_say(n, "She's in the hold, Captain." if t["park"] == "in" else "Parked behind the ship, Captain.")
		play.crew.order(n, "follow")


## the front door on his side of the rover (the far one means walking round the body)
func _rover_door(n: String) -> Variant:
	var rv = play.crew.rover()
	var nd: Node3D = play.crew.node_of(n)
	if rv == null or nd == null:
		return null
	var a: Vector3 = rv._door(0)
	var b: Vector3 = rv._door(1)
	return a if nd.global_position.distance_to(a) <= nd.global_position.distance_to(b) else b


func _rover(n: String, t: Dictionary, delta: float) -> void:
	var rv = play.crew.rover()
	if rv == null or rv.aboard:
		_drop(n)
		return
	var c: Dictionary = play.crew.members()[n]
	t["t"] = float(t.get("t", 0.0)) + delta
	if t["stage"] == "go":
		var door = _rover_door(n)
		var nd: Node3D = play.crew.node_of(n)
		var by_her: bool = nd != null and nd.global_position.distance_to(rv.global_position) < (5.8 if rv.turret_on else 3.2)
		t["by"] = float(t.get("by", 0.0)) + delta if by_her else 0.0
		if door != null and (_near(n, door, 1.6) or float(t["by"]) > 2.5):
			# in at the wheel (a door he can't reach exactly is fine once he's at her side), then to him
			t["stage"] = "drive"
			t["tries"] = 0
			if rv.turret_on:                  # the Outrider: up her ramp, and it closes, before she moves
				t["stage"] = "board"
				c["state"] = "walk"
				c["seat"] = 0
				rv.seats[0] = n
				play.crew.orders.erase(n)
				return
			c["state"] = "in"
			c["seat"] = 0
			rv.seats[0] = n
			(c["node"] as Node3D).visible = false
			play.crew.orders.erase(n)
			if t.has("to"):
				_park_go(rv, t)
			else:
				_rover_to_him(rv)
	elif t["stage"] == "board":
		if c["state"] == "in":
			t["stage"] = "drive"
			if t.has("to"):
				_park_go(rv, t)
			else:
				_rover_to_him(rv)
		elif c["state"] != "walk":
			_drop(n)
	elif t["stage"] == "drive":
		t["dt"] = float(t.get("dt", 0.0)) + delta
		if rv.by_road():
			t["dt"] = 0.0                    # from further off he comes by road: that takes as long as it takes
		if t.has("to"):
			var dd := Vector2(rv.position.x, rv.position.z).distance_to(t["to"])
			if rv.back_to != null:
				if float(t["dt"]) > 40.0:
					rv.back_to = null            # stuck backing: drive from where she is
				return
			if rv.auto_to == null:
				if dd < 5.0 or int(t["tries"]) >= 4:
					_park_done(n, rv, t)
				else:
					t["tries"] = int(t["tries"]) + 1
					_park_go(rv, t)
			elif float(t["dt"]) > 40.0 and int(t["tries"]) < 4:
				t["tries"] = int(t["tries"]) + 1
				t["dt"] = 0.0
				_park_go(rv, t)
			return
		if rv.auto_to != null and float(t["dt"]) > 25.0 and int(t["tries"]) < 4:
			# going round in circles (a spot she can't settle on): pick again from where she is now
			t["tries"] = int(t["tries"]) + 1
			t["dt"] = 0.0
			_rover_to_him(rv, int(t["tries"]))
			return
		if rv.auto_to == null:
			var d := Vector2(rv.position.x, rv.position.z).distance_to(_cap2())
			if d > 12.0 and int(t["tries"]) < 4:
				# Grigor 12-23 19:05Z: "bring it over close to me so I can see him, not just run to it": not there yet, again
				t["tries"] = int(t["tries"]) + 1
				t["dt"] = 0.0
				_rover_to_him(rv, int(t["tries"]))
				return
			task.erase(n)
			_say(n, "Rover's here, Captain. Get in!")


## a spot about 6 m from him, on open ground he can see: on her side of him first, then round him till one is clear
func _rover_to_him(rv, turn := 0) -> void:
	var cp := _cap2()
	var side := (Vector2(rv.position.x, rv.position.z) - cp)
	var a0 := (side.angle() if side.length() > 0.5 else 0.0) + turn * 0.9
	var spot := cp + Vector2.from_angle(a0) * 6.0
	if not main._solid(Vector3(spot.x, main.ground.height_at(spot.x, spot.y), spot.y)):
		rv.drive_to(spot)                  # her side of him, straight in (the plain way works best for her steering)
		return
	for k in 12:
		var a := a0 + (0.5 * ((k + 1) / 2) * (1 if k % 2 == 0 else -1))
		var q := cp + Vector2.from_angle(a) * 6.0
		var ok := true
		for dq in [Vector2.ZERO, Vector2(1.6, 0), Vector2(-1.6, 0), Vector2(0, 1.6), Vector2(0, -1.6)]:
			var p3 := Vector3(q.x + dq.x, main.ground.height_at(q.x + dq.x, q.y + dq.y), q.y + dq.y)
			if main._solid(p3) or main.ground.kinds_at(p3.x, p3.z).g > 0.3:
				ok = false
				break
		if ok:
			spot = q
			break
	rv.drive_to(spot)


# ------------------------------------------------------------------ Kaia (small: on her own)
func _scout_look() -> void:
	var s := best("scout", 30.0)
	if s[0] == "":
		return
	var n: String = s[0]
	var k: float = s[1]
	var cp := _cap2()
	# Scour ground before they see him
	var cb = play.combat
	if cb != null and not cb.cleared and not cb.in_fight():
		var dc := cp.distance_to(V3Combat.CAMP)
		if dc > SCOUT_CAMP_R * 2.5:
			said.erase("scour_ground")
		elif dc < SCOUT_CAMP_R * k and _once("scour_ground"):
			_say(n, "Hold up, Captain. Fresh boot prints, and a lookout spot on that rise. Scour ground, about %d m %s." % [roundi(dc / 10.0) * 10, way(V3Combat.CAMP - cp)])
			play.note("%s spotted the Scour camp ahead." % n)
	# Kesh's prints on the find job
	var j = play.jobs
	if j != null and not j.kesh.is_empty() and j.kesh.get("state", "") == "lost":
		var kp: Vector3 = (j.kesh["node"] as Node3D).global_position
		var dk := cp.distance_to(Vector2(kp.x, kp.z))
		if dk < 160.0 * k and dk > 50.0 and _once("kesh_tracks"):
			_say(n, "Small boot prints here, a day old, one foot dragging. Kesh, I'd say. They go %s." % way(Vector2(kp.x, kp.z) - cp))
		elif dk <= 50.0 and dk > 12.0 and _once("kesh_close"):
			_say(n, "She sat down here a while. She's close now, %s." % way(Vector2(kp.x, kp.z) - cp))
	# the way on in Lowhollow: when he stops to look about, she reads the draught
	var cv = play.cave
	if cv != null and cv.inside and _still_t > 4.0 and _once("cave_way", 60.0):
		var to := _cave_goal()
		if to != Vector2.INF and to.distance_to(cp) > 6.0:
			_say(n, "Feel that draught? It comes from %s. The way on is that way, about %d m." % [way(to - cp), roundi(to.distance_to(cp) / 5.0) * 5]
				if not to.is_equal_approx(CaveSite.mouth()) else "We've seen the deep end. The way out is %s, about %d m." % [way(to - cp), roundi(to.distance_to(cp) / 5.0) * 5])


## where the way on leads in the cave: the survey camp until he has found it, then back out
func _cave_goal() -> Vector2:
	var spec: Dictionary = play.cave.spec() if play.cave.has_method("spec") else {}
	if spec.is_empty():
		return Vector2.INF
	var cp: Array = spec.get("camp", [])
	if cp.size() >= 2 and not play.kit.taken.has("cave_camp"):
		return V3Cave.pt(float(cp[0]), float(cp[1]))
	for r in spec.get("rooms", []):         # a generated cave: its heart until he has looked there
		if r["kind"] == "heart" and not play.kit.taken.has(CaveSite.id + "_heart"):
			return V3Cave.pt(r["c"][0], r["c"][1])
	return CaveSite.mouth()


# ------------------------------------------------------------------ in a fight (V3Combat asks)
## a crewmate went down: the others are shaken unless Sefu is up and close to steady them
func on_crew_down(dn: String) -> void:
	var steady: bool = _free("Sefu") and dn != "Sefu" and _dist("Sefu") < 40.0
	if steady:
		_say("Sefu", "Steady! Keep firing, I've got %s." % dn)
		return
	for n in AWAY:
		if n != dn and _free(n) and not military(n):
			shaken[n] = SHAKEN_S


## their aim (x hit chance) and how quick they shoot (x the time between shots)
func aim_k(n: String) -> float:
	return (1.35 if military(n) else 1.0) * (0.7 if shaken.has(n) else 1.0) * (play.care.fit(n) if play.get("care") != null else 1.0)


func fire_k(n: String) -> float:
	return (0.8 if military(n) else 1.0) * (1.6 if shaken.has(n) else 1.0)


## x the raiders' chance to hit them (military use the ground)
func hit_k(n: String) -> float:
	return 0.75 if military(n) else 1.0


# ------------------------------------------------------------------ outfits (sprites: world thread)
func outfit_of(n: String) -> String:
	return outfit.get(n, "clothes")


func _outfits() -> void:
	var deep = play.cave.get("deep") if play.cave != null else null
	var bad: bool = deep != null and deep.in_bad_air
	var cp := _cap2()
	# Grigor NOTE 12-26 04:57Z: "I want the team to match my suit choice and stay with it until I change to my regular
	# clothing". Once any piece of a suit is on him, the away team wears that suit too, wherever they go; back in his
	# clothes, they follow the air again (sealed suits in bad air, hazmat by the wreck). Bad air still seals them up if
	# what he picked doesn't seal (armour).
	var mine := ""
	if play.kit != null and play.kit.has_method("sprite_outfit"):
		mine = String(play.kit.sprite_outfit()).trim_suffix("_helm").trim_suffix("_top")
	for n in AWAY:
		var nd: Node3D = play.crew.node_of(n)
		if nd == null:
			continue
		var p := Vector2(nd.global_position.x, nd.global_position.z)
		var o := "clothes"
		if mine != "":
			o = mine                             # his pick, until he's back in his clothes
			if bad and p.distance_to(cp) < 30.0 and not (mine in ["suit", "hazmat"]):
				o = "suit"
		elif bad and p.distance_to(cp) < 30.0:
			o = "suit"                           # the foul air in the deep hall: sealed suits on their own air
		elif p.distance_to(ValleyMap.WRECK) < 45.0:
			o = "hazmat"                         # the wreck's leaking fuel and coolant
		if outfit.get(n, "clothes") != o:
			outfit[n] = o                         # what protects them changes now; the picture follows in steps
			outfit_changed.emit(n, o)
			# Grigor NOTE 12-24 04:49Z: "I want them to tell me why and stop and dress up. Not just snap into a new
			# outfit". They stop where they are (down on one knee) for the three steps, and one of them says why.
			var fight: bool = play.combat != null and play.combat.in_fight()
			if not fight and _free(n) and not task.has(n):
				task[n] = {"kind": "dress", "t": 0.0, "at": nd.global_position}
			if _once("dress_" + o, 30.0):
				if mine != "" and o == mine:
					_say(n, {"armour": "Armour on, like you, captain.", "hazmat": "Hazmat on, same as you.",
						"suit": "Suiting up with you, captain."}.get(o, "Matching you, captain."))
				else:
					_say(n, {"hazmat": "Fuel and coolant in the air. Suits on.", "suit": "Bad air down here. Sealing up.",
						"clothes": "Air's clean. Suits off."}.get(o, "Changing."))
		_suit_steps(n, String(outfit.get(n, "clothes")))


## Grigor dislikes snapping (12-24 04:49Z, the crew "snapping into hazmat suits"): a suit goes on in three steps a
## moment apart, hood or helmet first, then the torso, then the legs (the three looks every suit has), and comes off
## the same way back. They keep walking while they do it, like pulling a shell on over their clothes.
const SUIT_STEP := 0.9
var _shown := {}                 ## name -> the look on them now
var _step_at := {}               ## name -> ms when the next step may come


func _suit_steps(n: String, want: String) -> void:
	var cur: String = _shown.get(n, "clothes")
	if cur == want:
		return
	var now := Time.get_ticks_msec()
	if now < int(_step_at.get(n, 0)):
		return
	var nx := V3Roles.next_look(cur, want)
	_shown[n] = nx
	_step_at[n] = now + int(SUIT_STEP * 1000.0)
	var cs = play.crew.members()[n].get("cs")
	if cs != null:
		cs.set_meta("outfit", nx)


## one step from the look cur toward want ("clothes", or a suit: "hazmat", "suit", "armour")
static func next_look(cur: String, want: String) -> String:
	var base := cur.trim_suffix("_helm").trim_suffix("_top")
	if cur == "clothes" or cur == "":
		return want + "_helm" if want != "clothes" else "clothes"
	if base != want:                     # taking this one off first (or all the way to clothes)
		if cur.ends_with("_helm"):
			return "clothes"
		if cur.ends_with("_top"):
			return base + "_helm"
		return base + "_top"
	if cur.ends_with("_helm"):
		return want + "_top"
	return want


# ------------------------------------------------------------------ rings
## a crew member's own orders, by what they are good at (Grigor 12-22 20:57Z: "give them orders specific to their
## skills"): on their ring in the live view and on their row in the device's crew page. [label, press id, main]
func items_for(n: String) -> Array:
	var out: Array = play.ideas.crew_items(n) if play.ideas != null and play.on("ideas") else []
	var asks: Array = play.asks.crew_items(n) if play.asks != null and play.on("asks") else []
	if not asks.is_empty() and asks[0][2]:
		out.append_array(asks)                # they are waiting for his answer: first
		asks = []
	var fight: bool = play.combat != null and play.combat.in_fight()
	# medics: Sefu (full), Mira (first aid, while she has her med pouch)
	if skill(n, "medic") > 0.0:
		if _hurt() and not _task_on("captain"):
			out.append(["PATCH ME UP", "role_treat:" + n, true])
		if play.combat != null:
			for dn in play.combat.crew_down:
				if dn != n and not _task_on(dn) and (not fight or ROSTER[n].get("combat_medic", false)):
					out.append(["HELP %s" % dn.to_upper(), "role_revive:%s:%s" % [n, dn], true])
	if n == "Odile" and play.combat != null:
		for dn in play.combat.crew_down:
			if dn != "Odile" and not _task_on(dn):
				out.append(["CARRY %s TO THE SHIP" % dn.to_upper(), "role_carry:" + dn, true])
	if n == "Odile" and not fight:
		if odile_load.used() < odile_load.cap and play.kit.pack.store.used() > 0:
			out.append(["TAKE SOME WEIGHT", "role_load", false])
		if odile_load.used() > 0:
			out.append(["GIVE IT BACK", "role_unload", false])
	if n == "Mira":
		out.append(["CHECK THE AIR", "role_air", false])
	if n == "Kaia" and not fight:
		out.append(["SCOUT AHEAD", "role_scout", true])
		out.append(["SURVEY THAT WAY", "role_survey", false])
	if n == "Rook" and can_fetch_rover():
		out.append(["BRING THE ROVER", "role_rover", true])
	if n == "Tomas" and rover_mechanic() == "Tomas":
		out.append(["CHECK THE ROVER", "role_check_rover", false])
	if n == "Ines" and not fight:
		out.append(["PLOT THE WAY", "role_nav", false])
	out.append_array(asks)                    # after what only they can do
	return out


## on the captain's own ring: in a fight, Rook can be called for the rover without walking over to him
func self_items() -> Array:
	if play.combat != null and play.combat.in_fight() and can_fetch_rover():
		return [["ROOK: BRING THE ROVER", "role_rover", true]]
	return []


func press(id: String) -> String:
	var p := id.split(":")
	match p[0]:
		"role_carry":
			return carry(p[1]) if p.size() > 1 else ""
		"role_rover":
			return fetch_rover()
		"role_treat":
			return treat_me(p[1]) if p.size() > 1 else ""
		"role_revive":
			return revive(p[1], p[2]) if p.size() > 2 else ""
		"role_load":
			return take_load()
		"role_unload":
			return give_back()
		"role_air":
			return check_air()
		"role_scout":
			return scout()
		"role_survey":
			return survey()
		"role_check_rover":
			return check_rover()
		"role_nav":
			return nav_read()
		"role_do":
			return do_job(p[1], p[2]) if p.size() > 2 else ""
	return ""


# ------------------------------------------------------------------ hand a tool job to the one who knows it
## job -> who does it [name, how well]: their trade first, then a backup (half speed). Rook carries the tool roll.
const JOB_CREW := {"bolt": [["Rook", 1.0], ["Odile", 0.5]], "fuse": [["Rook", 1.0]], "seal": [["Rook", 1.0]],
	"mend": [["Rook", 1.0], ["Mira", 0.5]], "pry": [["Odile", 1.0], ["Rook", 0.5]], "lift": [["Odile", 1.0], ["Rook", 0.5]],
	"cut": [["Rook", 0.5], ["Mira", 0.5]], "scan": [["Kaia", 1.0], ["Sefu", 0.5]]}
const COMMS_R := 60.0

func who_can(job: String) -> String:
	for e in JOB_CREW.get(job, []):
		var n: String = e[0]
		if n == "Rook" and not has_item.get("Rook", true) and float(e[1]) >= 1.0:
			continue                          # no tool roll, no tools
		var c: Dictionary = play.crew.members().get(n, {})
		if c.is_empty() or _down(n) or c["state"] in ["in", "walk"] or play.crew.flown.has(n) or not task.get(n, {}).is_empty():
			continue
		var nd: Node3D = c["node"]
		if nd.visible and nd.global_position.distance_to(main.captain.global_position) < COMMS_R:
			return n
	return ""


func doing(id: String) -> bool:
	for n in task:
		if task[n].get("kind", "") == "do" and task[n].get("id", "") == id:
			return true
	return false


func do_job(n: String, id: String) -> String:
	var sp: Dictionary = play.kit.job_spot(id)
	if sp.is_empty() or not _ready_for(n):
		return ""
	var k := 1.0
	for e in JOB_CREW.get(String(sp["job"]), []):
		if e[0] == n:
			k = float(e[1])
	var at: Vector2 = sp["pos"]
	task[n] = {"kind": "do", "id": id, "at": Vector3(at.x, main.ground.height_at(at.x, at.y), at.y), "t": 0.0, "k": k,
		"need": float(ToolJobs.JOBS[sp["job"]][2]) * 1.4 / k}
	_say(n, "On it, Captain." if k >= 1.0 else "Not my trade, but I'll manage.")
	return ""


## put them on an order if they stand about (a task needs them on one)
func _ready_for(n: String) -> bool:
	var c: Dictionary = play.crew.members().get(n, {})
	if c.is_empty() or _down(n) or c["state"] == "in" or c["state"] == "walk" or play.crew.flown.has(n):
		return false
	if not play.crew.orders.has(n):
		play.crew.orders[n] = "follow"
		c["state"] = "order"
	return (c["node"] as Node3D).visible


func treat_me(n: String) -> String:
	if not _hurt():
		_say(n, "You look fine to me, Captain.")
		return ""
	if not _ready_for(n):
		return "%s can't get to you." % n
	_drop(n)
	var k := skill(n, "medic")
	task[n] = {"kind": "treat", "who": "captain", "t": 0.0, "k": k}
	_say(n, "Stand still, Captain. I'm coming to you." if k >= 1.0 else "I'll do what I can. Stand still.")
	return ""


func revive(n: String, dn: String) -> String:
	if not _down(dn) or not _ready_for(n):
		return ""
	_drop(n)
	task[n] = {"kind": "revive", "who": dn, "t": 0.0, "k": skill(n, "medic")}
	_say(n, "Going to %s!" % dn)
	return ""


## Odile takes the heaviest things off him until her pack is full (she has a field pack of her own)
func take_load() -> String:
	if not _free("Odile") or _dist("Odile") > 12.0:
		return "Odile needs to be with you to take anything."
	var his: Items.Store = play.kit.pack.store
	var on: Dictionary = play.kit._equipped_counts()
	# he keeps what he needs at hand: water, the med kit, his gun and its magazines
	var ids := his.items.keys().filter(func(id): return his.count(id) > int(on.get(id, 0)) and not id in ["water", "medkit", "sidearm", "ammo"])
	ids.sort_custom(func(a, b): return Items.kg_of(a) * Items.size_of(a) > Items.kg_of(b) * Items.size_of(b))
	var kg := 0.0
	for id in ids:
		var n: int = his.count(id) - int(on.get(id, 0))
		var k := Items.move(his, odile_load, id, n)
		kg += k * Items.kg_of(id)
	if kg <= 0.0:
		return "Her pack is full."
	_say("Odile", "Give it here. I've got %.1f kg of yours." % kg)
	return ""


func give_back() -> String:
	if not _free("Odile") or _dist("Odile") > 12.0:
		return "Odile is too far off."
	var back := 0
	for e in odile_load.list():
		back += Items.move(odile_load, play.kit.pack.store, e[0], e[1])
	_say("Odile", "Here you go." if odile_load.used() == 0 else "Your pack's full. I'll hang on to the rest.")
	return ""


## Mira reads the air: bad air in the deep hall, wreck fumes, heat or cold
func check_air() -> String:
	if not _free("Mira") or _dist("Mira") > 40.0:
		return "Mira isn't close enough to read the air."
	var cp := _cap2()
	var dp = play.cave.get("deep") if play.cave != null else null
	var line := ""
	if dp != null and (dp.in_bad_air or float(dp.air) < 0.95):
		line = "Bad air, Captain. Stale, no oxygen in it. Out, or on a can, now."
	elif cp.distance_to(ValleyMap.WRECK) < 70.0:
		line = "Fumes off that wreck. Hazmat on before we get any closer."
	else:
		var t: float = play.body.temp() if play.body != null else 20.0
		line = "Air's clean. %d °C." % roundi(t)
		if t > 34.0:
			line += " Hot. Drink before you're thirsty."
		elif t < 4.0:
			line += " Cold. Keep moving, or get by a fire."
	_say("Mira", line)
	return ""


## Rook walks over to the rover, kneels at her wheels a moment and says how she is (Tomas, the ship's engineer, is
## the rover's mechanic at half strength when he brought him and Rook isn't with him: Grigor 12-31)
func rover_mechanic() -> String:
	var rv = play.crew.rover()
	if rv == null or rv.aboard or rv.driving:
		return ""
	for n in ["Rook", "Tomas"]:
		if not task.has(n) and play.crew.members().has(n) and play.crew.members()[n]["state"] in ["order", "out"] \
				and _dist(n) < 80.0 and not _down(n) and skill(n, "mechanic") > 0.0:
			return n
	return ""


func can_check_rover() -> bool:
	return rover_mechanic() != ""


func check_rover() -> String:
	var n := rover_mechanic()
	if n == "" or not _ready_for(n):
		return "Nobody who knows her is out here."
	task[n] = {"kind": "check", "who": "rover", "t": 0.0}
	_say(n, "I'll give her a once-over." if n == "Rook" else "Let's see what Rook's done to her.")
	return ""


## Ines, the navigator at half strength off the ship (Grigor 12-31: her secondary role): where his marker or the job
## lies from here, how far, and how long on foot
func nav_read() -> String:
	var to = main.map_marker() if main.has_method("map_marker") else null
	var what := "Your marker"
	if to == null and play.get("world") != null and play.world.get("waypoint") != null:
		to = play.world.waypoint
		what = "The waypoint"
	if to == null:
		_say("Ines", "No marker on the chart. Put one down and I'll plot it.")
		return ""
	var tp: Vector2 = Vector2(to.x, to.z) if to is Vector3 else to
	var d := tp - _cap2()
	var dirs := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
	var way: String = dirs[int(round(fposmod(d.angle(), TAU) / (TAU / 8.0))) % 8]
	var m := int(round(d.length() / 10.0) * 10.0)
	var mins := maxi(1, int(round(d.length() / 1.9 / 60.0)))
	_say("Ines", "%s is %d metres %s. About %d minute%s on foot." % [what, m, way, mins, "" if mins == 1 else "s"])
	return ""


func _rover_report() -> String:
	var rv = play.crew.rover()
	var bits := []
	var mud: float = float(rv.get("_mud")) if rv.get("_mud") != null else 0.0
	var wet: float = float(rv.get("_wet")) if rv.get("_wet") != null else 0.0
	var bad: String = play.breaks.report() if play.breaks != null else ""
	bits.append(bad if bad != "" else "Tyres and axles are good.")
	if wet > 0.3 and mud > 0.3:
		bits.append("Caked in creek mud, but it won't slow her.")
	var box: Items.Store = play.kit.rover_box
	bits.append("Box %d of %d full." % [box.used(), box.cap])
	var cg = play.get("cargo")
	if cg != null and cg.count("rover") > 0:
		bits.append("%d crate%s strapped on the rack." % [cg.count("rover"), "" if cg.count("rover") == 1 else "s"])
	return "She's sound. " + " ".join(bits)


## Kaia goes on ahead the way he faces, has a look round, reports, comes back
func scout() -> String:
	if not _ready_for("Kaia"):
		return "Kaia isn't out here."
	_drop("Kaia")
	var f: Vector2 = main.captain.facing
	if f.length() < 0.1:
		f = Vector2(0, -1)
	var at2 := _cap2() + f.normalized() * SCOUT_AHEAD
	var at := Vector3(at2.x, main.captain.global_position.y, at2.y)
	task["Kaia"] = {"kind": "scout", "who": "ahead", "t": 0.0, "stage": "go", "at": at}
	_say("Kaia", "Going ahead. Wait for my word.")
	return ""


## what the scout makes out from where she stands (Grigor 12-25: scouts see further and in more detail than he does and
## spot most of them; one behind cover stays unseen, and she doesn't know what she missed)
func _scout_count(nd: Node3D, cb) -> String:
	if nd == null:
		return ""
	var up := 0
	var seen := 0
	var mid := Vector2.ZERO
	for r in cb.alive():
		var n: Node3D = r["node"]
		if nd.global_position.distance_to(n.position) > V3Combat.SEE_SCOUT * cb.range_k() or cb.blocked(nd.global_position + Vector3(0, SCOUT_EYE, 0), n.position, V3Combat.STANCE_H[cb._stance_of(r)]):
			continue
		seen += 1
		mid += Vector2(n.position.x, n.position.z)
		up += 1 if cb._stance_of(r) == 0 else 0
	if seen == 0:
		return ""
	mid /= seen
	var num: String = ["", "One", "Two", "Three", "Four", "Five", "Six"][mini(seen, 6)]
	var how := " None of them on their feet." if up == 0 else (" All on their feet." if up == seen and seen > 1 else (" %d on their feet." % up if seen > 1 else ""))
	return "I make out %s Scour, %d m %s of you.%s Could be more behind cover." % [num.to_lower(), maxi(5, roundi(mid.distance_to(_cap2()) / 5.0) * 5), way(mid - _cap2()), how]


func _scout_report(n: String) -> String:
	var nd: Node3D = play.crew.node_of(n)
	var here := Vector2(nd.global_position.x, nd.global_position.z) if nd != null else _cap2()
	var cb = play.combat
	if cb != null and not cb.cleared:
		var said_of := _scout_count(nd, cb)
		if said_of != "":
			return said_of
	if cb != null and not cb.cleared and here.distance_to(V3Combat.CAMP) < 220.0:
		return "Scour ground, %d m %s. Lookouts on the rise. Go quiet." % [roundi(here.distance_to(V3Combat.CAMP) / 10.0) * 10, way(V3Combat.CAMP - _cap2())]
	var w = play.world
	if w != null:
		var best_d := 260.0
		var best_n := ""
		var best_p := Vector2.ZERO
		for id in w.PLACES:
			var pp: Vector2 = w.PLACES[id]["at"]
			var d := here.distance_to(pp)
			if d < best_d:
				best_d = d
				best_n = String(w.PLACES[id]["name"])
				best_p = pp
		if best_n != "":
			return "Clear ahead. %s is %d m %s." % [best_n, roundi(best_d / 10.0) * 10, way(best_p - _cap2())]
	return "Clear ahead. Nothing moving, good footing."


## Kaia's own scanner: the long narrow scan the way he faces, half again as far as his hand scanner, no scanner needed
func survey() -> String:
	if not _free("Kaia") or _dist("Kaia") > 40.0:
		return "Kaia isn't close enough."
	var w = play.world
	if w == null:
		return ""
	if not w._signal():
		_say("Kaia", "No signal under the rock.")
		return ""
	var here := _cap2()
	var face: Vector2 = main.captain.facing
	var found := []
	for id in w.PLACES:
		var pl: Dictionary = w.PLACES[id]
		var d: Vector2 = pl["at"] - here
		if d.length() < V3World.SURVEY_R and absf(face.angle_to(d)) < V3World.FOCUS * 1.5:
			w.pings.append({"pos": pl["at"], "t": w.hours(), "name": pl["name"]})
			if not w.known.has(id):
				w.known[id] = w.hours()
			found.append("%s, %s" % [pl["name"], w.dist_word(d.length())])
	_say("Kaia", ("Survey that way: " + "; ".join(found) + ".") if not found.is_empty() else "Nothing worth a mark that way.")
	return ""


# ------------------------------------------------------------------ the save
func save_state() -> Dictionary:
	return {"items": has_item.duplicate(), "rope_by": rope_by.duplicate(), "load": odile_load.items.duplicate()}


func load_state(d) -> void:
	if typeof(d) == TYPE_DICTIONARY:
		has_item = d.get("items", {})
		rope_by = d.get("rope_by", {})
		odile_load.items = {}
		var ld = d.get("load", {})
		if ld is Dictionary:
			for id in ld:
				odile_load.items[id] = int(ld[id])
