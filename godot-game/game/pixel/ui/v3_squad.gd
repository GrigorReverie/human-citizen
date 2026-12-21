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

const FACE_R := 17.0                 # points
const THEN := [["hold", "Hold"], ["guard", "Guard"], ["look", "Look"], ["scan", "Scan"], ["hunt", "Hunt"], ["watch", "Watch"], ["cover", "Cover"], ["ship", "Ship"]]
const STANCE_NEXT := {"relaxed": "sneak", "sneak": "combat", "combat": "relaxed"}

var hud
var faces: Array = []                # [{name, c: Vector2, r, ...squad entry}] this frame
var all_rect := Rect2()
var staged := {}                     # {at: Vector3, face: Vector2 (x, z), n}
var chips: Array = []                # [[id, label, Rect2]] of the staged order's row
var _t := 0.0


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
	return crew() != null and not (crew().sel as Dictionary).is_empty()


func layout() -> void:
	faces.clear()
	chips.clear()
	all_rect = Rect2()
	if not shown():
		staged = {}
		return
	var pt := V3Style.unit
	var x: float = pt * 30
	var y: float = hud.safe_top + pt * 84
	for e in crew().squad():
		var f: Dictionary = e.duplicate()
		f["c"] = Vector2(x, y)
		f["r"] = pt * FACE_R
		faces.append(f)
		y += pt * 50
	all_rect = Rect2(Vector2(x - pt * 18, y - pt * 16), Vector2(pt * 36, pt * 20))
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
	for f in faces:
		if p.distance_to(f["c"]) <= float(f["r"]) + V3Style.pt(8):
			return String(f["name"])
	if all_rect.has_area() and all_rect.grow(V3Style.pt(6)).has_point(p):
		return "*all"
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
	if n == "*all":
		var everyone: bool = (c.sel as Dictionary).size() >= faces.size()
		c.press("crew_pick:" + ("none" if everyone else "all"))
	else:
		c.press("crew_pick:" + n)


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
		{"id": "sq:crew_stance:%s:%s" % [n, nx], "label": nx.capitalize(), "icon": "eye"}]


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
	if faces.is_empty():
		return
	var pt := V3Style.unit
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
	# ALL
	var everyone := true
	for f in faces:
		everyone = everyone and bool(f.get("picked", false))
	V3Style.panel(c, all_rect, V3Style.a(V3Style.AMBER if everyone else V3Style.SMOKE, 0.86), V3Style.a(V3Style.AMBER if everyone else V3Style.HAIRLINE, 0.9), 10)
	V3Style.caps(c, Vector2(all_rect.position.x, all_rect.get_center().y + pt * 3), "ALL", 7, V3Style.SMOKE if everyone else V3Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER, all_rect.size.x, 600)
	# the hint while someone is picked
	if picked_any() and staged.is_empty():
		var vs: Vector2 = hud.vsize()
		var al := 0.6 + 0.2 * sin(_t * 2.4)
		V3Style.caps(c, Vector2(0, hud.safe_top + pt * 62), "TAP THE LAND TO SEND · HOLD + DRAG FOR ORDERS", 7.5, V3Style.a(V3Style.AMBER, al), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	if not staged.is_empty():
		_draw_staged(c)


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
