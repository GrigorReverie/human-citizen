extends RefCounted
## Version 2's on-foot controls on the Version 3 screen (Grigor 12-21 22:53Z: "in V2, I was able to switch between
## directional controls like joysticks for controls, or just simply tapping. The controls in V2 overall for the
## character were pretty good"). Ported from V2 scripts/touch_controls.gd + scripts/hud.gd MoveSwitch + ui/action_bar.gd.
## Drawn and hit-tested by the HUD (hud.foot):
##  - THE CORNER SWITCH (bottom left, on foot only): footprints = CHILL (tap to move), a stick = ACTION. One tap flips
##    it; the choice is kept on the phone (main.ctl.move_mode "tap" | "stick").
##  - CHILL (V2's default): tap the land = he walks there, double tap = he runs there, drag anywhere = steer him
##    directly (an unseen stick, push far to run), press and hold still = the action ring at that spot. A faint ring
##    where a tap landed, gone in half a second (no markers in the live view).
##  - ACTION: the left thumb is the walk stick, the right thumb the LOOK stick (he turns to face where it points, also
##    while walking); two faint rings show where the thumbs go. The bottom bar: STANCE, ITEMS, ORDERS open a row of
##    choices above it; PACK and MAP open the device.

var hud
var sw_c := Vector2.ZERO                 # the corner switch this frame (sw_r 0 = hidden)
var sw_r := 0.0
var bar: Array = []                      # [[key, icon, label, Rect2, lit, more]]
var row: Array = []                      # [[id, icon, label, Rect2, lit]]
var cat := ""                            # the open bar row: "" | stance | items | orders
var bar_top := 0.0                       # the top of the bar (and its open row): sticks start above this
# the look stick (Action)
var look_on := false
var look_o := Vector2.ZERO
var look_p := Vector2.ZERO
var look_v := Vector2.ZERO               # screen (x right, y down), 0..1
var _look_finger := -1
# Solo aim (Grigor 12-22, "Foxhole feel"): the look stick is the aim; held steady the cone tightens and the shot is truer
var aim_steady := 0.0                    # 0 just moved .. 1 steady (1.2 s)
var _last_look := Vector2.ZERO
# the tap ring (Chill)
var _ping := {}                          # {at: Vector3, t}
const PING_S := 0.5
var _last_tap := [Vector2(-999, -999), 0]

## STANCE and ITEMS moved to the MODE / ITEMS hold buttons on the right edge (Grigor 12-23)
## ORDERS left the bar (Grigor 12-26 combat tidy: squad orders live in SQUAD only; its word was cut to "ORDE")
const BAR := [["pack", "cargo", "PACK", false], ["map", "map", "MAP", false]]
const SHORT := {"lamp": "LAMP", "scanner": "SCANNER", "medkit": "MEDKIT", "o2can": "O2", "meal": "RATION", "water": "WATER",
	"multitool": "TOOL", "sidearm": "SIDEARM", "pry": "PRY BAR", "sealant": "SEALANT", "canteen": "CANTEEN"}
const ITEM_ICON := {"medkit": "medkit", "water": "drink", "canteen": "drink", "meal": "eat", "ration": "eat", "forage": "eat", "stew": "eat",
	"scanner": "scan", "lamp": "lamp", "sidearm": "pistol", "ammo": "mag", "rope": "rope", "chalk": "chalk", "beacon": "beacon", "o2can": "oxygen",
	"multitool": "wrench", "pry": "wrench"}
const ITEM_PRESS := {"medkit": "heal", "water": "drink", "canteen": "drink", "meal": "eat", "ration": "eat", "forage": "eat", "stew": "eat",
	"scanner": "scan"}


func _init(h) -> void:
	hud = h


func main():
	return hud.main


## on his feet in the open (not riding, not flying, not in the device)
func on_foot() -> bool:
	var m = main()
	if m.flight.phase != "ground" or not m.captain.visible:
		return false
	if m.get("rover") != null and m.rover.aboard:
		return false
	return true


## CHILL = tap to move (V2's default); else ACTION
func chill() -> bool:
	var c = main().get("ctl")
	return c == null or c.tap_mode()


