class_name V3Plan
extends CanvasLayer
## THE PLAN MAP (Grigor 12-24 05:40Z: the live view has too little room on the iPhone to set up a fight; he wants "a new
## window that is similar to the chart, basically a very simplified version, top down, where we can draw a plan". 06:00Z:
## "make it a preview of what they think is going to happen ... when I say execute, we close the tactical map and
## everything is in live only". 06:01Z: in phases, each on his signal). Mock-up: interface/v3/tactical-plan/ in the
## project files. The PLAN chip in Command opens it.
##  - DRAW: drag from someone (or pick several faces, then drag) = their way in this phase; four round buttons at its end
##    say what they do there: COVER, PIN, RUSH, WATCH. Tap the land = go there the short way; tap a raider = go for that
##    one; tap a picked person again = a job where they stand. UNDO takes back one order at a time.
##  - CHANGE IT: tap the round mark at the end of a way = another job, or DELETE; drag the mark or the line = another
##    shape; × on the phase he is in removes it; START OVER clears the lot. UNDO brings any of it back.
##  - PHASES: + adds the next one; everyone is shown where the last one leaves them. Tap a number to change that phase.
##  - PREVIEW: the crew's guess plays on the map (V3PlanPreview); after each phase the big button gives the signal.
##  - EXECUTE: the map closes and the plan runs in the live view (V3PlanRun; the phase button there is the HUD's).
##  - The medic stays back: ALL leaves Sefu out, only Sefu's own face or dot picks Sefu (Grigor 06:03Z).
##  - Only raiders the squad has seen are drawn; one that is out of sight stays as a dashed mark where they last were.
##  - Time runs at a quarter while the map is open, his Command clock. Under fire himself, LIVE turns red.
## This file draws and reads the fingers. The 3D view is not drawn while the map covers it, so the phone rests.
## Open it with V3Plan.of(main).open().

const BatchScript := preload("res://pixel/ui/v3_batch.gd")
const SLOW := 0.25                   # his Command clock (12-22)
const RAYS := 128
const SIGHT_MAX := 128.0
const TAP := 9.0                     # points a finger may wander and still be a tap
const MOUSE_ID := -7777
const ACT_NAME := {"cover": "COVER", "pin": "PIN", "rush": "RUSH", "watch": "WATCH"}
const PALE := Color("6fc7bb")        # the squad's lines: the brand teal, lighter to read on the dark land
const SMALL := 10.0                  # the smallest lettering (design system: readable in the sun)
const WALK_FIRST := 12000            # us: looking for what blocks the way when the map opens, and each frame after
const WALK_STEP := 3500
const PLAY_SPEED := 1.6              # the preview runs a little faster than life
const FIGHTERS := ["Rook", "Kaia", "Mira", "Odile"]      # ALL: everyone but the medic
const TALL_C := Color("b4bac0")      # cover that hides an upright man, cover that hides who crouches, brush
const LOW_C := Color("3c4349")
const BLOCK_C := Color("23282d")
const EDGE_C := Color("a9b0b6")
const BUSH_C := Color(0.45, 0.54, 0.41, 0.75)
const SHUT_C := Color("e6e2dc")      # no way through
const COVER_FAINT := 0.65            # the cover marks while he draws elsewhere
const FOE := Color("ff8078")         # danger on dark: thin lines and words

static var _drawn_once := false      # he has drawn a way before: no more showing how

var main: Node3D
var run: V3PlanRun
var canvas: Control
var is_open := false
var preview: V3PlanPreview = null    # the guess that is playing, null while he draws
var cur := 0                         # the phase he draws in
var shown := {}                      # name -> Vector2 where the plan has them now
var dots := {}                       # name ("" = him) -> screen point of their dot: like shown, but never on top of each other
var sel := {}                        # name -> true: who the next line is for
var ring := {}                       # the four choices at the end of a new way: {at: Vector2 world, legs}
var drag := {}                       # one finger on the map: {s, p, mode, who, line, cam}
var centre := Vector2.ZERO           # world point in the middle of the free part of the screen
var ppm := 8.0                       # game px per metre
var buttons: Array = []              # [{id, r: Rect2, round, label}]
var _fit_ppm := 8.0
var _cam_to := {}                    # the view glides there: {c, ppm}
var _touch := {}                     # finger -> {p, ms}
var _btn := ""                       # the button under the finger
var _btn_finger := 0
var _pinch := {}
var _map: ColorRect
var _mat: ShaderMaterial
var _sight: Image
var _sight_tex: ImageTexture
var _eye_n := 0
var _eye_t := 0.0
var _gather_t := 0.0
var _told_caught := false
var _views: Image
var _views_tex: ImageTexture
var _views_of := ""                  # whose views the picture holds
var _red := {}                       # name -> {of, seen: [bool per point]}: where their way is in view
var _solids: Array = []              # V3PlanSight.solids
var _solids_at := Vector2.INF
var walk: V3PlanWalk                 # where nobody can walk
var _bat
var _t := 0.0
var _line := ""                      # the one line of text at the top
var _line_t := 0.0
var _line_age := 0.0
var _pings: Array = []               # [{pos, t}] rings that spread from him when he signals
static var _told := 0                 # ways drawn so far: two hints, once each
var _seen_touch := false
var _hud_was := true


## the one plan map of this game (made the first time it is asked for)
static func of(m: Node3D) -> V3Plan:
	var had = m.get_node_or_null("V3Plan")
	if had != null:
		return had
	var p := V3Plan.new()
	p.name = "V3Plan"
	p.main = m
	m.add_child(p)
	return p


func _ready() -> void:
	layer = 20
	visible = false
	run = V3PlanRun.new()
	run.setup(main)
	add_child(run)
	run.changed.connect(_on_changed)
	_map = ColorRect.new()
	_map.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://pixel/ui/v3_plan_map.gdshader")
	_mat.set_shader_parameter("h_tex", load("res://pixel/valley/valley_h.png"))
	_mat.set_shader_parameter("k_tex", load("res://pixel/valley/valley_k.png"))
	_mat.set_shader_parameter("land", Vector4(ValleyMap.X0, ValleyMap.Z0, ValleyMap.W, ValleyMap.D))
	_mat.set_shader_parameter("hrange", Vector2(ValleyMap.H0, ValleyMap.H1))
	_mat.set_shader_parameter("axes", Vector4(ValleyMap.EAST.x, ValleyMap.EAST.y, ValleyMap.NORTH.x, ValleyMap.NORTH.y))
	_sight = Image.create(RAYS, 8, false, Image.FORMAT_L8)
	_sight_tex = ImageTexture.create_from_image(_sight)
	_mat.set_shader_parameter("sight", _sight_tex)
	_views = Image.create(V3PlanSight.RAYS, 16, false, Image.FORMAT_RGB8)
	_views_tex = ImageTexture.create_from_image(_views)
	_mat.set_shader_parameter("views", _views_tex)
	walk = V3PlanWalk.new(run)
	_mat.set_shader_parameter("shut", walk.tex)
	_map.material = _mat
	add_child(_map)
	canvas = Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	canvas.draw.connect(_draw)
	add_child(canvas)
	_bat = BatchScript.new(canvas)
	main.play.said.connect(_heard)


func _exit_tree() -> void:
	if is_open:
		Engine.time_scale = 1.0
		get_viewport().disable_3d = false


# ------------------------------------------------------------------ open and close
## false (and a toast says why) when there is nobody to plan with
func open() -> bool:
	if is_open:
		return true
	var hud = main.hud
	if main.flight.phase != "ground" or not main.captain.visible or run.people().is_empty():
		hud.toast("No squad out here to plan with.")
		return false
	hud.release_all()
	if hud.squad != null and hud.squad.cmd:
		hud.squad.set_cmd(false)
	is_open = true
	visible = true
	_plain()
	_touch = {}
	_pinch = {}
	_btn = ""
	preview = null
	_line = ""
	_hud_was = hud.visible
	hud.visible = false
	get_viewport().disable_3d = true
	run.hold_still = false
	run._look()
	run.hold_still = true
	if run.ways.keys().any(func(n): return run.from(n, run.phases).distance_to(run.you()) > 120.0):
		run.wipe()                                # drawn for another place; else what he drew before is still there
	run.gather()
	shown = {}
	cur = clampi(cur, 0, run.phases - 1)
	_place(true)
	_solids_at = Vector2.INF
	fit()
	_find_solids(true)
	for i in 8:
		_see(i)
	Engine.time_scale = SLOW
	_show_views()
	tell("Red is what they see. Draw your way round it" if not run.foes().is_empty() else "Drag from someone to draw their way", 5.0)
	return true


