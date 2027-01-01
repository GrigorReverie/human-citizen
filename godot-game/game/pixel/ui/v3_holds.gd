extends RefCounted
## Hold buttons like SQUAD (Grigor 12-23 15:44Z/16:11Z: "items, actions, and mode between combat, relax, sneak ...
## for items, basically the inventory system in a quick action format: drink, eat, flashlight, heal").
## ITEMS and MODE are round buttons on the right edge above SQUAD; the main action button gets a hold too.
## Tap = the quick thing (ITEMS: the last item used again; MODE: relaxed <-> sneak; ACTION: its own action).
## Hold = up to five choices fan out; slide or flick onto one and let go. Each choice keeps its place, so the
## thumb learns it.

var hud
var btns: Array = []                 # [{id, c, r, label, sub}]
var fan_id := ""                     # the open fan: "" | items | mode | act
var fan: Array = []                  # [[id, label, angle deg]]
var fan_c := Vector2.ZERO
var pick := ""
var last_item := ""                  # ITEMS tap uses this again
const FLICK := 26.0                  # points of drag that read as a flick toward a choice
const R_FAN := 116.0                 # points from the button to the choices
## items: [press id, chip, item ids that count for it, home angle]. TORCH is always there (his helmet lamp).
const ITEM_SLOTS := [["drink", "DRINK", ["water", "canteen"], 150.0], ["eat", "EAT", ["stew", "meal", "ration", "forage"], 178.0],
	["torch", "TORCH", [], 206.0], ["heal", "HEAL", ["medkit"], 234.0], ["chalk", "CHALK", ["chalk"], 262.0],
	["haz", "HAZMAT", ["hazpack"], 124.0]]
const MODES := [["relaxed", "RELAXED", 172.0], ["sneak", "SNEAK", 203.0], ["combat", "COMBAT", 235.0], ["crouch", "CROUCH", 268.0]]
const ACT_ANG := [180.0, 206.0, 233.0, 260.0]


func _init(h) -> void:
	hud = h


func main():
	return hud.main


func _kit():
	var pl = hud.main.get("play")
	return pl.get("kit") if pl != null else null


## the main button carries the hold mark only while holding it would open something (checked 4 times a second)
var _more_t := 0.0
var _more := false


func main_has_more() -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _more_t > 0.25:
		_more_t = now
		_more = shown() and not _acts_here().is_empty()
	return _more


func shown() -> bool:
	var f = hud.foot
	return f != null and f.on_foot() and not hud.device.is_open() and not hud.ring_open and not hud.talking() and not hud.mining() and not hud.stack_open and hud.scans.key == "" and hud.hidden_t <= 0.0 \
		and not (hud.squad != null and hud.squad.cmd) and main().get("play") != null


# ------------------------------------------------------------------ layout
func layout() -> void:
	btns.clear()
	if not shown():
		if fan_id != "":
			close()
		return
	var pt := V3Style.unit
	var vs: Vector2 = hud.vsize()
	var r := pt * 22
	# stack above where SQUAD sits (SQUAD's own spot even when no crew is out)
	var sy: float = vs.y * 0.56
	for b in hud._buttons:
		if b["kind"] in ["main", "small"]:
			sy = minf(sy, (b["c"] as Vector2).y - float(b["r"]) - pt * 14 - pt * 25)
		elif b["kind"] in ["pedal", "rocker", "alt"] and (b["rect"] as Rect2).end.x > vs.x - hud.side - pt * 64:
			sy = minf(sy, (b["rect"] as Rect2).position.y - pt * 14 - pt * 25)
	sy = maxf(sy, hud.safe_top + pt * 140)
	var x: float = vs.x - hud.side - pt * 14 - pt * 25
	var step := pt * 64
	var top: float = hud.safe_top + pt * 70 + r
	var my := maxf(sy - step, top + step)
	var iy := my - step
	var mx := x
	var ix := x
	if vs.x > vs.y and hud.dial != null and hud.dial.shown:
		# sideways the dial has the corner over them (12-31): they stand to the left where the column has no room
		var low: float = hud.safe_top + pt * 108 + r
		my = sy - step
		if my < low:
			my = sy
			mx = x - step
		iy = my - step
		ix = mx
		if iy < low:
			iy = my
			ix = mx - step
	# design system: no small sub-lines (nothing under 10 pt): MODE shows the mode itself, ITEMS just its name
	if hud.got("mode"):
		btns.append({"id": "mode", "c": Vector2(mx, my), "r": r, "label": {"relaxed": "RELAX"}.get(_mode_now(), _mode_now().to_upper()), "sub": ""})
	if hud.got("items"):
		btns.append({"id": "items", "c": Vector2(ix, iy), "r": r, "label": "ITEMS", "sub": ""})
	# his own scan (2027-01-01): tap = the last thing he looked for, hold = the choice (V3ScanUI). Not under the rock
	if hud.got("items") and hud.device.signal_ok():
		var sx := ix
		var syy := iy - step
		if syy < hud.safe_top + pt * (108 if vs.x > vs.y else 168) + r:
			sx = ix - step
			syy = iy
		btns.append({"id": "scan", "c": Vector2(sx, syy), "r": r, "label": "SCAN", "sub": ""})