func action() -> bool:
	return on_foot() and not chill()


func layout() -> void:
	_aim_tick()
	bar.clear()
	row.clear()
	sw_r = 0.0
	bar_top = hud.vsize().y
	if not on_foot() or hud.device.is_open() or hud.hidden_t > 0.0 or hud.talking() or hud.mining():
		if look_on:
			end_look()
		return
	var pt := V3Style.unit
	var vs: Vector2 = hud.vsize()
	sw_r = pt * 19 if hud.got("extras") or not chill() else 0.0
	sw_c = Vector2(hud.side + pt * 30, vs.y - hud.safe_bottom - pt * 14 - sw_r)
	if chill():
		cat = ""
		if look_on:
			end_look()
		return
	if not hud.got("extras"):                   # the first minutes: one thing at a time, the stick alone
		cat = ""
		return
	# Action's bar: from the switch to the main button, along the bottom edge
	var x0: float = sw_c.x + sw_r + pt * 8
	var x1: float = vs.x - hud.side - pt * 22 - pt * 66 - pt * 10
	var gap := pt * 5
	var h := pt * 40
	var w := minf(pt * 54, (x1 - x0 - gap * 4.0) / 5.0)       # same size as before: three chips, room to spare
	var y: float = sw_c.y + sw_r - h
	for i in BAR.size():
		var k: Array = BAR[i]
		bar.append([k[0], k[1], k[2], Rect2(Vector2(x0 + i * (w + gap), y), Vector2(w, h)), cat == k[0], k[3]])
	bar_top = y
	if cat == "":
		return
	var items := _row_items()
	var rw := minf(pt * 54, (x1 - x0 - gap * 5.0) / 6.0)
	var ry := y - gap - h
	var x := x0
	for it in items:
		if x + rw > x1 + pt:
			break
		row.append([it[0], it[1], it[2], Rect2(Vector2(x, ry), Vector2(rw, h)), it[3]])
		x += rw + gap
	bar_top = ry


## the open row's choices: [id, icon, label, lit]
func _row_items() -> Array:
	var m = main()
	var pl = m.get("play")
	var out := []
	match cat:
		"stance":
			var st := String(pl.combat.status) if pl != null and pl.get("combat") != null else "relaxed"
			for k in [["relaxed", "relax", "RELAXED"], ["sneak", "sneak", "SNEAK"], ["combat", "combat", "COMBAT"]]:
				out.append(["st:" + k[0], k[1], k[2], st == k[0]])
			var sp := int(m.get("stance_pick")) if m.get("stance_pick") != null else 0
			out.append(["pose:0", "person", "STAND", sp == 0])
			out.append(["pose:1", "down", "CROUCH", sp == 1])
		"items":
			for e in _pack_items():
				var id := String(e["id"])
				out.append(["it:" + id, String(ITEM_ICON.get(id, "box")), String(SHORT.get(id, String(e.get("name", id)).to_upper().split(" ")[-1].substr(0, 8))) \
					+ (" x%d" % int(e["n"]) if int(e.get("n", 1)) > 1 else ""), false])
			if out.is_empty():
				out.append(["it:", "cargo", "EMPTY", false])
		"orders":
			for k in [["follow", "crew", "FOLLOW"], ["hold", "close", "HOLD"], ["attack", "target", "ATTACK"], ["retreat", "back", "RETREAT"]]:
				out.append(["or:" + k[0], k[1], k[2], false])
	return out


func _pack_items() -> Array:
	var pl = main().get("play")
	if pl == null or pl.get("kit") == null:
		return []
	var inv: Dictionary = pl.inventory() if pl.has_method("inventory") else {}
	var st: Dictionary = inv.get("stores", {}).get("pack", {})
	return st.get("items", [])


# ------------------------------------------------------------------ hits + presses
func hit(p: Vector2) -> String:
	if sw_r > 0.0 and p.distance_to(sw_c) <= sw_r + V3Style.pt(6):
		return "sw"
	var bk := V3Style.pick(bar.map(func(b): return b[3]), p)
	if bk >= 0:
		return "bar:" + String(bar[bk][0])
	var rk := V3Style.pick(row.map(func(r): return r[3]), p)
	if rk >= 0:
		return "row:" + String(row[rk][0])
	return ""