## nothing picked, no ring, no line under the finger
func _plain() -> void:
	sel = {}
	ring = {}
	drag = {}


## everyone where this phase finds them (they slide there, or stand there at once)
func _place(now := false) -> void:
	for n in run.people():
		var p := run.from(n, cur)
		shown[n] = p if now or not shown.has(n) else (shown[n] as Vector2).lerp(p, 0.25)


## back to the live view: to Command while he is still planning, to the ground once the plan runs
func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	preview = null
	run.hold_still = false
	Engine.time_scale = 1.0
	get_viewport().disable_3d = false
	main.hud.visible = _hud_was
	if not run.running and main.hud.squad != null and main.hud.squad.shown() and not _dead():
		main.hud.squad.set_cmd(true)


func _dead() -> bool:
	return main.play.get("body") != null and main.play.body.dead


# ------------------------------------------------------------------ sizes and places
func vsize() -> Vector2:
	return canvas.get_viewport_rect().size


func upright() -> bool:
	return vsize().y >= vsize().x


## the part of the screen the buttons leave free
func _free() -> Rect2:
	var vs := vsize()
	var pt := V3Style.unit
	var top := _top() + pt * 52
	var low := pt * (150 if upright() else 84)
	return Rect2(pt * 14, top, vs.x - pt * 28, vs.y - top - low)


func _top() -> float:
	return main.hud.safe_top + V3Style.pt(4)


func w2s(w: Vector2) -> Vector2:
	var d := w - centre
	return _free().get_center() + Vector2(d.dot(ValleyMap.EAST), -d.dot(ValleyMap.NORTH)) * ppm


func s2w(s: Vector2) -> Vector2:
	var q := (s - _free().get_center()) / ppm
	return centre + ValleyMap.EAST * q.x - ValleyMap.NORTH * q.y


## everybody on the map: the squad, him, the raiders they know of and every way drawn
func fit(glide := false) -> void:
	var pts := [run.you()]
	for n in run.people():
		pts.append(run.from(n, 0))
	for n in run.ways:
		for l in run.ways[n]:
			if l != null:
				pts.append_array(l["pts"])
	var fs := run.foes()
	for id in fs:
		pts.append(run.spotted[id]["pos"])
	var lo := Vector2(INF, INF)
	var hi := -lo
	for p in pts:
		var q := Vector2((p as Vector2).dot(ValleyMap.EAST), (p as Vector2).dot(ValleyMap.NORTH))
		lo = lo.min(q)
		hi = hi.max(q)
	if fs.is_empty():
		var f: Vector2 = main.captain.facing.normalized() * 24.0      # nobody to fight: some land the way he looks
		var q2 := Vector2((run.you() + f).dot(ValleyMap.EAST), (run.you() + f).dot(ValleyMap.NORTH))
		lo = lo.min(q2)
		hi = hi.max(q2)
	var size := (hi - lo + Vector2(20, 20)).max(Vector2(58, 58) if upright() else Vector2(44, 44))      # room to go round
	var fr := _free()
	_fit_ppm = minf(fr.size.x / size.x, fr.size.y / size.y)
	var m := (lo + hi) * 0.5
	_cam_to = {"c": ValleyMap.EAST * m.x + ValleyMap.NORTH * m.y, "ppm": _fit_ppm}
	if not glide:
		centre = _cam_to["c"]
		ppm = _fit_ppm
		_cam_to = {}


## the dots of people who stand close are pushed apart till each can be read and touched
func _spread() -> void:
	dots = {"": w2s(run.you())}
	for n in shown:
		dots[n] = w2s(shown[n])
	var ks := dots.keys()
	var gap := V3Style.pt(29)
	for _k in 8:
		for i in ks.size():
			for j in range(i + 1, ks.size()):
				var d: Vector2 = dots[ks[j]] - dots[ks[i]]
				var L := d.length()
				if L >= gap:
					continue
				var way := d / L if L > 0.01 else Vector2.from_angle(j * 1.3)
				var by := (gap - L) * 0.5
				if i == 0:
					by *= 2.0                         # he stays where he is, the others make room
				else:
					dots[ks[i]] -= way * by
				dots[ks[j]] += way * by


func _layout() -> void:
	buttons = []
	var vs := vsize()
	var pt := V3Style.unit
	var top := _top()
	_add("live", Rect2(pt * 12, top, pt * 72, pt * 44), "LIVE")
	if preview != null:
		_add("edit", Rect2(vs.x - pt * 84, top, pt * 72, pt * 44), "EDIT")
	else:
		var ux := vs.x - pt * 12
		if run.can_undo():
			_add("undo", Rect2(ux - pt * 72, top, pt * 72, pt * 44), "UNDO")
			ux -= pt * 78
		if not run.ways.is_empty() or run.phases > 1:
			_add("over", Rect2(ux - pt * 104, top, pt * 104, pt * 44), "START OVER")
	var bot: float = vs.y - main.hud.safe_bottom
	var big := pt * 37
	var gc := Vector2(vs.x - pt * 12 - big, bot - big)
	_add("big", Rect2(gc - Vector2(big, big), Vector2(big, big) * 2.0), _big_label(), true)
	var y: float = gc.y
	var x := pt * 12
	var used := run.used()
	# faces: ALL and one each, in what the big button leaves of the width (sideways: right of the phases)
	var up := run.people()
	var n := up.size() + 1
	var right := gc.x - big - pt * 8
	var left := x if upright() else right - n * pt * 51
	var d := clampf((right - left - pt * 5 * (n - 1)) / n, pt * 34, pt * 46)
	var fx := left
	_add("face:*", Rect2(fx, y - d * 0.5, d, d), "ALL", true)
	for q in up:
		fx += d + pt * 5
		_add("face:" + q, Rect2(fx, y - d * 0.5, d, d), String(q).substr(0, 1), true)
	# the phases, then PREVIEW (or, on an empty sheet, the ready plans)
	var py := gc.y - big - pt * 54 if upright() else y - pt * 22
	var k_now := preview.phase if preview != null else cur
	for k in run.phases:
		if preview != null and k >= used:
			break
		var w := pt * 76 if k == k_now else pt * 44
		_add("phase:%d" % k, Rect2(x, py, w, pt * 44), "PHASE %d" % (k + 1) if k == k_now else str(k + 1))
		x += w
		if k == k_now and preview == null and (run.phases > 1 or run.drawn(k)):
			_add("drop:%d" % k, Rect2(x, py, pt * 32, pt * 44), "")
			x += pt * 32
		x += pt * 5
	if preview == null and run.phases < V3PlanRun.PHASES and used > 0:
		_add("add", Rect2(x, py, pt * 44, pt * 44), "+")
	var end := vs.x - pt * 12 if upright() else left - pt * 12
	if used > 0:
		_add("play", Rect2(end - pt * 92, py, pt * 92, pt * 44), "AGAIN" if preview != null else "PREVIEW")
	elif run.phases == 1:
		var ids := run.ideas()
		ids.reverse()
		for i in ids:
			var w := V3Style.caps_width(i["label"], SMALL, 650) + pt * 44
			_add("idea:" + String(i["id"]), Rect2(end - w, py, w, pt * 44), i["label"])
			buttons[-1]["who"] = i["who"]
			end -= w + pt * 7
	if not ring.is_empty():
		var c := _ring_c()
		var k := 0
		for a in V3PlanRun.ACTS:
			var rc := c + Vector2(0, -pt * 74).rotated(k * PI * 0.5)
			_add("act:" + a, Rect2(rc - Vector2(pt, pt) * 31, Vector2(pt, pt) * 62), ACT_NAME[a], true)
			k += 1
		_add("act:delete", Rect2(c - Vector2(pt, pt) * 31, Vector2(pt, pt) * 62), "DELETE", true)


## the ring stays whole on the screen, whatever its way ends next to
func _ring_c() -> Vector2:
	var pt := V3Style.unit
	var s := w2s(ring["at"])
	var fr := _free()
	return Vector2(clampf(s.x, pt * 112, vsize().x - pt * 112), clampf(s.y, fr.position.y + pt * 96, maxf(fr.position.y + pt * 97, fr.end.y - pt * 90)))


func _add(id: String, r: Rect2, label: String, is_round := false) -> void:
	buttons.append({"id": id, "r": r, "label": label, "round": is_round})


