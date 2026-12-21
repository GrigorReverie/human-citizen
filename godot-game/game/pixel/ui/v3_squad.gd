extends RefCounted
## Version 2's squad play on the Version 3 screen (12-21, Grigor: "squad gameplay ... was pretty good"; the logic is the
## gameplay thread's port, play.crew / play.combat). Drawn by the HUD, in the device style:
##  - SQUAD FACES down the left edge (Rook, Kaia, Mira): tap = pick (amber ring), ALL under them; the stance shows as
##    the face's rim (teal sneak, red combat), a cross when one is down, dim while riding in the rover.
##    Hold a face = their ring: Follow, Hold, Come, To the ship, next stance.
##  - With someone picked: a TAP on the land sends them there (they hold); HOLD the land and DRAG = the staged order
##    (V2's order panel): the spot, the way they will face and where each will stand are drawn, and a row of chips asks
##    what to do there (Hold, Guard, Look, Scan, Hunt, Watch, Cover, Ship). Nothing moves until a chip is tapped;
##    a tap anywhere else cancels.
##  - In a fight: a lock ring on his target (play.combat.target()): name, hits left, IN COVER / PINNED.
## TACTICAL (V2's TAC switch, Grigor 12-21: "I used to be able to select tactical and then do a bunch of stuff ... I
## liked that option"; V2 ui/tactics.gd + hud.refresh_squad + action_bar team row). The TAC button sits under the
## device button whenever the away team is out. TAC on shows what a commander needs and nothing else changes:
##  - the squad faces (only while TAC is on, V2 rule 12-18) and the group buttons ALL / A / B (fire teams: the squad
##    splits in halves until he puts someone in a team from their face's ring)
##  - the team row: MODE (relaxed > sneak > combat, him and the squad), FOLLOW / HOLD, FORM (next formation, they take
##    it round him), FIRE (hold fire > return > at will)
##  - every view cone (his, the squad's, the raiders') and each member's assigned place round him (ring + letter)
##  - the view pulls back just enough to keep the squad on screen (up to 2 x his own zoom; leaving puts it back)
## V2 EXACT (Grigor 12-21 22:53Z "I don't really like how the tac view works. I want it to work exactly how it worked in
## V2"): TAC sits bottom left just above the corner switch, the squad column (ALL / A / B, then the faces) grows up
## from it, the team row sits right of TAC. Hold a face or a group = a list of their orders beside the column (V2
## side list, not a ring). Hold the land + drag with someone picked = V2's ORDER panel: THEN once there (Hold, Guard,
## Look, Scan, Hunt, More: Watch, Cover, Ship), SETTINGS (Stance, Formation, Fire rule, Careful), GO / CANCEL;
## nothing moves until GO, a tap elsewhere cancels.
## DRAG = FACE + SPREAD (Grigor 12-21 23:34Z: "select everybody or a crew member, then tap and hold and drag. If it's a
## single one, I tell them where to face. If it's multiple, it's the formation that then spreads or narrows and faces
## the direction I am tapping and dragging. The options ... should be at the top of the screen ... and they should
## allow me to still do the tap and drag while the options are up"): the drag's way = their facing, its length = how
## far apart they stand (x0.6 .. x3 of 1.2 m; one person: facing only). The ORDER panel sits at the TOP, under the
## device button. While it is up the land belongs to the order: tap = move the spot, drag from the spot = face +
## spread again, drag from anywhere else = a new spot there + face + spread. Faces / ALL / A / B still pick who goes.
## Only CANCEL (or TAC off / the device) drops it.

const FACE_R := 17.0                 # points
const THEN1 := [["hold", "Hold"], ["guard", "Guard"], ["look", "Look"], ["scan", "Scan"], ["hunt", "Hunt"]]
const THEN2 := [["watch", "Watch"], ["cover", "Cover"], ["ship", "Ship"]]
const STANCES := [["relaxed", "Relaxed"], ["sneak", "Sneak"], ["combat", "Combat"]]
const FORMS := [["line", "Line"], ["column", "Column"], ["wedge", "Wedge"], ["spread", "Spread"]]
const ROES := [["hold", "Hold fire"], ["return", "Return"], ["will", "At will"]]
const GL := {"hold": "close", "guard": "eye", "look": "eye", "scan": "scan", "hunt": "target", "watch": "eye", "cover": "sneak",
	"ship": "ship", "relaxed": "relax", "sneak": "sneak", "combat": "target", "line": "crew", "column": "crew", "wedge": "crew",
	"spread": "crew", "return": "target", "will": "fire"}
const SAY := {"guard": "Going to hold the spot and guard it.", "watch": "Going to watch from there.", "look": "Going to look around there.",
	"scan": "Going to scan there.", "hunt": "Going to clear that area.", "cover": "Going to take cover there.", "ship": "Going there, then back to the ship."}
const STANCE_NEXT := {"relaxed": "sneak", "sneak": "combat", "combat": "relaxed"}