func press(id: String) -> void:
	var m = main()
	if id == "sw":
		flip()
		return
	if id.begins_with("bar:"):
		var k := id.substr(4)
		match k:
			"pack":
				cat = ""
				hud.device.open("kit")
			"map":
				cat = ""
				hud.device.open("map")
			_:
				cat = "" if cat == k else k
		return
	if not id.begins_with("row:"):
		return
	var r := id.substr(4)
	var pl = m.get("play")
	var head := r.substr(0, 3)
	var arg := r.substr(3)
	match head:
		"st:":
			if pl != null:
				var line: String = pl.press("status:" + arg)
				hud.toast(line if line != "" else arg.capitalize())
		"pos":
			m.stance_pick = int(r.substr(5))
			hud.toast("Crouched. Drag further to go faster, all the way out to get up and run." if m.stance_pick == 1 else "Standing.")
		"it:":
			_item(arg)
		"or:":
			_order(arg)


## the corner switch: Chill <-> Action (V2's words)
func flip() -> void:
	var c = main().ctl
	c.set_move_mode("stick" if c.tap_mode() else "tap")
	c.clear_goto()
	cat = ""
	end_look()
	hud.toast("Chill: tap to walk, double tap to run, hold still for actions." if c.tap_mode()
		else "Action: left stick walks, right stick looks, the bar below holds stance, items and orders.")


func _item(id: String) -> void:
	var m = main()
	if id == "":
		return
	if id in ["sidearm", "ammo", "rifle"]:
		var pl = m.get("play")
		if pl != null:
			pl.press("status:combat")
		hud.toast("Weapon ready.")
		cat = ""
		return
	if ITEM_PRESS.has(id):
		m.ui_press("p:" + String(ITEM_PRESS[id]))
		cat = ""
		return
	cat = ""
	hud.device.open("kit")


## quick squad orders: everyone at once (V2 action_bar._order)
func _order(k: String) -> void:
	var m = main()
	var pl = m.get("play")
	if pl == null or pl.get("crew") == null or pl.crew.squad().is_empty():
		hud.toast("No squad to order.")
		return
	match k:
		"follow":
			pl.press("crew_all:follow")
		"hold":
			pl.press("crew_all:hold")
		"attack":
			pl.press("status:combat")
			for e in pl.crew.squad():
				pl.crew.press("crew_stance:%s:combat" % e["name"])
			pl.press("fire_rule:will")
			if pl.combat.in_fight():
				pl.press("tactic:attack")
			hud.toast("Weapons free.")
		"retreat":
			pl.press("crew_all:follow")
			pl.press("fire_rule:hold")
			hud.toast("Falling back, holding fire.")
	cat = ""


# ------------------------------------------------------------------ Chill: taps
## a tap on the land in Chill: a double tap runs (V2: two taps within 0.38 s and 48 points)
func note_tap(p: Vector2) -> void:
	var now := Time.get_ticks_msec()
	var dbl: bool = now - int(_last_tap[1]) < 380 and p.distance_to(_last_tap[0]) < V3Style.pt(48)
	_last_tap = [p, now]
	var c = main().ctl
	c.want_run = dbl or (c.goto != null and c.goto_run)


func ping(at: Vector3) -> void:
	_ping = {"at": at, "t": Time.get_ticks_msec()}


# ------------------------------------------------------------------ Action: the look stick
func start_look(i: int, p: Vector2) -> void:
	look_on = true
	_look_finger = i
	look_o = p
	look_p = p
	look_v = Vector2.ZERO


func drag_look(p: Vector2) -> void:
	var R: float = hud.stick_radius()
	var d := p - look_o
	if d.length() > R * 1.2:
		look_o = p - d.normalized() * R * 1.2
		d = p - look_o
	look_p = p
	look_v = (d / R).limit_length(1.0)


func end_look() -> void:
	look_on = false
	_look_finger = -1
	look_v = Vector2.ZERO