func _big_label() -> String:
	return "PHASE %d" % preview.next_phase() if preview != null and preview.next_phase() > 0 else "EXECUTE"


# ------------------------------------------------------------------ fingers
func _input(e: InputEvent) -> void:
	if not is_open:
		return
	if e is InputEventScreenTouch:
		_seen_touch = true
		if e.pressed:
			_down(e.index, e.position)
		elif e.canceled:
			_cancel(e.index)
		else:
			_up(e.index, e.position)
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag:
		_seen_touch = true
		_move(e.index, e.position)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton or e is InputEventMouseMotion:
		get_viewport().set_input_as_handled()
		if e.device == InputEvent.DEVICE_ID_EMULATION or _seen_touch:
			return                            # a touch copied to the mouse
		if e is InputEventMouseMotion:
			if _touch.has(MOUSE_ID):
				_move(MOUSE_ID, e.position)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_down(MOUSE_ID, e.position)
			else:
				_up(MOUSE_ID, e.position)
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom(1.12 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12, e.position)


## a finger whose end never reached the game (iPhone took it for its own gesture) must not turn the next into a pinch
func _drop_lost() -> void:
	if _touch.is_empty() or not OS.has_feature("web"):
		return
	var ids = JavaScriptBridge.eval("JSON.stringify(window.hcFingers&&window.hcFingers.t>0?Object.keys(window.hcFingers.ids):null)", true)
	var live = JSON.parse_string(ids) if typeof(ids) == TYPE_STRING else null
	if typeof(live) != TYPE_ARRAY:
		return
	for i in _touch.keys():
		if i != MOUSE_ID and not (str(i) in live):
			_cancel(i)


func _down(i: int, p: Vector2) -> void:
	_drop_lost()
	_touch[i] = p
	_cam_to = {}
	if _touch.size() == 2:
		# two fingers: move and zoom the map, never a line
		drag = {}
		_btn = ""
		var k: Array = _touch.keys()
		_pinch = {"a": k[0], "b": k[1], "d": maxf((_touch[k[0]] as Vector2).distance_to(_touch[k[1]]), 1.0), "ppm": ppm, "w": s2w((_touch[k[0]] + _touch[k[1]]) * 0.5)}
		return
	if _touch.size() > 2:
		return
	var b := button_at(p)
	if b != "":
		_btn = b
		_btn_finger = i
		return
	if not ring.is_empty():
		shut_ring()                               # a touch beside the ring takes the way as it is (COVER)
	drag = {"s": p, "p": p, "f": i, "mode": "", "who": "", "way": "", "g": 0, "line": [], "cam": centre}
	if preview == null:
		drag["who"] = _crew_at(p)
		if drag["who"] == "" and sel.is_empty():
			_grab_way(p)


## nobody picked: what is it he touches?
func _about(p: Vector2) -> String:
	if p.distance_to(w2s(run.you())) < V3Style.pt(24):
		return "That's you."
	var at := {}
	for id in run.foes():
		at[id] = w2s(run.spotted[id]["pos"])
	var id := _nearest(p, at, 24.0)
	if id != "":
		var f: Dictionary = run.spotted[id]
		return f["name"] + (" walks the dotted round" if not f["round"].is_empty() else (" was last seen here" if not f["seen"] else " stays round here"))
	var w := s2w(p)
	for b in _solids:
		if V3PlanSight.gap(b, w) < V3Style.pt(6) / ppm:
			return "Tall: hides anyone behind it" if b["h"] >= V3PlanSight.TALL else ("Low: hides you only when crouched" if b["h"] >= V3PlanSight.HIDES else "Too low to hide behind")
	if run.sight.bushes.any(func(b): return w.distance_to(b) < 1.5):
		return "Bushes hide you while crouched"
	var fs := _lookers()
	if run.sight.seen(fs, w, true):
		return "Bright red: they see you even crouched"
	if run.sight.seen(fs, w, false):
		return "Pale red: they see you only upright"
	return "Drag from someone to draw their way"


func _move(i: int, p: Vector2) -> void:
	if not _touch.has(i):
		return
	_touch[i] = p
	if not _pinch.is_empty():
		if _touch.has(_pinch["a"]) and _touch.has(_pinch["b"]):
			var a: Vector2 = _touch[_pinch["a"]]
			var b: Vector2 = _touch[_pinch["b"]]
			ppm = clampf(float(_pinch["ppm"]) * a.distance_to(b) / float(_pinch["d"]), _fit_ppm * 0.6, _fit_ppm * 3.5)
			centre += (_pinch["w"] as Vector2) - s2w((a + b) * 0.5)
		return
	if drag.is_empty() or drag["f"] != i:
		return
	drag["p"] = p
	if drag["mode"] == "":
		if p.distance_to(drag["s"]) < V3Style.pt(TAP):
			return
		var who: String = drag["who"]
		if drag["way"] != "":
			drag["mode"] = "bend"
			run.remember()
			var pts: Array = (run.leg_of(drag["way"], cur)["pts"] as Array).duplicate()
			if pts.size() < 2:
				pts.append(pts[0])                    # a job where they stand: pulled out, it becomes a way
			drag["was"] = pts
			drag["g"] = clampi(drag["g"], 1, pts.size() - 1)
		elif preview == null and (who != "" or not sel.is_empty()):
			drag["mode"] = "way"
			if who != "" and not sel.has(who):
				sel = {who: true}
			drag["line"] = [s2w(drag["s"])]
			drag["red"] = [false]
		else:
			drag["mode"] = "pan"
	if drag["mode"] == "bend":
		var by := s2w(p) - s2w(drag["s"])
		var was: Array = drag["was"]
		if drag["g"] == was.size() - 1:                # the end goes behind cover it comes near to
			var b = run.sight.cover_at(was[-1] + by, run.TUCK)
			if b != null:
				by = run.sight.behind(b) - was[-1]
		run.bend(drag["way"], cur, was, drag["g"], by)
		return
	if drag["mode"] == "pan":
		var q: Vector2 = (p - (drag["s"] as Vector2)) / ppm
		centre = (drag["cam"] as Vector2) - ValleyMap.EAST * q.x + ValleyMap.NORTH * q.y
		return
	var w := s2w(p)
	if w.distance_to(drag["line"][-1]) > 0.6:
		(drag["line"] as Array).append(w)
		(drag["red"] as Array).append(run.sight.seen(_lookers(), w, true))


func _up(i: int, p: Vector2) -> void:
	if not _touch.has(i):
		return
	_touch.erase(i)
	if not _pinch.is_empty():
		if _touch.is_empty():
			_pinch = {}
		return
	if _btn != "" and _btn_finger == i:
		var b := _btn
		_btn = ""
		if button_at(p) == b:
			press(b)
		return
	if drag.is_empty() or drag["f"] != i:
		return
	var d := drag
	drag = {}
	match String(d["mode"]):
		"":
			_tap(d)
		"way":
			var line: Array = d["line"]
			if s2w(p).distance_to(line[-1]) > 0.3:
				line.append(s2w(p))
			if line.size() > 1:
				_drawn_once = true
				_ordered(run.order(sel.keys(), cur, line.slice(1), "cover", "", true, true), line[-1])


## taken away by the phone: nothing was meant by it
func _cancel(i: int) -> void:
	_touch.erase(i)
	if not drag.is_empty() and drag["f"] == i:
		drag = {}
	if _btn_finger == i:
		_btn = ""
	if _touch.is_empty():
		_pinch = {}


func _zoom(k: float, at: Vector2) -> void:
	var w := s2w(at)
	ppm = clampf(ppm * k, _fit_ppm * 0.6, _fit_ppm * 3.5)
	centre += w - s2w(at)


func button_at(p: Vector2) -> String:
	for k in range(buttons.size() - 1, -1, -1):         # the ring lies over everything
		var b: Dictionary = buttons[k]
		var r: Rect2 = b["r"]
		if b["round"] and p.distance_to(r.get_center()) <= r.size.x * 0.5 + V3Style.pt(3) or not b["round"] and r.has_point(p):
			return b["id"]
	return ""


func _nearest(p: Vector2, at: Dictionary, reach: float) -> String:           # at: name -> screen point
	var best := ""
	var bd := V3Style.pt(reach)
	for k in at:
		var d := p.distance_to(at[k])
		if d < bd:
			bd = d
			best = k
	return best


func _crew_at(p: Vector2) -> String:
	return _nearest(p, dots, 24.0)


