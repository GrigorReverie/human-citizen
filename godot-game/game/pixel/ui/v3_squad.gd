extends RefCounted
## SQUAD CONTROL: SOLO / SHOUT / COMMAND (Grigor 12-22 06:07Z: "Imagine we don't have anything right now, how would you
## have it? ... FPS similar to Foxhole when it's just me but also Call to Arms when I want to control my squad"; his
## picks 06:14Z: time slows to a quarter in Command, orders are instant by what you tap, he never takes over a crew
## member's body). Replaces the TAC column, the side list and the ORDER panel with GO. The logic stays the gameplay
## thread's (play.crew / play.combat); this file only draws and routes.
##  - SOLO (default): he is one soldier (Action: left thumb walks, right thumb aims; v3_foot draws the aim). The squad
##    follows and fights on its own. All that shows of it is the SQUAD button on the right edge: one dot per member
##    (teal fine, amber hit, red down).
##  - SHOUT: hold SQUAD = four shouts fan out round the thumb (ON ME, HOLD HERE, MY TARGET, TAKE COVER); slide onto
##    one and let go. The whole squad, no menu, no pause.
##  - COMMAND: tap SQUAD = the view lifts, time runs at a quarter (Engine.time_scale), the squad is picked, the
##    captain holds his spot. Unit cards along the bottom (tap = pick / unpick, ALL cycles all > team A > team B,
##    hold a card = move them to the other fire team), STANCE / FIRE / FORM chips above them, DONE at their right end.
##    Orders by what is tapped: the land = move there; a raider = attack; a cover marker (teal, by rocks) = take cover
##    there; a squad member = pick / unpick. Hold still on the land = the extras ring there (Guard, Look, Scan, Hunt,
##    Watch, Cover, Ship); drag on the land = there, facing the drag's way, spread by its length (one person: facing
##    only). The selection stays after an order (Call to Arms), unlike Solo's.

const SPACING := 1.2                 # metres between them at spread x1
const SPREAD_REF := 4.0              # metres of drag that mean spread x1 (drag length = spread x0.6 .. x3)
const PLAN_PATH := "res://pixel/ui/v3_plan.gd"   # the plan map's own thread builds it; the chip shows once it's there
const TIME_K := 0.25                 # Command's clock (his pick)
const STANCES := ["relaxed", "sneak", "combat"]
const FORMS := ["line", "column", "wedge", "spread"]
const ROES := ["hold", "return", "will"]
const ROE_NAME := {"hold": "HOLD FIRE", "return": "RETURN FIRE", "will": "AT WILL"}
## Grigor 12-23 15:42Z: shouts that fit the moment; each keeps its own direction so a flick finds it without looking.
## [id, chip, his words]. Slot = place round the button: 0 regroup on him, 1 stay put / cover, 2 the special job, 3 the extra.
## Grigor NOTE 12-26: "I want to always have the option to say to my squad mates to hold position and resume
## following": every set starts ON ME (slot 0) and HOLD (slot 1).
const SHOUT_SETS := {
	"explore": [["onme", "ON ME", "On me!"], ["hold", "HOLD", "Hold here."], ["scan", "SCAN HERE", "Kaia, scan here."], ["onguard", "ON GUARD", "On guard!"], ["ask", "ASK", ""]],
	# Grigor 12-26 combat tidy (layout A): the fight's tactics live here now, not as separate buttons
	"fight": [["onme", "ON ME", "On me!"], ["hold", "HOLD", "Hold there!"], ["target", "ATTACK", "On my target!"], ["flank", "FLANK", "Flank them!"], ["suppress", "SUPPRESS", "Suppress!"]],
	"ride": [["onme", "ON ME", "On me!"], ["hold", "HOLD", "Hold here."], ["mount", "MOUNT UP", "Mount up!"], ["load", "LOAD UP", "Load up!"], ["guard", "GUARD IT", "Guard her."]],
	"hurt": [["onme", "ON ME", "On me!"], ["hold", "HOLD", "Hold there!"], ["medic", "MEDIC", "Medic!"], ["cover", "COVER US", "Cover us!"]],
	# by the parked Brask (Grigor 12-24 05:23Z): walk them aboard up the ramp, or bring them down it
	"ship": [["onme", "ON ME", "On me!"], ["hold", "HOLD", "Hold here."], ["board", "BOARD", "All aboard!"], ["spread", "SPREAD OUT", "Spread out!"], ["ask", "ASK", ""]],
	"shipin": [["onme", "ON ME", "On me!"], ["hold", "STAY ABOARD", "Stay aboard."], ["disembark", "DISEMBARK", "Everyone out!"], ["spread", "SPREAD OUT", "Spread out!"]],
}
var SHOUTS: Array = SHOUT_SETS["explore"]
const SHOUT_ANG := [172.0, 203.0, 235.0, 268.0]   # degrees round the button (screen: 180 = left, 270 = up)
const SHOUT_ANG5 := [165.0, 190.0, 216.0, 243.0, 272.0]   # five shouts (the fight), on a wider ring (SHOUT_R5)
const SHOUT_R5 := 160.0
const FLICK := 26.0                  # points of drag from the button that read as a flick toward a shout
## the crew answer: [line, hand signal] (signals: wave = come on, palm = stop, point, fist = got it, down = get low)
const ANSWERS := {"onme": ["Coming.", "wave"], "hold": ["Holding.", "palm"], "scan": ["On it. Cover me.", "point"],
	"spread": ["Spreading out.", "fist"], "fallback": ["Falling back!", "wave"], "cover": ["Getting low!", "down"],
	"target": ["Got him.", "point"], "coverme": ["Covering you, go!", "fist"], "guard": ["We'll watch her.", "palm"],
	"mount": ["Mounting up.", "fist"], "load": ["Loading.", "fist"], "medic": ["Coming to you!", "wave"],
	"board": ["Going aboard.", "fist"], "flank": ["Going wide.", "point"], "suppress": ["Heads down!", "fist"], "onguard": ["Eyes out.", "palm"], "disembark": ["Coming down.", "wave"]}
var signals := []                    # [{node, kind, t}] hand signals drawn over a crew member's head
const SHOUT_R := 125.0               # points
const SAY := {"guard": "Going to hold the spot and guard it.", "watch": "Going to watch from there.", "look": "Going to look around there.",
	"scan": "Going to scan there.", "hunt": "Going to clear that area.", "cover": "Going to take cover there.", "ship": "Going there, then back to the ship."}

var hud
var cmd := false                     # COMMAND is on
var btn_c := Vector2.ZERO            # the SQUAD button this frame (btn_r 0 = hidden)
var btn_r := 0.0
var shout := false                   # the shout fan is open
var shout_pick := ""
var cards: Array = []                # [[key "*all" | name, Rect2]]
var chips: Array = []                # [[id, label, Rect2]] STANCE / FIRE / FORM / DONE
var title_r := Rect2()
var detail_r := Rect2()              # the one picked member's details (empty: none or several picked)
var staged := {}                     # a drag order on the land: {at: Vector3, face: Vector2 (x, z), n, spread, sp, len}
var cover_style := ""                 # "" = read the link's cover= once (default edge)
var covers: Array = []               # [Vector3] cover markers in Command
var _cov_t := 0.0
var _t := 0.0
var _base := 0.0                     # his zoom before Command
var _applied := 0.0
var _zt := 0.0
static var teams := {}               # name -> "A" | "B" | "" once he has moved anybody between teams


func _init(h) -> void:
	hud = h


func crew():
	var pl = hud.main.get("play")
	if pl == null or pl.get("crew") == null:
		return null
	return pl.crew


func combat():
	var pl = hud.main.get("play")
	return pl.combat if pl != null and pl.get("combat") != null else null


## the squad is out on the ground with him (not all riding in the rover), he is on foot, the device is shut
func shown() -> bool:
	var m = hud.main
	if crew() == null or m.flight.phase != "ground" or not m.captain.visible:
		return false
	if hud.device.is_open() or hud.talking() or hud.mining() or not hud.got("squad"):
		return false
	for e in crew().squad():
		if not bool(e.get("in_rover", false)):
			return true
	return not (crew().home as Dictionary).is_empty()      # nobody out: SQUAD asks who comes (Grigor 12-31)


## nobody of the squad out on foot: a tap or a hold on SQUAD asks who comes with him
func empty() -> bool:
	for e in crew().squad():
		if not bool(e.get("in_rover", false)):
			return false
	return true


## Grigor 12-31: "The squad is whoever I say comes with me, or when I call in the away team." Who's aboard the ship,
## one row each, the whole away team first
func open_pick() -> void:
	var cr = crew()
	if cr == null or (cr.home as Dictionary).is_empty():
		return
	var rows := []
	var team: Array = V3Roles.AWAY.filter(func(n): return cr.home.has(n))
	if team.size() > 1:
		rows.append({"key": "pick_team", "label": "Away team", "icon": "crew", "tone": "fine", "value": "%d" % team.size(), "id": "p:crew_join:team"})
	var rl = hud.main.play.get("roles") if hud.main.play != null else null
	for n in cr.EVERYONE:
		if not cr.home.has(n):
			continue
		var what := String(cr.ROLE.get(n, ""))
		if rl != null and not rl.info(n).is_empty():
			what = "%s · %s" % [String(rl.info(n).get("role", what)), String(rl.info(n).get("backup", ""))]
		rows.append({"key": "pick_" + n, "label": n, "icon": "you", "tone": "fine", "value": what, "id": "p:crew_join:" + n})
	hud.open_stack("Who comes with you?", rows)


## someone picked for the next order (only in Command)
## the name when exactly one is picked, else ""
func one_picked() -> String:
	var cr = crew()
	if cr == null or cr.sel.size() != 1:
		return ""
	return String(cr.sel.keys()[0])


func picked_any() -> bool:
	if live_pick != "":
		return true
	return cmd and crew() != null and not (crew().sel as Dictionary).is_empty()


# ------------------------------------------------------------------ one mate, in the live view
## Grigor 12-24 05:33Z: "When I'm not in combat mode, when I'm not in squad command mode, I should still be able to
## select my squad mates and tell them to go somewhere that I tap, but not as a whole squad, just as an individual ...
## clicking on them and then tapping next to me ... and tap and hold so that they can take an action."
## Team (Tim, Lili, Pip): tap a mate = they turn and answer ("Captain?") and are picked, one at a time; a small ring
## at their feet says who. Then: tap the land = they go there (he stays put); tap him or right by him = they come to
## him; hold a spot = their ring there (Move, Guard, Look ... plus their own skills). Tap them again = talk to them and
## let go. Tap another mate = pick that one instead. The pick lets go by itself after LIVE_HOLD s of nothing.
const LIVE_HOLD := 8.0
const LIVE_HI := ["Captain?", "Yes, Captain?", "Go ahead.", "Listening.", "What do you need?"]
var live_pick := ""
var _live_t := 0.0


