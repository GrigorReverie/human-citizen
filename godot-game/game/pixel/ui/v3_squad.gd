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

const FACE_R := 17.0                 # points
const THEN := [["hold", "Hold"], ["guard", "Guard"], ["look", "Look"], ["scan", "Scan"], ["hunt", "Hunt"], ["watch", "Watch"], ["cover", "Cover"], ["ship", "Ship"]]
const STANCE_NEXT := {"relaxed": "sneak", "sneak": "combat", "combat": "relaxed"}

var hud
var faces: Array = []                # [{name, c: Vector2, r, ...squad entry}] this frame
var all_rect := Rect2()
var staged := {}                     # {at: Vector3, face: Vector2 (x, z), n}
var chips: Array = []                # [[id, label, Rect2]] of the staged order's row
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
	tac_c = Vector2(x, hud.safe_top + pt * 128)       # under the device button, clear of the toasts
	tac_r = pt * 19
	if not tac:
		staged = {}
		return
	_tac_view()
	# ALL / A / B right of TAC, the team row under them
	var gx: float = x + pt * 28
	var gy: float = tac_c.y - pt * 13
	var sq: Array = crew().squad()
	var keys := ["*all"]
	if sq.size() >= 3 or not teams.is_empty():
		keys += ["*A", "*B"]
	for k in keys:
		var w := pt * (40 if k == "*all" else 30)
		var mem := team(k)
		var lit: bool = not mem.is_empty() and (crew().sel as Dictionary).size() == mem.size() and mem.all(func(n): return crew().sel.has(n))
		groups.append([k, "ALL" if k == "*all" else k.substr(1), Rect2(Vector2(gx, gy), Vector2(w, pt * 26)), lit])
		gx += w + pt * 6
	var ty: float = gy + pt * 34
	var tx: float = x + pt * 28
	for it in _team_items():
		var w2 := V3Style.caps_width(String(it[1]), 7.5, 600) + pt * 16
		team_row.append([it[0], it[1], Rect2(Vector2(tx, ty), Vector2(w2, pt * 26))])
		tx += w2 + pt * 6
	var y: float = ty + pt * 58
	for e in sq:
		var f: Dictionary = e.duplicate()
		f["c"] = Vector2(x, y)
		f["r"] = pt * FACE_R
		faces.append(f)
		y += pt * 50
	if not staged.is_empty():
		_layout_chips()


func _layout_chips() -> void:
	var vs: Vector2 = hud.vsize()
	var pt := V3Style.unit
	var h := pt * 30
	var gap := pt * 6
	var row_w := 0.0
	var ws := []
	for t in THEN:
		var w := V3Style.caps_width(t[1], 8.5, 600) + pt * 22
		ws.append(w)
	# two rows of four, centred above the bottom edge
	var y0: float = vs.y - hud.safe_bottom - pt * 190
	for row in 2:
		row_w = 0.0
		for k in 4:
			row_w += float(ws[row * 4 + k]) + (gap if k > 0 else 0.0)
		var x := vs.x * 0.5 - row_w * 0.5
		for k in 4:
			var i := row * 4 + k
			chips.append(["then:" + THEN[i][0], THEN[i][1], Rect2(Vector2(x, y0 + row * (h + gap)), Vector2(ws[i], h))])
			x += float(ws[i]) + gap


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
		if (ch[2] as Rect2).grow(V3Style.pt(4)).has_point(p):
			return String(ch[0])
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
	staged = {"at": g, "face": Vector2.ZERO, "n": crew().picked().size(), "sp": sp}
	return true


func stage_drag(sp: Vector2) -> void:
	if staged.is_empty():
		return
	var d: Vector2 = sp - staged["sp"]
	if d.length() < V3Style.pt(14):
		staged["face"] = Vector2.ZERO
		return
	var g = hud.main.ctl.ground_hit(sp)
	if g == null:
		return
	var a: Vector3 = staged["at"]
	var f := Vector2(g.x - a.x, g.z - a.z)
	if f.length() > 0.3:
		staged["face"] = f.normalized()


func pick_chip(id: String) -> void:
	if staged.is_empty():
		return
	var a: Vector3 = staged["at"]
	var fc: Vector2 = staged["face"]
	var then := id.substr(5)
	staged = {}
	crew().press("crew_send:%f:%f:%f:%f:%s" % [a.x, a.z, fc.x, fc.y, then])


func cancel() -> void:
	staged = {}


# ------------------------------------------------------------------ drawing
func draw(c: Control, delta: float) -> void:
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


## each member's assigned place round him (V2 sight_lines: a ring with their letter, a line from them while away)
func _draw_spots(c: Control) -> void:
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


func _draw_staged(c: Control) -> void:
	var pt := V3Style.unit
	var a: Vector3 = staged["at"]
	var cam: Camera3D = hud.main.rig.camera
	var sc := cam.unproject_position(a)
	c.draw_arc(sc, pt * 16, 0, TAU, 40, V3Style.a(V3Style.AMBER, 0.95), maxf(1.0, pt * 2), true)
	c.draw_circle(sc, pt * 3, V3Style.AMBER)
	var fc: Vector2 = staged["face"]
	var cr = crew()
	var n: int = maxi(1, int(staged["n"]))
	var spots: Array = cr.formation(Vector2(a.x, a.z), fc, n, 1.2, cr.form) if cr != null else []
	for s in spots:
		var sp := cam.unproject_position(Vector3(s.x, hud.main.ground.height_at(s.x, s.y), s.y))
		c.draw_circle(sp, pt * 4.5, V3Style.a(V3Style.TEXT, 0.9))
		c.draw_arc(sp, pt * 4.5, 0, TAU, 16, V3Style.a(V3Style.SMOKE, 0.9), maxf(1.0, pt), true)
	if fc.length() > 0.01:
		var tip := cam.unproject_position(a + Vector3(fc.x, 0, fc.y) * 6.0)
		var d := (tip - sc).normalized()
		c.draw_line(sc, tip, V3Style.AMBER, maxf(1.0, pt * 2))
		c.draw_line(tip, tip - d.rotated(0.5) * pt * 9, V3Style.AMBER, maxf(1.0, pt * 2))
		c.draw_line(tip, tip - d.rotated(-0.5) * pt * 9, V3Style.AMBER, maxf(1.0, pt * 2))
	# the order row
	var vs: Vector2 = hud.vsize()
	if chips.is_empty():
		return
	var top: Rect2 = chips[0][2]
	V3Style.caps(c, Vector2(0, top.position.y - pt * 10), "WHAT DO THEY DO THERE?", 8, V3Style.a(V3Style.TEXT, 0.85), HORIZONTAL_ALIGNMENT_CENTER, vs.x, 600)
	for ch in chips:
		var r: Rect2 = ch[2]
		var first: bool = ch[0] == "then:hold"
		V3Style.panel(c, r, V3Style.a(V3Style.AMBER if first else V3Style.SMOKE, 0.9), V3Style.a(V3Style.AMBER if first else V3Style.HAIRLINE, 0.95), 15)
		V3Style.caps(c, Vector2(r.position.x, r.get_center().y + pt * 3.5), String(ch[1]), 8.5, V3Style.SMOKE if first else V3Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 600)


## his target in a fight: a ring on them, their name, hits left, IN COVER / PINNED
func _draw_lock(c: Control) -> void:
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