var hud
var faces: Array = []                # [{name, c: Vector2, r, ...squad entry}] this frame
var all_rect := Rect2()
var staged := {}                     # {at: Vector3, face: Vector2 (x, z), n, spread (x of 1.2 m), sp, pg, act, stance, roe}
const SPACING := 1.2                 # metres between them at spread x1
const SPREAD_REF := 4.0              # metres of drag that mean spread x1 (V2 demo: drag length = spread x0.6 .. x3)
var chips: Array = []                # [[id, icon, label, Rect2, lit, more]] of the ORDER panel
var panel := Rect2()                 # the ORDER panel (V2 ui/order_panel.gd)
var _heads: Array = []               # [[text, Vector2, size, colour, align width]] its titles
var side := {}                       # the list beside the column: {title, rows [[id, label, Rect2]], rect}
var _t := 0.0
var tac := false                     # the TACTICAL switch
var tac_c := Vector2.ZERO            # the TAC button this frame (r = tac_r; 0 = hidden)
var tac_r := 0.0
var groups: Array = []               # [[key "*all" | "*A" | "*B", label, Rect2, lit]]
var team_row: Array = []             # [[id, label, Rect2]]
static var teams := {}               # name -> "A" | "B" | "" once he has assigned anybody
var _base := 0.0                     # his zoom when TAC came on
var _applied := 0.0
var _zt := 0.0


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


## faces show on foot when any of the away team is out on the ground
func shown() -> bool:
	var m = hud.main
	if crew() == null or m.flight.phase != "ground" or not m.captain.visible:
		return false
	if hud.device.is_open():
		return false
	for e in crew().squad():
		if not bool(e.get("in_rover", false)):
			return true                    # (all of them riding in the rover: no faces, the screen stays clear)
	return false


func picked_any() -> bool:
	return tac and crew() != null and not (crew().sel as Dictionary).is_empty()


func layout() -> void:
	faces.clear()
	chips.clear()
	groups.clear()
	team_row.clear()
	all_rect = Rect2()
	tac_r = 0.0
	if not shown():
		staged = {}
		if tac:
			set_tac(false)
		return
	var pt := V3Style.unit
	var x: float = pt * 30
	var vs: Vector2 = hud.vsize()
	# V2: bottom left, just above the corner switch
	var ft = hud.foot
	var base_y: float = (ft.sw_c.y - ft.sw_r) if ft != null and ft.sw_r > 0.0 else vs.y - hud.safe_bottom - pt * 14
	tac_r = pt * 19
	tac_c = Vector2(x, base_y - pt * 8 - tac_r)
	if not tac:
		staged = {}
		side = {}
		return
	_tac_view()
	# the squad column grows up from TAC: ALL / A / B, then the faces (V2 refresh_squad, portrait)
	var sq: Array = crew().squad()
	var keys := ["*all"]
	if sq.size() >= 3 or not teams.is_empty():
		keys += ["*A", "*B"]
	var fr := pt * FACE_R
	var y: float = tac_c.y - tac_r - pt * 12 - fr
	for i in range(sq.size() - 1, -1, -1):
		var f: Dictionary = (sq[i] as Dictionary).duplicate()
		f["c"] = Vector2(x, y)
		f["r"] = fr
		faces.push_front(f)
		y -= fr * 2 + pt * 22                # room for the name under each face
	y += pt * 8
	for i in range(keys.size() - 1, -1, -1):
		var k: String = keys[i]
		var mem := team(k)
		var lit: bool = not mem.is_empty() and (crew().sel as Dictionary).size() == mem.size() and mem.all(func(n): return crew().sel.has(n))
		groups.push_front([k, "ALL" if k == "*all" else k.substr(1), Rect2(Vector2(x - fr, y - fr), Vector2(fr * 2, fr * 2)), lit])
		y -= fr * 2 + pt * 8
	# the team row: right of TAC; it steps up clear of the right thumb's buttons (and Action's open row)
	var ty: float = tac_c.y - pt * 13
	if ft != null and ft.cat != "":
		ty = minf(ty, ft.bar_top - pt * 6 - pt * 26)
	var tx: float = x + tac_r + pt * 8
	var items := _team_items()
	var row_w := 0.0
	for it in items:
		row_w += V3Style.caps_width(String(it[1]), 7.5, 600) + pt * 22
	for _k in 3:
		var band := Rect2(Vector2(tx, ty), Vector2(row_w, pt * 26)).grow(pt * 6)
		var hit := false
		for b in hud._buttons:
			if b["kind"] in ["main", "small"] and band.intersects(Rect2(b["c"] - Vector2(b["r"], b["r"]), Vector2(b["r"], b["r"]) * 2)):
				ty = minf(ty, b["c"].y - b["r"] - pt * 8 - pt * 26)
				hit = true
		if not hit:
			break
	for it in items:
		var w2 := V3Style.caps_width(String(it[1]), 7.5, 600) + pt * 16
		team_row.append([it[0], it[1], Rect2(Vector2(tx, ty), Vector2(w2, pt * 26))])
		tx += w2 + pt * 6
	if not staged.is_empty():
		if not picked_any():
			staged = {}                      # nobody picked any more: nothing to order
		else:
			staged["n"] = crew().picked().size()
			_layout_chips()