func live_tap_member(n: String, nd: Node3D) -> bool:
	if cmd:
		return false
	if live_pick == n:
		live_pick = ""                         # again: a word with them, and let go
		return false
	live_pick = n
	_live_t = LIVE_HOLD
	var cr = crew()
	if cr != null and cr.members().has(n) and nd != null:
		var cs = cr.members()[n].get("cs")
		var cp: Vector3 = hud.main.captain.global_position
		if cs != null and cs.get("facing") != null:
			cs.facing = Vector2(cp.x - nd.global_position.x, cp.z - nd.global_position.z).normalized()
		hud.say(nd, n, LIVE_HI[(n.hash() + Time.get_ticks_msec() / 1500) % LIVE_HI.size()], 2.0)
	return true


func live_let_go() -> void:
	live_pick = ""


## the one picked mate goes to xz (then = what they do there); returns their line
func live_send(at: Vector2, then := "hold") -> String:
	var cr = crew()
	var n := live_pick
	if cr == null or n == "":
		return ""
	live_pick = ""
	var old: Dictionary = cr.sel
	cr.sel = {n: true}
	var line: String = cr.press("crew_send:%f:%f:%f:%f:%s:%f" % [at.x, at.y, 0.0, 0.0, then, SPACING])
	cr.sel = old if cmd else {}
	var nd: Node3D = cr.node_of(n)
	if nd != null:
		hud.say(nd, n, String(SAY.get(then, ["On my way.", "Moving.", "Going.", "Copy."][n.hash() % 4])), 2.4)
	return line


func live_come() -> void:
	var cr = crew()
	var n := live_pick
	live_pick = ""
	if cr != null and n != "":
		cr.order(n, "come")


func _live_tick(delta: float) -> void:
	if live_pick == "":
		return
	var cr = crew()
	var nd: Node3D = cr.node_of(live_pick) if cr != null else null
	_live_t -= delta / maxf(Engine.time_scale, 0.01)
	if cmd or _live_t <= 0.0 or nd == null or not nd.visible or not hud.main.captain.visible:
		live_pick = ""


# ------------------------------------------------------------------ layout
func layout() -> void:
	cards.clear()
	chips.clear()
	title_r = Rect2()
	btn_r = 0.0
	if not shown():
		staged = {}
		shout = false
		if cmd:
			set_cmd(false)
		return
	var pt := V3Style.unit
	var vs: Vector2 = hud.vsize()
	if not cmd and not hud.stack_open:
		# the SQUAD button: right edge, above the right thumb's buttons
		btn_r = pt * 25
		var y: float = vs.y * 0.56
		for b in hud._buttons:
			if b["kind"] in ["main", "small"]:
				y = minf(y, (b["c"] as Vector2).y - float(b["r"]) - pt * 14 - btn_r)
			elif b["kind"] in ["pedal", "rocker", "alt"] and (b["rect"] as Rect2).end.x > vs.x - hud.side - pt * 14 - btn_r * 2.0:
				y = minf(y, (b["rect"] as Rect2).position.y - pt * 14 - btn_r)
		btn_c = Vector2(vs.x - hud.side - pt * 14 - btn_r, maxf(y, hud.safe_top + pt * 140))
		phase_r = pt * 22 if phase_next() > 0 else 0.0
		phase_c = btn_c - Vector2(btn_r + pt * 12 + phase_r, 0)
		return
	_view()
	# the title, top
	title_r = Rect2(Vector2(vs.x * 0.5 - pt * 96, hud.safe_top + pt * 8), Vector2(pt * 172, pt * 28))
	# RAILS (Grigor 12-26 picked layout A of the combat tidy mock-up): the faces down the left edge, the squad's own
	# settings as teal icon buttons down the right edge, ORDERS and DONE under the right thumb; the middle stays clear
	# for tapping the land, raiders and cover
	var sq: Array = crew().squad()
	var keys := ["*all"]
	for e in sq:
		keys.append(String(e["name"]))
	var d := pt * 44
	var gap := pt * 12
	var items := [["stance", ""], ["fire", ""], ["form", ""]]
	if one_picked() != "":
		items.append(["team", fteam(one_picked()) if fteam(one_picked()) != "" else "-"])   # tap: A or B
	if ResourceLoader.exists(PLAN_PATH) and _plan_ready():
		items.append(["plan", ""])         # the top-down plan map (Grigor 12-24 05:48Z "Go, beside squad command")
	var done_r := pt * 40
	var done_c := Vector2(vs.x - hud.side - pt * 14 - done_r, vs.y - hud.safe_bottom - pt * 18 - done_r)
	var ord_r := pt * 30
	var ord_c := Vector2(done_c.x - done_r - pt * 14 - ord_r, done_c.y + done_r - ord_r)
	var rows: int = maxi(keys.size(), items.size())
	var top_min: float = title_r.end.y + pt * 60          # room for the details strip and a toast
	var bot_max: float = done_c.y - done_r - pt * 20
	var step := minf(d + gap, (bot_max - top_min) / maxf(rows, 1))
	d = minf(d, step - pt * 6)
	var y0 := clampf((top_min + bot_max) * 0.5 - step * rows * 0.5, top_min, bot_max - step * rows)
	for i in keys.size():
		cards.append([keys[i], Rect2(Vector2(hud.side + pt * 12, y0 + i * step), Vector2(d, d))])
	var rw := pt * 46
	for i in items.size():
		chips.append([items[i][0], items[i][1], Rect2(Vector2(vs.x - hud.side - pt * 12 - rw, y0 + i * step), Vector2(rw, minf(rw, step - pt * 6)))])
	# one picked: their details, a strip under the title (only then)
	detail_r = Rect2()
	if one_picked() != "":
		detail_r = Rect2(Vector2(hud.side + pt * 12, title_r.end.y + pt * 8), Vector2(vs.x - hud.side * 2.0 - pt * 24, pt * 40))
	chips.append(["orders", "ORDERS", Rect2(ord_c - Vector2(ord_r, ord_r), Vector2(ord_r, ord_r) * 2.0)])
	# DONE: where his main button sits (Grigor 12-23: BACK up top was too far to reach quickly)
	chips.append(["back", "DONE", Rect2(done_c - Vector2(done_r, done_r), Vector2(done_r, done_r) * 2.0)])
	_cov_t -= hud.get_process_delta_time() / maxf(Engine.time_scale, 0.01)
	if _cov_t <= 0.0:
		_cov_t = 0.5
		_find_covers()


func _stance_label() -> String:
	var v := ""
	for n in crew().picked():
		var x := String(crew().stance_of.get(n, "relaxed"))
		if v == "":
			v = x
		elif v != x:
			return "MIXED"
	return v.to_upper() if v != "" else "STANCE"


func _roe() -> String:
	var cb = combat()
	return String(cb.crew_fire) if cb != null else "return"


# ------------------------------------------------------------------ COMMAND on / off
func set_cmd(on: bool) -> void:
	menu = {}
	if on and not cmd and shown() and empty():
		open_pick()
		return
	if on == cmd:
		return
	var rig = hud.main.rig
	var cr = crew()
	if on and not shown():
		hud.toast("No squad to command. Call the away team first.")
		return
	cmd = on
	shout = false
	staged = {}
	if on:
		_base = rig._goal
		_applied = rig._goal
		_zt = 0.0
		Engine.time_scale = TIME_K
		if hud._ctl() != null:
			hud._ctl().clear_goto()
		hud._end_stick()
		if hud.foot != null:
			hud.foot.end_look()
		cr.press("crew_pick:none")             # Grigor 12-24 05:26Z: nobody picked when it opens; ALL picks everyone
		_cov_t = 0.0
		hud.toast("Command: time slowed. Tap faces (ALL for everyone), then the land, a raider or cover.")
	else:
		Engine.time_scale = 1.0
		if is_equal_approx(rig._goal, _applied):
			rig._goal = _base                      # untouched by hand: back to what it was
		if cr != null:
			cr.press("crew_pick:none")
		covers.clear()


## the view lifts: at least half as far out again, more to keep the squad on screen (2 x at most)
func _view() -> void:
	_zt -= hud.get_process_delta_time() / maxf(Engine.time_scale, 0.01)
	if _zt > 0.0:
		return
	_zt = 0.25
	var rig = hud.main.rig
	if not is_equal_approx(rig._goal, _applied):
		_base = rig._goal                          # he pinched: that is the base now
	var vs: Vector2 = hud.vsize()
	var cam: Camera3D = rig.camera
	var hw := maxf(vs.x * 0.5 - V3Style.pt(40), 40.0)
	var hh := maxf(vs.y * 0.5 - V3Style.pt(150), 40.0)
	var k := 0.0
	for e in crew().squad():
		var nd: Node3D = e.get("node")
		if nd == null or not nd.visible or bool(e.get("in_rover", false)):
			continue
		var sp := cam.unproject_position(nd.global_position + Vector3(0, 0.9, 0)) - vs * 0.5
		k = maxf(k, maxf(absf(sp.x) / hw, absf(sp.y) / hh))
	var goal := clampf(rig.size * maxf(k, 0.05), _base * 1.25, _base * 1.5)   # lift capped at x1.5: a wider view costs phone fps
	_applied = goal
	rig._goal = goal


# ------------------------------------------------------------------ hits
# ------------------------------------------------------------------ the plan's next phase (live view)
## Grigor 12-24 06:01Z: a plan runs "in phases ... it waits for my signal for phase 2". While a plan from the plan map
## runs and a phase is left: one round button beside SQUAD naming it (PHASE 2). Quiet while this phase still moves,
## amber once everyone is in place; he may press it early. The plan map's own thread owns V3Plan; this only reads it.
var phase_c := Vector2.ZERO
var phase_r := 0.0


func _plan_run():
	var pn = hud.main.get_node_or_null("V3Plan")
	if pn == null:
		return null
	var r = pn.get("run")
	return r if r != null and r.has_method("next_phase") else null


func phase_next() -> int:
	var r = _plan_run()
	return int(r.next_phase()) if r != null and not cmd else 0


func phase_at(p: Vector2) -> bool:
	return phase_r > 0.0 and p.distance_to(phase_c) <= phase_r + V3Style.pt(8)


func phase_press() -> void:
	var r = _plan_run()
	if r != null and int(r.next_phase()) > 0:
		r.next()
		if Input.has_method("vibrate_handheld"):
			Input.vibrate_handheld(20)