## the round mark at the end of someone's way in this phase
func mark_at(n: String) -> Vector2:
	var leg = run.leg_of(n, cur)
	if (leg["pts"] as Array).size() < 2:
		return dots.get(n, w2s(run.from(n, cur))) + Vector2(18, -18) * V3Style.unit
	return w2s(leg["pts"][-1])


## the mark or the line under his finger goes with it
func _grab_way(p: Vector2) -> void:
	var marks := {}
	for n in run.ways:
		if run.leg_of(n, cur) != null:
			marks[n] = mark_at(n)
	var hit := _nearest(p, marks, 24.0)
	if hit != "":
		drag["way"] = hit
		drag["g"] = 9999
		return
	var bd := V3Style.pt(16)
	for n in marks:
		var pts: Array = run.leg_of(n, cur)["pts"]
		for k in range(1, pts.size()):
			var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, w2s(pts[k - 1]), w2s(pts[k])))
			if d < bd:
				bd = d
				drag["way"] = n
				drag["g"] = k


func _ordered(made: Array, at: Vector2) -> void:
	if not made.is_empty():
		ring = {"at": at, "legs": made}
		if made.any(func(l): return l.get("stuck", false)):
			tell("No way through there. They stop in front of it", 3.5)


func shut_ring() -> void:
	if ring.is_empty():
		return
	ring = {}
	sel = {}                                      # an order clears the pick (Grigor 12-22)
	_told += 1
	if _told == 1:
		tell("Tap the round mark to change or delete it", 4.0)
	elif _told == 2 and run.phases == 1:
		tell("Tap + when they should wait for your signal", 4.0)


func _tap(d: Dictionary) -> void:
	if preview != null:
		return
	var p: Vector2 = d["s"]
	var who: String = d["who"]
	if d["way"] != "":
		ring = {"at": run.from(d["way"], cur + 1), "legs": [run.leg_of(d["way"], cur)], "old": d["way"]}
		return
	if not sel.is_empty() and who == "":
		var at := {}
		for id in run.foes():
			at[id] = w2s(run.spotted[id]["pos"])
		var foe := _nearest(p, at, 24.0)
		if foe != "":
			run.attack(sel.keys(), cur, foe)
			tell("On %s." % run.spotted[foe]["name"], 1.6)
			sel = {}
			return
	if who != "":
		if sel.has(who):
			_ordered(run.order(sel.keys(), cur, []), shown[who])
		else:
			sel[who] = true
			tell("Drag their way, or tap again for a job right here", 3.2)
		return
	if not sel.is_empty():
		var w := s2w(p)
		var mid := Vector2.ZERO
		for n in sel:
			mid += run.from(n, cur) / sel.size()
		var line := []
		for k in 8:
			line.append(mid.lerp(w, (k + 1) / 8.0))
		_ordered(run.order(sel.keys(), cur, line), w)
		return
	tell(_about(p), 3.0)


func press(id: String) -> void:
	var arg := id.get_slice(":", 1)
	var kind := id.get_slice(":", 0)
	if kind == "act":
		var old: String = ring.get("old", "")
		if arg == "delete":
			if old != "":
				run.erase(old, cur)
			else:
				run.undo()                            # just drawn: as if it never was
			_plain()
			return
		if old != "":
			run.remember()
			ring["legs"] = [run.leg_of(old, cur)]
		run.set_act(ring["legs"], arg)
		shut_ring()
		return
	if not ring.is_empty() and kind != "undo":
		shut_ring()
	match kind:
		"live":
			close()
		"undo":
			_plain()
			run.undo()
			cur = mini(cur, run.phases - 1)
		"over":
			_plain()
			run.start_over()
			cur = 0
			fit(true)
			tell("Clean sheet. UNDO brings it back")
		"drop":
			run.drop_phase(int(arg))
			cur = mini(int(arg), run.phases - 1)
			sel = {}
			tell("Phase %d removed" % (int(arg) + 1), 2.0)
		"edit":
			cur = mini(preview.phase, run.phases - 1)
			_edit()
		"face":
			_face(arg)
		"idea":
			for i in run.ideas():
				if i["id"] == arg:
					_plain()
					run.pitch(arg)
					cur = 0
					fit(true)
					tell("%s: %s" % [i["who"], i["line"]], 3.5)
		"phase":
			if preview != null:
				_edit()
			cur = int(arg)
			sel = {}
		"add":
			if run.add_phase():
				cur = run.phases - 1
				sel = {}
				tell("Phase %d starts on your signal" % run.phases, 3.2)
			else:
				tell("Draw something for this phase first")
		"play":
			_plain()
			preview = V3PlanPreview.new(run)
			_told_caught = false
			fit(true)
			tell("This is how they think it goes")
		"big":
			_big()


func _edit() -> void:
	preview = null
	_plain()


func _face(who: String) -> void:
	if preview != null:
		return
	if who != "*":
		if sel.has(who):
			sel.erase(who)
		else:
			sel[who] = true
		if who == V3PlanRun.MEDIC and sel.has(who):
			tell("%s stays back unless you draw a way" % who, 3.2)
			return
	else:
		var all := FIGHTERS.filter(func(n): return n in run.people())
		var had := all.all(func(n): return sel.has(n))
		sel = {}
		if not had:
			for n in all:
				sel[n] = true
	if not sel.is_empty():
		tell("Drag the way they go together" if sel.size() > 1 else "Drag where %s goes" % sel.keys()[0])


func _big() -> void:
	if preview != null and preview.next_phase() > 0:
		preview.next()
		_pings.append({"pos": run.you(), "t": 0.0})
		tell("Phase %d" % (preview.phase + 1), 1.4)
	elif run.execute():
		close()
	else:
		tell("Draw a way for someone first")


# ------------------------------------------------------------------ words: one line at a time
func tell(t: String, life := 2.6) -> void:
	_line = t
	_line_t = life
	_line_age = 0.0


## what the squad says (and the raiders they can see) goes on the line, never two at once
func _heard(_who, nm: String, t: String) -> void:
	if not is_open or preview != null or _line_t > 0.0 and _line_age < 1.4:
		return
	if run.crew().members().has(nm) or run.spotted.values().any(func(s): return s["name"] == nm and s["seen"]):
		tell("%s: %s" % [nm, t], 2.4)


func _on_changed() -> void:
	for n in sel.keys():
		if not (n in run.people()):
			sel.erase(n)


# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	if not is_open:
		return
	delta /= maxf(Engine.time_scale, 0.01)          # the map keeps real time
	_t += delta
	_line_t -= delta
	_line_age += delta
	if _dead() or main.flight.phase != "ground":
		close()
		return
	for q in _pings:
		q["t"] += delta
	_pings = _pings.filter(func(q): return q["t"] < 0.9)
	Engine.time_scale = SLOW
	if preview != null:
		var was := preview.ended
		preview.step(minf(delta, 0.1) * PLAY_SPEED)
		for n in preview.crew:
			shown[n] = preview.crew[n]["pos"]
		if not preview.caught.is_empty() and not _told_caught:
			_told_caught = true
			tell("%s spots %s" % [preview.foes[preview.caught["id"]]["name"], preview.caught["who"]], 3.0)
		if preview.ended and not was:
			tell("That's their best guess. A real fight can surprise" if preview.over >= 0 else "They wouldn't make it like this", 4.2)
	else:
		_gather_t -= delta
		if _gather_t <= 0.0 and drag.is_empty() and ring.is_empty():
			_gather_t = 0.5
			run.gather()
		for n in shown.keys():
			if not (n in run.people()):
				shown.erase(n)
		_place()
	_eye_t -= delta
	if _eye_t <= 0.0:
		_eye_t = 0.05                               # one pair of eyes at a time, each about three times a second
		_eye_n = (_eye_n + 1) % maxi(run.eyes(shown).size(), 1)
		_see(_eye_n)
	if centre.distance_to(_solids_at) > 30.0:
		_find_solids()
	if not _cam_to.is_empty():
		var k := minf(1.0, delta * 7.0)
		centre = centre.lerp(_cam_to["c"], k)
		ppm = lerpf(ppm, _cam_to["ppm"], k)
		if absf(ppm - float(_cam_to["ppm"])) < 0.01:
			_cam_to = {}
	walk.step(WALK_STEP)
	_show_views()
	_spread()
	_layout()
	var px := maxf(1.0, round(V3Style.pt(1.5) * V3Style.phys)) / maxf(V3Style.phys, 0.001)
	_mat.set_shader_parameter("size_px", vsize())
	_mat.set_shader_parameter("centre", s2w(vsize() * 0.5))
	_mat.set_shader_parameter("m_per_px", 1.0 / ppm)
	_mat.set_shader_parameter("px", px)
	canvas.queue_redraw()