## V2's ORDER panel, bottom centre: the title, the page's chips, SETTINGS, then GO / CANCEL
func _layout_chips() -> void:
	chips.clear()
	_heads.clear()
	var vs: Vector2 = hud.vsize()
	var pt := V3Style.unit
	var w := minf(vs.x - pt * 16, pt * 460)
	var x0 := (vs.x - w) * 0.5 + pt * 8
	var x1 := x0 + w - pt * 16
	var cw := pt * 50
	var ch := pt * 40
	var gap := pt * 5
	var pg: String = staged.get("pg", "then1")
	var cr = crew()
	var page := []                                # [id, icon, label, lit, more]
	match pg:
		"then1":
			for t in THEN1:
				page.append(["op:act:" + t[0], GL[t[0]], t[1], staged["act"] == t[0], false])
			page.append(["op:pg:then2", "more", "More", staged["act"] in ["watch", "cover", "ship"], true])
		"then2":
			for t in THEN2:
				page.append(["op:act:" + t[0], GL[t[0]], t[1], staged["act"] == t[0], false])
			page.append(["op:pg:then1", "back", "Back", false, false])
		"stance":
			var cur := _same_stance() if staged["stance"] == "" else String(staged["stance"])
			for t in STANCES:
				page.append(["op:stance:" + t[0], GL[t[0]], t[1], cur == t[0], false])
			page.append(["op:pg:then1", "back", "Back", false, false])
		"form":
			for t in FORMS:
				page.append(["op:form:" + t[0], GL[t[0]], t[1], String(cr.form) == t[0], false])
			page.append(["op:pg:then1", "back", "Back", false, false])
		_:
			var cur2 := _roe() if staged["roe"] == "" else String(staged["roe"])
			for t in ROES:
				page.append(["op:roe:" + t[0], "close" if t[0] == "hold" else GL[t[0]], t[1], cur2 == t[0], false])
			page.append(["op:pg:then1", "back", "Back", false, false])
	var cs := _same_stance() if staged["stance"] == "" else String(staged["stance"])
	var cr2 := _roe() if staged["roe"] == "" else String(staged["roe"])
	var rn := "Fire rule"
	for t in ROES:
		if t[0] == cr2:
			rn = t[1]
	var sets := [["op:pg:stance", GL.get(cs, "relax"), cs.capitalize() if cs != "" else "Stance", pg == "stance", true],
		["op:pg:form", "crew", String(cr.form).capitalize(), pg == "form", true],
		["op:pg:fire", "target", rn, pg == "fire", true],
		["op:careful", "sneak", "Careful", bool(cr.careful), false]]
	var acts := [["op:go", "waypoint", "Go", true, false], ["op:cancel", "close", "Cancel", false, false]]
	# lay out bottom-up so the bottom edge stays put
	var rows := [page, sets, acts]
	var heights := []
	for r in rows:
		var per := maxi(1, int((x1 - x0 + gap) / (cw + gap)))
		heights.append(ceili(float(r.size()) / per) * (ch + gap) - gap)
	var title_h := pt * 16
	var foot_h := pt * 16
	var total: float = pt * 8 + title_h + heights[0] + pt * 8 + title_h + heights[1] + pt * 10 + heights[2] + pt * 4 + foot_h + pt * 4
	# at the TOP (Grigor 12-21): under the device button, so both thumbs keep the land below free for the drag
	var top: float = hud.safe_top + pt * 56
	panel = Rect2(Vector2((vs.x - w) * 0.5, top), Vector2(w, total))
	var y := panel.position.y + pt * 8
	var sel: Array = cr.picked()
	var who: String = String(sel[0]) if sel.size() == 1 else "%d crew" % sel.size()
	var title: String = {"then1": "Then, once there", "then2": "Then, once there: more", "stance": "Stance", "form": "Formation", "fire": "Fire rule"}.get(pg, "")
	_heads.append(["ORDER · " + who.to_upper(), Vector2(x0, y + pt * 10), 8.5, V3Style.AMBER, -1.0, HORIZONTAL_ALIGNMENT_LEFT])
	_heads.append([title.to_upper(), Vector2(x0, y + pt * 10), 7.0, V3Style.a(V3Style.TEXT, 0.65), x1 - x0, HORIZONTAL_ALIGNMENT_RIGHT])
	y += title_h
	y = _flow(page, x0, x1, y, cw, ch, gap) + pt * 8
	_heads.append(["SETTINGS", Vector2(x0, y + pt * 10), 7.0, V3Style.a(V3Style.TEXT, 0.65), -1.0, HORIZONTAL_ALIGNMENT_LEFT])
	y += title_h
	y = _flow(sets, x0, x1, y, cw, ch, gap) + pt * 10
	y = _flow(acts, x0, x1, y, pt * 74, ch, gap) + pt * 4
	var hint := "TAP THE LAND: MOVE THE SPOT · DRAG: FACE"
	if int(staged.get("n", 1)) > 1:
		hint += " + SPREAD"
	_heads.append([hint, Vector2(x0, y + pt * 11), 6.5, V3Style.a(V3Style.AMBER, 0.75), x1 - x0, HORIZONTAL_ALIGNMENT_CENTER])


func _flow(items: Array, x0: float, x1: float, y: float, cw: float, ch: float, gap: float) -> float:
	var x := x0
	for it in items:
		if x + cw > x1 + 0.5:
			x = x0
			y += ch + gap
		chips.append([it[0], it[1], it[2], Rect2(Vector2(x, y), Vector2(cw, ch)), it[3], it[4]])
		x += cw + gap
	return y + ch