func _draw_phase(c) -> void:
	if phase_r <= 0.0:
		return
	var r = _plan_run()
	var n := phase_next()
	if r == null or n <= 0:
		return
	var pt := V3Style.unit
	var ready: bool = bool(r.phase_done())
	var pulse := 0.85 + 0.15 * sin(_t * 4.0) if ready else 1.0
	c.draw_circle(phase_c + Vector2(0, pt * 1.5), phase_r + pt, Color(0, 0, 0, 0.25))
	c.draw_circle(phase_c, phase_r, V3Style.a(V3Style.AMBER if ready else V3Style.SMOKE, (0.92 if ready else 0.8) * pulse))
	c.draw_arc(phase_c, phase_r, 0, TAU, 40, V3Style.a(V3Style.AMBER if ready else V3Style.HAIRLINE, 0.95), maxf(1.0, pt * 1.4), true)
	var tc := V3Style.SMOKE if ready else V3Style.TEXT
	V3Style.caps(c, Vector2(phase_c.x - phase_r, phase_c.y - pt * 3), "PHASE", 6.5, tc, HORIZONTAL_ALIGNMENT_CENTER, phase_r * 2, 700)
	V3Style.caps(c, Vector2(phase_c.x - phase_r, phase_c.y + pt * 9), str(n), 9, tc, HORIZONTAL_ALIGNMENT_CENTER, phase_r * 2, 700)


func button_at(p: Vector2) -> bool:
	return btn_r > 0.0 and p.distance_to(btn_c) <= btn_r + V3Style.pt(8)


## Command's own buttons: "card:<key>", "chip:<id>", "title" or ""
func ui_at(p: Vector2) -> String:
	if not menu.is_empty():
		var mi := V3Style.pick(menu["rects"], p)
		return "opt:%d" % mi if mi >= 0 else "menu_close"      # open list: a tap elsewhere only closes it
	var ck := V3Style.pick(cards.map(func(c): return c[1]), p)
	if ck >= 0:
		return "card:" + String(cards[ck][0])
	if detail_r.has_point(p):
		return "title"
	var hk := V3Style.pick(chips.map(func(c): return c[2]), p)
	if hk >= 0:
		return "chip:" + String(chips[hk][0])
	if title_r.has_point(p):
		return "title"
	return ""


func ui_press(id: String) -> void:
	var cr = crew()
	var pl = hud.main.play
	if id.begins_with("card:"):
		var k := id.substr(5)
		if k == "*all":
			_cycle_all()
		else:
			cr.press("crew_pick:" + k)
		return
	if id == "menu_close":
		menu = {}
		return
	if id.begins_with("opt:"):
		var oi := int(id.substr(4))
		var m := menu
		menu = {}
		if oi >= 0 and oi < (m["opts"] as Array).size():
			_menu_apply(String(m["chip"]), String(m["opts"][oi][1]))
		return
	if id in ["chip:stance", "chip:fire", "chip:form", "chip:team", "chip:orders"]:
		_menu_open(id)
		return
	match id:
		"chip:back":
			set_cmd(false)
		"chip:stance":
			var cur := _stance_label().to_lower()
			var nx: String = STANCES[(STANCES.find(cur) + 1) % 3] if cur in STANCES else "relaxed"
			for n in cr.picked():
				cr.press("crew_stance:%s:%s" % [n, nx])
			hud.toast("%s: %s." % ["Squad" if cr.picked().size() > 1 else String(cr.picked()[0]) if not cr.picked().is_empty() else "Squad", nx])
		"chip:fire":
			var nf: String = ROES[(ROES.find(_roe()) + 1) % 3]
			hud.toast(pl.press("fire_rule:" + nf))
		"chip:team":
			var who := one_picked()
			if who != "":
				set_team(who, "B" if fteam(who) == "A" else "A")
				hud.toast("%s: team %s." % [who, fteam(who)])
		"chip:plan":
			if ResourceLoader.exists(PLAN_PATH):
				var pc = load(PLAN_PATH)
				pc.of(hud.main).open()
		"chip:form":
			var nm: String = FORMS[(FORMS.find(String(cr.form)) + 1) % 4]
			hud.toast(cr.press("crew_form:" + nm))


## the chips' lists (Grigor NOTE 12-25 19:48Z: "when I tap it, it collapses up and I can chose the options. I don't
## like that cycling of things"): tap a chip = its choices stack up above it, the current one lit; tap one to pick it,
## anywhere else to close. Holding ALL lists ALL / TEAM A / TEAM B the same way.
var menu := {}                   ## {chip, opts: [[label, value, current]], rects: [Rect2], from: Rect2}

func _menu_open(id: String) -> void:
	var cr = crew()
	var opts := []
	match id:
		"chip:stance":
			var cur := _stance_label().to_lower()
			for v in STANCES:
				opts.append([{"relaxed": "RELAX"}.get(v, v.to_upper()), v, v == cur, "st:" + v])
		"chip:fire":
			for v in ROES:
				opts.append([ROE_NAME[v], v, v == _roe(), "fire:" + v])
		"chip:form":
			for v in FORMS:
				opts.append([v.to_upper(), v, v == String(cr.form), "form:" + v])
		"chip:orders":
			for sh in SHOUT_SETS[moment()]:
				opts.append([sh[1], sh[0], false])
		"chip:team":
			var who := one_picked()
			if who == "":
				return
			for v in ["A", "B"]:
				opts.append(["TEAM " + v, v, fteam(who) == v])
		"card:*all":
			var al := _all_label()
			for v in ["ALL", "TEAM A", "TEAM B"]:
				opts.append([v, v, v == al and cr.sel.size() > 0])
	var from := Rect2()
	for ch in chips:
		if "chip:" + String(ch[0]) == id:
			from = ch[2]
	for cd in cards:
		if "card:" + String(cd[0]) == id:
			from = cd[1]
	if from.size == Vector2.ZERO:
		return
	var pt := V3Style.unit
	var vs: Vector2 = hud.vsize()
	var side: bool = id in ["chip:stance", "chip:fire", "chip:form", "chip:team", "chip:plan"]   # right rail: opens to its left
	var w := pt * 60 if side else from.size.x
	for o in opts:
		w = maxf(w, V3Style.caps_width(String(o[0]), 7.5, 650) + pt * (52 if o.size() > 3 else 26))
	var h := pt * 40 if side else pt * 34
	var rects := []
	if side:
		var x := from.position.x - pt * 8 - w
		var y := clampf(from.position.y, title_r.end.y + pt * 8, vs.y - hud.safe_bottom - pt * 8 - opts.size() * (h + pt * 4))
		for i in opts.size():
			rects.append(Rect2(Vector2(x, y), Vector2(w, h)))
			y += h + pt * 4
	else:
		var x := clampf(from.get_center().x - w * 0.5, pt * 8, vs.x - pt * 8 - w)
		var y := from.position.y - pt * 6
		for i in opts.size():
			y -= h
			rects.append(Rect2(Vector2(x, y), Vector2(w, h)))
			y -= pt * 4
	menu = {"chip": id, "opts": opts, "rects": rects, "from": from}
	for ti in hud._toasts.size():              # nothing lies over the list while it is open: they fade out
		hud.dismiss_toast(ti)


func _menu_apply(id: String, v: String) -> void:
	var cr = crew()
	var pl = hud.main.play
	match id:
		"chip:stance":
			for n in cr.picked():
				cr.press("crew_stance:%s:%s" % [n, v])
			hud.toast("%s: %s." % ["Squad" if cr.picked().size() != 1 else String(cr.picked()[0]), v])
		"chip:fire":
			hud.toast(pl.press("fire_rule:" + v))
		"chip:form":
			hud.toast(cr.press("crew_form:" + v))
		"chip:team":
			var who := one_picked()
			if who != "":
				set_team(who, v)
				hud.toast("%s: team %s." % [who, v])
		"chip:orders":
			SHOUTS = SHOUT_SETS[moment()]
			do_shout(v)
		"card:*all":
			var key: String = {"ALL": "*all", "TEAM A": "*A", "TEAM B": "*B"}[v]
			cr.press("crew_pick:none")
			for n in team(key):
				cr.press("crew_pick:" + String(n))


func _draw_menu(c) -> void:
	if menu.is_empty():
		return
	var pt := V3Style.unit
	var from: Rect2 = menu["from"]
	hud._flush(c)
	if String(menu["chip"]) == "chip:orders":
		c.draw_arc(from.get_center(), from.size.x * 0.5, 0, TAU, 40, V3Style.a(V3Style.AMBER, 0.95), maxf(1.0, pt * 1.5), true)
	else:
		c.draw_rect(from.grow(pt * 1.5), V3Style.a(V3Style.AMBER, 0.95), false, maxf(1.0, pt * 1.5))   # the chip it came from (outline: panel() fills a clear colour with smoke)
	for i in (menu["opts"] as Array).size():
		var r: Rect2 = menu["rects"][i]
		var o: Array = menu["opts"][i]
		var cur: bool = o[2]
		var col: Color = V3Style.TEAL if cur else V3Style.TEXT
		V3Style.panel(c, r, V3Style.a(V3Style.SMOKE, V3Style.GLASS_SHEET), V3Style.a(V3Style.TEAL if cur else V3Style.HAIRLINE, 0.95), 6)
		if o.size() > 3:
			_glyph(c, String(o[3]), r.position + Vector2(pt * 20, r.size.y * 0.5), 14, col)
			V3Style.caps(c, Vector2(r.position.x + pt * 38, r.get_center().y + pt * 3), String(o[0]), 7.5, col, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - pt * 44, 700 if cur else 650)
		else:
			V3Style.caps(c, Vector2(r.position.x, r.get_center().y + pt * 3), String(o[0]), 7.5, col, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 700 if cur else 650)


## the squad's settings as pictures (Grigor 12-26: "formation should just display what type of formation it is"):
## "st:<stance>", "fire:<rule>", "form:<shape>" (the shape drawn as dots), "plan"
func _glyph(c, g: String, at: Vector2, size: float, col: Color) -> void:
	var pt := V3Style.unit
	var k := g.get_slice(":", 1)
	if g.begins_with("st:"):
		V3Style.icon(c, {"relaxed": "relax", "sneak": "sneak", "combat": "combat"}.get(k, "relax"), at, size, col)
	elif g.begins_with("fire:"):
		V3Style.icon(c, "target" if k == "will" else "firerule", at, size, col)
		if k == "hold":
			var q := pt * size * 0.45
			c.draw_line(at + Vector2(-q, q), at + Vector2(q, -q), col, maxf(1.0, pt * 1.6))
	elif g.begins_with("form:"):
		var u := pt * size / 14.0
		var pts: Array = {"line": [[-6, 0], [-3, 0], [0, 0], [3, 0], [6, 0]], "column": [[0, -6], [0, -2], [0, 2], [0, 6]],
			"wedge": [[0, -4], [-3, 0], [3, 0], [-6, 4], [6, 4]], "spread": [[-6, -5], [5, -6], [0, 0], [-5, 5], [6, 5]]}.get(k, [])
		for p in pts:
			c.draw_circle(at + Vector2(p[0], p[1]) * u, maxf(1.0, u * 1.25), col)
	elif g == "plan":
		V3Style.icon(c, "map", at, size, col)