## Solo aim: how steady the look stick is held decides play.combat's cone and how true the shot is
func _aim_tick() -> void:
	var dt: float = hud.get_process_delta_time() / maxf(Engine.time_scale, 0.01)
	var ld := look_dir()
	if ld == Vector2.ZERO:
		aim_steady = 0.0
	elif _last_look != Vector2.ZERO and absf(ld.angle_to(_last_look)) > deg_to_rad(25.0) * dt:
		aim_steady = maxf(0.0, aim_steady - dt * 3.0)
	else:
		aim_steady = minf(1.0, aim_steady + dt / 1.2)
	_last_look = ld
	var pl = main().get("play")
	var cb = pl.combat if pl != null and pl.get("combat") != null else null
	if cb == null:
		return
	if ld != Vector2.ZERO:
		cb.aim_half = lerpf(16.0, 4.0, aim_steady)
		cb.aim_k = lerpf(0.7, 1.4, aim_steady)
	else:
		cb.aim_half = cb.CONE_HALF
		cb.aim_k = 1.0


## the aim wedge from him the way he faces (only while the look stick aims and the gun is out)
func _draw_aim(c) -> void:
	var pl = main().get("play")
	var cb = pl.combat if pl != null and pl.get("combat") != null else null
	if cb == null or look_dir() == Vector2.ZERO or not cb.gun_ready():
		return
	var m = main()
	var pt := V3Style.unit
	var cam: Camera3D = m.rig.camera
	var o: Vector3 = m.captain.global_position + Vector3(0, 1.2, 0)
	var f: Vector2 = m.cs.facing if m.get("cs") != null else m.captain.facing
	var reach: float = maxf(cb.fire_range(), cb.RANGE * 0.85)
	var h := deg_to_rad(float(cb.aim_half))
	var a := cam.unproject_position(o)
	var l := f.rotated(-h) * reach
	var r := f.rotated(h) * reach
	var bl := cam.unproject_position(o + Vector3(l.x, 0, l.y))
	var br := cam.unproject_position(o + Vector3(r.x, 0, r.y))
	# a light wedge that fades out toward its reach (Grigor 12-22: the aim cone hid too much)
	var al := 0.06 + 0.08 * aim_steady
	var far := Color(V3Style.AMBER, 0.0)
	c.draw_polygon(PackedVector2Array([a, bl, br]), PackedColorArray([V3Style.a(V3Style.AMBER, al), far, far]))
	var la := 0.3 + 0.3 * aim_steady
	for e in [bl, br]:
		c.draw_polyline_colors(PackedVector2Array([a, a.lerp(e, 0.6)]), PackedColorArray([V3Style.a(V3Style.AMBER, la), V3Style.a(V3Style.AMBER, 0.0)]), maxf(1.0, pt), true)


## the way he should face (world x, z), or ZERO: the look stick pushed past a quarter (V2 look_active)
func look_dir() -> Vector2:
	if not look_on or look_v.length() < 0.25:
		return Vector2.ZERO
	var cam: Camera3D = main().rig.camera
	var r := Vector2(cam.global_basis.x.x, cam.global_basis.x.z).normalized()
	var u := Vector2(-cam.global_basis.z.x, -cam.global_basis.z.z).normalized()
	return (r * look_v.x - u * look_v.y).normalized()