func _same_stance() -> String:
	var v := ""
	var first := true
	for n in crew().picked():
		var x := String(crew().stance_of.get(n, "relaxed"))
		if first:
			v = x
			first = false
		elif v != x:
			return ""
	return v


func _roe() -> String:
	var pl = hud.main.play
	return String(pl.combat.crew_fire) if pl.get("combat") != null else ""


# ------------------------------------------------------------------ the list beside the column (V2 side_list)
## hold a face: their orders; hold ALL / A / B: the group's orders (V2 _face_hold / _team_hold + group_items)
func open_side(key: String) -> void:
	var items := []
	var title := ""
	if key.begins_with("*") and key != "*tac" and not key.begins_with("*tm:"):
		var mem := team(key)
		if mem.is_empty():
			return
		title = "Squad" if key == "*all" else "Team " + key.substr(1)
		for t in [["follow", "FOLLOW"], ["hold", "HOLD"], ["fire:hold", "HOLD FIRE"], ["fire:return", "RETURN FIRE"], ["fire:will", "FIRE AT WILL"],
				["st:sneak", "SNEAK"], ["st:combat", "COMBAT"], ["st:relaxed", "RELAXED"], ["clear", "CLEAR"]]:
			items.append(["grp:%s:%s" % [key, t[0]], t[1]])
	elif not key.begins_with("*"):
		title = key
		var st := "relaxed"
		for f in faces:
			if f["name"] == key:
				st = String(f.get("stance", "relaxed"))
		var nx: String = STANCE_NEXT.get(st, "sneak")
		items = [["sq:crew:follow:" + key, "FOLLOW"], ["sq:crew:hold:" + key, "HOLD"], ["sq:crew:come:" + key, "COME HERE"],
			["sq:crew:ship:" + key, "TO THE SHIP"], ["sq:crew_stance:%s:%s" % [key, nx], nx.to_upper()]]
		var cur := fteam(key)
		for t in [["TEAM A", "A"], ["TEAM B", "B"], ["NO TEAM", ""]]:
			items.append(["sq:team:%s:%s" % [key, t[1]], t[0] + (" (NOW)" if cur == t[1] else "")])
	else:
		return
	var pt := V3Style.unit
	var anchor := Rect2()
	for f in faces:
		if f["name"] == key:
			anchor = Rect2(f["c"] - Vector2(f["r"], f["r"]), Vector2(f["r"], f["r"]) * 2)
	for g in groups:
		if g[0] == key:
			anchor = g[2]
	var w := pt * 150
	for it in items:
		w = maxf(w, V3Style.caps_width(String(it[1]), 8, 600) + pt * 32)
	var rh := pt * 30
	var h := pt * 26 + rh * items.size()
	var vs: Vector2 = hud.vsize()
	var y := clampf(anchor.get_center().y - h * 0.5, hud.safe_top + pt * 60, vs.y - hud.safe_bottom - pt * 8 - h)
	var rect := Rect2(Vector2(anchor.end.x + pt * 12, y), Vector2(w, h))
	var rows := []
	for k in items.size():
		rows.append([items[k][0], items[k][1], Rect2(Vector2(rect.position.x, rect.position.y + pt * 24 + k * rh), Vector2(w, rh))])
	side = {"title": title, "rows": rows, "rect": rect}


func side_at(p: Vector2) -> String:
	for r in side.get("rows", []):
		if (r[2] as Rect2).has_point(p):
			return String(r[0])
	return ""


func side_press(id: String) -> void:
	side = {}
	var m = hud.main
	if id.begins_with("sq:"):
		m.ui_press(id)
		return
	if not id.begins_with("grp:"):
		return
	var a := id.split(":")
	var mem := team(a[1])
	var cr = crew()
	var pl = m.play
	match a[2]:
		"follow", "hold":
			for n in mem:
				cr.press("crew:%s:%s" % [a[2], n])
			hud.toast("%s: %s." % ["Squad" if a[1] == "*all" else "Team " + a[1].substr(1), "with you" if a[2] == "follow" else "holding here"])
		"fire":
			hud.toast(pl.press("fire_rule:" + a[3]))
		"st":
			for n in mem:
				cr.press("crew_stance:%s:%s" % [n, a[3]])
			hud.toast("Sneaking." if a[3] == "sneak" else ("Weapons ready." if a[3] == "combat" else "Easy."))
		"clear":
			cr.press("crew_pick:none")


# ------------------------------------------------------------------ hits
func face_at(p: Vector2) -> String:
	if tac_r > 0.0 and p.distance_to(tac_c) <= tac_r + V3Style.pt(6):
		return "*tac"
	for g in groups:
		if (g[2] as Rect2).grow(V3Style.pt(3)).has_point(p):
			return String(g[0])
	for t in team_row:
		if (t[2] as Rect2).grow(V3Style.pt(3)).has_point(p):
			return "*tm:" + String(t[0])
	for f in faces:
		if p.distance_to(f["c"]) <= float(f["r"]) + V3Style.pt(8):
			return String(f["name"])
	return ""