## hold a card: that member's own orders; hold ALL: pick everyone, team A or team B from a list
func ui_hold(id: String) -> void:
	if id == "card:*all" or id == "chip:orders":
		_menu_open(id)
		return
	if not id.begins_with("card:"):
		return
	# Grigor NOTE 12-24 04:27Z: "the squad-mate specific orders should be usable through the squad command menu too,
	# when holding a member's card": hold a face = their own ring (role jobs first). Teams moved to a TEAM chip.
	var n := id.substr(5)
	hud.open_ring("sq:" + n)


## ALL: everyone, and again: nobody (Grigor 12-22)
func _cycle_all() -> void:
	var cr = crew()
	var all := team("*all")
	var now := (cr.sel as Dictionary).keys()
	var full: bool = not all.is_empty() and now.size() == all.size() and all.all(func(q): return now.has(q))
	cr.press("crew_pick:none")
	if full:
		hud.toast("Nobody picked.")
		return
	for q in all:
		cr.press("crew_pick:" + q)
	hud.toast("Whole squad picked.")


## hold ALL: team A > team B > team A
func _cycle_teams() -> void:
	var cr = crew()
	var nx := "*B" if _all_label() == "TEAM A" else "*A"
	if team(nx).is_empty():
		nx = "*A" if nx == "*B" else "*B"
	if team(nx).is_empty():
		return
	cr.press("crew_pick:none")
	for q in team(nx):
		cr.press("crew_pick:" + q)
	hud.toast({"*A": "Team A picked.", "*B": "Team B picked."}[nx])


## the label on the ALL card: what is picked now
func _all_label() -> String:
	var cr = crew()
	var now := (cr.sel as Dictionary).keys()
	for k in ["*all", "*A", "*B"]:
		var mem := team(k)
		if not mem.is_empty() and mem.size() == now.size() and mem.all(func(q): return now.has(q)):
			return {"*all": "ALL", "*A": "TEAM A", "*B": "TEAM B"}[k]
	return "ALL"


# ------------------------------------------------------------------ SHOUT
func shout_open() -> void:
	if empty():
		open_pick()
		return
	shout = true
	shout_pick = ""
	SHOUTS = SHOUT_SETS[moment()]
	if Input.has_method("vibrate_handheld"):
		Input.vibrate_handheld(15)


func _ang(i: int) -> float:
	return SHOUT_ANG5[i] if SHOUTS.size() >= 5 else SHOUT_ANG[i]


func _shout_spots() -> Array:
	var out := []
	for i in SHOUTS.size():
		var a := deg_to_rad(_ang(i))
		out.append(btn_c + Vector2(cos(a), sin(a)) * V3Style.pt(SHOUT_R5 if SHOUTS.size() >= 5 else SHOUT_R))
	return out


## what's going on decides the four shouts: someone hurt > a fight > by the rover or the Brask > exploring
func moment() -> String:
	var cb = combat()
	var rl = hud.main.play.get("roles")
	var down: bool = cb != null and not (cb.crew_down as Dictionary).is_empty()
	if down or (rl != null and rl._hurt() and (cb == null or cb.in_fight() or hud.main.play.body.wound > 0.25)):
		return "hurt"
	if cb != null and cb.in_fight():
		return "fight"
	var m = hud.main
	var cp: Vector3 = m.captain.global_position
	if m.rover != null and not m.rover.aboard and m.rover.global_position.distance_to(cp) < 12.0:
		return "ride"
	if m._parked and Vector2(cp.x - m._ship_at.x - m.sk.foot.x, cp.z - m._ship_at.z - m.sk.foot.z).length() < m.sk.crew_near:   # by her ramp
		return "shipin" if not (crew().flown as Dictionary).is_empty() else "ship"
	return "explore"


func shout_hover(p: Vector2) -> void:
	shout_pick = ""
	var v := p - btn_c
	if v.length() > V3Style.pt(FLICK):
		# a flick: the way the finger went picks the shout, however far it went
		var ang := fposmod(rad_to_deg(v.angle()), 360.0)
		var best := 999.0
		for i in SHOUTS.size():
			var da := absf(fposmod(ang - _ang(i) + 180.0, 360.0) - 180.0)
			if da < best and da < 26.0:
				best = da
				shout_pick = SHOUTS[i][0]
		if shout_pick != "":
			return
	var spots := _shout_spots()
	var bd := V3Style.pt(48)
	for i in spots.size():
		var d: float = p.distance_to(spots[i])
		if d < bd:
			bd = d
			shout_pick = SHOUTS[i][0]


func shout_release(p: Vector2) -> void:
	shout_hover(p)
	shout = false
	if shout_pick != "":
		do_shout(shout_pick)
	shout_pick = ""


func do_shout(id: String) -> String:
	if id == "ask":                            # everything that isn't an order for a fight (V3Asks)
		hud.main._play_press("asks")
		return ""
	var cr = crew()
	var cb = combat()
	var pl = hud.main.play
	var m = hud.main
	var words := ""
	for st in SHOUT_SETS.values():
		for s in st:
			if s[0] == id:
				words = s[2]
	var fight: bool = cb != null and cb.in_fight()
	var line := ""
	var cp: Vector3 = m.captain.global_position
	cr.quiet = true
	line = _shout_do(id, cr, cb, pl, m, fight, cp)
	cr.quiet = false
	if line == "" and not id in ["onme", "hold", "cover", "fallback", "medic"]:
		return ""
	hud.say(m.captain, "", words, 2.2)
	_answer(id, _who)
	return line


var _who := ""
func _shout_do(id: String, cr, cb, pl, m, fight: bool, cp: Vector3) -> String:
	var line := ""
	var who := ""
	match id:
		"fallback":
			if cb != null:
				cb.set_tactic("")
			line = pl.press("crew_all:come")
		"scan":
			cr.sel = {}
			for e in cr.squad():
				if not bool(e.get("down", false)) and not bool(e.get("in_rover", false)):
					cr.sel[String(e["name"])] = true
			if cr.sel.is_empty():
				hud.toast("No one out to send.")
				return ""
			line = cr.send(Vector2(cp.x, cp.z) + m.captain.facing * 2.0, Vector2.ZERO, "scan", 1.2)
			for n in cr.act:
				if cr.act[n] == "going to scan":
					who = n
		"spread":
			cr.sel = {}
			for e in cr.squad():
				if not bool(e.get("down", false)) and not bool(e.get("in_rover", false)):
					cr.sel[String(e["name"])] = true
			var f2: Vector2 = m.captain.facing
			line = cr.send(Vector2(cp.x, cp.z) + f2 * 3.0, f2, "watch", 3.6)
			cr.sel = {}
		"coverme":
			line = cb.set_tactic("suppress") if cb != null and fight else pl.press("crew_all:hold")
		"guard":
			var rp: Vector3 = m.rover.global_position
			cr.sel = {}
			for e in cr.squad():
				if not bool(e.get("down", false)) and not bool(e.get("in_rover", false)):
					cr.sel[String(e["name"])] = true
			line = cr.send(Vector2(rp.x, rp.z), Vector2(cp.x - rp.x, cp.z - rp.z).normalized() * -1.0, "guard", 3.0)
			cr.sel = {}
		"mount":
			m.rover.mount_up()
			line = "Mount up."
			who = "Rook"
		"load":
			var rl = pl.get("roles")
			line = rl.press("role_load") if rl != null else ""
			if line == "":
				line = "Nothing to load."
			who = "Odile"
		"medic":
			var rl = pl.get("roles")
			var med := "Sefu" if rl.skill("Sefu", "medic") > 0.9 and cr.orders.has("Sefu") else "Mira"
			who = med
			var dn := ""
			if cb != null:
				for q in cb.crew_down:
					if q != med:
						dn = q
						break
			line = rl.press("role_revive:%s:%s" % [med, dn]) if dn != "" else rl.press("role_treat:" + med)
		"board":
			for e in cr.squad():
				var bn := String(e["name"])
				if not bool(e.get("down", false)) and not bool(e.get("in_rover", false)) and not cr.flown.has(bn):
					cr.order(bn, "ship")
					if who == "":
						who = bn
			if m.has_method("ramp_toggle") and not m.ramp_open:
				m.ramp_toggle(true)
			line = "All aboard." if who != "" else ""
			if line == "":
				hud.toast("Everyone's aboard already.")
				return ""
		"disembark":
			if m.has_method("ramp_toggle") and not m.ramp_open:
				m.ramp_toggle(true)
			var names: Array = (cr.flown as Dictionary).keys()
			line = cr.disembark()
			who = String(names[0]) if not names.is_empty() else ""
		"onme":
			# Grigor NOTE 12-26: the first ON ME after he placed them = they keep their place round him at his pace;
			# ON ME again (nobody placed) = back into formation behind him
			var kept: Array = cr.on_me_keep() if cr.has_method("on_me_keep") else []
			if not kept.is_empty():
				if fight:
					cb.set_tactic("")
				_who = String(kept[0])
				return "Keeping our spots round you."
			if not (cr.flown as Dictionary).is_empty() and m._parked:
				cr.disembark()                    # aboard: ON ME brings them down the ramp to him
			# Grigor NOTE 12-24 04:54Z: ON ME = they fall in behind him in a column, in his footsteps
			cr.form = "column"
			cr.trail = true
			line = pl.press("crew_all:follow")
			if fight:
				cb.set_tactic("")
		"onguard":
			# ... and ON GUARD = a ring round him, each facing out, Sefu at his back
			line = pl.press("crew_all:ring")
		"hold":
			line = pl.press("crew_all:hold")
		"target":
			var tg: Dictionary = cb.target() if cb != null else {}
			if tg.is_empty() and cb != null:
				cb._pick_target()
				tg = cb.target()
			if tg.is_empty():
				hud.toast("No target in sight.")
				return ""
			line = cb.set_tactic("attack")
		"flank", "suppress":
			if cb == null or not fight:
				return ""
			line = cb.set_tactic(id)
		"cover":
			if fight:
				line = cb.set_tactic("")
			else:
				for e in cr.squad():
					var nd: Node3D = e.get("node")
					if nd == null or bool(e.get("down", false)) or bool(e.get("in_rover", false)):
						continue
					cr.sel = {String(e["name"]): true}
					cr.send(Vector2(nd.global_position.x, nd.global_position.z), Vector2.ZERO, "cover")
				cr.sel = {}
				line = "Taking cover."
	_who = who
	return line


## the crew answer him: one of them (the one it's for, else the nearest) says a short line and gives a hand signal
func _answer(id: String, who := "") -> void:
	var cr = crew()
	var cp: Vector3 = hud.main.captain.global_position
	if who == "" or cr.node_of(who) == null or not cr.node_of(who).visible:
		who = ""
		var bd := INF
		for e in cr.squad():
			var nd: Node3D = e.get("node")
			if nd == null or not nd.visible or bool(e.get("down", false)) or bool(e.get("in_rover", false)):
				continue
			var d := nd.global_position.distance_to(cp)
			if d < bd and d < 60.0:
				bd = d
				who = String(e["name"])
	if who == "" or not ANSWERS.has(id):
		return
	var nd: Node3D = cr.node_of(who)
	var a: Array = ANSWERS[id]
	signals = signals.filter(func(sg): return sg["node"] != nd)
	signals.append({"node": nd, "kind": a[1], "t": 1.6})
	var line: String = a[0]
	get_tree_safe_timer(0.45, func(): hud.say(nd, who, line, 2.4))