# ------------------------------------------------------------------ drawing
func draw(c) -> void:
	var pt := V3Style.unit
	if not _ping.is_empty():
		var age := (Time.get_ticks_msec() - int(_ping["t"])) / 1000.0
		if age >= PING_S:
			_ping = {}
		else:
			var k := age / PING_S
			var sp: Vector2 = hud._screen(_ping["at"])
			c.draw_arc(sp, pt * (8 + 10 * k), 0, TAU, 28, V3Style.a(V3Style.TEXT, 0.7 * (1.0 - k)), maxf(1.0, pt * 1.3), true)
	if sw_r <= 0.0:
		return
	# the switch: footprints (Chill) or a stick in amber (Action)
	var tap := chill()
	c.draw_circle(sw_c + Vector2(0, pt * 1.5), sw_r + pt, Color(0, 0, 0, 0.22))
	c.draw_circle(sw_c, sw_r, V3Style.a(V3Style.SMOKE, 0.62 if tap else 0.84))
	c.draw_arc(sw_c, sw_r, 0, TAU, 40, V3Style.a(V3Style.TEXT, 0.45) if tap else V3Style.AMBER, maxf(1.0, pt * (1.2 if tap else 2.0)), true)
	var col := V3Style.a(V3Style.TEXT, 0.85)
	if tap:
		for kk in [[Vector2(-4.5, 3.5), -0.25], [Vector2(4.0, -3.5), 0.2]]:
			var o: Vector2 = sw_c + (kk[0] as Vector2) * pt
			var rot: float = kk[1]
			var sole := PackedVector2Array()
			for i in 13:
				var a := TAU * i / 12.0
				sole.append(o + Vector2(cos(a) * 2.6, sin(a) * 4.2).rotated(rot) * pt)
			c.draw_polyline(sole, col, maxf(1.0, pt * 1.2), true)
			c.draw_circle(o + Vector2(0, 6.4).rotated(rot) * pt, pt * 1.4, col)
	else:
		c.draw_arc(sw_c, pt * 9, 0, TAU, 32, V3Style.AMBER, maxf(1.0, pt * 1.3), true)
		c.draw_circle(sw_c + Vector2(2.5, -2.5) * pt, pt * 4, V3Style.AMBER)
	if tap:
		return
	# Action: the aim, the thumb rings, the look stick, the bar and its row
	_draw_aim(c)
	var R: float = hud.stick_radius()
	var line := V3Style.a(V3Style.TEXT, 0.22)
	var fl := bar_top - pt * 70
	var vs: Vector2 = hud.vsize()
	if not hud.stick_on:
		c.draw_arc(Vector2(vs.x * 0.22, fl), R, 0, TAU, 48, line, maxf(1.0, pt), true)
	if not look_on:
		c.draw_arc(Vector2(vs.x * 0.70, fl), R, 0, TAU, 48, line, maxf(1.0, pt), true)
	else:
		c.draw_arc(look_o, R, 0, TAU, 48, V3Style.a(V3Style.TEXT, 0.55), maxf(1.0, pt * 1.3), true)
		var kp := look_o + look_v * R
		c.draw_circle(kp, R * 0.4, V3Style.a(V3Style.TEXT, 0.3))
		c.draw_arc(kp, R * 0.4, 0, TAU, 32, V3Style.a(V3Style.AMBER, 0.85), maxf(1.0, pt * 1.3), true)
		V3Style.icon(c, "eye", kp, 11, V3Style.a(V3Style.SMOKE, 0.9))
	for b in bar:
		_chip(c, b[3], String(b[1]), String(b[2]), bool(b[4]), bool(b[5]))
	for r in row:
		_chip(c, r[3], String(r[1]), String(r[2]), bool(r[4]), false)


## Look A chip: dark glass, cream hairline, amber when lit; a line icon over one word; `more` = a small chevron
func _chip(c, r: Rect2, icon: String, label: String, lit: bool, more: bool) -> void:
	var pt := V3Style.unit
	V3Style.panel(c, r, V3Style.a(V3Style.AMBER if lit else V3Style.SMOKE, 0.9 if lit else 0.84), V3Style.a(V3Style.AMBER if lit else V3Style.HAIRLINE, 0.95), 7)
	var ic := V3Style.SMOKE if lit else V3Style.AMBER
	V3Style.icon(c, icon, Vector2(r.get_center().x, r.position.y + pt * 14), 12, ic)
	V3Style.caps(c, Vector2(r.position.x, r.end.y - pt * 7), label, 6.0, V3Style.SMOKE if lit else V3Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 600)
	if more:
		var tip := Vector2(r.end.x - pt * 6, r.position.y + pt * 6)
		c.draw_line(tip + Vector2(-pt * 3, 0), tip, V3Style.a(ic, 0.8), maxf(1.0, pt))
		c.draw_line(tip, tip + Vector2(0, pt * 3), V3Style.a(V3Style.AMBER if not lit else V3Style.SMOKE, 0.8), maxf(1.0, pt))