func chip_at(p: Vector2) -> String:
	for ch in chips:
		if (ch[3] as Rect2).grow(V3Style.pt(2)).has_point(p):
			return String(ch[0])
	if panel.has_point(p):
		return "op:panel"                    # on the panel between chips: nothing, but not a cancel
	return ""


func tap_face(n: String) -> void:
	var c = crew()
	if c == null:
		return
	if n == "*tac":
		set_tac(not tac)
	elif n.begins_with("*tm:"):
		_team_press(n.substr(4))
	elif n.begins_with("*"):
		var mem := team(n)
		if mem.is_empty():
			return
		var same: bool = (c.sel as Dictionary).size() == mem.size() and mem.all(func(q): return c.sel.has(q))
		c.press("crew_pick:none")
		if not same:
			for q in mem:
				c.press("crew_pick:" + q)
			hud.toast("%s picked. Tap a spot to send them, hold the land for orders." % ("Squad" if n == "*all" else "Team " + n.substr(1)))
	else:
		c.press("crew_pick:" + n)


# ------------------------------------------------------------------ TACTICAL (V2's TAC)
func set_tac(on: bool) -> void:
	if on == tac:
		return
	var rig = hud.main.rig
	if on and not shown():
		hud.toast("No squad to command. Call the away team first.")
		return
	tac = on
	if on:
		_base = rig._goal
		_applied = rig._goal
		_zt = 0.0
		hud.toast("Tactical view on: squad faces, team buttons and view cones. Your squad keeps its places round you.")
	else:
		if is_equal_approx(rig._goal, _applied):
			rig._goal = _base                      # untouched by hand: back to what it was
		if crew() != null:
			crew().press("crew_pick:none")
		staged = {}
		hud.toast("Tactical view off. Orders and places stay.")


## the view pulls back just enough to keep the squad on screen (V2 Tactics._process; 2 x, not 3, on a phone)
func _tac_view() -> void:
	_zt -= hud.get_process_delta_time()
	if _zt > 0.0:
		return
	_zt = 0.25
	var rig = hud.main.rig
	if not is_equal_approx(rig._goal, _applied):
		_base = rig._goal                          # he pinched: that is the base now
	var vs: Vector2 = hud.vsize()
	var cam: Camera3D = rig.camera
	var hw := maxf(vs.x * 0.5 - V3Style.pt(78), 40.0)
	var hh := maxf(vs.y * 0.5 - V3Style.pt(130), 40.0)
	var k := 0.0
	for e in crew().squad():
		var nd: Node3D = e.get("node")
		if nd == null or not nd.visible or bool(e.get("in_rover", false)):
			continue
		var sp := cam.unproject_position(nd.global_position + Vector3(0, 0.9, 0)) - vs * 0.5
		k = maxf(k, maxf(absf(sp.x) / hw, absf(sp.y) / hh))
	var goal := clampf(rig.size * maxf(k, 0.05), _base, _base * 2.0)
	_applied = goal
	rig._goal = goal


## fire teams: A / B as he assigned them, else the squad in halves (V2 hud.fteam)
func team(k: String) -> Array:
	var live := []
	for e in crew().squad():
		if not bool(e.get("down", false)):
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
	if count < 3:
		return ""
	return "A" if i < (count + 1) / 2 else "B"


func set_team(n: String, k: String) -> void:
	if teams.is_empty():                       # the first pick freezes the automatic split, so nobody else moves
		var names: Array = crew().squad().map(func(e): return String(e["name"]))
		var split := {}
		for i in names.size():
			split[names[i]] = fteam(names[i], i, names.size())
		teams = split
	teams[n] = k
	hud.toast("%s: %s." % [n, ("team " + k) if k != "" else "no fire team"])


func _team_items() -> Array:
	var pl = hud.main.play
	var st := String(pl.combat.status) if pl.get("combat") != null else "relaxed"
	var sq: Array = crew().squad()
	var all_follow: bool = not sq.is_empty() and sq.all(func(e): return String(e.get("order", "")) == "follow")
	var fire := String(pl.combat.crew_fire) if pl.get("combat") != null else "return"
	return [["mode", st.to_upper()], ["follow", "FOLLOW" if all_follow else "HOLD"], ["form", String(crew().form).to_upper()],
		["fire", {"hold": "HOLD FIRE", "return": "RETURN", "will": "AT WILL"}.get(fire, "FIRE")]]


func _team_press(id: String) -> void:
	var m = hud.main
	var pl = m.play
	var cr = crew()
	match id:
		"mode":                                  # relaxed > sneak > combat for everybody, him too (the squad copies him)
			var order := ["relaxed", "sneak", "combat"]
			var nx: String = order[(order.find(String(pl.combat.status)) + 1) % 3]
			var line: String = pl.press("status:" + nx)
			for e in cr.squad():
				cr.press("crew_stance:%s:%s" % [e["name"], nx])
			hud.toast(line if line != "" else nx.capitalize())
		"follow":
			var sq: Array = cr.squad()
			var all_follow: bool = sq.all(func(e): return String(e.get("order", "")) == "follow")
			pl.press("crew_all:" + ("hold" if all_follow else "follow"))
		"form":                                  # the next formation, and they take their places round him in it
			var order2 := ["line", "column", "wedge", "spread"]
			var nf: String = order2[(order2.find(String(cr.form)) + 1) % 4]
			cr.press("crew_form:" + nf)
			var cap: Node3D = m.captain
			var fc: Vector2 = m.cs.facing if m.get("cs") != null else Vector2(0, -1)
			var at := Vector2(cap.global_position.x, cap.global_position.z) + fc * 2.5
			cr.press("crew_pick:all")
			cr.press("crew_send:%f:%f:%f:%f:hold" % [at.x, at.y, fc.x, fc.y])
			hud.toast("Formation: %s." % nf)
		"fire":
			var order3 := ["hold", "return", "will"]
			var nfire: String = order3[(order3.find(String(pl.combat.crew_fire)) + 1) % 3]
			hud.toast(pl.press("fire_rule:" + nfire))