## a short delay with no node of our own (the crew answer a beat after his shout)
func get_tree_safe_timer(s: float, f: Callable) -> void:
	var tr: SceneTree = hud.get_tree()
	if tr == null:
		f.call()
		return
	tr.create_timer(s, true, false, true).timeout.connect(f)


# ------------------------------------------------------------------ COMMAND orders
## send the picked ones; the order uses the pick up (Grigor 12-22: pick, tap, done: nobody stays picked)
func cmd_send(at: Vector2, face := Vector2.ZERO, then := "hold", gap := SPACING) -> String:
	var cr = crew()
	if not picked_any():
		hud.toast("Pick someone first: tap a face, or ALL.")
		return ""
	var who: Array = cr.picked()
	var line: String = cr.press("crew_send:%f:%f:%f:%f:%s:%f" % [at.x, at.y, face.x, face.y, then, gap])
	cr.sel = {}
	if line == "":
		hud.toast("They can't go: no one out to send.")
	elif SAY.has(then) and not who.is_empty():
		var nd: Node3D = cr.node_of(String(who[0]))
		if nd != null:
			hud.say(nd, String(who[0]), SAY[then], 3.0)
	return line


## a tap in Command: a squad member (pick), a raider (attack), a cover marker (take cover) or the land (move)
func cmd_tap(p: Vector2) -> void:
	var cr = crew()
	var m = hud.main
	var cam: Camera3D = m.rig.camera
	for cv in covers:                        # a cover marker right under the finger beats a person beside it
		if p.distance_to(cam.unproject_position(cv)) < V3Style.pt(12):
			cmd_send(Vector2(cv.x, cv.z), Vector2.ZERO, "cover")
			return
	var reach := V3Style.pt(26)
	var who := ""
	for e in cr.squad():
		var nd: Node3D = e.get("node")
		if nd == null or not nd.visible:
			continue
		var d := p.distance_to(cam.unproject_position(nd.global_position + Vector3(0, 0.9, 0)))
		if d < reach:
			reach = d
			who = String(e["name"])
	if who != "":
		cr.press("crew_pick:" + who)
		return
	if _rover_at(p):
		board()
		return
	if picked_any() and ship_at_px(p):
		board_ship(cr.picked())              # Grigor NOTE 12-29 20:16Z: tap ALL, then the ship = they go aboard
		cr.sel = {}
		return
	var foe := raider_at(p)
	if foe != "":
		attack(foe)
		return
	for cv in covers:
		if p.distance_to(cam.unproject_position(cv)) < V3Style.pt(22):
			cmd_send(Vector2(cv.x, cv.z), Vector2.ZERO, "cover")
			return
	var g = m.ctl.ground_hit(p) if m.get("ctl") != null else null
	if g != null:
		cmd_send(Vector2(g.x, g.z))
		hud.foot.ping(g)


## the Burro under the finger (its body, on screen)
func _rover_at(p: Vector2) -> bool:
	var rv = hud.main.get("rover")
	if rv == null or not rv.visible:
		return false
	var cam: Camera3D = hud.main.rig.camera
	var c := cam.unproject_position(rv.global_position + Vector3(0, 1.0, 0))
	var f := cam.unproject_position(rv.global_position + rv.global_basis.x * 2.6 + Vector3(0, 1.0, 0))
	var b := cam.unproject_position(rv.global_position - rv.global_basis.x * 2.6 + Vector3(0, 1.0, 0))
	var seg := Geometry2D.get_closest_point_to_segment(p, f, b)
	return p.distance_to(seg) < V3Style.pt(18) or p.distance_to(c) < V3Style.pt(22)


## the parked ship under the finger: her hull on the ground (her outline, a little grown, nose east) or her middle on
## screen
func ship_at_px(p: Vector2) -> bool:
	var m = hud.main
	if not bool(m.get("_parked")) or m.flight.phase != "ground" or m.get("sk") == null:
		return false
	if _hull_at_px(p, m._ship_at, m.sk):
		return true
	for e in m.fleet.standing():                # another of his ships: she is the one he means
		if _hull_at_px(p, e[0], e[1]):
			return m.fleet.take(e[1].id)
	return false


func _hull_at_px(p: Vector2, at: Vector3, sk: ShipKind) -> bool:
	var m = hud.main
	if p.distance_to(m.rig.camera.unproject_position(at + Vector3(0, sk.mid, 0))) < V3Style.pt(sk.tap_r * 0.6):
		return true
	var g = m.ctl.ground_hit(p) if m.get("ctl") != null else null
	if g == null:
		return false
	return Rect2(sk.half.position + Vector2(at.x, at.z), sk.half.size).grow(1.5).has_point(Vector2(g.x, g.z))


## these walk up her ramp and wait in the hold (V3Crew "ship"); the ramp comes down for them if it was up
func board_ship(names: Array) -> void:
	var cr = crew()
	var m = hud.main
	var went: Array = []
	for n in names:
		var e: Dictionary = {}
		for q in cr.squad():
			if String(q["name"]) == String(n):
				e = q
		if e.is_empty() or bool(e.get("down", false)) or bool(e.get("in_rover", false)) or cr.flown.has(n):
			continue
		var q0: bool = cr.quiet
		cr.quiet = true                      # one line for them all, below
		cr.order(String(n), "ship")
		cr.quiet = q0
		went.append(String(n))
	if went.is_empty():
		hud.toast("They're aboard already.")
		return
	if m.has_method("ramp_toggle") and not m.ramp_open:
		m.ramp_toggle(true)
	var nd: Node3D = cr.node_of(went[0])
	if nd != null:
		hud.say(nd, went[0], "Going aboard." if went.size() == 1 else "All aboard.", 2.2)
	hud.toast("%s: to the %s." % [went[0] if went.size() == 1 else "Squad", String(m.sk.title)])


## the picked ones walk to the rover and climb into their seats (V2 mount_up, only them)
func board() -> void:
	var cr = crew()
	var rv = hud.main.get("rover")
	if not picked_any() or rv == null:
		hud.toast("Pick someone first: tap a face.")
		return
	var who: Array = cr.picked()
	for n in who:
		cr.order(n, "")                      # off the squad's orders: the rover has them now
	rv.mount_up(who)
	cr.sel = {}
	hud.toast("%s: to the %s." % [String(who[0]) if who.size() == 1 else "Squad", rv.title])


func raider_at(p: Vector2) -> String:
	var cb = combat()
	if cb == null:
		return ""
	var cam: Camera3D = hud.main.rig.camera
	var best := ""
	var bd := V3Style.pt(26)
	for h in cb.hostiles():
		var n: Node3D = h.get("node")
		if n == null or not n.visible or not (String(h.get("state", "")) in ["calm", "warn", "alert"]):
			continue
		var d := p.distance_to(cam.unproject_position(n.global_position + Vector3(0, 0.9, 0)))
		if d < bd:
			bd = d
			best = String(h["id"])
	return best


## attack a raider: in a fight his aim locks on them and the squad moves up on them; before one they close in and hunt
func attack(id: String) -> void:
	var cb = combat()
	var r: Dictionary = cb._raider_by(id)
	if r.is_empty():
		return
	var n: Node3D = r["node"]
	var foe := Vector2(n.position.x, n.position.z)
	if cb.in_fight():
		cb.press("aim:" + id)
		var line: String = cb.set_tactic("attack")
		crew().sel = {}
		hud.toast(line if line != "" else "Attack %s." % r["name"])
		return
	var cr = crew()
	var mid := Vector2.ZERO
	var k := 0
	for q in cr.picked():
		var nd: Node3D = cr.node_of(q)
		if nd != null:
			mid += Vector2(nd.global_position.x, nd.global_position.z)
			k += 1
	if k == 0:
		return
	mid /= k
	var at := foe + (mid - foe).normalized() * 12.0
	cmd_send(at, (foe - at).normalized(), "hunt")


## cover markers: the sheltered side of rocks and walls near him, away from the nearest raider (or his facing)
func _find_covers() -> void:
	covers.clear()
	var cb = combat()
	if cb == null:
		return
	var m = hud.main
	var cap := Vector2(m.captain.global_position.x, m.captain.global_position.z)
	var fc0: Vector2 = m.cs.facing if m.get("cs") != null else Vector2(0, -1)
	var foe: Vector2 = cap + fc0 * 30.0
	var bd := 120.0
	var foes: Array[Vector2] = []
	for r in cb.alive():
		var n: Node3D = r["node"]
		if n.visible:
			foes.append(Vector2(n.position.x, n.position.z))
		var d := Vector2(n.position.x, n.position.z).distance_to(cap)
		if d < bd:
			bd = d
			foe = Vector2(n.position.x, n.position.z)
	var found := []
	for c in cb._cov(cap, 34.0):
		if float(c["h"]) < 1.1:
			continue
		var cp: Vector2 = c["pos"]
		if cp.distance_to(cap) > 34.0:
			continue
		var spot: Vector2 = cp + (cp - foe).normalized() * (float(c["r"]) + 0.6)
		if foes.any(func(q): return q.distance_to(spot) < 2.5):
			continue                                 # one of them is behind it: a tap there means him, not his crate
		found.append([spot.distance_to(cap), spot])
	found.sort_custom(func(a, b): return a[0] < b[0])
	for f in found.slice(0, 8):
		var s: Vector2 = f[1]
		covers.append(Vector3(s.x, m.ground.height_at(s.x, s.y), s.y))


# ------------------------------------------------------------------ drag orders (Command)
func stage(sp: Vector2) -> bool:
	if not picked_any():
		return false
	var g = hud.main.ctl.ground_hit(sp)
	if g == null:
		return false
	staged = {"at": g, "face": Vector2.ZERO, "n": crew().picked().size(), "sp": sp, "spread": 1.0}
	return true


## the drag: its way = where they face, its length = how far apart they stand (several people only)
func stage_drag(sp: Vector2) -> void:
	if staged.is_empty():
		return
	var d: Vector2 = sp - staged["sp"]
	if d.length() < V3Style.pt(14):
		return
	var g = hud.main.ctl.ground_hit(sp)
	if g == null:
		return
	var a: Vector3 = staged["at"]
	var f := Vector2(g.x - a.x, g.z - a.z)
	if f.length() > 0.3:
		staged["face"] = f.normalized()
		staged["len"] = f.length()
		if int(staged.get("n", 1)) > 1:
			staged["spread"] = clampf(f.length() / SPREAD_REF, 0.6, 3.0)