## how far this pair of eyes sees, all the way round: rocks and walls taller than a man, and the land itself
func _see(k: int) -> void:
	var es := run.eyes(shown)
	var rows := PackedVector4Array()
	for i in 8:
		var e: Dictionary = es[i] if i < es.size() else {}
		rows.append(Vector4(e["pos"].x, e["pos"].y, e["reach"], 0.0) if not e.is_empty() else Vector4.ZERO)
	_mat.set_shader_parameter("eye", rows)
	if k >= es.size() or k >= 8:
		return
	var o: Vector2 = es[k]["pos"]
	var reach := minf(float(es[k]["reach"]), SIGHT_MAX - 1.0)
	var far := PackedFloat32Array()
	far.resize(RAYS)
	far.fill(reach)
	var y0: float = main.ground.height_at(o.x, o.y) + 1.6
	for i in RAYS:
		# the land: past a rise that hides a standing man
		var dir := Vector2.from_angle(TAU * (i + 0.5) / RAYS)
		var top := -INF
		var s := 6.0
		while s < reach:
			var p := o + dir * s
			var h: float = main.ground.height_at(p.x, p.y)
			if (h + 1.7 - y0) / s < top:
				far[i] = s - 3.0
				break
			top = maxf(top, (h - y0) / s)
			s += 7.0
	for b in run.sight.blocks:
		if b["h"] < V3PlanSight.TALL:
			continue
		var d: Vector2 = b["pos"] - o
		var L := d.length()
		var r: float = b["r"]
		if L - r > reach or L < r + 0.4:
			continue
		var half := asin(clampf(r / L, 0.0, 1.0))
		var a0 := d.angle()
		for i in range(floori((a0 - half) / TAU * RAYS), ceili((a0 + half) / TAU * RAYS) + 1):
			var u := posmod(i, RAYS)
			var hit: float = V3PlanSight.ray(o, Vector2.from_angle(TAU * (u + 0.5) / RAYS), b)
			if hit > 0.0 and hit < far[u]:
				far[u] = hit
	for i in RAYS:
		_sight.set_pixel(i, k, Color(far[i] / SIGHT_MAX, 0, 0))
	_sight_tex.update(_sight)


## the rocks, trunks, crates and walls round here
func _find_solids(again := false) -> void:
	_solids_at = centre
	run.sight.find(centre, again)
	_solids = run.sight.solids
	walk.find(centre, _solids)
	walk.step(WALK_FIRST)
	var side := V3PlanWalk.N * V3PlanWalk.CELL
	_mat.set_shader_parameter("home", Vector4(main._ship_at.x, main._ship_at.z, main.sk.plan.x, main.sk.plan.y) if main._parked else Vector4.ZERO)
	_mat.set_shader_parameter("shut_rect", Vector4(walk.origin.x, walk.origin.y, side, side))


## the raiders whose view counts now: while he draws, only till the phase the shooting starts in
func _lookers() -> Dictionary:
	if preview != null:
		return preview.foes
	return run.spotted if cur <= run.quiet_to() else {}


## their views as rows for the map's shader (only when one of them moved)
func _show_views() -> void:
	var fs := _lookers()
	var ids := fs.keys().filter(func(id): return run.sight.calm(fs[id])).slice(0, 8)
	var rows := PackedVector4Array()
	var of := ""
	for i in 8:
		if i >= ids.size():
			rows.append(Vector4.ZERO)
			continue
		var f: Dictionary = fs[ids[i]]
		rows.append(Vector4(f["pos"].x, f["pos"].y, (f["face"] as Vector2).angle(), 1.0))
		of += "%s %.0f %.0f %.2f|" % [ids[i], f["pos"].x * 2.0, f["pos"].y * 2.0, rows[i].z]
	_mat.set_shader_parameter("foe", rows)
	if of == _views_of:
		return
	_views_of = of
	_mat.set_shader_parameter("view_reach", Vector2(run.sight.reach(false), run.sight.reach(true)))
	_mat.set_shader_parameter("view_half", deg_to_rad(run.combat().VIEW_HALF))
	for i in ids.size():
		var f: Dictionary = fs[ids[i]]
		for low in 2:
			var fan: PackedVector3Array = run.sight.fan(ids[i], f["pos"], f["face"], low == 1)
			for k in fan.size():
				_views.set_pixel(k, i * 2 + low, Color(fan[k].x / 40.0, fan[k].y / 40.0, fan[k].z / 40.0))
	_views_tex.update(_views)


## for each point of their way in this phase: would a raider notice them there?
func _in_view(n: String, leg: Dictionary) -> Array:
	var pts: Array = leg["pts"]
	var of := "%s%d%s%s%s" % [leg["act"], pts.size(), pts[0], pts[-1], pts[pts.size() / 2]] + _views_of
	if not _red.has(n) or _red[n]["of"] != of:
		var fs := _lookers()
		_red[n] = {"of": of, "seen": pts.map(func(p): return run.sight.seen(fs, p, leg["act"] != "rush"))}
	return _red[n]["seen"]


# ------------------------------------------------------------------ drawing
func _draw() -> void:
	if not is_open:
		return
	var c = _bat
	var pt := V3Style.unit
	var all := Rect2(Vector2.ZERO, vsize()).grow(pt * 10)
	for b in run.sight.bushes:
		var s := w2s(b)
		if all.has_point(s):
			for k in 3:
				c.draw_circle(s + Vector2.from_angle(k * 2.1 + b.x) * 0.55 * ppm, 0.8 * ppm, BUSH_C)
	for b in _solids:
		var poly := PackedVector2Array()
		for q in b["pts"]:
			poly.append(w2s(q))
		# tall = solid and light, hides anybody. Low = dark with a light edge, hides who crouches. Lower still: hides nobody, but they
		# have to go round it, so it stays easy to see.
		var h: float = b["h"]
		c.draw_colored_polygon(poly, TALL_C if h >= V3PlanSight.TALL else (LOW_C if h >= V3PlanSight.HIDES else BLOCK_C))
		poly.append(poly[0])
		c.draw_polyline(poly, V3Style.a(V3Style.SMOKE, 0.9) if h >= V3PlanSight.TALL else V3Style.a(EDGE_C, 1.0 if h >= V3PlanSight.HIDES else 0.6), pt * 1.3)
	_draw_ship(c)
	_draw_round(c)
	if preview == null:
		_draw_covers(c)
	_draw_ways(c)
	if drag.get("mode", "") == "way":
		_draw_line(c, drag["line"], V3Style.AMBER, false)
		c.draw_circle(w2s(drag["line"][-1]), pt * 5, V3Style.AMBER)
		_draw_red(c, drag["line"], drag["red"])
		_draw_cover(c, drag["line"][-1])
	elif drag.get("mode", "") == "bend" and drag["g"] == drag["was"].size() - 1:
		_draw_cover(c, run.from(drag["way"], cur + 1))
	elif not _drawn_once and preview == null and run.ways.is_empty() and drag.is_empty() and sel.is_empty():
		_draw_how(c)
	c.flush()
	_draw_shots(c)
	if preview != null:
		for f in preview.foes.values():
			_draw_foe(c, f, f["supp"] > 0.7)
	else:
		for id in run.spotted:
			_draw_foe(c, run.spotted[id], run.combat().supp.has(id))
	for q in _pings:
		var k: float = q["t"] / 0.9
		c.draw_arc(w2s(q["pos"]), (8.0 + k * 70.0) * ppm, 0, TAU, 40, V3Style.a(V3Style.AMBER, (1.0 - k) * 0.9), pt * 2)
	c.flush()
	if preview != null and not preview.caught.is_empty():
		_draw_eye(c, w2s(preview.caught["pos"]))
	_draw_you(c)
	for n in run.crew().members():
		_draw_member(c, n)
	c.flush()
	_draw_ui(c)
	c.flush()


## the rover, from above (the parked Brask is in the map's picture: her real hull, in teal)
func _draw_ship(c) -> void:
	if main.rover != null and is_instance_valid(main.rover) and main.rover.visible:
		_oblong(c, main.rover.global_position, main.rover.global_basis.x, 5.2, 2.4)