## TAC's cones for the HUD: his and the squad's (the raiders' come from play.combat.cones())
func tac_cones() -> Array:
	var out := []
	if not tac:
		return out
	var m = hud.main
	if m.get("cs") != null and m.captain.visible:
		out.append({"pos": m.captain.global_position, "facing": m.cs.facing, "half": 55.0, "reach": 28.0, "state": "calm", "mine": true})
	var rv = m.get("rover")
	for e in crew().squad():
		var n := String(e["name"])
		if bool(e.get("in_rover", false)) or bool(e.get("down", false)) or rv == null or not rv.crew.has(n):
			continue
		var cs2 = rv.crew[n].get("cs")
		var nd: Node3D = e.get("node")
		if cs2 == null or nd == null or not nd.visible:
			continue
		out.append({"pos": nd.global_position, "facing": cs2.facing, "half": 55.0, "reach": 28.0, "state": "calm", "squad": true})
	return out


## the ring for one face
func ring_for(n: String) -> Array:
	var c = crew()
	if c == null:
		return []
	var st := "relaxed"
	for f in faces:
		if f["name"] == n:
			st = String(f.get("stance", "relaxed"))
	var nx: String = STANCE_NEXT.get(st, "sneak")
	return [{"id": "sq:crew:follow:" + n, "label": "Follow", "icon": "crew", "main": true},
		{"id": "sq:crew:hold:" + n, "label": "Hold", "icon": "close"},
		{"id": "sq:crew:come:" + n, "label": "Come", "icon": "waypoint"},
		{"id": "sq:crew:ship:" + n, "label": "To the ship", "icon": "ship"},
		{"id": "sq:crew_stance:%s:%s" % [n, nx], "label": nx.capitalize(), "icon": "eye"},
		{"id": "sq:team:%s:%s" % [n, "B" if fteam(n) == "A" else "A"], "label": "Team " + ("B" if fteam(n) == "A" else "A"), "icon": "crew"},
		{"id": "sq:team:%s:" % n, "label": "No team", "icon": "close"}]


## a tap on the land with someone picked: send them there (they hold)
func send_tap(sp: Vector2) -> bool:
	if not picked_any():
		return false
	var g = hud.main.ctl.ground_hit(sp) if hud.main.get("ctl") != null else null
	if g == null:
		return false
	var line: String = crew().press("crew_send:%f:%f:0:0:hold" % [g.x, g.z])
	if line == "":
		hud.toast("They can't go: no one out to send.")
	return true


## hold on the land with someone picked: stage an order there (drag = the way they face)
func stage(sp: Vector2) -> bool:
	if not picked_any():
		return false
	var g = hud.main.ctl.ground_hit(sp)
	if g == null:
		return false
	staged = {"at": g, "face": Vector2.ZERO, "n": crew().picked().size(), "sp": sp, "pg": "then1", "act": "hold", "stance": "", "roe": "", "spread": 1.0}
	return true


## a finger on the land while the panel is up: from the spot = aim it again; anywhere else = a new spot if it drags
func order_down(sp: Vector2) -> void:
	if staged.is_empty():
		return
	var sc: Vector2 = hud.main.rig.camera.unproject_position(staged["at"])
	if sp.distance_to(sc) < V3Style.pt(30):
		staged["sp"] = sc
		staged.erase("new")
	else:
		staged["sp"] = sp
		staged["new"] = true


## the finger lifts: a tap away from the spot moves the spot there (the facing and spread stay)
func order_up(sp: Vector2, tap: bool) -> void:
	if staged.is_empty():
		return
	if tap and staged.get("new", false):
		var g = hud.main.ctl.ground_hit(sp)
		if g != null:
			staged["at"] = g
	staged.erase("new")


## the drag: its way = where they face, its length = how far apart they stand (several people only)
func stage_drag(sp: Vector2) -> void:
	if staged.is_empty():
		return
	var d: Vector2 = sp - staged["sp"]
	if d.length() < V3Style.pt(14):
		return
	if staged.get("new", false):
		var g0 = hud.main.ctl.ground_hit(staged["sp"])
		if g0 == null:
			return
		staged["at"] = g0
		staged.erase("new")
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


func pick_chip(id: String) -> void:
	if staged.is_empty() or id == "op:panel":
		return
	var a := id.split(":")
	var cr = crew()
	match a[1]:
		"act":
			staged["act"] = a[2]
		"pg":
			staged["pg"] = a[2]
		"stance":
			staged["stance"] = a[2]
			staged["pg"] = "then1"
		"form":
			cr.press("crew_form:" + a[2])          # the formation stays as he last set it (V2)
			staged["pg"] = "then1"
		"roe":
			staged["roe"] = a[2]
			staged["pg"] = "then1"
		"careful":
			cr.press("crew_careful:" + ("0" if cr.careful else "1"))
		"cancel":
			staged = {}
		"go":
			_go()