func spacing() -> float:
	return SPACING * float(staged.get("spread", 1.0))


## the finger lifts: they go there, facing the drag's way, as far apart as it said
func send_staged() -> void:
	if staged.is_empty():
		return
	var a: Vector3 = staged["at"]
	var fc: Vector2 = staged["face"]
	var gap := spacing()
	staged = {}
	cmd_send(Vector2(a.x, a.z), fc, "hold", gap)


func cancel() -> void:
	staged = {}


## valley's land ring with someone picked (Command): the extras there
func spot_items(xz: String) -> Array:
	var own := []
	_live_t = maxf(_live_t, LIVE_HOLD + 10.0)      # the ring is up: don't let go under his finger
	var pl = hud.main.play
	if live_pick != "" and pl != null and pl.get("roles") != null and live_pick in V3Roles.AWAY:
		for it in pl.roles.items_for(live_pick):     # their own skills (PATCH ME UP, SCOUT AHEAD ...)
			own.append({"id": "p:" + String(it[1]), "label": _short_l(String(it[0]).capitalize()), "icon": "crew"})
	return [{"id": "spot:sq_hold:" + xz, "label": "Move here", "icon": "waypoint", "main": true},
		{"id": "spot:sq_guard:" + xz, "label": "Guard", "icon": "eye"},
		{"id": "spot:sq_look:" + xz, "label": "Look around", "icon": "search"},
		{"id": "spot:sq_scan:" + xz, "label": "Scan", "icon": "scan"},
		{"id": "spot:sq_hunt:" + xz, "label": "Hunt", "icon": "target"},
		{"id": "spot:sq_cover:" + xz, "label": "Cover", "icon": "sneak"},
		{"id": "spot:sq_watch:" + xz, "label": "Watch", "icon": "eye"},
		{"id": "spot:sq_ship:" + xz, "label": "Then ship", "icon": "ship"}] + own


func _short_l(t: String) -> String:
	return t if t.length() <= 14 else t.substr(0, 13) + "."


# ------------------------------------------------------------------ fire teams
## A / B as he set them, else the squad in halves (V2 hud.fteam)
func team(k: String) -> Array:
	var live := []
	for e in crew().squad():
		if not bool(e.get("down", false)) and not bool(e.get("in_rover", false)):
			live.append(String(e["name"]))
	if k == "*all":
		return live
	var out := []
	for i in live.size():
		if fteam(live[i], i, live.size()) == k.substr(1):
			out.append(live[i])
	return out


func fteam(n: String, i := -1, count := 3) -> String:
	if not teams.is_empty():
		return String(teams.get(n, ""))
	if i < 0:
		var names: Array = crew().squad().map(func(e): return String(e["name"]))
		i = names.find(n)
		count = names.size()
	if count < 2:
		return ""
	return "A" if i < (count + 1) / 2 else "B"


func set_team(n: String, k: String) -> void:
	if teams.is_empty():                       # the first change freezes the automatic split, so nobody else moves
		var names: Array = crew().squad().map(func(e): return String(e["name"]))
		var split := {}
		for i in names.size():
			split[names[i]] = fteam(names[i], i, names.size())
		teams = split
	teams[n] = k
	hud.toast("%s: %s." % [n, ("team " + k) if k != "" else "no fire team"])


## Command's cones for the HUD: his and the squad's (the raiders' come from play.combat.cones())
func tac_cones() -> Array:
	var out := []
	if not cmd:
		return out
	var m = hud.main
	if m.get("cs") != null and m.captain.visible:
		out.append({"pos": m.captain.global_position, "facing": m.cs.facing, "half": 55.0, "reach": combat().fire_range(), "state": "calm", "mine": true})
	var rv = m.get("rover")
	for e in crew().squad():
		var n := String(e["name"])
		if bool(e.get("in_rover", false)) or bool(e.get("down", false)) or rv == null or not rv.crew.has(n):
			continue
		var cs2 = rv.crew[n].get("cs")
		var nd: Node3D = e.get("node")
		if cs2 == null or nd == null or not nd.visible:
			continue
		out.append({"pos": nd.global_position, "facing": cs2.facing, "half": 55.0, "reach": combat().fire_range(), "state": "calm", "squad": true})
	return out


## kept for the valley's "sq:<name>" ring (a member's own orders)
func ring_for(n: String) -> Array:
	var c = crew()
	if c == null:
		return []
	var out := []
	var pl = hud.main.play
	if pl != null and pl.get("roles") != null and n in V3Roles.AWAY:
		for it in pl.roles.items_for(n):     # their own jobs: PATCH ME UP, SCOUT AHEAD, BRING THE ROVER ...
			out.append({"id": "p:" + String(it[1]), "label": String(it[0]).capitalize(), "icon": "crew", "main": out.is_empty() and bool(it[2])})
	return out + [{"id": "sq:crew:follow:" + n, "label": "Follow", "icon": "crew", "main": out.is_empty()},
		{"id": "sq:crew:hold:" + n, "label": "Hold", "icon": "close"},
		{"id": "sq:crew:come:" + n, "label": "Come", "icon": "waypoint"},
		{"id": "sq:crew:ship:" + n, "label": "To the ship", "icon": "ship"},
		] + STANCES.filter(func(v): return v != String(c.stance_of.get(n, "relaxed"))).map(func(v): return {"id": "sq:crew_stance:%s:%s" % [n, v], "label": {"relaxed": "Relax"}.get(v, v.capitalize()), "icon": {"relaxed": "relax", "sneak": "sneak", "combat": "combat"}[v]})


## valley_main's tap path: with one mate picked in the live view, a tap on the land sends them (he stays put), a tap on
## him or right by him calls them over. A tap on a person goes on to the valley (pick another / talk).
func send_tap(sp: Vector2) -> bool:
	if cmd or live_pick == "":
		return false
	var m = hud.main
	var cam: Camera3D = m.rig.camera
	var cr = crew()
	var dc := sp.distance_to(cam.unproject_position(m.captain.global_position + Vector3(0, 0.9, 0)))
	for e in cr.squad():
		var nd: Node3D = e.get("node")
		if nd == null or not nd.visible:
			continue
		var d := sp.distance_to(cam.unproject_position(nd.global_position + Vector3(0, 0.9, 0)))
		if d < V3Style.pt(28) and d < dc:
			return false                         # on a mate (nearer than him): the valley picks / talks
	if dc < V3Style.pt(34):
		live_come()
		return true
	if ship_at_px(sp):
		var n := live_pick
		live_pick = ""
		board_ship([n])                          # one mate picked + a tap on the ship: aboard
		return true
	var g = m.ctl.ground_hit(sp) if m.get("ctl") != null else null
	if g == null:
		return false
	if Vector2(g.x - m.captain.global_position.x, g.z - m.captain.global_position.z).length() < 2.5:
		live_come()                              # "tapping next to me or a space around me so that they come by"
	else:
		live_send(Vector2(g.x, g.z))
	hud.foot.ping(g)
	return true


# ------------------------------------------------------------------ drawing
## the live pick: a thin teal ring at their feet (squashed for the 3/4 view), fading out as the pick runs out
func _draw_live(c) -> void:
	if live_pick == "" or cmd:
		return
	var nd: Node3D = crew().node_of(live_pick)
	if nd == null:
		return
	var cam: Camera3D = hud.main.rig.camera
	var fp := cam.unproject_position(nd.global_position)
	var r := V3Style.pt(11)
	var a := clampf(_live_t / 1.5, 0.25, 1.0) * (0.75 + 0.25 * sin(_t * 5.0))
	var col := Color(V3Style.TEAL, 0.85 * a)
	var pts := PackedVector2Array()
	for i in 25:
		var t := TAU * i / 24.0
		pts.append(fp + Vector2(cos(t) * r, sin(t) * r * 0.5))
	c.draw_polyline(pts, col, V3Style.pt(1.5), true)

func _health(n: String) -> Color:
	var cb = combat()
	if cb == null:
		return V3Style.TEAL
	if cb.crew_down.has(n):
		return V3Style.DANGER
	return V3Style.AMBER if int(cb.crew_hits.get(n, 0)) > 0 else V3Style.TEAL


## health left 0..1 (hits left of four)
func _hp(n: String, down := false) -> float:
	var cb = combat()
	if down:
		return 0.0
	if cb == null:
		return 1.0
	return clampf(1.0 - float(cb.crew_hits.get(n, 0)) / 4.0, 0.0, 1.0)


func draw(c, delta: float) -> void:
	_t += delta / maxf(Engine.time_scale, 0.01)
	_live_tick(delta)
	_draw_live(c)
	_draw_lock(c)
	if btn_r > 0.0:
		_draw_button(c)
	_draw_phase(c)
	if shout:
		_draw_shout(c)
	_draw_signals(c, delta / maxf(Engine.time_scale, 0.01))
	if not cmd:
		return
	_draw_cmd_world(c)
	if not staged.is_empty():
		_draw_staged(c)
	_draw_cmd_ui(c)
	hud._flush(c)
	_draw_menu(c)


func _draw_button(c) -> void:
	var pt := V3Style.unit
	var lit := shout
	c.draw_circle(btn_c + Vector2(0, pt * 1.5), btn_r + pt, Color(0, 0, 0, 0.25))
	c.draw_circle(btn_c, btn_r, V3Style.a(V3Style.AMBER if lit else V3Style.SMOKE, 0.92 if lit else 0.86))
	c.draw_arc(btn_c, btn_r, 0, TAU, 40, V3Style.a(V3Style.AMBER if lit else V3Style.HAIRLINE, 0.95), maxf(1.0, pt * 1.4), true)
	V3Style.caps_fit(c, Vector2(btn_c.x - btn_r + pt * 3, btn_c.y + pt * 1.5), "SQUAD", 10, V3Style.SMOKE if lit else V3Style.TEXT, btn_r * 2 - pt * 6, 700)
	if not lit and not empty():
		V3Style.hold_mark(c, btn_c, btn_r)
	var sq: Array = crew().squad()
	for i in sq.size():
		var col := _health(String(sq[i]["name"]))
		if bool(sq[i].get("in_rover", false)):
			col = V3Style.a(V3Style.TEXT, 0.4)
		c.draw_circle(btn_c + Vector2((i - (sq.size() - 1) * 0.5) * pt * 8, pt * 9), pt * 2.6, col)