func _oblong(c, at: Vector3, way: Vector3, long: float, wide: float) -> void:
	var p := Vector2(at.x, at.z)
	var f := Vector2(way.x, way.z).normalized()
	var s := Vector2(-f.y, f.x) * wide * 0.5
	f *= long * 0.5
	var poly := PackedVector2Array()
	for q in [p + f - s * 0.6, p + f + s * 0.6, p + f * 0.6 + s, p - f + s, p - f - s, p + f * 0.6 - s]:
		poly.append(w2s(q))
	c.draw_colored_polygon(poly, Color("2f5a56"))
	poly.append(poly[0])
	c.draw_polyline(poly, V3Style.TEAL, V3Style.pt(1.3))


func _draw_line(c, pts: Array, col: Color, dotted: bool, start := Vector2.INF) -> void:
	var pt := V3Style.unit
	var s := PackedVector2Array()
	for q in pts:
		s.append(w2s(q))
	if s.size() < 2:
		return
	if start != Vector2.INF:
		s[0] = start
	if not dotted:
		c.draw_polyline(s, V3Style.a(V3Style.SMOKE, 0.8 * col.a), pt * 6)
		c.draw_polyline(s, col, pt * 2.6)
		return
	var left := 0.0
	for i in range(1, s.size()):
		var a := s[i - 1]
		var L := a.distance_to(s[i])
		while left < L:
			var q := a.lerp(s[i], left / L)
			c.draw_circle(q, pt * 2.9, V3Style.a(V3Style.SMOKE, 0.8 * col.a))
			c.draw_circle(q, pt * 1.7, col)
			left += pt * 7
		left -= L


## the stretch of a way where a raider would notice them, and an eye where it begins
func _draw_red(c, pts: Array, seen: Array, start := Vector2.INF) -> void:
	var pt := V3Style.unit
	var first := seen.find(true)
	if first < 0:
		return
	for i in range(1, mini(pts.size(), seen.size())):
		if seen[i]:
			c.draw_line(start if i == 1 and start != Vector2.INF else w2s(pts[i - 1]), w2s(pts[i]), FOE, pt * 4)
	_draw_eye(c, w2s(pts[first]))


func _draw_eye(c, s: Vector2) -> void:
	var pt := V3Style.unit
	s.y -= pt * 22
	c.draw_circle(s, pt * 9.5, V3Style.SMOKE)
	c.draw_arc(s, pt * 9.5, 0, TAU, 24, FOE, pt * 1.6)
	_glyph(c, "watch", s, 11, FOE)


## no way through: they stop in front of it
func _draw_shut(c, s: Vector2) -> void:
	var pt := V3Style.unit
	c.draw_circle(s, pt * 9.5, V3Style.SMOKE)
	c.draw_arc(s, pt * 9.5, 0, TAU, 24, SHUT_C, pt * 2)
	c.draw_line(s - Vector2(5, 5) * pt, s + Vector2(5, 5) * pt, SHUT_C, pt * 2)


## the sentry walks this round
func _draw_round(c) -> void:
	var fs := _lookers()
	for id in fs:
		var f: Dictionary = fs[id]
		if not f["round"].is_empty() and run.sight.calm(f):
			var pts: Array = f["round"].map(func(q): return q["pos"])
			_draw_line(c, pts + [pts[0]], V3Style.a(FOE, 0.8), true)


## all the cover there is, faintly (Grigor 12-25: "a faint indicator of what is available for cover"): a thin bracket on
## the side the raiders can't see, a thin ring while no raiders are known. Never smaller than can be seen on a phone.
func _draw_covers(c) -> void:
	var pt := V3Style.unit
	var all := Rect2(Vector2.ZERO, vsize()).grow(pt * 10)
	for e in run.sight.covers():
		var b: Dictionary = e["b"]
		var s := w2s(b["pos"])
		if not all.has_point(s):
			continue
		var r := maxf((V3PlanSight.edge(b, e["way"]) + 0.7) * ppm, pt * 6)
		if e["way"] == Vector2.ZERO:
			if b["kind"] == "thing":
				for g in Geometry2D.offset_polygon(b["pts"], 0.7, Geometry2D.JOIN_ROUND):
					var ring := PackedVector2Array()
					for q in g:
						ring.append(w2s(q))
					ring.append(ring[0])
					c.draw_polyline(ring, V3Style.a(PALE, COVER_FAINT), pt * 1.4)
				continue
			c.draw_arc(s, r, 0, TAU, 20, V3Style.a(PALE, COVER_FAINT), pt * 1.4)
			continue
		var way := (w2s((b["pos"] as Vector2) + e["way"]) - s).angle()
		c.draw_arc(s, r, way - 1.0, way + 1.0, 10, V3Style.a(V3Style.SMOKE, COVER_FAINT), pt * 4)      # reads on the red too
		c.draw_arc(s, r, way - 0.95, way + 0.95, 10, V3Style.a(PALE, COVER_FAINT), pt * 2)


## things to crouch behind near the finger: a bracket on the side they can't see, amber = letting go here tucks in there
func _draw_cover(c, p: Vector2) -> void:
	if run.foes().is_empty():
		return
	var pick = run.sight.cover_at(p, run.TUCK)
	for b in _solids:
		if not V3PlanSight.usable(b) or V3PlanSight.gap(b, p) > 9.0:
			continue
		var s := w2s(b["pos"])
		var to: Vector2 = run.sight.behind(b)
		var way := (w2s(to) - s).angle()
		var on := is_same(b, pick)
		c.draw_arc(s, to.distance_to(b["pos"]) * ppm, way - 0.95, way + 0.95, 14, V3Style.AMBER if on else PALE, V3Style.unit * (4.0 if on else 2.6))


## this phase bright, the ones before and after it faint with their number
func _draw_ways(c) -> void:
	var pt := V3Style.unit
	var now := preview.phase if preview != null else cur
	for k in run.phases:
		for n in run.ways:
			var leg = run.leg_of(n, k)
			if leg == null or preview != null and (k < now or not preview.crew.has(n)):
				continue
			var pts: Array = leg["pts"]
			var tail: Vector2 = pts[-1]
			var here := pts.size() < 2
			if preview != null and k == now:
				var l: Array = preview.crew[n]["legs"]
				var walk: bool = not l.is_empty() and int(l[0]["k"]) == k
				pts = [preview.crew[n]["pos"]] + (l[0]["pts"] as Array).slice(int(l[0]["i"])) if walk else []
			var al := 1.0 if k == now else (0.34 if k < now else 0.26)
			var col := V3Style.a(V3Style.AMBER if k == now and sel.has(n) else PALE, al)
			_draw_line(c, pts, col, k > now, dots[n] if k == now and dots.has(n) else Vector2.INF)
			if k == now and preview == null and not _lookers().is_empty():
				_draw_red(c, pts, _in_view(n, leg), dots.get(n, Vector2.INF))
			if here and k != now:
				continue
			var e: Vector2 = mark_at(n) if k == now and preview == null else (dots.get(n, w2s(tail)) + Vector2(18, -18) * pt if here else w2s(tail))
			var r := pt * (10.0 if here else 11.5)
			c.draw_circle(e, r, V3Style.a(V3Style.SMOKE, minf(1.0, al * 2.0)))
			c.draw_arc(e, r, 0, TAU, 28, col, pt * 1.6)
			if leg.get("stuck", false) and k == now and preview == null:
				_draw_shut(c, e + (w2s(leg["raw"][-1]) - e).normalized() * pt * 24)
			if k == now:
				_glyph(c, leg["act"], e, 13, col)
			else:
				_word(c, e, str(k + 1), 11.5, col)