func hit(p: Vector2) -> String:
	for b in btns:
		if p.distance_to(b["c"]) <= float(b["r"]) + V3Style.pt(6):
			return String(b["id"])
	return ""


func _btn(id: String) -> Dictionary:
	for b in btns:
		if b["id"] == id:
			return b
	return {}


# ------------------------------------------------------------------ what each holds
func _mode_now() -> String:
	var m = main()
	if int(m.get("stance_pick")) == 1:
		return "crouch"
	var cb = m.play.get("combat")
	return String(cb.status) if cb != null else "relaxed"


func _pack_counts() -> Dictionary:
	var out := {}
	for e in hud.foot._pack_items():
		out[String(e["id"])] = int(out.get(String(e["id"]), 0)) + int(e.get("n", 1))
	return out


## [id, label] of what he carries for that slot (count included), or [] when none
func _item_slot(slot: Array, have: Dictionary) -> Array:
	if slot[0] == "torch":
		return ["torch", "TORCH " + ("ON" if main().get("torch_off") else "OFF")]
	if slot[0] == "haz" and _kit() != null and _kit().haz_wearing():
		return ["haz", "SUIT OFF"]                 # wearing the packed suit: the same place packs it away
	var n := 0
	for k in slot[2]:
		n += int(have.get(k, 0))
	if n <= 0:
		return []
	return [slot[0], String(slot[1]) + (" x%d" % n if n > 1 else "")]


func _item_label(id: String) -> String:
	for s in ITEM_SLOTS:
		if s[0] == id:
			return String(s[1])
	return ""


func _fan_for(id: String) -> Array:
	var out := []
	match id:
		"items":
			var have := _pack_counts()
			var used := {}
			for s in ITEM_SLOTS:
				var it := _item_slot(s, have)
				if it.is_empty() or used.has(float(s[3])):
					continue
				used[float(s[3])] = true
				out.append([it[0], it[1], float(s[3])])
		"mode":
			var now := _mode_now()
			for md in MODES:
				var lb: String = md[1]
				if md[0] == "crouch" and now == "crouch":
					lb = "STAND"
				out.append([md[0], lb, md[2]])
		"act":
			var k := 0
			for a in _acts_here():
				if k >= ACT_ANG.size():
					break
				out.append([a["id"], String(a["label"]).to_upper(), ACT_ANG[k]])
				k += 1
	return out


## the rest he can do right where he stands, leaving out what already has a button on screen (Grigor 12-23: no
## doubles): the nearest thing's ring, and the rover's or the Brask's when he's by them
func _acts_here() -> Array:
	var m = main()
	var out := []
	var seen := {}
	for b in hud._buttons:
		seen[String(b["id"])] = true
	var src := []
	var cb = m.play.get("combat") if m.get("play") != null else null
	if cb != null and cb.in_fight() and cb.has_gun():
		# his own fight moves first (Grigor 12-26 combat tidy: hold TAKE COVER)
		src.append({"id": "p:reload", "label": "Reload", "icon": "mag", "off": not cb.can_reload()})
	var cp: Vector3 = m.captain.global_position
	var best := {}
	var bd := INF
	for mk in m.ui_markers():
		if String(mk["key"]).begins_with("crew_"):
			continue
		var pos: Vector3 = mk["pos"]
		var d := Vector2(pos.x - cp.x, pos.z - cp.z).length()
		if d <= float(mk.get("r", 4.0)) + 0.3 and d < bd:
			bd = d
			best = mk
	if not best.is_empty():
		src.append_array(m.ring_items("m:" + String(best["key"])))
	if m.has_method("_near_rover") and m._near_rover():
		src.append_array(m.ring_items("rover"))
	if m.has_method("_near_ship") and m._near_ship():
		src.append_array(m.ring_items("ship"))
	for it in src:
		var id := String(it["id"])
		if seen.has(id) or it.get("off", false):
			continue
		seen[id] = true
		out.append(it)
	return out


# ------------------------------------------------------------------ touch
## a tap: the quick thing
func tap(id: String) -> void:
	match id:
		"scan":
			hud.scans.tap("scan", _btn("scan").get("c", fan_c))
		"items":
			# Grigor NOTE 12-25 19:58Z: "When I tap items button, I should open my own inventory". The quick items
			# stay on the hold (and the flick).
			hud.device.kit_focus = "me"
			hud.device.open("kit")
		"mode":
			_mode("sneak" if _mode_now() == "relaxed" else "relaxed")