## hand signals: a small hand drawn just over the head, a quick pop then a fade (no text, reads at a glance)
func _draw_signals(c, dt: float) -> void:
	if signals.is_empty():
		return
	var cam: Camera3D = hud.main.rig.camera
	var pt := V3Style.unit
	var keep := []
	for sg in signals:
		sg["t"] = float(sg["t"]) - dt
		var nd: Node3D = sg["node"]
		if float(sg["t"]) <= 0.0 or nd == null or not is_instance_valid(nd) or not nd.visible:
			continue
		keep.append(sg)
		var age := 1.6 - float(sg["t"])
		var al := clampf(float(sg["t"]) / 0.4, 0.0, 1.0)
		var pop := 1.0 + 0.25 * maxf(0.0, 1.0 - age / 0.18)
		var sp := cam.unproject_position(nd.global_position + Vector3(0, 2.35, 0))
		var r := pt * 6.5 * pop
		c.draw_circle(sp, r + pt * 1.5, V3Style.a(V3Style.SMOKE, 0.78 * al))
		var col := V3Style.a(V3Style.AMBER, al)
		var w := maxf(1.0, pt * 1.3)
		match String(sg["kind"]):
			"palm":           # flat hand up: stop / hold
				c.draw_rect(Rect2(sp + Vector2(-r * 0.38, -r * 0.15), Vector2(r * 0.76, r * 0.7)), col, false, w)
				for k in 4:
					var x := -r * 0.3 + k * r * 0.2
					c.draw_line(sp + Vector2(x, -r * 0.15), sp + Vector2(x, -r * 0.62), col, w)
			"fist":           # raised fist: got it
				c.draw_rect(Rect2(sp + Vector2(-r * 0.38, -r * 0.45), Vector2(r * 0.76, r * 0.6)), col, false, w)
				c.draw_line(sp + Vector2(0, r * 0.15), sp + Vector2(0, r * 0.62), col, w)
			"point":          # pointing: there
				c.draw_line(sp + Vector2(-r * 0.55, r * 0.2), sp + Vector2(r * 0.6, -r * 0.2), col, w)
				c.draw_line(sp + Vector2(r * 0.6, -r * 0.2), sp + Vector2(r * 0.25, -r * 0.45), col, w)
				c.draw_line(sp + Vector2(r * 0.6, -r * 0.2), sp + Vector2(r * 0.35, r * 0.12), col, w)
			"down":           # palm pressed down: get low
				c.draw_line(sp + Vector2(-r * 0.55, -r * 0.1), sp + Vector2(r * 0.55, -r * 0.1), col, w)
				c.draw_line(sp + Vector2(0, -r * 0.1), sp + Vector2(0, r * 0.55), col, w)
				c.draw_line(sp + Vector2(-r * 0.25, r * 0.3), sp + Vector2(0, r * 0.55), col, w)
				c.draw_line(sp + Vector2(r * 0.25, r * 0.3), sp + Vector2(0, r * 0.55), col, w)
			_:                # wave: come on (an arc of the arm)
				var sw := sin(age * 14.0) * 0.5
				c.draw_arc(sp + Vector2(0, r * 0.45), r * 0.75, -PI * 0.5 - 0.7 + sw, -PI * 0.5 + 0.7 + sw, 10, col, w, true)
				var tip := sp + Vector2(0, r * 0.45) + Vector2.from_angle(-PI * 0.5 + sw) * r * 0.75
				c.draw_circle(tip, r * 0.18, col)
	signals = keep


func _draw_shout(c) -> void:
	var pt := V3Style.unit
	var spots := _shout_spots()
	hud._flush(c)
	for i in SHOUTS.size():
		var s: Array = SHOUTS[i]
		var lit: bool = shout_pick == s[0]
		var w := V3Style.caps_width(String(s[1]), 8, 700) + pt * 24
		var r := Rect2(spots[i] - Vector2(w * 0.5, pt * 14), Vector2(w, pt * 28))
		r.position.x = clampf(r.position.x, pt * 4, hud.vsize().x - w - pt * 4)       # never cut at the screen edge
		V3Style.panel(c, r, V3Style.a(V3Style.AMBER if lit else V3Style.SMOKE, 0.94), V3Style.a(V3Style.AMBER if lit else V3Style.HAIRLINE, 0.95), 14)
		V3Style.caps(c, Vector2(r.position.x, r.get_center().y + pt * 3), String(s[1]), 8, V3Style.SMOKE if lit else V3Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 700)


func _draw_cmd_world(c) -> void:
	var pt := V3Style.unit
	var m = hud.main
	var cam: Camera3D = m.rig.camera
	var cr = crew()
	# picked: an amber ring at their feet
	for n in cr.sel:
		var nd: Node3D = cr.node_of(n)
		if nd == null or not nd.visible:
			continue
		var sp := cam.unproject_position(nd.global_position)
		_ellipse(c, sp, pt * 10, pt * 5, V3Style.AMBER, pt * 1.6)
	# cover markers (Grigor 12-24 05:30Z: "the blue icons that appear when taking cover are a little bit too intrusive"):
	# "edge" = a short teal line on the ground at the cover's foot, like light on its edge; "dot" = one small teal dot;
	# "shield" = the old filled shield. Link cover=edge|dot|shield.
	if cover_style == "":
		var o = m.get("opts")
		cover_style = String(o.get("cover", "dot")) if o is Dictionary else "dot"   # Grigor 12-24 06:20Z picked C: one small dot
	for cv in covers:
		var s := cam.unproject_position(cv)
		if cover_style == "edge":
			var w := pt * 9
			var pulse := 0.7 + 0.3 * sin(_t * 2.2 + cv.x)
			c.draw_line(s + Vector2(-w, 0), s + Vector2(w, 0), Color(0, 0, 0, 0.3), maxf(1.0, pt * 3.2))
			c.draw_line(s + Vector2(-w, 0), s + Vector2(w, 0), V3Style.a(V3Style.TEAL, 0.9 * pulse), maxf(1.0, pt * 1.6))
			c.draw_line(s + Vector2(-w, 0), s + Vector2(-w, -pt * 3), V3Style.a(V3Style.TEAL, 0.9 * pulse), maxf(1.0, pt * 1.4))
			c.draw_line(s + Vector2(w, 0), s + Vector2(w, -pt * 3), V3Style.a(V3Style.TEAL, 0.9 * pulse), maxf(1.0, pt * 1.4))
			continue
		if cover_style == "dot":
			c.draw_circle(s, pt * 3.3, V3Style.a(V3Style.SMOKE, 0.9))     # smoke edge: reads on sand as well as grass
			c.draw_circle(s, pt * 2.4, V3Style.a(V3Style.TEAL, 0.9))
			continue
		var r := pt * 7
		var pts := PackedVector2Array([s + Vector2(0, -r), s + Vector2(r * 0.9, -r * 0.5), s + Vector2(r * 0.8, r * 0.5), s + Vector2(0, r),
			s + Vector2(-r * 0.8, r * 0.5), s + Vector2(-r * 0.9, -r * 0.5), s + Vector2(0, -r)])
		c.draw_colored_polygon(pts, V3Style.a(V3Style.TEAL, 0.3))
		c.draw_polyline(pts, V3Style.TEAL, maxf(1.0, pt * 1.3), true)
	# raiders that can be ordered on: red corner brackets
	var cb = combat()
	if cb != null:
		for h in cb.hostiles():
			var n: Node3D = h.get("node")
			if n == null or not n.visible or not (String(h.get("state", "")) in ["warn", "alert"]):
				continue
			var s2 := cam.unproject_position(n.global_position + Vector3(0, 0.9, 0))
			var q := pt * 13
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					var k := s2 + Vector2(sx, sy) * q
					c.draw_line(k, k - Vector2(sx * pt * 5, 0), V3Style.DANGER, maxf(1.0, pt * 1.6))
					c.draw_line(k, k - Vector2(0, sy * pt * 5), V3Style.DANGER, maxf(1.0, pt * 1.6))