## the four acts as line pictures: cover = down behind a rise, pin = bursts at a wall, rush = two arrows, watch = an eye
func _glyph(c, act: String, at: Vector2, size: float, col: Color) -> void:
	var k := V3Style.pt(size) / 22.0
	var w := maxf(V3Style.pt(size / 22.0 * 2.4), 1.0)
	var o := at - Vector2(11, 11) * k
	var draw := func(pts: Array) -> void:
		var s := PackedVector2Array()
		for q in pts:
			s.append(o + (q as Vector2) * k)
		c.draw_polyline(s, col, w)
	match act:
		"cover":
			draw.call([Vector2(2, 17), Vector2(4, 12.5), Vector2(7.5, 10), Vector2(11, 9.2), Vector2(14.5, 10), Vector2(18, 12.5), Vector2(20, 17), Vector2(2, 17)])
			draw.call([Vector2(11, 9), Vector2(11, 3)])
		"pin":
			for q in [[Vector2(1, 6), Vector2(7, 6)], [Vector2(1, 11), Vector2(11, 11)], [Vector2(1, 16), Vector2(7, 16)], [Vector2(15.5, 5), Vector2(15.5, 17)], [Vector2(20, 8), Vector2(20, 14)]]:
				draw.call(q)
		"rush":
			draw.call([Vector2(4, 4), Vector2(11, 11), Vector2(4, 18)])
			draw.call([Vector2(11, 4), Vector2(18, 11), Vector2(11, 18)])
		"delete":
			for q in [[Vector2(4, 6), Vector2(18, 6)], [Vector2(9, 6), Vector2(9, 3), Vector2(13, 3), Vector2(13, 6)], [Vector2(6, 6), Vector2(7, 19), Vector2(15, 19), Vector2(16, 6)]]:
				draw.call(q)
		"watch":
			draw.call([Vector2(1, 11), Vector2(5, 6.8), Vector2(11, 5), Vector2(17, 6.8), Vector2(21, 11), Vector2(17, 15.2), Vector2(11, 17), Vector2(5, 15.2), Vector2(1, 11)])
			c.draw_circle(at, 2.8 * k, col)


## how it works, shown once: a finger draws a line from the nearest member
func _draw_how(c) -> void:
	var up := run.people()
	if up.is_empty():
		return
	var pt := V3Style.unit
	var a: Vector2 = dots.get(up[0], Vector2.ZERO)
	var side := 1.0 if a.x < vsize().x * 0.5 else -1.0
	var q := clampf(fmod(_t, 3.2) / 2.2, 0.0, 1.0)
	if fmod(_t, 3.2) > 2.7:
		return
	var s := PackedVector2Array()
	for i in int(q * 24.0) + 1:
		var u := i / 24.0
		s.append(a.bezier_interpolate(a + Vector2(-side * 60, -20) * pt, a + Vector2(-side * 70, -120) * pt, a + Vector2(side * 10, -170) * pt, u))
	c.draw_polyline(s, V3Style.a(V3Style.AMBER, 0.8), pt * 2.6)
	c.draw_circle(s[-1], pt * 17, Color(0.93, 0.91, 0.89, 0.22))
	c.draw_arc(s[-1], pt * 17, 0, TAU, 32, Color(0.93, 0.91, 0.89, 0.75), pt * 1.5)


## rounds on their way: the preview's, or the real ones if a fight is on while he plans
func _draw_shots(c) -> void:
	if preview != null:
		for s in preview.shots:
			var q := minf(float(s["t"]) / 0.18, 1.0)
			var a := w2s(s["a"])
			var b := w2s(s["b"])
			if q < 1.0:
				c.draw_line(a.lerp(b, maxf(0.0, q - 0.45)), a.lerp(b, q), FOE if s["hostile"] else Color("ffe2a6"), V3Style.pt(2.2))
			elif s["hit"]:
				var o := (float(s["t"]) - 0.18) / 0.22
				c.draw_arc(b, V3Style.pt(3.0 + 14.0 * o), 0, TAU, 24, Color(1.0, 0.886, 0.65, 1.0 - o), V3Style.pt(2))
		return
	var cb = run.combat()
	for s in cb.shots:
		var a := Vector2(s["a"].x, s["a"].z)
		var b := Vector2(s["b"].x, s["b"].z)
		if s["hostile"] and not run.spotted.values().any(func(f): return f["seen"] and (f["pos"] as Vector2).distance_to(a) < 2.0):
			continue                                  # nobody sees who fired: no line that gives them away
		c.draw_line(w2s(a.lerp(b, 0.12)), w2s(b), V3Style.a(FOE if s["hostile"] else Color("ffe2a6"), 0.85), V3Style.pt(1.8))