## GO: the settings first, then they move (V2 order_panel._go)
func _go() -> void:
	var cr = crew()
	var pl = hud.main.play
	var at: Vector3 = staged["at"]
	var fc: Vector2 = staged["face"]
	if staged["stance"] != "":
		for n in cr.picked():
			cr.press("crew_stance:%s:%s" % [n, staged["stance"]])
	if staged["roe"] != "" and pl.get("combat") != null:
		pl.press("fire_rule:" + String(staged["roe"]))
	var act := String(staged["act"])
	var who: Array = cr.picked()
	var gap := spacing()
	staged = {}
	cr.press("crew_send:%f:%f:%f:%f:%s:%f" % [at.x, at.z, fc.x, fc.y, act, gap])
	if SAY.has(act) and not who.is_empty():
		var nd: Node3D = cr.node_of(String(who[0]))
		if nd != null:
			hud.say(nd, String(who[0]), SAY[act], 3.0)


func cancel() -> void:
	staged = {}


# ------------------------------------------------------------------ drawing
func draw(c, delta: float) -> void:
	_t += delta
	_draw_lock(c)
	var pt := V3Style.unit
	if tac_r > 0.0:
		# the TAC button: crosshair ring, amber when on
		c.draw_circle(tac_c + Vector2(0, pt * 1.5), tac_r + pt, Color(0, 0, 0, 0.25))
		c.draw_circle(tac_c, tac_r, V3Style.a(V3Style.AMBER if tac else V3Style.SMOKE, 0.9 if tac else 0.84))
		c.draw_arc(tac_c, tac_r, 0, TAU, 40, V3Style.a(V3Style.AMBER, 0.95), maxf(1.0, pt * 1.3), true)
		V3Style.icon(c, "target", tac_c - Vector2(0, pt * 4), 13, V3Style.SMOKE if tac else V3Style.AMBER)
		V3Style.caps(c, Vector2(tac_c.x - tac_r, tac_c.y + pt * 11), "TAC", 6.5, V3Style.SMOKE if tac else V3Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER, tac_r * 2, 700)
	if not tac:
		return
	_draw_spots(c)
	for g in groups:
		var r: Rect2 = g[2]
		var lit: bool = g[3]
		V3Style.panel(c, r, V3Style.a(V3Style.AMBER if lit else V3Style.SMOKE, 0.88), V3Style.a(V3Style.AMBER if lit else V3Style.HAIRLINE, 0.95), 13)
		V3Style.caps(c, Vector2(r.position.x, r.get_center().y + pt * 3), String(g[1]), 7.5, V3Style.SMOKE if lit else V3Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 700)
	for tr in team_row:
		var r2: Rect2 = tr[2]
		var down: bool = String(tr[0]) == "mode" and String(tr[1]) != "RELAXED"
		V3Style.panel(c, r2, V3Style.a(V3Style.SMOKE, 0.86), V3Style.a(V3Style.DANGER if String(tr[1]) == "COMBAT" else (V3Style.TEAL if String(tr[1]) == "SNEAK" else V3Style.HAIRLINE), 0.95), 6)
		V3Style.caps(c, Vector2(r2.position.x, r2.get_center().y + pt * 3), String(tr[1]), 7.5, V3Style.AMBER if down else V3Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER, r2.size.x, 600)
	if faces.is_empty():
		return
	for f in faces:
		var cc: Vector2 = f["c"]
		var r: float = f["r"]
		var picked: bool = f.get("picked", false)
		var down: bool = f.get("down", false)
		var dim: bool = f.get("in_rover", false)
		var st := String(f.get("stance", "relaxed"))
		var rim: Color = {"sneak": V3Style.TEAL, "combat": V3Style.DANGER}.get(st, V3Style.HAIRLINE)
		c.draw_circle(cc + Vector2(0, pt * 1.5), r + pt, Color(0, 0, 0, 0.25))
		c.draw_circle(cc, r, V3Style.a(V3Style.AMBER if picked else V3Style.SMOKE, 0.9 if picked else (0.55 if dim else 0.84)))
		c.draw_arc(cc, r, 0, TAU, 40, V3Style.a(rim, 0.95), maxf(1.0, pt * (2.0 if st != "relaxed" else 1.0)), true)
		if picked:
			c.draw_arc(cc, r + pt * 4, 0, TAU, 40, V3Style.a(V3Style.AMBER, 0.85), maxf(1.0, pt * 1.5), true)
		var ini := String(f["name"]).substr(0, 1)
		var col := V3Style.SMOKE if picked else V3Style.a(V3Style.TEXT, 0.5 if dim else 1.0)
		var w := V3Style.text_size(ini, 15, 600).x
		V3Style.text(c, cc + Vector2(-w * 0.5, pt * 5.5), ini, 15, col, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
		if down:
			c.draw_line(cc + Vector2(-r, -r) * 0.6, cc + Vector2(r, r) * 0.6, V3Style.DANGER, maxf(1.0, pt * 2.5))
			c.draw_line(cc + Vector2(r, -r) * 0.6, cc + Vector2(-r, r) * 0.6, V3Style.DANGER, maxf(1.0, pt * 2.5))
		var nm := String(f["name"])
		V3Style.caps(c, Vector2(cc.x - r - pt * 10, cc.y + r + pt * 10), nm, 6.5, V3Style.a(V3Style.TEXT, 0.5 if dim else 0.85), HORIZONTAL_ALIGNMENT_CENTER, r * 2 + pt * 20, 600)
		var ft := fteam(nm)
		if ft != "":
			V3Style.caps(c, cc + Vector2(r * 0.45, -r * 0.35), ft, 7, V3Style.AMBER, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
	# the hint while someone is picked
	if picked_any() and staged.is_empty():
		var vs: Vector2 = hud.vsize()
		var al := 0.6 + 0.2 * sin(_t * 2.4)
		V3Style.caps(c, Vector2(0, vs.y - hud.safe_bottom - pt * 150), "TAP THE LAND TO SEND · HOLD + DRAG FOR ORDERS", 7.5, V3Style.a(V3Style.AMBER, al), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	if not staged.is_empty():
		_draw_staged(c)
	_draw_side(c)


## each member's assigned place round him (V2 sight_lines: a ring with their letter, a line from them while away)
func _draw_spots(c) -> void:
	var cr = crew()
	var m = hud.main
	var cam: Camera3D = m.rig.camera
	var pt := V3Style.unit
	var cp := Vector2(m.captain.global_position.x, m.captain.global_position.z)
	for n in cr._rel:
		var nd: Node3D = cr.node_of(n)
		if nd == null or not nd.visible:
			continue
		var w: Vector2 = cp + (cr._rel[n] as Vector2)
		var sp := cam.unproject_position(Vector3(w.x, m.ground.height_at(w.x, w.y) + 0.05, w.y))
		var here := Vector2(nd.global_position.x, nd.global_position.z).distance_to(w) < 1.2
		var a := 0.35 if here else 0.9
		c.draw_arc(sp, pt * 9, 0, TAU, 24, V3Style.a(V3Style.AMBER, a), maxf(1.0, pt * 1.2), true)
		var ini := String(n).substr(0, 1)
		var w0 := V3Style.text_size(ini, 9, 600).x
		V3Style.text(c, sp + Vector2(-w0 * 0.5, pt * 3.5), ini, 9, V3Style.a(V3Style.TEXT, a), HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
		if not here:
			c.draw_line(cam.unproject_position(nd.global_position + Vector3(0, 0.1, 0)), sp, V3Style.a(V3Style.AMBER, 0.35), maxf(1.0, pt * 0.8), true)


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
		# the arrow runs to the finger (its length is the spread), at least far enough to read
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
	# the ORDER panel: over everything under it
	if chips.is_empty():
		return
	hud._flush(c)
	V3Style.panel(c, panel, V3Style.a(V3Style.SMOKE, 0.92), V3Style.a(V3Style.HAIRLINE, 0.95), 10)
	for h in _heads:
		V3Style.caps(c, h[1], String(h[0]), float(h[2]), h[3], h[5], float(h[4]), 700 if h[3] == V3Style.AMBER else 600)
	for chp in chips:
		hud.foot._chip(c, chp[3], String(chp[1]), String(chp[2]).to_upper(), bool(chp[4]), bool(chp[5]))


func _draw_side(c) -> void:
	if side.is_empty():
		return
	hud._flush(c)
	var pt := V3Style.unit
	var r: Rect2 = side["rect"]
	V3Style.panel(c, r, V3Style.a(V3Style.SMOKE, 0.92), V3Style.a(V3Style.HAIRLINE, 0.95), 8)
	V3Style.caps(c, Vector2(r.position.x + pt * 12, r.position.y + pt * 16), String(side["title"]).to_upper(), 7.5, V3Style.AMBER, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
	for row in side["rows"]:
		var rr: Rect2 = row[2]
		c.draw_line(Vector2(rr.position.x + pt * 10, rr.position.y), Vector2(rr.end.x - pt * 10, rr.position.y), V3Style.a(V3Style.HAIRLINE, 0.6), maxf(1.0, pt * 0.6))
		var now := String(row[1]).ends_with("(NOW)")
		c.draw_colored_polygon(PackedVector2Array([rr.position + Vector2(pt * 14, rr.size.y * 0.5 - pt * 3), rr.position + Vector2(pt * 17, rr.size.y * 0.5),
			rr.position + Vector2(pt * 14, rr.size.y * 0.5 + pt * 3), rr.position + Vector2(pt * 11, rr.size.y * 0.5)]), V3Style.AMBER)
		V3Style.caps(c, Vector2(rr.position.x + pt * 24, rr.get_center().y + pt * 3.5), String(row[1]), 8, V3Style.AMBER if now else V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)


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
	# hits left as pips under the ring (three hits make them yield)
	var hp := clampi(int(tg.get("hp", 0)), 0, 6)
	for i in hp:
		c.draw_circle(sp + Vector2((i - (hp - 1) * 0.5) * pt * 7, r + pt * 8), pt * 2.2, V3Style.DANGER)