func _ellipse(c, at: Vector2, rx: float, ry: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 25:
		var a := TAU * i / 24.0
		pts.append(at + Vector2(cos(a) * rx, sin(a) * ry))
	c.draw_polyline(pts, col, maxf(1.0, w), true)


func _draw_cmd_ui(c) -> void:
	var pt := V3Style.unit
	var cr = crew()
	hud._flush(c)
	# shapes first (one batch), then every word: mixing them broke the batch into a draw call per card part
	var txt := []
	V3Style.panel(c, title_r, V3Style.a(V3Style.SMOKE, 0.9), V3Style.a(V3Style.AMBER, 0.95), 14)
	_q(txt, "caps", c, Vector2(title_r.position.x, title_r.get_center().y + pt * 3.5), "COMMAND · TIME ×¼", 8.5, V3Style.AMBER, HORIZONTAL_ALIGNMENT_CENTER, title_r.size.x, 700)
	for ch in chips:
		var r: Rect2 = ch[2]
		var id := String(ch[0])
		var cc := r.get_center()
		if id == "back" or id == "orders":
			var back := id == "back"
			var rr := r.size.x * 0.5
			c.draw_circle(cc + Vector2(0, pt * 1.5), rr + pt, Color(0, 0, 0, 0.25))
			c.draw_circle(cc, rr, V3Style.a(V3Style.AMBER if back else V3Style.SMOKE, 0.95 if back else 0.9))
			c.draw_arc(cc, rr, 0, TAU, 48, V3Style.a(V3Style.AMBER if back else V3Style.HAIRLINE, 0.95), maxf(1.0, pt * 1.3), true)
			_q(txt, "caps", c, Vector2(r.position.x, cc.y + pt * 3.5), String(ch[1]), 8.5 if back else 7.5, V3Style.SMOKE if back else V3Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 750 if back else 700)
			if not back:
				V3Style.hold_mark(c, cc, rr)          # ORDERS holds a list too
			continue
		# the right rail: teal = the squad's own (Grigor 12-26: no "THEY" word, it's obviously theirs)
		V3Style.panel(c, r, V3Style.a(V3Style.SMOKE, 0.9), V3Style.a(V3Style.TEAL, 0.95), 8)
	hud._flush(c)                      # the rail's plates down first: their pictures go on top
	for ch in chips:
		var r: Rect2 = ch[2]
		var id := String(ch[0])
		var cc := r.get_center()
		match id:
			"stance":
				var sl := _stance_label().to_lower()
				_glyph(c, "st:" + (sl if sl in STANCES else "combat"), cc, 16, V3Style.TEAL)
				if sl == "mixed":
					_q(txt, "caps", c, Vector2(r.position.x, r.end.y - pt * 4), "MIXED", 5.5, V3Style.TEAL, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 700)
			"fire":
				_glyph(c, "fire:" + _roe(), cc, 16, V3Style.TEAL)
			"form":
				_glyph(c, "form:" + String(cr.form), cc, 16, V3Style.TEAL)
			"plan":
				_glyph(c, "plan", cc - Vector2(0, pt * 4), 14, V3Style.TEAL)
				_q(txt, "caps", c, Vector2(r.position.x, r.end.y - pt * 6), "PLAN", 6, V3Style.TEAL, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 700)
			"team":
				_q(txt, "caps", c, Vector2(r.position.x, cc.y + pt * 4), "TEAM " + String(ch[1]), 7, V3Style.TEAL, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 750)
	var sq := {}
	for e in cr.squad():
		sq[String(e["name"])] = e
	for cd in cards:
		var k := String(cd[0])
		var r: Rect2 = cd[1]
		var cc := r.get_center()
		var rad := r.size.x * 0.5
		if k == "*all":
			var al := _all_label()
			var lit_all: bool = cr.sel.size() > 0 and (al != "ALL" or cr.sel.size() == team("*all").size())
			c.draw_circle(cc + Vector2(0, pt * 1.5), rad + pt, Color(0, 0, 0, 0.25))
			c.draw_circle(cc, rad, V3Style.a(V3Style.AMBER if lit_all else V3Style.SMOKE, 0.9))
			c.draw_arc(cc, rad, 0, TAU, 40, V3Style.a(V3Style.AMBER if lit_all else V3Style.HAIRLINE, 0.95), maxf(1.0, pt * 1.3), true)
			var lab: String = {"ALL": "ALL", "TEAM A": "A", "TEAM B": "B"}.get(al, "ALL")
			_q(txt, "caps", c, Vector2(r.position.x, cc.y + pt * 3), lab, 8.5, V3Style.SMOKE if lit_all else V3Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 750)
			continue
		var e: Dictionary = sq.get(k, {})
		var lit: bool = cr.sel.has(k)
		var down: bool = bool(e.get("down", false))
		var dim: bool = bool(e.get("in_rover", false))
		var hp := _hp(k, down)
		var hc := _health(k)
		c.draw_circle(cc + Vector2(0, pt * 1.5), rad + pt * 2, Color(0, 0, 0, 0.25))
		c.draw_circle(cc, rad - pt * 3, V3Style.a(V3Style.AMBER if lit else V3Style.SMOKE, 0.92 if lit else (0.55 if dim else 0.86)))
		# the rim: health left, as an arc from the top (full = whole ring); what was lost is a dark track
		c.draw_arc(cc, rad - pt * 1.2, 0, TAU, 40, Color(0, 0, 0, 0.45), pt * 2.6, true)
		if hp > 0.0:
			c.draw_arc(cc, rad - pt * 1.2, -PI * 0.5, -PI * 0.5 + TAU * hp, 40, V3Style.a(hc, 0.4 if dim else 1.0), pt * 2.6, true)
		if down:
			var q := rad * 0.45
			c.draw_line(cc + Vector2(-q, -q), cc + Vector2(q, q), V3Style.DANGER, pt * 2.2)
			c.draw_line(cc + Vector2(q, -q), cc + Vector2(-q, q), V3Style.DANGER, pt * 2.2)
		else:
			var ini := k.substr(0, 1)
			var w := V3Style.text_size(ini, 13, 700).x
			_q(txt, "text", c, cc + Vector2(-w * 0.5, pt * 4.5), ini, 13, V3Style.SMOKE if lit else V3Style.a(V3Style.TEXT, 0.5 if dim else 1.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
		# stance: a small badge low right (none when relaxed)
		var st := String(e.get("stance", "relaxed"))
		if st != "relaxed" and not down:
			var bc := cc + Vector2(rad * 0.72, rad * 0.72)
			c.draw_circle(bc, pt * 7, V3Style.a(V3Style.SMOKE, 0.95))
			V3Style.icon(c, "sneak" if st == "sneak" else "combat", bc, 9, V3Style.TEAL if st == "sneak" else V3Style.DANGER)
		var ft := fteam(k)
		if ft != "":
			_q(txt, "caps", c, Vector2(cc.x + rad * 0.55, r.position.y + pt * 4), ft, 6, V3Style.AMBER, HORIZONTAL_ALIGNMENT_LEFT, -1, 750)
	# one picked: the details
	var one := one_picked()
	if one != "" and detail_r.size.x > 0.0:
		var e1: Dictionary = sq.get(one, {})
		var r1 := detail_r
		V3Style.panel(c, r1, V3Style.a(V3Style.SMOKE, 0.9), V3Style.a(V3Style.AMBER, 0.9), 8)
		var pl = hud.main.get("play")
		var role := String(e1.get("role", ""))
		if pl != null and pl.get("roles") != null:
			role = String(pl.roles.role_of(one))
		var down1: bool = bool(e1.get("down", false))
		_q(txt, "caps", c, r1.position + Vector2(pt * 10, pt * 16), one + ("  ·  " + role if role != "" else ""), 7.5, V3Style.AMBER, HORIZONTAL_ALIGNMENT_LEFT, r1.size.x - pt * 20, 700)
		var hits := _hp(one, down1)
		var hw := "DOWN" if down1 else ("UNHURT" if hits >= 0.99 else "HURT %d/4" % roundi(hits * 4.0))
		var doing := String(e1.get("act", ""))
		if doing == "":
			doing = String(e1.get("order", ""))
		var line2 := "%s  ·  %s" % [hw, String(e1.get("stance", "relaxed")).to_upper()]
		if doing != "":
			line2 += "  ·  " + doing.to_upper()
		_q(txt, "caps", c, r1.position + Vector2(pt * 10, pt * 31), line2, 6, V3Style.DANGER if down1 else V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, r1.size.x - pt * 20, 600)
	# words grouped by size and weight: each font size/weight has its own glyph sheet, so switching breaks the batch
	txt.sort_custom(func(a, b): return a[0] < b[0])
	for t in txt:
		var a: Array = t[2]
		if t[1] == "caps":
			V3Style.caps(a[0], a[1], a[2], a[3], a[4], a[5], a[6], a[7])
		else:
			V3Style.text(a[0], a[1], a[2], a[3], a[4], a[5], a[6], a[7])


func _q(txt: Array, kind: String, c, at: Vector2, s: String, size: float, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, weight := 500) -> void:
	txt.append([size * 10000.0 + weight + (0.5 if kind == "caps" else 0.0), kind, [c, at, s, size, col, align, w, weight]])


func _draw_staged(c) -> void:
	var pt := V3Style.unit
	var a: Vector3 = staged["at"]
	var cam: Camera3D = hud.main.rig.camera
	var sc := cam.unproject_position(a)
	c.draw_arc(sc, pt * 16, 0, TAU, 40, V3Style.a(V3Style.AMBER, 0.95), maxf(1.0, pt * 2), true)
	c.draw_circle(sc, pt * 3, V3Style.AMBER)
	var fc: Vector2 = staged["face"]
	var cr = crew()
	var n: int = maxi(1, int(staged["n"]))
	var spots: Array = cr.formation(Vector2(a.x, a.z), fc, n, spacing(), cr.form) if cr != null else []
	for s in spots:
		var sp := cam.unproject_position(Vector3(s.x, hud.main.ground.height_at(s.x, s.y), s.y))
		c.draw_circle(sp, pt * 4.5, V3Style.a(V3Style.TEXT, 0.9))
		c.draw_arc(sp, pt * 4.5, 0, TAU, 16, V3Style.a(V3Style.SMOKE, 0.9), maxf(1.0, pt), true)
	if fc.length() > 0.01:
		var tip := cam.unproject_position(a + Vector3(fc.x, 0, fc.y) * maxf(3.0, float(staged.get("len", 6.0))))
		var d := (tip - sc).normalized()
		c.draw_line(sc, tip, V3Style.AMBER, maxf(1.0, pt * 2))
		c.draw_line(tip, tip - d.rotated(0.5) * pt * 9, V3Style.AMBER, maxf(1.0, pt * 2))
		c.draw_line(tip, tip - d.rotated(-0.5) * pt * 9, V3Style.AMBER, maxf(1.0, pt * 2))
		if n > 1:
			var tag := "%.1f M APART" % spacing()
			var tw := V3Style.caps_width(tag, 7.5, 700) + pt * 12
			var tc := sc - d * pt * 34                       # behind the spot: never under his finger
			var tr := Rect2(tc - Vector2(tw * 0.5, pt * 8), Vector2(tw, pt * 16))
			V3Style.panel(c, tr, V3Style.a(V3Style.SMOKE, 0.85), V3Style.a(V3Style.AMBER, 0.8), 5)
			V3Style.caps(c, Vector2(tr.position.x, tr.get_center().y + pt * 3), tag, 7.5, V3Style.AMBER, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x, 700)


## his target in a fight: a ring on them, their name, hits left, IN COVER / PINNED
func _draw_lock(c) -> void:
	var cb = combat()
	if cb == null or not cb.has_method("target"):
		return
	var tg: Dictionary = cb.target()
	if tg.is_empty() or not (tg["node"] is Node3D) or not is_instance_valid(tg["node"]):
		return
	var n: Node3D = tg["node"]
	if not n.visible:
		return
	var pt := V3Style.unit
	var cam: Camera3D = hud.main.rig.camera
	var sp := cam.unproject_position(n.global_position + Vector3(0, 0.9, 0))
	var r := pt * 15
	var a0 := _t * 1.4
	c.draw_arc(sp, r, 0, TAU, 40, Color(0, 0, 0, 0.35), maxf(1.0, pt * 3), true)
	c.draw_arc(sp, r, 0, TAU, 40, V3Style.a(V3Style.DANGER, 0.85), maxf(1.0, pt * 1.3), true)
	for k in 4:
		var a := a0 + k * PI * 0.5
		var d := Vector2(cos(a), sin(a))
		c.draw_line(sp + d * (r + pt * 2), sp + d * (r + pt * 7), V3Style.DANGER, maxf(1.0, pt * 2))
	var tag := String(tg.get("name", ""))
	if bool(tg.get("suppressed", false)):
		tag += " · PINNED"
	elif bool(tg.get("in_cover", false)):
		tag += " · IN COVER"
	var w := V3Style.caps_width(tag, 7.5, 600)
	var rr := Rect2(Vector2(sp.x - w * 0.5 - pt * 6, sp.y - r - pt * 26), Vector2(w + pt * 12, pt * 16))
	V3Style.panel(c, rr, V3Style.a(V3Style.SMOKE, 0.85), V3Style.a(V3Style.DANGER, 0.9), 5)
	V3Style.caps(c, Vector2(rr.position.x, rr.get_center().y + pt * 3), tag, 7.5, V3Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, 600)
	var hp := clampi(int(tg.get("hp", 0)), 0, 6)
	for i in hp:
		c.draw_circle(sp + Vector2((i - (hp - 1) * 0.5) * pt * 7, r + pt * 8), pt * 2.2, V3Style.DANGER)


## the plan map's EXECUTE hands the plan to the squad's fight rules (combat's "plan"): until the game has them, no PLAN
## chip (a plan that runs and does nothing is worse than none). Link plan=1 shows it anyway.
func _plan_ready() -> bool:
	var m = hud.main
	if m == null:
		return false
	var o = m.get("opts")
	if o is Dictionary and String(o.get("plan", "")) == "1":
		return true
	var pl = m.get("play")
	var cb = pl.get("combat") if pl != null else null
	return cb != null and "plan" in cb