## raiders are triangles, on this map as on the wrist map (design system: colour = whose, shape = what)
func _mark(at: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([at + Vector2(0, -r * 1.05), at + Vector2(r, r * 0.75), at + Vector2(-r, r * 0.75)])


func _draw_foe(c, f: Dictionary, down: bool) -> void:
	var pt := V3Style.unit
	var s := w2s(f["pos"])
	var ring_of := func(r: float, col: Color, dash: bool) -> void:
		var d := _mark(s, r)
		for i in 3:
			var a := d[i]
			var b := d[(i + 1) % 3]
			if dash:
				c.draw_line(a.lerp(b, 0.08), a.lerp(b, 0.38), col, pt * 1.6)
				c.draw_line(a.lerp(b, 0.62), a.lerp(b, 0.92), col, pt * 1.6)
			else:
				c.draw_line(a, b, col, pt * 1.8)
	if not (f["state"] in ["calm", "warn", "alert"]):
		ring_of.call(pt * 7, V3Style.DIM_TEXT, false)          # given up
		return
	if not f.get("seen", true):
		ring_of.call(pt * 9.5, V3Style.a(FOE, 0.75), true)
		return
	var fc: Vector2 = f["face"]
	if fc.length() > 0.1 and f["state"] == "alert":
		var way := (w2s(f["pos"] + fc) - s).normalized()
		c.draw_colored_polygon(PackedVector2Array([s, s + way.rotated(-0.45) * pt * 22, s + way * pt * 24, s + way.rotated(0.45) * pt * 22]), V3Style.a(FOE, 0.22))
	if float(f.get("eye", 0.0)) > 0.02 and f["state"] != "alert":
		c.draw_arc(s, pt * 15, -PI * 0.5, -PI * 0.5 + TAU * float(f["eye"]), 24, V3Style.AMBER, pt * 3)      # getting sure of somebody
	c.draw_colored_polygon(_mark(s, pt * 12), V3Style.SMOKE)
	if down:                                                   # heads down
		ring_of.call(pt * 9, FOE, false)
		c.draw_polyline(PackedVector2Array([s + Vector2(-3.6, -1.6) * pt, s + Vector2(0, 2) * pt, s + Vector2(3.6, -1.6) * pt]), V3Style.TEXT, pt * 1.8)
	else:
		c.draw_colored_polygon(_mark(s, pt * 9.6), FOE)


func _draw_you(c) -> void:
	var pt := V3Style.unit
	var s := w2s(run.you())
	var f: Vector2 = main.captain.facing
	var way := Vector2(f.dot(ValleyMap.EAST), -f.dot(ValleyMap.NORTH)).normalized() if f.length() > 0.01 else Vector2(0, -1)
	var side := Vector2(-way.y, way.x)
	var pts := PackedVector2Array([s + way * pt * 11, s - way * pt * 8 + side * pt * 8, s - way * pt * 4, s - way * pt * 8 - side * pt * 8])
	c.draw_colored_polygon(PackedVector2Array([pts[0], pts[1], pts[2]]), V3Style.AMBER)
	c.draw_colored_polygon(PackedVector2Array([pts[0], pts[2], pts[3]]), V3Style.AMBER)
	pts.append(pts[0])
	c.draw_polyline(pts, V3Style.SMOKE, pt * 1.4)


func _hp(n: String) -> float:
	if preview != null and preview.crew.has(n):
		return float(preview.crew[n]["hp"]) if preview.up(n) else 0.0
	var cb = run.combat()
	return 0.0 if cb.crew_down.has(n) else clampf(1.0 - float(cb.crew_hits.get(n, 0)) / float(cb.CREW_HP), 0.05, 1.0)


func _rim(c, at: Vector2, r: float, hp: float) -> void:
	var pt := V3Style.unit
	c.draw_arc(at, r, 0, TAU, 36, Color("454c53"), pt * 2.6)
	var col := FOE if hp <= 0.0 else (V3Style.AMBER if hp < 0.7 else PALE)
	c.draw_arc(at, r, -PI * 0.5, -PI * 0.5 + TAU * (hp if hp > 0.0 else 1.0), 36, col, pt * 2.6)


func _draw_member(c, n: String) -> void:
	var nd: Node3D = run.crew().node_of(n)
	if nd == null or not nd.visible:
		return
	var up: bool = n in run.people()
	if preview != null and up:
		up = preview.up(n)
	elif not up and not run.combat().crew_down.has(n):
		return                                        # riding in the rover
	var pt := V3Style.unit
	var s: Vector2 = dots.get(n, w2s(run.at(n)))
	var lit := sel.has(n)
	var cs = run.crew().members()[n].get("cs")
	var face: Vector2 = preview.crew[n]["face"] if preview != null and preview.crew.has(n) else (cs.facing if cs != null else Vector2.ZERO)
	if up and face.length() > 0.1:
		var way := Vector2(face.dot(ValleyMap.EAST), -face.dot(ValleyMap.NORTH)).normalized()
		c.draw_colored_polygon(PackedVector2Array([s + way * pt * 19, s + way.rotated(0.42) * pt * 12, s + way.rotated(-0.42) * pt * 12]), V3Style.AMBER if lit else PALE)
	var r := pt * (10.0 if preview != null and preview.crew.has(n) and preview.crew[n]["low"] else 13.0)      # crouched
	c.draw_circle(s, r, V3Style.AMBER if lit else V3Style.SMOKE)
	_rim(c, s, r, _hp(n))
	_word(c, s, n.substr(0, 1), 12.5, V3Style.SMOKE if lit else (V3Style.TEXT if up else FOE))


func _word(c, at: Vector2, t: String, size: float, col: Color) -> void:
	var w := V3Style.text_size(t, size, 700).x
	V3Style.text(c, at + Vector2(-w * 0.5, V3Style.pt(size * 0.35)), t, size, col, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)


## he is being shot at himself while he looks at the map
func in_danger() -> bool:
	var cb = run.combat()
	return cb != null and cb._clock - float(cb.crew_shot_t.get("_cap", -99.0)) < 4.0


func _draw_ui(c) -> void:
	var vs := vsize()
	var pt := V3Style.unit
	# a dark foot under the buttons, so the land never fights with them
	for i in 16:
		var h := pt * (176.0 if upright() else 104.0) * (1.0 - i / 24.0)
		c.draw_rect(Rect2(0, vs.y - h, vs.x, h), Color(0.05, 0.057, 0.066, 0.13))
	var word := ""                                # only the preview needs a title
	var col := PALE
	if preview != null:
		word = preview.verdict() if preview.ended else "PREVIEW · PHASE %d" % (preview.phase + 1)
	var tw := V3Style.caps_width(word, SMALL, 700) + pt * 28
	var tr := Rect2(vs.x * 0.5 - tw * 0.5, _top() + pt * 8, tw, pt * 28)
	if word != "":
		V3Style.panel(c, tr, V3Style.a(V3Style.SMOKE, 0.92), V3Style.a(col, 0.95), 14)
		V3Style.caps(c, Vector2(tr.position.x, tr.get_center().y + pt * 3.2), word, SMALL, col, HORIZONTAL_ALIGNMENT_CENTER, tw, 700)
	if _line_t > 0.0 and ring.is_empty():
		var lw := minf(V3Style.text_size(_line, 13, 500).x + pt * 26, vs.x - pt * 24)
		var lr := Rect2(vs.x * 0.5 - lw * 0.5, _top() + pt * 52, lw, pt * 34)
		V3Style.panel(c, lr, V3Style.a(V3Style.SMOKE, 0.92), V3Style.a(V3Style.GLASS, 0.95), 7)
		V3Style.text(c, Vector2(lr.position.x + pt * 8, lr.get_center().y + pt * 4.6), _line, 13, V3Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER, lw - pt * 16, 500)
	var over_ring := false
	for b in buttons:
		if String(b["id"]).begins_with("act:") and not over_ring:
			over_ring = true
			c.flush()                                 # the ring covers whatever it opens over
		_draw_button(c, b)


func _draw_button(c, b: Dictionary) -> void:
	var pt := V3Style.unit
	var id: String = b["id"]
	var r: Rect2 = b["r"]
	var cc := r.get_center()
	var rad := r.size.x * 0.5
	var down := _btn == id
	var kind := id.get_slice(":", 0)
	var arg := id.get_slice(":", 1)
	match kind:
		"face":
			var lit: bool = sel.has(arg) if arg != "*" else sel.size() >= FIGHTERS.size() and FIGHTERS.all(func(n): return sel.has(n))
			c.draw_circle(cc, rad, V3Style.AMBER if lit else V3Style.SMOKE)
			if arg == "*":
				c.draw_arc(cc, rad - pt, 0, TAU, 36, V3Style.AMBER if lit else V3Style.HAIRLINE, pt * 2)
				V3Style.caps(c, Vector2(r.position.x, cc.y + pt * 3), "ALL", SMALL, V3Style.SMOKE if lit else V3Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 750)
			else:
				_rim(c, cc, rad - pt * 1.3, _hp(arg))
				_word(c, cc, b["label"], 14, V3Style.SMOKE if lit else V3Style.TEXT)
		"big":
			var signal_now: bool = b["label"] != "EXECUTE"
			var quiet: bool = signal_now and not preview.phase_done()      # they are still on their way: he can, but needn't
			var off: bool = not signal_now and run.used() == 0
			var fill := V3Style.GLASS if off else (V3Style.SMOKE if quiet else (V3Style.AMBER_DOWN if down else V3Style.AMBER))
			if signal_now and not quiet:
				c.draw_circle(cc, rad + pt * (2.0 + 3.0 * absf(sin(_t * 2.6))), V3Style.a(V3Style.AMBER, 0.28))
			c.draw_circle(cc, rad - pt * 4, fill)
			c.draw_arc(cc, rad - pt, 0, TAU, 48, V3Style.a(V3Style.HAIRLINE if off else V3Style.AMBER, 0.9), pt * 1.5)
			var ink := V3Style.DIM_TEXT if off else (V3Style.AMBER if quiet else V3Style.SMOKE)
			var words := String(b["label"]).split(" ")
			for i in words.size():
				var y := cc.y + pt * (3.4 + (i - (words.size() - 1) * 0.5) * 14.0)
				V3Style.caps(c, Vector2(r.position.x, y), words[i], SMALL, ink, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 750)
		"act":
			c.draw_circle(cc, rad, V3Style.a(V3Style.GLASS if down else V3Style.SMOKE, 0.95))
			var ink := Color("ff9a94") if arg == "delete" else V3Style.TEXT
			c.draw_arc(cc, rad, 0, TAU, 40, FOE if arg == "delete" else V3Style.HAIRLINE, pt * 1.3)
			_glyph(c, arg, cc - Vector2(0, pt * 7), 21, ink)
			V3Style.caps(c, Vector2(r.position.x, cc.y + pt * 17), b["label"], SMALL, ink, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 650)
		_:
			var hot := id == "live" and in_danger()
			var ink := V3Style.TEXT
			var line := FOE if hot else V3Style.HAIRLINE
			var box := r
			if kind == "drop":                            # it sits in its phase's box
				line = Color(0, 0, 0, 0)
			elif kind == "phase" and int(arg) == (preview.phase if preview != null else cur):
				ink = V3Style.AMBER
				line = V3Style.AMBER
				if buttons.any(func(q): return q["id"] == "drop:" + arg):
					box.size.x += pt * 32
			elif kind == "play":
				line = V3Style.TEAL
			elif kind == "add":
				ink = V3Style.DIM_TEXT
			if kind != "drop":
				V3Style.panel(c, box, V3Style.a(FOE if hot else (V3Style.GLASS if down else V3Style.SMOKE), 0.94), V3Style.a(line, 0.95), 7)
			if kind == "drop":
				for q in [Vector2(4, 4), Vector2(4, -4)]:
					c.draw_line(cc - q * pt, cc + q * pt, V3Style.TEXT, pt * 1.7)
				return
			var x := r.position.x
			if kind == "idea":
				var fc := r.position + Vector2(pt * 20, r.size.y * 0.5)
				c.draw_circle(fc, pt * 12, V3Style.SMOKE)
				c.draw_arc(fc, pt * 12, 0, TAU, 30, PALE, pt * 2)
				_word(c, fc, String(b["who"]).substr(0, 1), 11.5, V3Style.TEXT)
				x += pt * 32
			elif kind == "play":
				var tri := r.position + Vector2(pt * 14, r.size.y * 0.5)
				c.draw_colored_polygon(PackedVector2Array([tri + Vector2(0, -6) * pt, tri + Vector2(9, 0) * pt, tri + Vector2(0, 6) * pt]), PALE)
				x += pt * 22
			V3Style.caps(c, Vector2(x, cc.y + pt * 3.2), b["label"], 11.0 if kind == "add" or kind == "phase" and b["label"].length() == 1 else SMALL, ink, HORIZONTAL_ALIGNMENT_CENTER, r.end.x - x - (pt * 6 if kind in ["idea", "play"] else 0.0), 650)