func open(id: String, at := Vector2.INF) -> void:
	fan_id = id
	pick = ""
	fan = _fan_for(id)
	if at != Vector2.INF:
		fan_c = at
	else:
		var b := _btn(id)
		fan_c = b.get("c", fan_c)
	if fan.is_empty():
		if id == "items":
			hud.voice("Pack's got nothing for that, Captain.", "Nothing in the pack I can use.")
		else:
			hud.voice("Nothing else here, Captain.", "Nothing else to do here.")
		fan_id = ""
		return
	if Input.has_method("vibrate_handheld"):
		Input.vibrate_handheld(15)


func close() -> void:
	fan_id = ""
	fan = []
	pick = ""


func _spot(e: Array) -> Vector2:
	var a := deg_to_rad(float(e[2]))
	return fan_c + Vector2(cos(a), sin(a)) * V3Style.pt(R_FAN)


func hover(p: Vector2) -> void:
	pick = ""
	var v := p - fan_c
	if v.length() > V3Style.pt(FLICK):
		var ang := fposmod(rad_to_deg(v.angle()), 360.0)
		var best := 999.0
		for e in fan:
			var da := absf(fposmod(ang - float(e[2]) + 180.0, 360.0) - 180.0)
			if da < best and da < 14.0:
				best = da
				pick = String(e[0])
		if pick != "":
			return
	var bd := V3Style.pt(46)
	for e in fan:
		var d: float = p.distance_to(_spot(e))
		if d < bd:
			bd = d
			pick = String(e[0])


func release(p: Vector2) -> void:
	hover(p)
	var id := fan_id
	var got := pick
	close()
	if got == "":
		return
	match id:
		"items":
			_use(got)
		"mode":
			_mode(got)
		"act":
			main().ui_press(got)


func _use(id: String) -> void:
	var m = main()
	last_item = id
	match id:
		"torch":
			m.ui_press("torch")
		"haz":
			if _kit() != null:
				var said: String = _kit().haz_toggle()
				if said != "":
					hud.toast(said)
		_:
			m.ui_press("p:" + id)


func _mode(id: String) -> void:
	var m = main()
	if id == "crouch":
		m.stance_pick = 0 if int(m.stance_pick) == 1 else 1
		hud.toast("Crouched. Drag further to go faster, all the way out to get up and run." if m.stance_pick == 1 else "Standing.")
		return
	m.stance_pick = 0
	var line: String = m.play.press("status:" + id)
	hud.toast(line if line != "" else id.capitalize())


# ------------------------------------------------------------------ draw
func draw(c) -> void:
	var pt := V3Style.unit
	for b in btns:
		var lit: bool = fan_id == b["id"]
		var bc: Vector2 = b["c"]
		var r: float = b["r"]
		c.draw_circle(bc + Vector2(0, pt * 1.5), r + pt, Color(0, 0, 0, 0.25))
		c.draw_circle(bc, r, V3Style.a(V3Style.AMBER if lit else V3Style.SMOKE, 0.92 if lit else 0.86))
		c.draw_arc(bc, r, 0, TAU, 40, V3Style.a(V3Style.AMBER if lit else V3Style.HAIRLINE, 0.95), maxf(1.0, pt * 1.4), true)   # one amber thing: no amber rims
		if b["id"] == "scan" and hud.scans.ready_():
			hud.scans.draw_charge(c, bc, r + pt)
			V3Style.icon(c, hud.scans.scan.info()["icon"], bc - Vector2(0, pt * 5), 15, hud.scans.scan.info()["col"])
		V3Style.caps_fit(c, Vector2(bc.x - r + pt * 3, bc.y + pt * (13 if b["id"] == "scan" else 3.5)), String(b["label"]), 10, V3Style.SMOKE if lit else V3Style.TEXT, r * 2 - pt * 6, 700)
		if not lit:
			V3Style.hold_mark(c, bc, r)
	if fan_id == "":
		return
	hud._flush(c)
	for e in fan:
		var lit: bool = pick == e[0]
		var sp := _spot(e)
		var w := V3Style.caps_width(String(e[1]), 8, 700) + pt * 24
		var rr := Rect2(sp - Vector2(w * 0.5, pt * 14), Vector2(w, pt * 28))
		rr.position.x = clampf(rr.position.x, pt * 4, hud.vsize().x - w - pt * 4)
		V3Style.panel(c, rr, V3Style.a(V3Style.AMBER if lit else V3Style.SMOKE, 0.94), V3Style.a(V3Style.AMBER if lit else V3Style.HAIRLINE, 0.95), 14)
		V3Style.caps(c, Vector2(rr.position.x, rr.get_center().y + pt * 3), String(e[1]), 8, V3Style.SMOKE if lit else V3Style.TEXT,
			HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, 700)
