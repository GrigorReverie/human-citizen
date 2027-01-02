extends CanvasLayer
## Version 3 interface (thread "Build the Version 3 interface", 12-20): the on-screen controls and HUD in the neutral
## device style (pixel/ui/v3_style.gd). Everything here is drawn by one canvas and every touch is read here FIRST
## (_input), finger by finger, so a button can never swallow the stick and a lost finger can never lock it:
## - move stick: put a thumb down anywhere that is not a button; the stick appears there, follows the thumb if it
##   runs past the edge; light drag walks, full drag runs. In flight: up = forward along the nose, sides turn.
## - right thumb: one round amber main action (FLY / LAND / DRIVE ...) with up to four smaller context actions on an
##   arc; in flight a tall CLIMB / DESCEND rocker sits above it (slide between the halves, let go = hold height).
## - hold the captain (or the parked ship, the rover) for half a second: a ring of icon buttons; tap outside closes.
## - tap the captain: a thought; tap a person: they talk. Speech shows as bubbles over heads (say()).
## - top left: the wrist device (pixel/ui/v3_device.gd): MAP, CREW, CARGO, YOU. Tap outside closes it.
## Touches AND real mouse clicks both work (some browsers hand over only one of them).

const DevScript := preload("res://pixel/ui/v3_device.gd")
const SquadScript := preload("res://pixel/ui/v3_squad.gd")
const HoldsScript := preload("res://pixel/ui/v3_holds.gd")
const BatchScript := preload("res://pixel/ui/v3_batch.gd")
const TestScript := preload("res://pixel/ui/v3_test_menu.gd")
const FootScript := preload("res://pixel/ui/v3_foot.gd")
const ScanScript := preload("res://pixel/ui/v3_scan_ui.gd")
const DialScript := preload("res://pixel/ui/v3_dial.gd")

var main: Node
var canvas: Control
var device: Control
var dial: Control                      # which way, how far (pixel/ui/v3_dial.gd): top right, a tap opens it across the top
var dial_open: bool:
	get: return dial != null and dial.open
var tester: Control                    # the testing menu behind the wrench (pixel/ui/v3_test_menu.gd)
var scans: Control                     # what to scan for, echoes and the forecast (pixel/ui/v3_scan_ui.gd)
var hidden_t := 0.0                  # PHOTO: everything hidden (PHOTO_HOLD = until a tap in the top right corner)
## Grigor NOTE 12-24 15:07Z: photo mode "should stay activated until I tap around the top right corner of the screen"
const PHOTO_HOLD := 1.0e9
const PHOTO_CORNER := 90.0            # pt from the top right corner that bring the interface back


func photo_on() -> void:
	hidden_t = PHOTO_HOLD


func photo_off() -> void:
	hidden_t = 0.0

# fingers: index -> {role, start, pos, t, moved, ...}
var _touch := {}
var _seen_touch := false
const MOUSE_ID := 50
const STICK_R_ROVER := 76.0          # points: the drive stick's reach in the rover (50 on foot and in the air)
const STICK_HELD := 98              # main._stick_id while this HUD's stick is held (>= 0 = touch drives it)

# the stick
var stick_on := false
var stick_o := Vector2.ZERO
var stick_p := Vector2.ZERO
var stick_v := Vector2.ZERO
var stick_used := false
var _stick_finger := -1
# Version 2's twin sticks in the air (12-21): the right thumb's height stick (up climbs / down sinks in HOVER, the
# throttle in FLIGHT; sideways slides her), floating where the thumb lands on the right half
var hstick_on := false
var hstick_o := Vector2.ZERO
var hstick_raw := Vector2.ZERO        # -1..1, y up (the thumb's own push, for the drawing)
var hstick_v := Vector2.ZERO          # shaped (Version 2 stick curve), y up: what the flight core gets
var _hstick_finger := -1
var hstick_used := false

# buttons laid out each frame: [{id, rect/centre, r, kind}]
var _buttons: Array = []
var _btn_down := {}                  # id -> finger index
var rocker := 0.0                    # -1 descend .. 1 climb (held)
var pedal := 0.0                     # driving: -1 reverse / brake .. 1 gas (the lever's finger position)

# the hold ring
var ring_open := false
var ring_target := ""
var ring_at := Vector2.ZERO
var ring_items: Array = []
var _ring_t := 0.0

# speech
var _pinch := {}                     # two fingers on the world: {a, b, d (last distance)}
var ring_stack: Array = []          # parent rings while a group is fanned out (BACK returns)
const MARK_ICON := 13.0               # in-reach mark icon, pt (12-26 NOTE "a bit small": was 10)
var _mark_in := {}                    # key -> when it came into reach (the short pop)
var _marks_drawn: Array = []         # [key, screen pos, r] of floating icons this frame
## CROWDED MARKS (Grigor 12-29, via the Mule round: "when there's too many buttons in the proximity ... the menu that
## pops up with all the options is right in the middle and it's scrollable"; V1 had it as pSTK). Things in reach whose
## marks land within STACK_PT of each other fold into one mark with a count; a tap opens the STACK list: a sheet in the
## middle of the screen, one clear row per thing (icon, name, state), dragged to scroll when it holds more than fits.
## Shared: anyone can open it with open_stack(title, entries) (entry: key, label, icon, tone fine|worn|bad, value, id;
## swatch: [main, detail] = two paint colours in place of the icon; locked: true = shown dim, a tap presses it but the list stays).
const STACK_PT := 30.0
const STACK_ROW := 52.0                # pt per row (the tap target is the whole row, 44 pt at least)
var stack_open := false
var stack_title := ""
var stack_rows: Array = []
var stack_scroll := 0.0
var _stack_t := 0.0
var _stack_groups := {}                # "stack:N" -> the markers folded into it this frame
var _head := ""                       # a big centre line (a death, a new day)
var _head_t := 0.0
var bubbles: Array = []              # {who: Node3D or null, at: Vector3, name, text, t, life, kind}
var _toast := ""
var _toast_t := 0.0

var _t := 0.0
var safe_top := 0.0
var safe_bottom := 0.0
var side := 0.0                 ## sideways in the installed app: room for the camera cut-out at both ends (0 in a browser)
var _bat                               # the canvas stand-in: shapes in one batch (pixel/ui/v3_batch.gd)
var foot                               # V2's on-foot controls: corner switch, Chill / Action, the bar (pixel/ui/v3_foot.gd)
var steer_hidden := false              # Chill: a drag steers him through an unseen stick (only a faint dot shows)
var holds                              # ITEMS / MODE hold buttons + the main button's hold (pixel/ui/v3_holds.gd)
var squad                              # V3 squad faces, staged orders, lock ring (pixel/ui/v3_squad.gd)
var talk: V3TalkWindow             # the conversation window (pixel/ui/v3_talk_window.gd)
var readout := ""
var readout2 := ""                 # test builds: build + place under the readout (pixel/feedback.gd), for screenshots
var _dpr := 1.0
var _dpr_t := 0.0
var _win_last := Vector2.ZERO


func setup(m: Node) -> void:
	main = m
	layer = 8
	_lit_dim = ColorRect.new()
	_lit_dim.name = "LitDim"
	_lit_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lit_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = LIT_SHADER
	_lit_dim.material = sm
	_lit_dim.visible = false
	add_child(_lit_dim)
	canvas = Control.new()
	canvas.name = "V3Canvas"
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	canvas.draw.connect(_draw_all)
	add_child(canvas)
	dial = DialScript.new()
	dial.name = "Dial"
	add_child(dial)
	dial.setup(self, m)
	device = DevScript.new()
	device.name = "Device"
	device.hud = self
	device.main = m
	add_child(device)
	device.setup()
	tester = TestScript.new()
	tester.name = "TestMenu"
	add_child(tester)
	tester.setup(self)
	scans = ScanScript.new()
	scans.name = "ScanUI"
	add_child(scans)
	scans.setup(self)


# ------------------------------------------------------------------ sizes
func _measure() -> void:
	var vs := canvas.get_viewport_rect().size
	var win := Vector2(get_viewport().get_window().size) if get_viewport().get_window() else vs
	# the browser's pixel ratio, asked now and then (a JS call every frame costs on phones)
	if OS.has_feature("web") and (_dpr_t <= 0.0 or win != _win_last):
		_dpr_t = 2.0
		_win_last = win
		_dpr = maxf(1.0, float(JavaScriptBridge.eval("window.devicePixelRatio || 1")))
	elif AppBuild.on():
		_dpr = AppBuild.dpr()
	var dpr := _dpr
	if main.get("opts") is Dictionary and main.opts.has("dpr"):
		dpr = float(main.opts["dpr"])               # tests: a phone's pixel ratio on the desktop (stills at phone size)
	var css_w := win.x / dpr                       # phone points across
	V3Style.unit = vs.x / maxf(css_w, 1.0)          # game px per point
	V3Style.phys = win.x / maxf(vs.x, 1.0)          # screen px per game px
	safe_top = V3Style.pt(8)
	safe_bottom = V3Style.pt(14)
	var e := AppBuild.edges(win) / maxf(V3Style.phys, 0.001)
	if e != Vector4.ZERO:                 # the installed app has the whole glass: clear of the camera and the home bar
		safe_top = maxf(safe_top, e.y)
		safe_bottom = maxf(safe_bottom, e.w)
		side = maxf(maxf(e.x, e.z) - V3Style.pt(8), 0.0)


func vsize() -> Vector2:
	return canvas.get_viewport_rect().size


# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	delta /= maxf(Engine.time_scale, 0.01)   # the HUD keeps real time (Command slows the world, not the screen)
	_t += delta
	_dpr_t -= delta
	_measure()
	if hidden_t > 0.0 and hidden_t < PHOTO_HOLD:
		hidden_t -= delta
	_ring_t = move_toward(_ring_t, 1.0 if ring_open else 0.0, delta * 8.0)
	if talk == null:
		talk = V3TalkWindow.new(self)
	if not convo.is_empty() and not talk.is_open():
		convo = {}                         # the window was shut from elsewhere (asks, ideas): the talk is over too
	_layout()
	if foot == null:
		foot = FootScript.new(self)
	foot.layout()
	if squad == null:
		squad = SquadScript.new(self)
	squad.layout()
	if holds == null:
		holds = HoldsScript.new(self)
	holds.layout()
	_settle()
	_holds(delta)
	_convo_tick(delta)
	_watch_fingers(delta)
	_rocker_to_main()
	_drive_to_main()
	# Grigor 12-21: "text when talking to someone disappears too fast". A line said to him stays at least as long as
	# it takes to read, and after that until he taps the screen or walks away from whoever said it (25 s at most)
	var cap: Node3D = main.get("captain") if main else null
	for b in bubbles:
		b["t"] += delta
		if b.get("hold", false) and b["t"] >= b["life"] and b["t"] < 25.0 and cap != null and typeof(b["who"]) == TYPE_OBJECT \
				and is_instance_valid(b["who"]) and (b["who"] as Node3D).global_position.distance_to(cap.global_position) < 9.0:
			b["t"] = b["life"] - 0.001
			b["held"] = float(b.get("held", 0.0)) + delta
			if float(b["held"]) > 25.0:
				b["hold"] = false
	bubbles = bubbles.filter(func(b): return b["t"] < b["life"] and (typeof(b["who"]) != TYPE_OBJECT or is_instance_valid(b["who"])))
	_toast_tick(delta)
	_head_t -= delta
	canvas.queue_redraw()


## first minutes (pixel/ui/v3_welcome.gd): a new player's buttons come one at a time, when they are first useful
func got(id: String) -> bool:
	var w = main.get("welcome") if main else null
	return w == null or w.got(id)


## the buttons on screen this frame (positions in game px)
func _exit_tree() -> void:
	if not is_equal_approx(Engine.time_scale, 1.0):
		Engine.time_scale = 1.0            # Command's slow clock never outlives the HUD


func _layout() -> void:
	_buttons.clear()
	if hidden_t > 0.0:
		dial.hide_now()
		return
	var vs := vsize()
	var pt := V3Style.unit
	if mining():
		dial.hide_now()
		return                             # both thumbs are on the rock (V3MineView)
	var alone: bool = ring_open or stack_open or tester.open or device.is_open() or (squad != null and squad.cmd) or talking() or scans.key != ""
	if alone:
		dial.hide_now()
	else:
		dial.layout()
	# the wrist device button (top left; the open dial lies over it when the phone is upright)
	if got("device") and not (dial.open and dial.panel.intersects(Rect2(Vector2.ZERO, Vector2(side + pt * 50, safe_top + pt * 46)))):
		_buttons.append({"id": "device", "kind": "square", "c": Vector2(side + pt * 30, safe_top + pt * 26), "r": pt * 20, "icon": "device"})
	if alone:
		return                             # (a conversation: only the wrist device keeps its corner)
	# photo: a faint camera top right, one tap hides the HUD for the picture (Grigor 12-23: not behind a menu)
	# under the dial, which has the corner (12-31; feedback.gd moves the test page's NOTE button out of its way)
	if dial.shown and not dial.open:
		_buttons.append({"id": "dial", "kind": "dial", "c": dial.c, "r": dial.r, "rect": dial.rect()})
	if got("extras") and not (dial.open and not dial.wide):
		_buttons.append({"id": "photo", "kind": "ghost", "c": Vector2(vs.x - side - pt * 98, safe_top + pt * 26) if dial.wide else Vector2(vs.x - side - pt * 26, safe_top + pt * 122), "r": pt * 15, "icon": "camera"})
	# testing (switched on in YOU): the wrench beside it
	if tester.offered() and not (dial.open and not dial.wide):
		_buttons.append({"id": "test", "kind": "test", "c": Vector2(vs.x - side - pt * 136, safe_top + pt * 26) if dial.wide else Vector2(vs.x - side - pt * 70, safe_top + pt * 122), "r": pt * 17, "icon": "wrench"})
	var acts: Array = main.ui_actions() if main.has_method("ui_actions") else []
	if not got("ride"):
		acts = acts.filter(func(a): return not a["id"] in ["fly", "r_drive", "r_ramp"])
	var main_r := pt * 33
	var mc := Vector2(vs.x - side - pt * 22 - main_r, vs.y - safe_bottom - pt * 22 - main_r)
	var first := true
	var k := 0
	var flying: bool = main.flight.phase == "air" and not changing_over()
	var drv := driving()
	for a in acts:
		if a.get("main", false) and first:
			first = false
			_buttons.append({"id": a["id"], "kind": "main", "c": mc, "r": main_r, "icon": a.get("icon", "more"), "label": a.get("label", ""),
				"off": a.get("off", false), "busy": a.get("busy", false)})
			continue
		# small ones on an arc round the main button, from its left side up and over
		var small_r := pt * 25       # design system: small buttons r 25 (labels fit inside)
		var ang: float = [PI, PI * 1.25, PI * 1.5, PI * 0.82][k % 4]
		if drv:
			ang = [PI, PI * 0.82, PI * 1.18, PI * 0.68][k % 4]
		elif flying:
			# up-left first: straight left sits on the HOVER / CPL pills in the middle (polish 12-22)
			ang = [PI * 1.2, PI * 0.86, PI * 1.02, PI * 0.7][k % 4]
		var dist := main_r + small_r + pt * 16
		if flying and twin_air():
			# in the air the middle holds the HOVER / CPL pills: the steps stand in a column over the main button
			ang = PI * 1.5
			dist = main_r + small_r + pt * 14 + k * (small_r * 2 + pt * 20)
		if foot != null and foot.action():
			# Action: the bar runs along the bottom, so the small ones stand in a column above the main button
			ang = PI * 1.5
			dist = main_r + small_r + pt * 12 + k * (small_r * 2 + pt * 18)
		_buttons.append({"id": a["id"], "kind": "small", "c": mc + Vector2(cos(ang), sin(ang)) * dist, "r": small_r,
			"icon": a.get("icon", "more"), "label": a.get("label", ""), "off": a.get("off", false)})
		k += 1
	if flying and _ctl() != null and _ctl().slider():
		# the altimeter: drag to the height wanted (Grigor 12-20 19:59Z "an altimeter where I can set the altitude, like a
		# slider from ground to space"); a little taller than the rocker, same place
		var ws := pt * 44
		var hs := minf(pt * 230, mc.y - main_r - pt * 16 - safe_top - pt * 110)
		var rs := Rect2(Vector2(mc.x - ws * 0.5, mc.y - main_r - pt * 16 - hs), Vector2(ws, hs))
		_buttons.append({"id": "alt", "kind": "alt", "rect": rs, "c": rs.get_center(), "r": hs * 0.5})
	elif flying and twin_air():
		pass                               # the right thumb's height stick floats where it lands (drawn in _draw_hstick)
	elif flying:
		# the climb / descend rocker, right above the main button
		var w := pt * 52
		var h := pt * 132
		var r := Rect2(Vector2(mc.x - w * 0.5, mc.y - main_r - pt * 16 - h), Vector2(w, h))
		_buttons.append({"id": "rocker", "kind": "rocker", "rect": r, "c": r.get_center(), "r": h * 0.5})
	elif drv or lever_drive():
		# the gas lever, right above the main button: push up = gas, pull down = brake / reverse (Grigor 12-20:
		# "one for gas and stop, like forward and back, and another for just turning")
		var w2 := pt * 56
		var h2 := pt * 150
		var r2 := Rect2(Vector2(mc.x - w2 * 0.5, mc.y - main_r - pt * 16 - h2), Vector2(w2, h2))
		_buttons.append({"id": "pedal", "kind": "pedal", "rect": r2, "c": r2.get_center(), "r": h2 * 0.5})
	if flying and main.has_method("flight_pills"):
		# Version 2's HOVER / FLIGHT button between the sticks, with CPL / DEC and DIR / REL above it (hover only)
		var pills: Array = main.flight_pills()
		var pw := pt * 74
		var ph := pt * 30
		var py := vs.y - safe_bottom - pt * 20 - ph
		for pi in pills.size():
			var pl: Dictionary = pills[pi]
			var w0 := pw if pi == 0 else pt * 54
			var rr := Rect2(Vector2(vs.x * 0.5 - w0 * 0.5, py - ph), Vector2(w0, ph))
			if pi > 0:
				rr = Rect2(Vector2(vs.x * 0.5 + (-pt * 58 if pi == 1 else pt * 4), py - ph * 2 - pt * 10), Vector2(w0, ph))
			_buttons.append({"id": pl["id"], "kind": "pill", "rect": rr, "c": rr.get_center(), "r": ph * 0.5,
				"label": pl["label"], "on": pl.get("on", false), "off": pl.get("off", false)})


# ------------------------------------------------------------------ nothing on top of anything
## Grigor 12-23 23:07Z (driving the rover: the lever sat on ROOK: TO MARKER, DISMOUNT on SCAN): "The interface overlaps
## each other. Make sure it doesn't for this and other menus." Every fixed control and readout claims its space first;
## then each small button keeps its own spot if it is free, else takes the nearest free spot round the main button.
func footprints(with_small := true) -> Array:
	var pt := V3Style.unit
	var out := []
	if talking():
		out.append(["talk", talk.rect()])
	if mining():
		out.append_array(hands().footprints())
		return out
	for b in _buttons:
		match String(b["kind"]):
			"small":
				if with_small:
					out.append([String(b["id"]), small_print(b)])
			"pedal", "rocker", "alt":
				var r: Rect2 = b["rect"]
				out.append([String(b["id"]), r])
				# the speed / height number to its left
				out.append([String(b["id"]) + "_read", Rect2(Vector2(r.position.x - pt * 50, r.get_center().y - pt * 14), Vector2(pt * 46, pt * 32))])
			"pill", "dial":
				out.append([String(b["id"]), b["rect"]])
			_:
				var rr: float = b["r"]
				out.append([String(b["id"]), Rect2(b["c"] - Vector2(rr, rr), Vector2(rr, rr) * 2.0)])
	if dial_open:
		out.append(["dial", dial.rect()])
	if stack_open:
		out.append(["stack", stack_rects()["sheet"]])
	if tester.open:
		out.append(["test_menu", tester.sheet()])
	if scans.key != "" and not scans.panel().is_empty():
		out.append(["echo", scans.panel()["sheet"]])
	if scans.sky_rect().size.x > 0.0:
		out.append(["forecast", scans.sky_rect()])
	if squad != null and squad.btn_r > 0.0:
		out.append(["squad", Rect2(squad.btn_c - Vector2(squad.btn_r, squad.btn_r), Vector2(squad.btn_r, squad.btn_r) * 2.0)])
	if squad != null and squad.phase_r > 0.0:
		out.append(["phase", Rect2(squad.phase_c - Vector2(squad.phase_r, squad.phase_r), Vector2(squad.phase_r, squad.phase_r) * 2.0)])
	if holds != null:
		for hb in holds.btns:
			var hr: float = hb["r"]
			out.append(["hold_" + String(hb["id"]), Rect2(hb["c"] - Vector2(hr, hr), Vector2(hr, hr) * 2.0)])   # words inside
	if foot != null:
		if foot.sw_r > 0.0:
			out.append(["switch", Rect2(foot.sw_c - Vector2(foot.sw_r, foot.sw_r), Vector2(foot.sw_r, foot.sw_r) * 2.0)])
		for k in foot.bar:
			out.append(["bar_" + String(k[0]), k[3]])
		for k in foot.row:
			out.append(["row_" + String(k[0]), k[3]])
	if hstick_on and turret_stick():
		out.append(["turret_stick", _turret_rect(hstick_o + _turret_off)])
	return out


## a small button and its caption underneath
func small_print(b: Dictionary) -> Rect2:
	var pt := V3Style.unit
	var r: float = b["r"]
	var lw := minf(V3Style.caps_width(String(b.get("label", "")), 7.5), r * 2.0 + pt * 20)
	var hw := maxf(r, lw * 0.5 + pt * 2)
	var cc: Vector2 = b["c"]
	return Rect2(Vector2(cc.x - hw, cc.y - r), Vector2(hw * 2.0, r + pt * 24))


func _settle() -> void:
	var smalls := _buttons.filter(func(b): return b["kind"] == "small")
	if smalls.is_empty():
		return
	var pt := V3Style.unit
	var vs := vsize()
	var mc := Vector2.ZERO
	var mr := pt * 33
	for b in _buttons:
		if b["kind"] == "main":
			mc = b["c"]
			mr = b["r"]
	if mc == Vector2.ZERO:
		mc = Vector2(vs.x - side - pt * 55, vs.y - safe_bottom - pt * 55)
	var taken := []
	for f in footprints(false):
		taken.append((f[1] as Rect2).grow(pt * 3))
	var screen := Rect2(Vector2(pt * 4, safe_top + pt * 56), Vector2(vs.x - pt * 8, vs.y - safe_bottom - safe_top - pt * 56))
	for b in smalls:
		var want: Vector2 = b["c"]
		var spot := want
		if not _free(small_print(b), taken, screen):
			var best := INF
			var r: float = b["r"]
			for ring in 8:
				var d := mr + r + pt * 14 + ring * pt * 22
				for i in 25:
					var a := PI * 0.5 + PI * float(i) / 24.0          # the left half round the main button, bottom to top
					var c := mc + Vector2(cos(a), sin(a)) * d
					var cost := c.distance_to(want)
					if cost >= best:
						continue
					b["c"] = c
					if _free(small_print(b), taken, screen):
						best = cost
						spot = c
		b["c"] = spot
		taken.append(small_print(b).grow(pt * 3))


func _free(r: Rect2, taken: Array, screen: Rect2) -> bool:
	# abs(): an empty footprint grown by a margin, or a tiny window, can come out negative (Godot warns on every test)
	r = r.abs()
	if not screen.abs().encloses(r):
		return false
	for t in taken:
		var tr: Rect2 = (t as Rect2).abs()
		if tr.size.x > 0.0 and tr.size.y > 0.0 and tr.intersects(r):
			return false
	return true


func _hit(p: Vector2) -> Dictionary:
	for b in _buttons:
		if b["kind"] in ["rocker", "pedal", "alt", "pill"]:
			if (b["rect"] as Rect2).grow(V3Style.pt(6 if b["kind"] != "pill" else 4)).has_point(p):
				return b
		elif p.distance_to(b["c"]) <= b["r"] + V3Style.pt(6):
			return b
	return {}


# ------------------------------------------------------------------ input (first, before anything else)
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		_seen_touch = true
		if e.pressed:
			for b in bubbles:              # a tap lets held talk lines go (once they have been up long enough to read)
				b["hold"] = false
			_down(e.index, e.position)
			_click(e.index, true)
		else:
			_click(e.index, false)
			_up(e.index, e.position)
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag:
		_seen_touch = true
		if not _touch.has(e.index):
			# a finger we never saw land (its press was lost, or cleared as stale): treat it as landing here
			_down(e.index, e.position)
		_move(e.index, e.position)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		# a real mouse (desktop), or a phone that only sends mouse events; touches copied to mouse are skipped
		if e.device == InputEvent.DEVICE_ID_EMULATION or _seen_touch:
			return
		if e.pressed:
			_down(MOUSE_ID, e.position)
			_click(MOUSE_ID, true)
		else:
			_click(MOUSE_ID, false)
			_up(MOUSE_ID, e.position)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion:
		if e.device == InputEvent.DEVICE_ID_EMULATION or _seen_touch or not _touch.has(MOUSE_ID):
			return
		_move(MOUSE_ID, e.position)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and (e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		if tester.wheel(e.position, 1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0):
			get_viewport().set_input_as_handled()
		elif device.is_open() and device.wheel(e.position, 1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0):
			get_viewport().set_input_as_handled()


## a finger on a button is heard (pixel/play/v3_sound.gd decides what clicks)
func _click(i: int, down: bool) -> void:
	if _touch.has(i) and main.play != null and main.play.sound != null:
		main.play.sound.life.touch(String(_touch[i]["role"]), down, float(_touch[i]["moved"]))


func _notification(what: int) -> void:
	# only the app going away lets go of every finger (not the canvas losing focus: in an embedded page on iPhone
	# that can come and go on its own; stale fingers are cleared by _watch_fingers instead)
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		release_all()


## the page itself counts the fingers on the glass; a finger we still hold that the page says is gone is let go
## (a touch the phone took for its own gesture, or an end that never reached the game)
var _js_ok := false
var _watch_t := 0.0
func _watch_fingers(delta: float) -> void:
	if not OS.has_feature("web"):
		return
	if not _js_ok:
		_js_ok = true
		JavaScriptBridge.eval("(function(){if(window.hcFingers)return;var f=window.hcFingers={n:0,t:0,ids:{}};function u(e){f.n=e.touches?e.touches.length:0;f.t=Date.now();f.ids={};if(e.touches)for(var i=0;i<e.touches.length;i++)f.ids[e.touches[i].identifier|0]=1;}['touchstart','touchmove','touchend','touchcancel'].forEach(function(k){document.addEventListener(k,u,{capture:true,passive:true});});})()", true)
	_watch_t -= delta
	var held := 0
	for i in _touch:
		if i != MOUSE_ID:
			held += 1
	if held == 0 or _watch_t > 0.0:
		return
	_watch_t = 0.25
	var ids = JavaScriptBridge.eval("JSON.stringify(window.hcFingers&&window.hcFingers.t>0?Object.keys(window.hcFingers.ids):null)", true)
	if typeof(ids) != TYPE_STRING:
		return
	var live = JSON.parse_string(ids)
	if typeof(live) != TYPE_ARRAY:
		return
	for i in _touch.keys():
		if i == MOUSE_ID:
			continue
		if not (str(i) in live):
			if (Time.get_ticks_msec() - int(_touch[i]["ms"])) > 150:
				_up(i, _touch[i]["pos"])


## every finger let go (app hidden, a call, a system gesture): nothing stays pressed
func release_all() -> void:
	_pinch = {}
	for i in _touch.keys():
		_up(i, _touch[i]["pos"])
	_touch.clear()
	_end_stick()
	_end_hstick()
	_btn_down.clear()
	if rocker != 0.0:
		main._up = 0.0
	rocker = 0.0


func _down(i: int, p: Vector2) -> void:
	if OS.has_environment("V3DBG"): print("DOWN ", i, " ", p, " f", Engine.get_process_frames())
	if _touch.has(i):                      # this finger never said goodbye: finish it first
		_up(i, _touch[i]["pos"])
	var t := {"role": "", "start": p, "pos": p, "t": 0.0, "moved": 0.0, "ms": Time.get_ticks_msec()}
	_touch[i] = t
	if hidden_t >= PHOTO_HOLD:
		# photo mode: the picture is his; only the top right corner brings the interface back, every other touch is
		# swallowed (so framing taps don't walk him off)
		t["role"] = "photo"
		if p.x > vsize().x - side - V3Style.pt(PHOTO_CORNER) and p.y < safe_top + V3Style.pt(PHOTO_CORNER):
			photo_off()
		return
	if mining():
		t["role"] = "mine"
		hands().down(i, p)
		return
	if scans.busy():
		t["role"] = "scan"                 # the choice of what to scan for, or an echo being read
		scans.down(p)
		return
	if stack_open:
		t["role"] = "stack"                # the list owns the screen: a row, a drag to scroll, or outside closes it
		t["last"] = p
		return
	if tester.open:
		t["role"] = "test"                 # the testing menu too
		tester.finger_down(p)
		return
	if squad != null and squad.cmd and not squad.menu.is_empty():
		t["role"] = "cmdui"                # an open chip list takes the next tap: a choice, or anywhere closes it
		t["cmdui"] = squad.ui_at(p)
		return
	for ti in _toasts.size():
		if float(_toasts[ti][1]) > 0.15 and (_toasts[ti][2] as Rect2).grow(V3Style.pt(4)).has_point(p):
			t["role"] = "toast"            # a tap on a message lets it go
			dismiss_toast(ti)
			return
	if _head_t > 0.15 and _head != "" and absf(p.y - (vsize().y * 0.40 + V3Style.pt(32))) < V3Style.pt(42):
		t["role"] = "toast"
		_head_t = minf(_head_t, 0.15)
		return
	if talking() and not device.is_open():
		var db := _hit(p)
		if db.is_empty():
			t["role"] = "talk"             # a row, the rest of the line, or outside = he takes his leave
			talk.down(p)
			return
	if device.is_open():
		if device.contains(p):
			t["role"] = "device"
			device.touch_down(i, p)
		else:
			t["role"] = "close"            # tap outside closes (project rule)
		return
	if ring_open:
		t["role"] = "ring"
		return
	if squad != null and squad.cmd:
		# COMMAND (Grigor 12-22): the screen is the squad's; only the device button keeps its own job
		var u: String = squad.ui_at(p)
		if u != "":
			t["role"] = "cmdui"
			t["cmdui"] = u
			return
		if _hit(p).is_empty():
			for other in _touch:
				var to: Dictionary = _touch[other]
				if other != i and to["role"] == "cmd" and float(to["moved"]) < V3Style.pt(18):
					to["role"] = "pinch"
					t["role"] = "pinch"
					squad.cancel()
					_pinch = {"a": other, "b": i, "d": maxf(p.distance_to(to["pos"]), 1.0), "d0": maxf(p.distance_to(to["pos"]), 1.0)}
					return
			t["role"] = "cmd"
			return
	if squad != null and squad.phase_at(p):
		t["role"] = "phase"                # the plan's next phase
		return
	if squad != null and squad.button_at(p):
		t["role"] = "sqbtn"                # tap = COMMAND, hold = the shouts
		return
	if dial.contains(p):
		t["role"] = "dial"                 # a tap on the open dial folds it
		return
	var hb: String = holds.hit(p) if holds != null else ""
	if hb != "":
		t["role"] = "hbtn"                 # tap = the quick thing, hold / flick = its choices
		t["hold"] = hb
		return
	var fh: String = foot.hit(p) if foot != null else ""
	if fh != "":
		t["role"] = "foot"
		t["foot"] = fh
		return
	var mk := _mark_hit(p)
	if mk != "":
		t["role"] = "mark"
		t["mark"] = mk
		return
	var ek: String = scans.mark_at(p) if not ring_open and _hit(p).is_empty() else ""
	if ek != "":
		t["role"] = "echo"
		t["mark"] = ek
		return
	var b := _hit(p)
	if not b.is_empty():
		t["role"] = "btn"
		t["btn"] = b["id"]
		_btn_down[b["id"]] = i
		if b["kind"] == "rocker":
			_rocker_at(b, p)
		elif b["kind"] == "pedal":
			_pedal_at(b, p)
		elif b["kind"] == "alt":
			_alt_at(b, p)
		return
	if twin_air() or turret_stick():
		# twin sticks in the air (and aboard the rover: her turret): the right half holds the height stick. Two fingers that land close together while
		# the first has hardly moved are a pinch (zoom), wherever they are; two thumbs far apart are the two sticks.
		var close := vsize().x * 0.45
		for other in [_stick_finger, _hstick_finger, _go_finger()]:
			if other != -1 and _touch.has(other) and other != i and float(_touch[other]["moved"]) < V3Style.pt(18) \
					and (_touch[other]["pos"] as Vector2).distance_to(p) < close and _touch[other]["role"] in ["stick", "hstick", "go"]:
				if other == _stick_finger:
					_end_stick()
				elif other == _hstick_finger:
					_end_hstick()
				_touch[other]["role"] = "pinch"
				t["role"] = "pinch"
				_pinch = {"a": other, "b": i, "d": maxf(p.distance_to(_touch[other]["pos"]), 1.0), "d0": maxf(p.distance_to(_touch[other]["pos"]), 1.0)}
				return
		if p.x > vsize().x * 0.5:
			if not hstick_on:
				t["role"] = "hstick"
				_start_hstick(i, p)
			else:
				t["role"] = "world"
			return
	var go := _go_finger()
	if go != -1 and float(_touch[go]["moved"]) < V3Style.pt(18):
		# tap-to-go: a second finger while the first has hardly moved = a pinch too
		_touch[go]["role"] = "pinch"
		t["role"] = "pinch"
		_pinch = {"a": go, "b": i, "d": maxf(p.distance_to(_touch[go]["pos"]), 1.0), "d0": maxf(p.distance_to(_touch[go]["pos"]), 1.0)}
		return
	if _ctl() != null and _ctl().taps_go() and _ctl().mover() not in ["", "air"] and not stick_on:
		t["role"] = "go"                   # tap the land = go there; keep the finger down and drag = lead him
		return
	# Action: a second finger close to a look thumb that has hardly moved = a pinch / two-finger look too
	for other in _touch:
		var to2: Dictionary = _touch[other]
		if other != i and to2["role"] == "look" and float(to2["moved"]) < V3Style.pt(18) and (to2["pos"] as Vector2).distance_to(p) < vsize().x * 0.45:
			if foot != null and foot.has_method("end_look"):
				foot.end_look()
			to2["role"] = "pinch"
			t["role"] = "pinch"
			_pinch = {"a": other, "b": i, "d": maxf(p.distance_to(to2["pos"]), 1.0), "d0": maxf(p.distance_to(to2["pos"]), 1.0)}
			return
	if foot != null and foot.action() and p.x > vsize().x * 0.5 and not foot.look_on:
		t["role"] = "look"                 # Action: the right thumb is the look stick (V2)
		foot.start_look(i, p)
		return
	if not stick_on:
		t["role"] = "stick"
		_start_stick(i, p)
	elif _touch.has(_stick_finger) and float(_touch[_stick_finger]["moved"]) < V3Style.pt(18):
		# a second finger while the first has hardly moved: a pinch (zoom in for detail), not a walk
		var a: int = _stick_finger
		var ta: Dictionary = _touch[a]
		_end_stick()
		ta["role"] = "pinch"
		t["role"] = "pinch"
		_pinch = {"a": a, "b": i, "d": maxf(p.distance_to(ta["pos"]), 1.0), "d0": maxf(p.distance_to(ta["pos"]), 1.0)}
	else:
		t["role"] = "world"


func _move(i: int, p: Vector2) -> void:
	if not _touch.has(i):
		return
	var t: Dictionary = _touch[i]
	t["moved"] = maxf(t["moved"], p.distance_to(t["start"]))
	t["pos"] = p
	if t["role"] == "stack":
		if t["moved"] > V3Style.pt(8):
			stack_scroll = clampf(stack_scroll - (p.y - (t["last"] as Vector2).y), 0.0, _stack_max_scroll())
		t["last"] = p
		return
	match t["role"]:
		"mine":
			if mining():
				hands().move(i, p)
		"test":
			tester.finger_move(p)
		"scan":
			scans.move(p)
		"stick":
			_drag_stick(p)
		"hstick":
			_drag_hstick(p)
		"cmd":
			if squad.staged.is_empty() and t["moved"] > V3Style.pt(12):
				squad.stage(t["start"])
			squad.stage_drag(p)
		"shout":
			squad.shout_hover(p)
			if squad.shout_pick != String(t.get("on", "")):
				t["on"] = squad.shout_pick
				t["on_ms"] = Time.get_ticks_msec()
		"hbtn":
			if t["moved"] > V3Style.pt(holds.FLICK):
				t["role"] = "hfan"             # a flick: open and pick by the way the finger went
				holds.open(String(t["hold"]))
				holds.hover(p)
		"hfan":
			holds.hover(p)
		"pinch":
			_pinch_move()
		"device":
			device.touch_move(i, p)
		"btn":
			var b := _find(t["btn"])
			if not b.is_empty() and b["kind"] == "rocker":
				_rocker_at(b, p)
			elif not b.is_empty() and b["kind"] == "pedal":
				_pedal_at(b, p)
			elif not b.is_empty() and b["kind"] == "alt":
				_alt_at(b, p)
		"look":
			foot.drag_look(p)
		"go":
			if _ctl().mover() == "foot":
				# Chill (V2): a finger that moves is steering him directly, like the stick but unseen
				if t["moved"] > V3Style.pt(14) and not stick_on:
					_ctl().clear_goto()
					t["role"] = "stick"
					_start_stick(i, t["start"])
					steer_hidden = true
					_drag_stick(p)
			elif t["moved"] > V3Style.pt(14) or float(t["t"]) > 0.25:
				_ctl().goto_screen(p, true)


func _up(i: int, p: Vector2) -> void:
	if OS.has_environment("V3DBG"): print("UP ", i, " ", p, " ", _touch.get(i, {}).get("role", "?"))
	if not _touch.has(i):
		return
	var t: Dictionary = _touch[i]
	_touch.erase(i)
	# real time, not frames: a slow frame must not turn a tap into a hold
	var tap: bool = t["moved"] < V3Style.pt(12) and Time.get_ticks_msec() - int(t["ms"]) < 450
	if tap and dial_open and t["role"] in ["dial", "stick", "hstick", "world", "look", "go"]:
		tap = false                        # tap outside closes (project rule), and does nothing else; steering leaves it open
		dial.close()
	match t["role"]:
		"mine":
			if mining():
				hands().up(i, p)
		"stick":
			_end_stick()
			if tap:
				_tap_world(t["start"])
		"hstick":
			_end_hstick()
			if tap:
				_tap_world(t["start"])
		"sqbtn":
			if t["moved"] < V3Style.pt(14) and squad.button_at(p):
				squad.set_cmd(true)
		"phase":
			if t["moved"] < V3Style.pt(14) and squad.phase_at(p):
				squad.phase_press()
		"shout":
			squad.shout_release(p)
		"hbtn":
			if t["moved"] < V3Style.pt(14):
				holds.tap(String(t["hold"]))
		"hfan":
			if holds.fan_id != "":
				holds.release(p)
		"cmdui":
			if t["moved"] < V3Style.pt(14) and squad.ui_at(p) == String(t["cmdui"]):
				squad.ui_press(String(t["cmdui"]))
		"cmd":
			if not squad.staged.is_empty():
				squad.send_staged()
			elif tap:
				squad.cmd_tap(t["start"])
		"world":
			if tap:
				_tap_world(t["start"])
		"look":
			foot.end_look()
			if tap:
				_tap_world(t["start"])
		"foot":
			if t["moved"] < V3Style.pt(14) and foot.hit(p) == String(t["foot"]):
				foot.press(String(t["foot"]))
		"go":
			if tap and _ctl().mover() == "foot":
				# Chill: a tap walks him there, a double tap runs (V2); a faint ring where it landed
				foot.note_tap(t["start"])
				var was = _ctl().goto
				_tap_world(t["start"])
				if _ctl().goto != null and _ctl().goto != was:
					foot.ping(_ctl().goto)
			elif tap:
				_tap_world(t["start"])          # a person, the captain ... or else the land: go there
			elif _ctl() != null:
				_ctl().goto_lead = false          # let go after leading: he finishes the walk to that spot
		"device":
			device.touch_up(i, p)
		"close":
			if t["moved"] < V3Style.pt(12):
				device.close()
		"ring":
			if t["moved"] < V3Style.pt(12):
				var it := _ring_hit(p)
				if it.is_empty():
					close_ring()
				elif it.has("group"):
					ring_stack.append(ring_items)
					ring_items = (it["group"] as Array) + [{"id": "back", "label": "Back", "icon": "back"}]
					_ring_t = 0.55
				elif it["id"] == "back" and not ring_stack.is_empty():
					ring_items = ring_stack.pop_back()
					_ring_t = 0.55
				else:
					close_ring()
					main.ui_press(it["id"])
		"btn":
			var id: String = t["btn"]
			_btn_down.erase(id)
			if id == "rocker":
				rocker = 0.0
				main._up = 0.0
			elif id == "alt":
				pass
			elif id == "pedal":
				if not lever_drive():
					pedal = 0.0                # the split lever springs back; the aim lever stays put
			else:
				var b := _find(id)
				var inside := false
				if not b.is_empty():
					inside = (b["rect"] as Rect2).grow(V3Style.pt(14)).has_point(p) if b["kind"] == "pill" else p.distance_to(b["c"]) <= b["r"] + V3Style.pt(18)
				if inside and not b.get("off", false) and not (id == "r_fire" and tap and scans.tap(id, b["c"])):
					_press(id)
		"pinch":
			# one finger up ends it; the other stays inert until it lifts (it must not start a walk)
			var rg = main.get("rig")
			if rg != null and rg.get("look_held") != null:
				rg.look_held = false
				# a quick two-finger tap (no drag, no pinch): the view comes home to him at once
				var quick: bool = Time.get_ticks_msec() - int(_pinch.get("ms0", t["ms"])) < 350 and float(_pinch.get("go", 0.0)) < V3Style.pt(10)
				if quick and Time.get_ticks_msec() - int(t["ms"]) < 400 and absf(float(_pinch.get("d", 1.0)) - float(_pinch.get("d0", _pinch.get("d", 1.0)))) < V3Style.pt(16):
					rg.look_home()
			var other: int = _pinch.get("b", -1) if _pinch.get("a", -1) == i else _pinch.get("a", -1)
			if _touch.has(other):
				_touch[other]["role"] = "held"
			_pinch = {}
		"test":
			tester.finger_up(p)
		"scan":
			scans.up(p, t["moved"])
		"echo":
			if t["moved"] < V3Style.pt(14):
				scans.tap_echo(String(t["mark"]))
		"stack":
			if tap:
				_stack_tap(p)
		"mark":
			if t["moved"] < V3Style.pt(14):
				if String(t["mark"]).begins_with("stack:"):
					open_stack_marks(String(t["mark"]))
				else:
					_mark_open(String(t["mark"]))
		"talk":
			if t["moved"] < V3Style.pt(14):
				talk.tap(p)
			else:
				talk.down(Vector2(-9999, -9999))
		"held":
			pass


func _find(id: String) -> Dictionary:
	for b in _buttons:
		if b["id"] == id:
			return b
	return {}


func _press(id: String) -> void:
	if id == "device":
		device.toggle()
		return
	if id == "dial":
		dial.toggle()
		return
	if id == "test":
		tester.show_it()
		return
	if main.has_method("ui_press"):
		main.ui_press(id)


func _rocker_at(b: Dictionary, p: Vector2) -> void:
	var r: Rect2 = b["rect"]
	rocker = 1.0 if p.y < r.get_center().y else -1.0


func _rocker_to_main() -> void:
	if main.flight.phase != "air" and rocker != 0.0:
		rocker = 0.0
		_btn_down.erase("rocker")
		main._up = 0.0
	if rocker_held():
		main._up = rocker


## a finger rests on that button now (the handbrake)
func held(id: String) -> bool:
	return _btn_down.has(id)


## tests: hold a rocker half (1 up, -1 down, 0 let go)
func hold_rocker(v: float) -> void:
	rocker = v
	if v == 0.0:
		_btn_down.erase("rocker")
		main._up = 0.0
	else:
		_btn_down["rocker"] = 98


func rocker_held() -> bool:
	return _btn_down.has("rocker") and rocker != 0.0


# ------------------------------------------------------------------ the stick
func stick_radius() -> float:
	# driving the Burro (Grigor NOTE 12-26 "the joypad for the rover the area could be bigger so it is easier to fine
	# drive"): half as wide again, so a small turn is a longer, finer push
	var rv = main.get("rover") if main != null else null
	if rv != null and bool(rv.get("aboard")) and bool(rv.get("driving")) or main.riding() != null:
		return V3Style.pt(STICK_R_ROVER)
	return V3Style.pt(50)


func _start_stick(i: int, p: Vector2) -> void:
	stick_on = true
	_stick_finger = i
	stick_o = p
	stick_p = p
	stick_v = Vector2.ZERO
	# not the finger's own number: on iPhone those are huge and wrap negative on their way into the engine, and a
	# negative id reads as "no stick" (the keyboard then zeroed it every frame: Grigor 12-20 "the joypad appears ...
	# but I cannot get the character to move")
	main._stick_id = STICK_HELD
	main._stick = Vector2.ZERO


func _drag_stick(p: Vector2) -> void:
	var R := stick_radius()
	var d := p - stick_o
	# the base follows a thumb that runs past the edge, so turning back answers at once
	if d.length() > R * 1.2:
		stick_o = p - d.normalized() * R * 1.2
		d = p - stick_o
	stick_p = p
	var m := minf(d.length() / R, 1.0)
	var dz := 0.1
	var out := 0.0 if m < dz else pow((m - dz) / (1.0 - dz), 1.2)
	stick_v = d.normalized() * out if d.length() > 0.001 else Vector2.ZERO
	var cr = main.get("core")
	if main.flight.phase == "air" and cr != null and String(main.opts.get("curve", "1")) != "0":
		# Version 2's stick curve in the air (a half push gives about a fifth: small corrections are easy on a phone)
		var raw := (d / R).limit_length(1.0)
		stick_v = StickFeel.radial("L", raw) if (cr.mode == "hover" and cr.directional) else StickFeel.split("L", raw)
	if driving():
		# driving: this thumb only steers (left / right); the gas lever is the other thumb
		var sx := clampf(d.x / R, -1.0, 1.0)
		stick_v = Vector2(signf(sx) * (0.0 if absf(sx) < dz else pow((absf(sx) - dz) / (1.0 - dz), 1.2)), 0.0)
	main._stick = Vector2(stick_v.x, -stick_v.y)
	if out > 0.15:
		stick_used = true


func _end_stick() -> void:
	stick_on = false
	steer_hidden = false
	_stick_finger = -1
	stick_v = Vector2.ZERO
	if main._stick_id != 99:
		main._stick_id = -1
		main._stick = Vector2.ZERO


## he is sitting down or getting up in flight (ShipAloft): a moment without flight controls
func changing_over() -> bool:
	return main.get("aloft") != null and main.aloft.busy()


## the height stick (twin sticks in the air)
func twin_air() -> bool:
	return not changing_over() and main.flight.phase == "air" and main.get("core") != null and _ctl() != null and _ctl().twin()


## aboard the Outrider the right thumb aims her turret (12-30, Grigor: "two joysticks. One for driving and one for the turret")
func turret_stick() -> bool:
	var rv = main.get("rover") if main != null else null
	return rv != null and bool(rv.get("aboard")) and bool(rv.get("turret_on")) and main.flight.phase != "air"


const TURRET_R := 0.8                    # of the drive stick's radius
var _turret_off := Vector2.ZERO          # the ring is drawn this far from where his thumb came down (clear of the buttons)


func _turret_rect(o: Vector2) -> Rect2:
	var R := stick_radius() * TURRET_R
	return Rect2(o - Vector2(R, R), Vector2(R * 2.0, R * 2.0 + V3Style.pt(24)))      # its word under it


## the ring keeps off the buttons and the screen's edge; the push still counts from where the thumb is
func _turret_clear(p: Vector2) -> Vector2:
	var R := stick_radius() * TURRET_R
	var o := Vector2(minf(p.x, vsize().x - R - V3Style.pt(8)), p.y)
	var prints := footprints()
	for _i in 6:
		var hit := false
		for e in prints:
			var q: Rect2 = e[1]
			if _turret_rect(o).intersects(q):
				o.y = q.position.y - R - V3Style.pt(28)
				hit = true
		if not hit:
			break
	return o - p


func _start_hstick(i: int, p: Vector2) -> void:
	hstick_on = false
	_turret_off = _turret_clear(p) if turret_stick() else Vector2.ZERO
	hstick_on = true
	_hstick_finger = i
	hstick_o = p
	hstick_raw = Vector2.ZERO
	hstick_v = Vector2.ZERO


func _drag_hstick(p: Vector2) -> void:
	var R := stick_radius() * (TURRET_R if turret_stick() else 1.0)
	var d := p - hstick_o
	if d.length() > R * 1.2:
		hstick_o = p - d.normalized() * R * 1.2
		d = p - hstick_o
	hstick_raw = Vector2(d.x, -d.y) / R
	hstick_raw = hstick_raw.limit_length(1.0)
	if String(main.opts.get("curve", "1")) != "0":
		hstick_v = StickFeel.split("R", hstick_raw)
	else:
		var dz := 0.1
		hstick_v = Vector2(0.0 if absf(hstick_raw.x) < dz else hstick_raw.x, 0.0 if absf(hstick_raw.y) < dz else hstick_raw.y)
	if hstick_raw.length() > 0.2:
		hstick_used = true


func _end_hstick() -> void:
	hstick_on = false
	_hstick_finger = -1
	hstick_raw = Vector2.ZERO
	hstick_v = Vector2.ZERO


## tests: hold the height stick at a push (x right, y up; ZERO lets go)
func hold_hstick(v: Vector2) -> void:
	if v == Vector2.ZERO:
		_end_hstick()
		return
	hstick_on = true
	_hstick_finger = 97
	hstick_raw = v.limit_length(1.0)
	hstick_v = StickFeel.split("R", hstick_raw) if String(main.opts.get("curve", "1")) != "0" else hstick_raw


## the turret's stick: the same ring as the drive stick, and while he pushes it a fine broken line on the land where it points
func _draw_turret(c) -> void:
	var R := stick_radius() * TURRET_R
	if not hstick_on:
		return
	var o := hstick_o + _turret_off
	c.draw_circle(o, R, Color(0.11, 0.125, 0.14, 0.34))
	c.draw_arc(o, R, 0, TAU, 64, V3Style.a(V3Style.TEXT, 0.5), maxf(1.0, V3Style.pt(1.2)), true)
	var kp := o + Vector2(hstick_raw.x, -hstick_raw.y) * R
	c.draw_circle(kp, V3Style.pt(21), V3Style.a(V3Style.TEXT, 0.42))
	c.draw_arc(kp, V3Style.pt(21), 0, TAU, 40, V3Style.a(V3Style.TEXT, 0.85), maxf(1.0, V3Style.pt(1.2)), true)
	V3Style.caps(c, Vector2(o.x - R, o.y + R + V3Style.pt(20)), "TURRET", 7.5, V3Style.a(V3Style.TEXT, 0.7), HORIZONTAL_ALIGNMENT_CENTER, R * 2.0, 600)
	if hstick_raw.length() < 0.25 or main.rover.tool == "scan":
		return
	var rv = main.rover
	var f := Vector3(cos(rv.aim), 0, -sin(rv.aim))
	var d := 5.0
	while d < rv.turret.reach:
		var a: Vector3 = rv.global_position + f * d
		var b: Vector3 = a + f * 0.7
		a.y = main.ground.height_at(a.x, a.z) + 0.1
		b.y = main.ground.height_at(b.x, b.z) + 0.1
		c.draw_line(_screen(a), _screen(b), V3Style.a(V3Style.TEXT, 0.95 * (1.0 - 0.6 * d / rv.turret.reach)), maxf(1.0, V3Style.pt(2.0)))
		d += 2.1


func _draw_hstick(c) -> void:
	var tur := turret_stick()
	if not (twin_air() or tur) or ring_open or device.is_open():
		return
	if tur:
		_draw_turret(c)
		return
	var R := stick_radius()
	var vs := vsize()
	var thr: bool = main.core.mode == "flight"
	var word := "THROTTLE" if thr else "HEIGHT"
	if not hstick_on:
		if hstick_used:
			return
		# until he first uses it: a quiet capsule where a right thumb lands, with a word
		var o := Vector2(vs.x - V3Style.pt(36) - R, vs.y * 0.62)
		var al := 0.55 + 0.25 * sin(_t * 2.4)
		var cap := Rect2(o - Vector2(V3Style.pt(22), R), Vector2(V3Style.pt(44), R * 2.0))
		V3Style.panel(c, cap, Color(0.11, 0.125, 0.14, 0.22 * al), V3Style.a(V3Style.TEXT, 0.35 * al), 22)
		V3Style.icon(c, "up", o - Vector2(0, R * 0.55), 14, V3Style.a(V3Style.TEXT, 0.5 * al))
		V3Style.icon(c, "down", o + Vector2(0, R * 0.55), 14, V3Style.a(V3Style.TEXT, 0.5 * al))
		V3Style.caps(c, Vector2(o.x - R, o.y + R + V3Style.pt(16)), word, 8, V3Style.a(V3Style.TEXT, 0.6 * al), HORIZONTAL_ALIGNMENT_CENTER, R * 2.0)
		return
	var o2 := hstick_o
	c.draw_circle(o2, R, Color(0.11, 0.125, 0.14, 0.34))
	c.draw_arc(o2, R, 0, TAU, 64, V3Style.a(V3Style.TEXT, 0.5), maxf(1.0, V3Style.pt(1.2)), true)
	# the up-down line is the one that matters; the sides slide her
	c.draw_line(o2 + Vector2(0, -R + V3Style.pt(8)), o2 + Vector2(0, R - V3Style.pt(8)), V3Style.a(V3Style.TEXT, 0.22), maxf(1.0, V3Style.pt(1)))
	V3Style.icon(c, "up", o2 + Vector2(0, -R - V3Style.pt(12)), 12, V3Style.a(V3Style.AMBER if hstick_raw.y > 0.1 else V3Style.TEXT, 0.8))
	V3Style.icon(c, "down", o2 + Vector2(0, R + V3Style.pt(12)), 12, V3Style.a(V3Style.AMBER if hstick_raw.y < -0.1 else V3Style.TEXT, 0.8))
	var kp := o2 + Vector2(hstick_raw.x, -hstick_raw.y) * R
	c.draw_circle(kp, V3Style.pt(21), V3Style.a(V3Style.TEXT, 0.42))
	c.draw_arc(kp, V3Style.pt(21), 0, TAU, 40, V3Style.a(V3Style.TEXT, 0.85), maxf(1.0, V3Style.pt(1.2)), true)
	V3Style.caps(c, Vector2(o2.x - R, o2.y + R + V3Style.pt(26)), word, 7.5, V3Style.a(V3Style.TEXT, 0.7), HORIZONTAL_ALIGNMENT_CENTER, R * 2.0, 600)


func _draw_pill(c, b: Dictionary) -> void:
	var r: Rect2 = b["rect"]
	var down := _btn_down.has(b["id"])
	var on: bool = b.get("on", false)
	var off: bool = b.get("off", false)
	# the flight pills (12-30 NOTE "all flight interfaces are too intrusive"): lighter glass, a fainter edge, a slimmer
	# plate inside the same tap area
	var pr := r.grow_individual(-V3Style.pt(4), -V3Style.pt(3), -V3Style.pt(4), -V3Style.pt(3))
	var fill := V3Style.a(V3Style.AMBER, 0.85) if on else V3Style.a(V3Style.GLASS if down else V3Style.SMOKE, 0.5)
	V3Style.panel(c, pr, fill, V3Style.a(V3Style.AMBER if (down or on) else V3Style.HAIRLINE, 0.55), 13)
	var col := V3Style.SMOKE if on else (V3Style.DIM_TEXT if off else V3Style.TEXT)
	V3Style.caps(c, Vector2(r.position.x, r.get_center().y + V3Style.pt(3.5)), String(b["label"]), 8.5, V3Style.a(col, 0.85), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 600)


# ------------------------------------------------------------------ hold ring + taps on the world
func _holds(delta: float) -> void:
	for i in _touch:
		var t: Dictionary = _touch[i]
		t["t"] = (Time.get_ticks_msec() - int(t["ms"])) / 1000.0
		if _scan_hold(t):
			continue
		if t["role"] == "hbtn" and t["t"] > 0.3 and t["moved"] < V3Style.pt(12):
			t["role"] = "hfan"
			holds.open(String(t["hold"]))
			continue
		if t["role"] == "btn" and t["t"] > 0.4 and t["moved"] < V3Style.pt(12) and holds != null and holds.shown():
			var mb := _find(String(t["btn"]))
			if not mb.is_empty() and mb["kind"] == "main":
				# hold the main button: the rest he can do right here fans out round it (Grigor 12-23)
				_btn_down.erase(String(t["btn"]))
				t["role"] = "hfan"
				holds.open("act", mb["c"])
				continue
		if t["role"] == "sqbtn" and t["t"] > 0.3 and t["moved"] < V3Style.pt(12):
			t["role"] = "shout"                # hold SQUAD: the four shouts fan out
			squad.shout_open()
			continue
		if t["role"] == "cmdui" and t["t"] > 0.45 and t["moved"] < V3Style.pt(12):
			t["role"] = "held"
			squad.ui_hold(String(t["cmdui"]))
			continue
		if t["role"] == "mark" and String(t["mark"]).begins_with("crew_") and t["t"] > 0.4 and t["moved"] < V3Style.pt(12) and not ring_open:
			# a crew member: tap picks them to move them (like Rook), hold = their options (Grigor NOTE 12-25 07:28Z)
			t["role"] = "held"
			open_ring("m:" + String(t["mark"]))
			continue
		if t["role"] == "cmd" and t["t"] > 0.4 and t["moved"] < V3Style.pt(12) and squad.staged.is_empty() and not ring_open:
			# Command: hold still on the land = the extras ring there for the picked ones
			t["role"] = "held"
			var gc = _ctl().ground_hit(t["start"]) if _ctl() != null else null
			if gc != null and squad.picked_any():
				open_ring("spot:%.2f:%.2f" % [gc.x, gc.z])
			continue
		if t["role"] == "go" and t["t"] > 0.4 and t["moved"] < V3Style.pt(12) and not ring_open and _ctl() != null and _ctl().mover() == "foot":
			# Chill (V2): press and hold still = the action ring at that spot (a person, him, the ship ... or the land)
			var tg0 := _target_at(t["start"])
			if tg0 == "":
				var g = _ctl().ground_hit(t["start"])
				if g != null:
					tg0 = "spot:%.2f:%.2f" % [g.x, g.z]
			t["role"] = "held"
			if tg0 != "":
				open_ring(tg0)
			continue
		if t["role"] in ["stick", "world", "go", "hstick", "look"] and t["t"] > 0.5 and t["moved"] < V3Style.pt(12) and not ring_open:
			var tg := _target_at(t["start"])
			if tg != "":
				if t["role"] == "stick":
					_end_stick()
				if t["role"] == "hstick":
					_end_hstick()
				if t["role"] == "look":
					foot.end_look()
				if t["role"] == "go" and _ctl() != null:
					_ctl().clear_goto()
				t["role"] = "held"
				open_ring(tg)


## a finger resting on anything that scans: what to scan for (the same choice for his own scan, the beacon, the rover, the ship)
func _scan_hold(t: Dictionary) -> bool:
	if t["role"] == "shout":
		if String(t.get("on", "")) != "scan" or Time.get_ticks_msec() - int(t["on_ms"]) < 380:
			return false
		squad.shout = false
		squad.shout_pick = ""
		t["role"] = "scan"
		scans.open_list(scans.holds("shout"), t["pos"])
		return true
	if float(t["t"]) < scans.HOLD_S or float(t["moved"]) > V3Style.pt(12):
		return false
	var h := {}
	var at: Vector2 = t["pos"]
	match String(t["role"]):
		"hbtn":
			h = scans.holds(String(t["hold"]))
		"btn":
			h = scans.holds(String(t["btn"]))
			if not h.is_empty():
				_btn_down.erase(t["btn"])
		"ring":
			var it := _ring_hit(t["pos"])
			h = scans.holds(String(it.get("id", ""))) if not it.get("off", false) else {}
			if not h.is_empty():
				close_ring()
		"device":
			h = scans.holds(device.scan_id(t["pos"]))
			if not h.is_empty():
				device.drop_touch(t)
	if h.is_empty():
		return false
	t["role"] = "scan"
	scans.open_list(h, at)
	return true


func signal_here() -> bool:
	return device.signal_ok()


## what is under this screen point that has a ring: the captain, the parked ship, the rover
func _target_at(p: Vector2) -> String:
	var best := ""
	var bd := V3Style.pt(34)
	for tg in main.ui_targets() if main.has_method("ui_targets") else []:
		var sp := _screen(tg["at"])
		var d := p.distance_to(sp + Vector2(0, -V3Style.pt(tg.get("lift", 0.0))))
		var r: float = V3Style.pt(tg.get("r", 34.0))
		if d < r and (best == "" or d < bd):
			best = tg["id"]
			bd = d
	return best


func _screen(at: Vector3) -> Vector2:
	var cam: Camera3D = main.rig.camera
	return cam.unproject_position(at)


func open_ring(target: String) -> void:
	ring_items = main.ring_items(target) if main.has_method("ring_items") else []
	if ring_items.is_empty():
		return
	ring_target = target
	ring_open = true
	ring_stack.clear()
	var at: Vector3 = main.target_at(target)
	ring_at = _screen(at + Vector3(0, 1.0, 0))
	var vs := vsize()
	var R := _ring_r()
	ring_at.x = clampf(ring_at.x, R + V3Style.pt(30), vs.x - R - V3Style.pt(30))
	# room for the words of the buttons at its sides (12-26 NOTE: words must read whole): if both sides can't fit on
	# this screen, the ring stands in the middle (its title still names the thing)
	var side := 0.0
	for it in ring_items:
		side = maxf(side, minf(V3Style.caps_width(String(it.get("label", "")), 8, 650) + V3Style.pt(14), _rlm()))
	var mx := R + V3Style.pt(30) + side
	ring_at.x = vs.x * 0.5 if mx * 2.0 > vs.x else clampf(ring_at.x, mx, vs.x - mx)
	ring_at.y = clampf(ring_at.y, R + V3Style.pt(70), vs.y - R - V3Style.pt(40))
	if Input.has_method("vibrate_handheld"):
		Input.vibrate_handheld(15)


func _ring_r() -> float:
	return V3Style.pt(70 if ring_items.size() <= 6 else 84)


func close_ring() -> void:
	ring_open = false
	ring_stack.clear()


func _ring_spots() -> Array:
	var n := ring_items.size()
	var R := _ring_r()
	var out := []
	for k in n:
		var a := -PI * 0.5 + TAU * k / n
		out.append(ring_at + Vector2(cos(a), sin(a)) * R * (0.6 + 0.4 * _ring_t))
	return out


func _ring_hit(p: Vector2) -> Dictionary:
	var spots := _ring_spots()
	for k in spots.size():
		if p.distance_to(spots[k]) < V3Style.pt(28):
			return ring_items[k]
	for k in spots.size():                 # its words are part of the button too
		var lb := String(ring_items[k].get("label", ""))
		if lb != "" and ring_label_rect(spots[k], V3Style.pt(24), lb).grow(V3Style.pt(3)).has_point(p):
			return ring_items[k]
	return {}


func _tap_world(p: Vector2) -> void:
	if main.has_method("ui_tap"):
		main.ui_tap(p)


# ------------------------------------------------------------------ speech bubbles + toast
## someone says something: a bubble over their head (who = their Node3D; null = at the point `at`)
func say(who: Node3D, name: String, text: String, life := 4.5, kind := "talk") -> void:
	var words := text.split(" ", false).size()
	life = maxf(life, 2.5 + 0.38 * words)          # time to read it (about 160 words a minute, plus a glance)
	var hold: bool = kind == "talk" and who != null and main != null and who != main.get("captain")
	for b in bubbles:
		if who != null and typeof(b["who"]) == TYPE_OBJECT and is_instance_valid(b["who"]) and b["who"] == who:
			b["name"] = name
			b["text"] = text
			b["t"] = 0.0
			b["life"] = life
			b["kind"] = kind
			b["hold"] = hold
			b["held"] = 0.0
			return
	bubbles.append({"who": who, "at": who.global_position if who else Vector3.ZERO, "name": name, "text": text, "t": 0.0,
		"life": life, "kind": kind, "hold": hold})
	if bubbles.size() > 4:
		bubbles.pop_front()


## a big line in the middle of the screen (a death, a new day): it matters more than a toast
func headline(t: String, life := 4.5) -> void:
	_head = t
	_head_t = maxf(life, read_time(t) + 1.0)
	_head_life = _head_t


## Grigor NOTE 12-24 04:18Z (in the cave): "I didn't have time to read the message ... I need time to read them. Maybe
## a way to dismiss them by tapping them would work better." Every message stays as long as it takes to read slowly
## (a word every 0.4 s, 3 s at least, on top of what the caller asked), a newer one waits its turn instead of wiping
## it, and a tap on it lets it go.
static func read_time(t: String) -> float:
	return 3.0 + t.split(" ", false).size() * 0.4


var _toasts: Array = []                 # [text, seconds left, rect] newest last; up to 3 at once, none wipes another
var _toast_r := Rect2()                 # the newest one's box
var _head_life := 4.5


## did someone just say this in a bubble? (so the same words aren't toasted too)
func said_recently(t: String) -> bool:
	for b in bubbles:
		if String(b["text"]) == t:
			return true
	return false


## design system 12-24: the game's own "no" (no signal, nothing to use, nothing to do) is said by the nearest crew member
## who is out with him, in their words, or thought by the captain when he's alone. Returns who said it ("" = him).
const VOICE_R := 22.0


var _sig_was := true


func voice(crew_line: String, own_thought: String) -> String:
	var pl = main.get("play")
	var cr = pl.get("crew") if pl != null else null
	var cp: Vector3 = main.captain.global_position
	if cr != null:
		var best := ""
		var bd := VOICE_R
		for n in cr.members():
			var nd: Node3D = cr.node_of(n)
			if nd == null or not nd.is_visible_in_tree():
				continue
			var d := nd.global_position.distance_to(cp)
			if d < bd:
				bd = d
				best = n
		if best != "" and not bool(cr.get("quiet")):
			say(cr.node_of(best), best, crew_line, 3.5)
			return best
	say(main.captain, "", own_thought, 3.0, "thought")
	return ""


func toast(t: String, life := 3.0) -> void:
	var lt := maxf(life, read_time(t))
	if t.begins_with("Scan: ") or t.begins_with("Same spot"):
		_toasts = _toasts.filter(func(e): return not (String(e[0]).begins_with("Scan: ") or String(e[0]).begins_with("Same spot")))      # a new scan's answer takes the old one's place
	for e in _toasts:
		if e[0] == t:
			e[1] = maxf(float(e[1]), lt)     # the same words again: keep it up, don't flash it
			_toasts.erase(e)
			_toasts.append(e)
			_toast_sync()
			return
	_toasts.append([t, lt, Rect2()])
	if _toasts.size() > 3:
		_toasts.pop_front()
	_toast_sync()


func _toast_sync() -> void:
	if _toasts.is_empty():
		_toast_t = 0.0
		return
	_toast = _toasts[-1][0]
	_toast_t = _toasts[-1][1]


func _toast_tick(delta: float) -> void:
	if mining():
		return                             # they wait until his hands are free
	for e in _toasts:
		e[1] = float(e[1]) - delta
	_toasts = _toasts.filter(func(e): return float(e[1]) > 0.0)
	_toast_sync()


## a tap on a message: gone
func dismiss_toast(i := -1) -> void:
	if _toasts.is_empty():
		return
	_toasts[i][1] = minf(float(_toasts[i][1]), 0.15)
	_toast_sync()


# ------------------------------------------------------------------ drawing
func _draw_all() -> void:
	# night (22-06) and inside the cave: softer words and hairlines, the main button as an outline (link dark=0 off)
	var h: float = float(main.get("hour")) if main.get("hour") != null else 12.0
	var want_dark := (bool(main.get("in_cave_dark")) or h >= 21.5 or h < 5.5) and String(main.opts.get("dark", "1")) != "0"
	V3Style.set_dark(want_dark)
	if _bat == null:
		_bat = BatchScript.new(canvas)
	if String(main.opts.get("batch", "1")) == "0":
		_bat = canvas                        # link batch=0: straight onto the canvas (to compare)
	_draw_layers(_bat)
	if _bat.has_method("flush"):
		_bat.flush()


func _flush(c) -> void:
	if c.has_method("flush"):
		c.flush()


func _draw_layers(c) -> void:
	var vs := vsize()
	var pt := V3Style.unit
	if hidden_t > 0.0:
		return
	# readout (project rule: fps etc. top centre), small and quiet
	if readout != "" and not dial_open:
		var fs := V3Style.pt(9.5)
		# between the N beside the wrist device and the dial: too long for that = two lines
		var x0 := pt * 70
		var room := vs.x - pt * (116 if dial.wide else 84) - x0
		var lines: Array = [readout]
		if V3Style.text_size(readout, 9.5).x > room:
			var bits := readout.split(" · ")
			var half := int(ceil(bits.size() * 0.5))
			lines = [" · ".join(bits.slice(0, half)), " · ".join(bits.slice(half))]
		if readout2 != "":
			lines.append_array(Array(readout2.split("\n")))
		var ry := safe_top + V3Style.pt(12)
		for ln in lines:
			var w := V3Style.text_size(ln, 9.5).x
			var at := Vector2(clampf(vs.x * 0.5 - w * 0.5, x0, maxf(x0, x0 + room - w)), ry)
			V3Style.text(c, at + Vector2(0, pt), ln, 9.5, Color(0, 0, 0, 0.55))
			V3Style.text(c, at, ln, 9.5, V3Style.a(V3Style.TEXT, 0.78))
			ry += fs * 1.35
	if mining():
		hands().draw(c, get_process_delta_time())
		_flush(c)
	elif not talking():
		_draw_cones(c)
		_draw_goto(c)
		_draw_nav(c)
		scans.draw_live(c)
		_draw_marks(c)
		_draw_bubbles(c)                   # while someone talks to him the window holds the words
		_draw_status(c)
	if foot != null and not (squad != null and squad.cmd):
		foot.draw(c)
	if squad != null:
		squad.draw(c, get_process_delta_time())
	if holds != null:
		holds.draw(c)
	# buttons
	for b in _buttons:
		match b["kind"]:
			"square":
				_draw_device_btn(c, b)
			"ghost":
				var dn: bool = _btn_down.has(b["id"])
				V3Style.icon(c, b["icon"], b["c"] + Vector2(0, V3Style.pt(1)), 15, Color(0, 0, 0, 0.18))
				V3Style.icon(c, b["icon"], b["c"], 15, V3Style.a(V3Style.TEXT, 0.75 if dn else 0.32))
			"test":
				c.draw_circle(b["c"], b["r"], V3Style.a(V3Style.SMOKE, 0.85 if _btn_down.has(b["id"]) else 0.55))
				V3Style.icon(c, b["icon"], b["c"], 15, V3Style.AMBER if _btn_down.has(b["id"]) else V3Style.a(V3Style.TEXT, 0.85))
			"main":
				_draw_main(c, b)
			"small":
				_draw_small(c, b)
			"rocker":
				_draw_rocker(c, b)
			"alt":
				_draw_alt(c, b)
			"pedal":
				_draw_pedal(c, b)
			"pill":
				_draw_pill(c, b)
	if not talking():
		_draw_stick(c)
		_draw_hstick(c)
	if _ring_t > 0.01:
		_flush(c)                            # the ring covers what is under it
		_draw_ring(c)
	if talking():
		_flush(c)
		talk.draw(c)
	_flush(c)
	if stack_open:
		_draw_stack(c)
	if _head_t > 0.0 and _head != "":
		var ha := clampf(_head_t * 2.0, 0.0, 1.0) * clampf((_head_life - _head_t) * 4.0 + 0.2, 0.0, 1.0)
		var hw := vs.x - V3Style.pt(60)
		var hr := Rect2(Vector2(V3Style.pt(30), vs.y * 0.40), Vector2(hw, V3Style.pt(64)))
		c.draw_rect(Rect2(Vector2(0, hr.position.y - V3Style.pt(10)), Vector2(vs.x, hr.size.y + V3Style.pt(20))), Color(0.02, 0.02, 0.03, 0.55 * ha))
		var f := V3Style.font(500, 100.0, 0.0)
		var fs := int(round(V3Style.pt(17)))
		c.draw_multiline_string(f, Vector2(hr.position.x, hr.position.y + fs * 1.4), _head, HORIZONTAL_ALIGNMENT_CENTER, hw, fs, 3, V3Style.a(V3Style.TEXT, ha))
	_flush(c)
	var wrench := _buttons.any(func(b): return b["id"] == "test")
	var ty := safe_top + V3Style.pt(145 if wrench and not dial.wide else 58)      # (never on the wrench)
	if scans.sky_rect().size.x > 0.0:
		ty = maxf(ty, scans.sky_rect().end.y + V3Style.pt(6))
	var rails: bool = squad != null and squad.cmd and not squad.cards.is_empty()
	if rails:
		# Command's rails (12-26): toasts drop from under the title, between the faces and the squad's buttons
		ty = maxf(squad.title_r.end.y, squad.detail_r.end.y) + V3Style.pt(8)
	var tx0 := V3Style.pt(30)
	var tx1 := vs.x - V3Style.pt(30)
	if tester.open and tester.wide():      # sideways the menu has the right side: what it says goes beside it
		tx1 = tester.sheet().position.x - V3Style.pt(30)
	if not rails and dial.shown:
		# clear of the dial (12-31): under it on an upright phone, beside it sideways
		if dial.wide:
			tx0 = dial.panel.end.x + V3Style.pt(10) if dial.open else V3Style.pt(130)
			tx1 = vs.x - V3Style.pt(162 if wrench else 130)
		else:
			ty = dial.panel.end.y + V3Style.pt(8) if dial.open else maxf(ty if wrench else 0.0, dial.rect().end.y + V3Style.pt(6))
			if dial.open:
				tx0 = V3Style.pt(88)              # (test builds: NOTE stands to the left there)
	var up := false
	for ti in range(_toasts.size() - 1 if not mining() else -1, -1, -1):          # newest at the top, older ones below it
		var e: Array = _toasts[ti]
		var al := clampf(float(e[1]) * 3.0, 0.0, 1.0)
		var f := V3Style.font(400, 100.0, 0.0)
		var fs := int(round(V3Style.pt(12)))
		var maxw := vs.x - V3Style.pt(136) if rails else tx1 - tx0
		var tsz := f.get_multiline_string_size(String(e[0]), HORIZONTAL_ALIGNMENT_CENTER, maxw - V3Style.pt(24), fs)
		var tw := minf(tsz.x + V3Style.pt(28), maxw)
		var h := tsz.y + V3Style.pt(16)
		var r := Rect2(Vector2((tx0 + tx1) * 0.5 - tw * 0.5, ty - (h if up else 0.0)), Vector2(tw, h))
		e[2] = r
		if ti == _toasts.size() - 1:
			_toast_r = r
		V3Style.panel(c, r, V3Style.a(V3Style.SMOKE, 0.88 * al), V3Style.a(V3Style.HAIRLINE, al), 6)
		c.draw_multiline_string(f, Vector2(r.position.x + V3Style.pt(12), r.position.y + V3Style.pt(8) + fs * 0.95), String(e[0]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - V3Style.pt(24), fs, -1, V3Style.a(V3Style.TEXT, al))
		ty += (-(h + V3Style.pt(6)) if up else h + V3Style.pt(6))


func _draw_device_btn(c, b: Dictionary) -> void:
	var r := Rect2(b["c"] - Vector2(b["r"], b["r"]), Vector2(b["r"], b["r"]) * 2.0)
	var down: bool = _btn_down.has("device") or device.is_open()
	V3Style.panel(c, r, V3Style.a(V3Style.GLASS if down else V3Style.SMOKE, 0.82), V3Style.a(V3Style.HAIRLINE, 0.95), 7)
	V3Style.icon(c, "device", b["c"], 17, V3Style.AMBER if down else V3Style.TEXT)
	# the body needs him (thirst, cold, bleeding ...): the device glows
	if device.warn() and not device.is_open():
		var gl := snappedf(0.45 + 0.35 * sin(_t * 3.0), 0.1)
		c.draw_style_box(V3Style.box(Color(0, 0, 0, 0), V3Style.a(V3Style.DANGER, gl), 9, 2.0), r.grow(V3Style.pt(3)))
	# something new on the device: a small amber dot
	if device.has_news() and not device.is_open():
		c.draw_circle(r.position + Vector2(r.size.x - V3Style.pt(4), V3Style.pt(4)), V3Style.pt(3.5), V3Style.AMBER)
	# north (Grigor 12-21 NOTE "I need a way to tell where north is"): the game's north is screen up, on the map too.
	# A small N with an up tick beside the device button says so.
	var nx := r.end.x + V3Style.pt(9)
	var ny := r.position.y + V3Style.pt(4)
	var tick := PackedVector2Array([Vector2(nx - V3Style.pt(3.5), ny + V3Style.pt(4)), Vector2(nx, ny), Vector2(nx + V3Style.pt(3.5), ny + V3Style.pt(4))])
	c.draw_polyline(tick, Color(0, 0, 0, 0.5), maxf(2.0, V3Style.pt(2.6)))
	c.draw_polyline(tick, V3Style.a(V3Style.TEXT, 0.85), maxf(1.0, V3Style.pt(1.3)))
	V3Style.caps(c, Vector2(nx - V3Style.pt(6), ny + V3Style.pt(15)), "N", 8, Color(0, 0, 0, 0.55), HORIZONTAL_ALIGNMENT_CENTER, V3Style.pt(12), 600)
	V3Style.caps(c, Vector2(nx - V3Style.pt(6), ny + V3Style.pt(14)), "N", 8, V3Style.a(V3Style.TEXT, 0.9), HORIZONTAL_ALIGNMENT_CENTER, V3Style.pt(12), 600)


func _draw_main(c, b: Dictionary) -> void:
	var down := _btn_down.has(b["id"])
	var off: bool = b.get("off", false)
	var col := V3Style.AMBER_DOWN if down else V3Style.AMBER
	if off:
		col = V3Style.GLASS
	var cc: Vector2 = b["c"]
	var r: float = b["r"]
	var dk := V3Style.dark and not off
	c.draw_circle(cc + Vector2(0, V3Style.pt(2)), r + V3Style.pt(1), Color(0, 0, 0, 0.28))
	if dk:
		# night / cave: an outline on smoke instead of a bright amber disc
		c.draw_circle(cc, r, V3Style.a(V3Style.SMOKE if not down else V3Style.GLASS, V3Style.GLASS_OVER))
		c.draw_arc(cc, r - V3Style.pt(1), 0, TAU, 48, V3Style.DARK_MAIN, maxf(1.5, V3Style.pt(2)), true)
	else:
		c.draw_circle(cc, r, V3Style.a(col, 0.96 if not off else 0.75))
		c.draw_arc(cc, r + V3Style.pt(4), 0, TAU, 48, V3Style.a(V3Style.AMBER if not off else V3Style.HAIRLINE, 0.7), maxf(1.0, V3Style.pt(1.5)), true)
	if b.get("busy", false):
		# boarding / climbing in: a slow turning arc round the button (tap = stop)
		var a0 := fmod(_t * 3.2, TAU)
		c.draw_arc(cc, r + V3Style.pt(4), a0, a0 + PI * 0.6, 24, V3Style.SMOKE, maxf(2.0, V3Style.pt(3)), true)
	V3Style.icon(c, b["icon"], cc - Vector2(0, V3Style.pt(6)), 22, (V3Style.DARK_MAIN if dk else V3Style.SMOKE) if not off else V3Style.DIM_TEXT)
	var scn: bool = b["id"] == "r_fire" and main.rover.tool == "scan"
	if scn:
		scans.draw_charge(c, cc, r + V3Style.pt(4))
	if not off and not down and (scn or holds != null and holds.main_has_more()):
		V3Style.hold_mark(c, cc, r)
	V3Style.caps_fit(c, Vector2(cc.x - r + V3Style.pt(4), cc.y + V3Style.pt(17)), String(b["label"]), 10, (V3Style.DARK_MAIN if dk else V3Style.SMOKE) if not off else V3Style.DIM_TEXT,
		r * 2.0 - V3Style.pt(8), 700)


func _draw_small(c, b: Dictionary) -> void:
	var down := _btn_down.has(b["id"])
	var off: bool = b.get("off", false)
	var cc: Vector2 = b["c"]
	var r: float = b["r"]
	c.draw_circle(cc + Vector2(0, V3Style.pt(1.5)), r + V3Style.pt(1), Color(0, 0, 0, 0.25))
	c.draw_circle(cc, r, V3Style.a(V3Style.GLASS if down else V3Style.SMOKE, 0.86))
	c.draw_arc(cc, r, 0, TAU, 40, V3Style.a(V3Style.AMBER if down else V3Style.HAIRLINE, 0.95), maxf(1.0, V3Style.pt(1)), true)
	var ic := V3Style.DIM_TEXT if off else (V3Style.AMBER if down else V3Style.TEXT)
	var two := String(b["label"]).get_slice(": ", String(b["label"]).get_slice_count(": ") - 1).contains(" ")
	V3Style.icon(c, b["icon"], cc - Vector2(0, V3Style.pt(9 if two else 6)), 16, V3Style.a(ic, 0.5 if off else 1.0))
	var lb := String(b["label"])
	if lb.contains(": "):
		lb = lb.get_slice(": ", 1)               # "SQUAD: SUPPRESS" -> "SUPPRESS": the group shows round it already
	# inside the ring (Grigor's recording 12-24: GEAR UP, RAMP DOWN, ENGINES OFF spilled out): the chord at the label's
	# height is the room; caps_fit narrows the letters (never smaller type) until it fits
	var lc := V3Style.a(ic, 0.5 if off else 0.95)
	var ly := V3Style.pt(11)
	var room := 2.0 * sqrt(maxf(r * r - ly * ly, 0.0)) - V3Style.pt(4)
	var words := lb.split(" ", false)
	if words.size() >= 2 and V3Style.font(600, 88.0, 0.0).get_string_size(lb.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1,
			int(round(V3Style.pt(V3Style.size_of(10))))).x > room:
		# too long for one line even a little narrowed: two short lines (RAMP / DOWN) beat squeezed letters
		var l1 := V3Style.pt(8)
		var l2 := V3Style.pt(18)
		var room1 := 2.0 * sqrt(maxf(r * r - l1 * l1, 0.0)) - V3Style.pt(4)
		var room2 := 2.0 * sqrt(maxf(r * r - l2 * l2, 0.0)) - V3Style.pt(4)
		V3Style.caps_fit(c, Vector2(cc.x - room1 * 0.5, cc.y + l1), words[0], 10, lc, room1, 600)
		V3Style.caps_fit(c, Vector2(cc.x - room2 * 0.5, cc.y + l2), " ".join(words.slice(1)), 10, lc, room2, 600)
	else:
		V3Style.caps_fit(c, Vector2(cc.x - room * 0.5, cc.y + ly), lb, 10, lc, room, 600)


func _draw_rocker(c, b: Dictionary) -> void:
	var r: Rect2 = b["rect"]
	var half := r.size.y * 0.5
	var top := Rect2(r.position, Vector2(r.size.x, half))
	var bot := Rect2(r.position + Vector2(0, half), Vector2(r.size.x, half))
	V3Style.panel(c, r.grow(V3Style.pt(1)), Color(0, 0, 0, 0.22), Color(0, 0, 0, 0.0001), 26)
	V3Style.panel(c, r, V3Style.a(V3Style.SMOKE, V3Style.GLASS_OVER), V3Style.a(V3Style.HAIRLINE, 0.95), 26)
	if rocker > 0.0:
		c.draw_style_box(V3Style.box(V3Style.a(V3Style.AMBER, 0.9), Color(0, 0, 0, 0), 26), top.grow_individual(-V3Style.pt(3), -V3Style.pt(3), -V3Style.pt(3), -V3Style.pt(1)))
	elif rocker < 0.0:
		c.draw_style_box(V3Style.box(V3Style.a(V3Style.AMBER, 0.9), Color(0, 0, 0, 0), 26), bot.grow_individual(-V3Style.pt(3), -V3Style.pt(1), -V3Style.pt(3), -V3Style.pt(3)))
	c.draw_line(Vector2(r.position.x + V3Style.pt(10), r.get_center().y), Vector2(r.end.x - V3Style.pt(10), r.get_center().y), V3Style.a(V3Style.HAIRLINE, 0.9), maxf(1.0, V3Style.pt(1)))
	V3Style.icon(c, "up", top.get_center() - Vector2(0, V3Style.pt(6)), 18, V3Style.SMOKE if rocker > 0.0 else V3Style.TEXT)
	V3Style.caps(c, Vector2(top.position.x, top.get_center().y + V3Style.pt(14)), "CLIMB", 7, V3Style.SMOKE if rocker > 0.0 else V3Style.DIM_TEXT, HORIZONTAL_ALIGNMENT_CENTER, top.size.x, 600)
	V3Style.icon(c, "down", bot.get_center() + Vector2(0, V3Style.pt(4)), 18, V3Style.SMOKE if rocker < 0.0 else V3Style.TEXT)
	V3Style.caps(c, Vector2(bot.position.x, bot.get_center().y - V3Style.pt(9)), "DESCEND", 7, V3Style.SMOKE if rocker < 0.0 else V3Style.DIM_TEXT, HORIZONTAL_ALIGNMENT_CENTER, bot.size.x, 600)
	# height beside it (left), the one flight number he needs
	var alt: int = int(round(main.flight.alt))
	var s := "%d" % alt
	var ax := r.position.x - V3Style.pt(8)
	var ay := r.get_center().y
	var w := V3Style.text_size(s, 20, 500).x
	V3Style.text(c, Vector2(ax - w, ay + V3Style.pt(1)), s, 20, Color(0, 0, 0, 0.5), HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
	V3Style.text(c, Vector2(ax - w, ay), s, 20, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
	var lw := V3Style.caps_width("M ALT", 7.5)
	V3Style.caps(c, Vector2(ax - lw, ay + V3Style.pt(13)), "M ALT", 7.5, Color(0, 0, 0, 0.5))
	V3Style.caps(c, Vector2(ax - lw, ay + V3Style.pt(12)), "M ALT", 7.5, V3Style.DIM_TEXT)


## Grigor 12-31: driving the rover, a faint wedge on the stick behind her: thumb inside it = she backs straight, no turn
func _draw_back_cone(c, o: Vector2, R: float) -> void:
	var rv = main.get("rover")
	if rv == null or not bool(rv.get("driving")) or not bool(rv.get("directional")) or bool(rv.get("lever_mode")) or not bool(rv.get("back_cone_on")):
		return
	var cam: Camera3D = main.rig.camera
	var r := Vector3(cam.global_basis.x.x, 0, cam.global_basis.x.z).normalized()
	var u := Vector3(-cam.global_basis.z.x, 0, -cam.global_basis.z.z).normalized()
	var h: float = float(rv.get("heading")) + PI
	var tail := Vector3(cos(h), 0, -sin(h))
	var a := atan2(-tail.dot(u), tail.dot(r))           # screen angle (y down) of straight back
	var w: float = rv.BACK_CONE
	var pts := PackedVector2Array([o])
	for i in 9:
		var t := a - w + 2.0 * w * i / 8.0
		pts.append(o + Vector2(cos(t), sin(t)) * R)
	var on := bool(rv.get("in_back_cone"))
	c.draw_colored_polygon(pts, V3Style.a(V3Style.AMBER if on else V3Style.TEXT, 0.22 if on else 0.09))
	c.draw_arc(o, R, a - w, a + w, 12, V3Style.a(V3Style.AMBER if on else V3Style.TEXT, 0.8 if on else 0.4), maxf(1.5, V3Style.pt(2)), true)


func _draw_stick(c) -> void:
	var R := stick_radius()
	var flying: bool = main.flight.phase == "air" and main.core != null and (not main.core.directional or main.core.mode == "flight")
	if driving():
		_draw_steer(c, R)
		return
	if stick_on and steer_hidden:
		# Chill: steering with an unseen stick, only a faint dot where the finger first landed (V2)
		c.draw_arc(stick_o, V3Style.pt(7), 0, TAU, 20, V3Style.a(V3Style.TEXT, 0.35), maxf(1.0, V3Style.pt(1.2)), true)
		return
	if not stick_on and foot != null and foot.action():
		return                               # Action: the two thumb rings are drawn with the bar (v3_foot.gd)
	if not stick_on and _ctl() != null and _ctl().taps_go() and _ctl().mover() != "air":
		# tap-to-go: no stick ring, just the word until he has tapped somewhere
		if not _ctl().used and not _ctl().hint_done and not ring_open and not device.is_open() and not (squad != null and squad.cmd) and not main.get("aboard_parked"):
			var vs0 := vsize()
			_ctl().hint_seen(get_process_delta_time())
			var al0 := (0.55 + 0.25 * sin(_t * 2.4)) * clampf((_ctl().HINT_S - _ctl().hint_t) / 2.0, 0.0, 1.0)
			var hy := V3Style.pt(150) if main.flight.phase == "air" else V3Style.pt(72)     # above the flight pills
			V3Style.caps(c, Vector2(0, vs0.y - safe_bottom - hy), "TAP TO WALK · DOUBLE TAP TO RUN · HOLD FOR ACTIONS" if _ctl().mover() == "foot" else "TAP THE LAND TO GO THERE", 8, V3Style.a(V3Style.TEXT, 0.7 * al0), HORIZONTAL_ALIGNMENT_CENTER, vs0.x)
		return
	if not stick_on:
		# until he first uses it: a quiet ring where a left thumb naturally lands, with a word
		if stick_used or ring_open or device.is_open() or (_ctl() != null and _ctl().hint_done):
			return
		var vs := vsize()
		var o := Vector2(side + V3Style.pt(36) + R, vs.y - safe_bottom - V3Style.pt(40) - R)
		if _ctl() != null:
			_ctl().hint_seen(get_process_delta_time())
		var al := (0.55 + 0.25 * sin(_t * 2.4)) * (clampf((_ctl().HINT_S - _ctl().hint_t) / 2.0, 0.0, 1.0) if _ctl() != null else 1.0)
		c.draw_circle(o, R, Color(0.11, 0.125, 0.14, 0.22 * al))
		c.draw_arc(o, R, 0, TAU, 64, V3Style.a(V3Style.TEXT, 0.35 * al), maxf(1.0, V3Style.pt(1)), true)
		c.draw_circle(o, V3Style.pt(17), V3Style.a(V3Style.TEXT, 0.16 * al))
		V3Style.caps(c, Vector2(o.x - R, o.y + R + V3Style.pt(16)), "DRAG TO FLY" if flying else "DRAG TO MOVE", 8, V3Style.a(V3Style.TEXT, 0.6 * al), HORIZONTAL_ALIGNMENT_CENTER, R * 2.0)
		return
	var o2 := stick_o
	c.draw_circle(o2, R, Color(0.11, 0.125, 0.14, 0.34))
	c.draw_arc(o2, R, 0, TAU, 64, V3Style.a(V3Style.TEXT, 0.5), maxf(1.0, V3Style.pt(1.2)), true)
	# ticks: in flight forward is marked (up = along her nose) and the sides turn
	if flying:
		c.draw_line(o2 + Vector2(0, -R - V3Style.pt(3)), o2 + Vector2(0, -R + V3Style.pt(6)), V3Style.a(V3Style.AMBER, 0.9), maxf(1.0, V3Style.pt(2)))
		c.draw_arc(o2, R + V3Style.pt(5), PI * 0.85, PI * 1.15, 10, V3Style.a(V3Style.TEXT, 0.5), maxf(1.0, V3Style.pt(1.2)), true)
		c.draw_arc(o2, R + V3Style.pt(5), -PI * 0.15, PI * 0.15, 10, V3Style.a(V3Style.TEXT, 0.5), maxf(1.0, V3Style.pt(1.2)), true)
	else:
		for k in 4:
			var a := PI * 0.5 * k
			var d := Vector2(cos(a), sin(a))
			c.draw_line(o2 + d * (R - V3Style.pt(5)), o2 + d * (R + V3Style.pt(2)), V3Style.a(V3Style.TEXT, 0.4), maxf(1.0, V3Style.pt(1)))
		# run ring: past it he runs
		c.draw_arc(o2, R * 0.88, 0, TAU, 48, V3Style.a(V3Style.TEXT, 0.12), maxf(1.0, V3Style.pt(1)), true)
		_draw_back_cone(c, o2, R)
	var kp := o2 + stick_v * R
	var full := stick_v.length() > 0.85
	c.draw_circle(kp, V3Style.pt(21), V3Style.a(V3Style.AMBER if full and not flying else V3Style.TEXT, 0.42))
	c.draw_arc(kp, V3Style.pt(21), 0, TAU, 40, V3Style.a(V3Style.TEXT, 0.85), maxf(1.0, V3Style.pt(1.2)), true)


func _draw_ring(c) -> void:
	var al := _ring_t
	var vs := vsize()
	c.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.02, 0.02, 0.03, 0.28 * al))
	var spots := _ring_spots()
	var R := _ring_r()
	c.draw_arc(ring_at, R * (0.6 + 0.4 * _ring_t), 0, TAU, 64, V3Style.a(V3Style.HAIRLINE, 0.6 * al), maxf(1.0, V3Style.pt(1)), true)
	var title: String = main.target_name(ring_target) if main.has_method("target_name") else ring_target
	V3Style.caps(c, Vector2(ring_at.x - R, ring_at.y + V3Style.pt(4)), title, 10, V3Style.a(V3Style.TEXT, al), HORIZONTAL_ALIGNMENT_CENTER, R * 2.0, 600)
	for k in spots.size():
		var it: Dictionary = ring_items[k]
		var p: Vector2 = spots[k]
		var r := V3Style.pt(24)
		var amber: bool = it.get("main", false)
		c.draw_circle(p + Vector2(0, V3Style.pt(1.5)), r + V3Style.pt(1), Color(0, 0, 0, 0.3 * al))
		c.draw_circle(p, r, V3Style.a(V3Style.AMBER if amber else V3Style.SMOKE, 0.94 * al))
		c.draw_arc(p, r, 0, TAU, 40, V3Style.a(V3Style.AMBER if amber else V3Style.HAIRLINE, al), maxf(1.0, V3Style.pt(1)), true)
		V3Style.icon(c, it.get("icon", "more"), p, 16, V3Style.a(V3Style.SMOKE if amber else V3Style.TEXT, al * (0.45 if it.get("dim", false) else 1.0)))      # dim: not here (a tap says where)
		# Grigor NOTE 12-26 05:04Z (the wreck hatch ring): "The full text isn't readable for the options". The words sat
		# across the lower half of the button and spilled past its edge (dark letters off the amber disc, lost on the
		# ground). Now the button carries only its icon and the words get their own small dark plate just outside it,
		# on the side away from the ring's middle (above for the top half, below for the rest), kept on screen.
		var lb := String(it.get("label", ""))
		if lb != "":
			var lr := ring_label_rect(p, r, lb)
			V3Style.panel(c, lr, V3Style.a(V3Style.SMOKE, 0.9 * al), V3Style.a(V3Style.AMBER if amber else V3Style.HAIRLINE, 0.8 * al), 8)
			var tw := V3Style.caps_width(lb, 8, 650)
			if tw + V3Style.pt(14) <= lr.size.x + 0.5:
				V3Style.caps(c, Vector2(lr.position.x, lr.get_center().y + V3Style.pt(3)), lb, 8, V3Style.a(V3Style.AMBER if amber else V3Style.TEXT, al), HORIZONTAL_ALIGNMENT_CENTER, lr.size.x, 650)
			else:                          # a long one narrows its letters to fit, never smaller type, never cut
				V3Style.caps_fit(c, Vector2(lr.position.x + V3Style.pt(6), lr.get_center().y + V3Style.pt(3)), lb, 8, V3Style.a(V3Style.AMBER if amber else V3Style.TEXT, al), lr.size.x - V3Style.pt(12), 650)


## the widest a ring button's words may be (longer ones narrow their letters)
func _rlm() -> float:
	return V3Style.pt(110)


## where a ring button's words go: a plate just outside the button, away from the ring's middle, on screen
func ring_label_rect(p: Vector2, r: float, lb: String) -> Rect2:
	var w := minf(V3Style.caps_width(lb, 8, 650) + V3Style.pt(14), _rlm())
	var h := V3Style.pt(17)
	var gap := V3Style.pt(3)
	var vs := vsize()
	var d := (p - ring_at).normalized() if p.distance_to(ring_at) > 1.0 else Vector2(0, 1)
	if absf(d.x) > 0.3:                    # (12-30: 0.6 put two words side by side under a ring of 7 or 9, over each other)
		# a button at the ring's side: its words beside it, outward (if the screen edge allows, else under it)
		var room := (vs.x - V3Style.pt(4)) - (p.x + r + gap) if d.x > 0.0 else (p.x - r - gap) - V3Style.pt(4)
		if room >= V3Style.pt(60):
			var ww := minf(w, room)               # a tight edge narrows the letters (caps_fit), never cuts them
			var sx := p.x + r + gap if d.x > 0.0 else p.x - r - gap - ww
			return Rect2(sx, p.y - h * 0.5, ww, h)
	var up := d.y < 0.0
	var y := p.y - r - gap - h if up else p.y + r + gap
	var x := clampf(p.x - w * 0.5, V3Style.pt(4), vs.x - w - V3Style.pt(4))
	return Rect2(x, y, w, h)


func _draw_bubbles(c) -> void:
	if ring_open:
		return                             # talk sat on the ring's buttons (polish 12-22); it is back when the ring shuts
	var placed: Array[Rect2] = []
	for b in bubbles:
		var wv = b["who"]
		var who: Node3D = null
		if typeof(wv) == TYPE_OBJECT:
			if not is_instance_valid(wv):
				continue
			who = wv
		var at: Vector3 = who.global_position if who else b["at"]
		var cam: Camera3D = main.rig.camera
		if cam.is_position_behind(at):
			continue
		var head := cam.unproject_position(at + Vector3(0, 2.2, 0))
		if not Rect2(Vector2.ZERO, vsize()).grow(-V3Style.pt(4)).has_point(head):
			continue                       # the speaker is off screen: no bubble pinned to a corner over the buttons
		var al := clampf(b["t"] * 6.0, 0.0, 1.0) * clampf((b["life"] - b["t"]) * 2.5, 0.0, 1.0)
		var maxw := V3Style.pt(190)
		var fs := int(round(V3Style.pt(V3Style.size_of(12))))
		var f := V3Style.font(400, 100.0, 0.0)
		var tsz := f.get_multiline_string_size(b["text"], HORIZONTAL_ALIGNMENT_LEFT, maxw - V3Style.pt(20), fs)
		var nw: float = V3Style.caps_width(b["name"], 7.5) if b["name"] != "" else 0.0
		var w: float = maxf(tsz.x, nw) + V3Style.pt(20)
		var h: float = tsz.y + V3Style.pt(14) + (V3Style.pt(13) if b["name"] != "" else 0.0)
		var r := Rect2(Vector2(head.x - w * 0.5, head.y - h - V3Style.pt(10)), Vector2(w, h))
		var vs := vsize()
		r.position.x = clampf(r.position.x, V3Style.pt(8), vs.x - w - V3Style.pt(8))
		r.position.y = clampf(r.position.y, dial.panel.end.y + V3Style.pt(4) if dial_open and not dial.wide else safe_top + V3Style.pt(54), vs.y - h - V3Style.pt(8))
		for q in placed:
			if q.intersects(r):
				r.position.y = q.position.y - h - V3Style.pt(6)
		placed.append(r)
		var thought: bool = b["kind"] == "thought"
		var fill := V3Style.a(V3Style.SMOKE, 0.9 * al)
		var line := V3Style.a(V3Style.TEAL if thought else V3Style.HAIRLINE, al)
		V3Style.panel(c, r, fill, line, 7)
		# the tail: a small wedge down to the head (thoughts: two little dots instead)
		var tx := clampf(head.x, r.position.x + V3Style.pt(10), r.end.x - V3Style.pt(10))
		if thought:
			c.draw_circle(Vector2(tx, r.end.y + V3Style.pt(5)), V3Style.pt(2.6), line)
			c.draw_circle(Vector2(tx + V3Style.pt(2), r.end.y + V3Style.pt(11)), V3Style.pt(1.6), line)
		else:
			var tri := PackedVector2Array([Vector2(tx - V3Style.pt(6), r.end.y - 1), Vector2(tx + V3Style.pt(6), r.end.y - 1), Vector2(tx, r.end.y + V3Style.pt(8))])
			c.draw_colored_polygon(tri, fill)
			c.draw_line(tri[0] + Vector2(0, 1), tri[2], line, maxf(1.0, V3Style.pt(1)))
			c.draw_line(tri[1] + Vector2(0, 1), tri[2], line, maxf(1.0, V3Style.pt(1)))
		var y := r.position.y + V3Style.pt(7)
		if b["name"] != "":
			V3Style.caps(c, Vector2(r.position.x + V3Style.pt(10), y + V3Style.pt(8)), b["name"], 7.5, V3Style.a(V3Style.TEAL_LINE, al), HORIZONTAL_ALIGNMENT_LEFT, -1, 600)   # names teal: amber is only for what you press
			y += V3Style.pt(13)
		c.draw_multiline_string(f, Vector2(r.position.x + V3Style.pt(10), y + fs * 0.95), b["text"], HORIZONTAL_ALIGNMENT_LEFT,
			maxw - V3Style.pt(20), fs, -1, V3Style.a(V3Style.TEXT, al))


# ------------------------------------------------------------------ floating icons (the interaction standard)
## every usable thing near him wears a small icon (same size for all); faint while out of reach, lit in reach;
## a tap opens its ring. People, crates, the job board, finds, fixes, ropes, lamps, raiders who gave up ...
const MARK_MAX := 6
## one of the ship's systems he isn't standing at (V3ShipSys): he walks over to it, and its menu opens there
func _ship_mark_tap(key: String) -> bool:
	if key.begins_with("city_") and main.city != null:
		if main.city.near(key):
			return false
		main.city.go(key)
		return true
	if key.begins_with("deck_") and main.sk.decks != null:
		if main.sk.decks.near(key):
			return false
		main.sk.decks.go(key)
		return true
	var w = main.play.wear if main.get("play") != null else null
	if not key.begins_with("sys_") or w == null:
		return false
	if w.near(key.substr(4)):
		if not w.by.has(key.substr(4)) or main.play.kit.working != "":
			return false
		w.check(key.substr(4))                 # one of her systems: straight to the machine
		return true
	var says: String = w.go(key.substr(4))
	if says != "":
		toast(says)
	return true


## tapping a crew member's mark outside Command picks them, the same as tapping Rook: tap the land to send them, him
## to call them, tap them again for a word (Grigor NOTE 12-25 07:28Z "I should be able to do the same for each member.
## I should only see the options when I long press")
func _crew_mark_tap(key: String) -> bool:
	if not key.begins_with("crew_") or squad == null or squad.cmd:
		return false
	var n := key.substr(5)
	var nd: Node3D = null
	for m in main.ui_markers():
		if String(m["key"]) == key:
			nd = m.get("node")
			break
	if nd == null:
		return false
	if not squad.live_tap_member(n, nd) and main.has_method("_crew_talk"):
		main._crew_talk(n, nd)
	return true


func _mark_hit(p: Vector2) -> String:
	if ring_open or stack_open or device.is_open():
		return ""
	var best := V3Style.pt(22)              # the nearest one: two marks can stand closer than two fingertips
	var hit := ""
	for m in _marks_drawn:
		if m[3] and p.distance_to(m[1]) < best:
			best = p.distance_to(m[1])
			hit = m[0]
	return hit


## SCAN lights up what you can use (design system 12-24, "what can I use?" B): for LIT_S seconds every usable thing in
## view shows its icon and name, and the rest of the world dims round them; then the quiet marks come back.
const LIT_S := 4.0
const LIT_MAX := 16
const LIT_SHADER := """
shader_type canvas_item;
uniform vec4 holes[16];
uniform int n = 0;
uniform vec2 size = vec2(400.0, 800.0);
uniform float amt = 0.0;
void fragment() {
	vec2 p = UV * size;
	float keep = 0.0;
	for (int i = 0; i < 16; i++) {
		if (i >= n) break;
		vec2 d = (p - holes[i].xy) / holes[i].zw;
		keep = max(keep, 1.0 - smoothstep(0.75, 1.0, length(d)));
	}
	COLOR = vec4(0.055, 0.067, 0.078, 0.62 * amt * (1.0 - keep));
}
"""
var lit_t := -100.0
var lit_at := Vector2.ZERO            # where that scan was made, and how far it reached (m)
var lit_r := INF
var _lit_dim: ColorRect


func light_up(at := Vector2.ZERO, r := INF) -> void:
	lit_t = _t
	lit_at = at
	lit_r = r


func lit_amount() -> float:
	var e := _t - lit_t
	if e < 0.0 or e > LIT_S:
		return 0.0
	return minf(1.0, minf(e / 0.25, (LIT_S - e) / 0.6))


func _draw_lit(c) -> bool:
	var amt := lit_amount()
	if _lit_dim != null:
		_lit_dim.visible = amt > 0.0
	if amt <= 0.0:
		return false
	var cam: Camera3D = main.rig.camera
	var vs := vsize()
	var holes: Array[Vector4] = []
	var pt := V3Style.unit
	for m in main.ui_markers():
		if holes.size() >= LIT_MAX:
			break
		var key := String(m["key"])
		if key.begins_with("crew_"):
			continue
		var pos: Vector3 = m["pos"]
		if Vector2(pos.x, pos.z).distance_to(lit_at) > lit_r or cam.is_position_behind(pos):
			continue
		var sp := cam.unproject_position(pos)
		if not Rect2(Vector2.ZERO, vs).grow(pt * 20).has_point(sp):
			continue
		var foot := cam.unproject_position(pos - Vector3(0, 1.0, 0))
		var hgt := maxf(pt * 30, absf(foot.y - sp.y) * 1.4)
		holes.append(Vector4(sp.x, (sp.y + foot.y) * 0.5, hgt * 1.3, hgt * 1.1))
		var nm := String(m.get("name", m.get("title", "")))
		if nm == "":
			var its: Array = m.get("items", [])
			nm = String(its[0].get("label", "")) if not its.is_empty() and its[0] is Dictionary else ""
		var ic := _mark_icon(String(m.get("icon", "more")))
		var top := sp - Vector2(0, pt * 6)
		for o in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			V3Style.icon(c, ic, top + o * maxf(1.0, pt * 0.9), 14, V3Style.a(V3Style.SMOKE, 0.9 * amt))
		V3Style.icon(c, ic, top, 14, V3Style.a(V3Style.TEXT, amt))
		if nm != "":
			var w := V3Style.caps_width(nm, 12, 600)
			var at := Vector2(top.x - w * 0.5, top.y + pt * 20)
			for o in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				V3Style.caps(c, at + o * maxf(1.0, pt), nm, 12, V3Style.a(V3Style.SMOKE, 0.9 * amt), HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
			V3Style.caps(c, at, nm, 12, V3Style.a(V3Style.TEXT, amt), HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
	if _lit_dim != null:
		var sm := _lit_dim.material as ShaderMaterial
		var arr := []
		for hv in holes:
			arr.append(hv)
		while arr.size() < LIT_MAX:
			arr.append(Vector4(-999, -999, 1, 1))
		sm.set_shader_parameter("holes", arr)
		sm.set_shader_parameter("n", holes.size())
		sm.set_shader_parameter("size", vs)
		sm.set_shader_parameter("amt", amt)
	return true


func _draw_marks(c) -> void:
	_marks_drawn.clear()
	_stack_groups.clear()
	if not main.has_method("ui_markers") or ring_open or stack_open:
		if _lit_dim != null:
			_lit_dim.visible = false
		return
	var lit := _draw_lit(c)
	var cam: Camera3D = main.rig.camera
	var cp: Vector3 = main.captain.global_position
	var r := V3Style.pt(13)
	var placed: Array[Vector2] = []
	var folded := _fold_marks(c, cam, cp, r)
	for m in main.ui_markers():
		if _marks_drawn.size() >= MARK_MAX and not m.has("tone"):
			continue
		if folded.has(String(m["key"])):
			continue
		var pos: Vector3 = m["pos"]
		var reach: float = float(m.get("r", 4.0))
		var d := Vector2(pos.x - cp.x, pos.z - cp.z).length()
		if d > reach * 2.2 and not m.has("tone") or cam.is_position_behind(pos):
			continue
		var near := d <= reach + 0.3
		if String(m["key"]).begins_with("crew_"):
			# crew wear no icon over their heads (Grigor 12-22): the person is the button, tap them
			_marks_drawn.append([m["key"], cam.unproject_position(pos - Vector3(0, 1.1, 0)), r, near])
			continue
		var sp := cam.unproject_position(pos)
		for q in placed:
			if q.distance_to(sp) < r * 2.2:
				sp.x = q.x + r * 2.4
		placed.append(sp)
		if m.has("tone"):
			V3ShipMarks.draw(c, m, sp, near)
			_marks_drawn.append([m["key"], sp, r, true])
			continue
		if lit:
			_marks_drawn.append([m["key"], sp, r, near])       # lit: its name is up already, keep it tappable
			continue
		var al := 1.0 if near else clampf(1.0 - (d - reach) / (reach * 1.2), 0.45, 0.8)    # (12-26: was 0.25..0.6, too faint)
		if not near:
			_mark_in.erase(String(m["key"]))
		if not near and mark_style != "badge":
			# Grigor 12-24 05:30Z: "the icons for searching stuff are a little bit too intrusive". Out of reach the
			# thing only catches the light (glint) or carries a small mark on the ground (tick); the badge with its
			# icon comes up once he's close enough to use it.
			_quiet_mark(c, sp, cam.unproject_position(pos - Vector3(0, 1.0, 0)), al, String(m["key"]))
			_marks_drawn.append([m["key"], sp, r, near])
			continue
		if mark_style != "badge":
			# in reach: just the small icon with a soft shadow, no disc (it reads, it doesn't shout)
			# Grigor NOTE 12-26 04:43Z (Halden, 22:00): "a bit small and hard to notice in certain light and background
			# color". Still no disc with a rim, but: 13 pt (was 10), a soft dark pad behind it that parts it from any
			# ground (sand, grass, stone), a warm glow at night, and a short pop the moment it comes into reach.
			var ic2 := _mark_icon(String(m.get("icon", "more")))
			var key2 := String(m["key"])
			if not _mark_in.has(key2):
				_mark_in[key2] = _t
			var pop := 1.0 + 0.35 * maxf(0.0, 1.0 - (_t - float(_mark_in[key2])) / 0.45)
			var bob := sin(Time.get_ticks_msec() / 600.0) * V3Style.pt(0.8)
			var at2 := sp + Vector2(0, bob)
			var isz := MARK_ICON * pop
			var pad := V3Style.pt(MARK_ICON * 0.82) * pop
			c.draw_circle(at2, pad + V3Style.pt(2.5), V3Style.a(V3Style.SMOKE, 0.16))
			c.draw_circle(at2, pad, V3Style.a(V3Style.SMOKE, 0.42))
			if V3Style.dark:
				# at night the dark pad melts into the dark ground: a faint warm glow and a thin warm ring take over
				c.draw_circle(at2, pad + V3Style.pt(5), V3Style.a(V3Style.AMBER, 0.13 + 0.05 * sin(_t * 2.2)))
				c.draw_arc(at2, pad + V3Style.pt(1), 0, TAU, 32, V3Style.a(V3Style.AMBER, 0.45), maxf(1.0, V3Style.pt(1)), true)
			for o in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:   # 1 px smoke edge: reads on orange sand too
				V3Style.icon(c, ic2, at2 + o * maxf(1.0, V3Style.pt(0.75)), isz, V3Style.a(V3Style.SMOKE, 0.9))
			V3Style.icon(c, ic2, at2, isz, V3Style.a(V3Style.AMBER, 1.0))
			var prog2: float = float(m.get("ring", 0.0))
			if prog2 > 0.001:
				c.draw_arc(sp, pad + V3Style.pt(2), -PI * 0.5, -PI * 0.5 + TAU * clampf(prog2, 0.0, 1.0), 40, V3Style.AMBER, maxf(1.0, V3Style.pt(1.6)), true)
			_marks_drawn.append([m["key"], sp, r, near])
			continue
		c.draw_circle(sp + Vector2(0, V3Style.pt(1.5)), r + V3Style.pt(1), Color(0, 0, 0, 0.3 * al))
		c.draw_circle(sp, r, V3Style.a(V3Style.SMOKE, 0.86 * al))
		c.draw_arc(sp, r, 0, TAU, 32, V3Style.a(V3Style.AMBER if near else V3Style.HAIRLINE, al), maxf(1.0, V3Style.pt(1.2)), true)
		var ic := _mark_icon(String(m.get("icon", "more")))
		V3Style.icon(c, ic, sp, 13, V3Style.a(V3Style.AMBER if near else V3Style.TEXT, al))
		var prog: float = float(m.get("ring", 0.0))
		if prog > 0.001:
			c.draw_arc(sp, r + V3Style.pt(3.5), -PI * 0.5, -PI * 0.5 + TAU * clampf(prog, 0.0, 1.0), 40, V3Style.AMBER, maxf(1.0, V3Style.pt(2)), true)
		_marks_drawn.append([m["key"], sp, r, near])


## crowded marks: things in reach whose marks would land within STACK_PT of each other become one stack mark (drawn
## here, tappable as "stack:N"). Returns the keys folded away, which the single-mark loop then skips.
func _fold_marks(c, cam: Camera3D, cp: Vector3, r: float) -> Dictionary:
	var groups: Array = []                 # [centre, [markers]]
	var lim := V3Style.pt(STACK_PT)
	var ship := _ship_crowd(cam, lim)
	if not ship.is_empty():
		groups.append(ship)
	for m in main.ui_markers():
		var key := String(m["key"])
		if m.has("tone") and not ship.is_empty():
			continue
		if key.begins_with("crew_") or key.begins_with("person_"):
			continue                       # crew and townsfolk are tapped on their bodies, never folded
		var pos: Vector3 = m["pos"]
		var reach: float = float(m.get("r", 4.0))
		# the ship's own marks are full size all over the room he is in (the other rooms' are only dots): those fold
		# wherever he stands in it
		if m.has("tone") and bool(m.get("small", false)) or cam.is_position_behind(pos):
			continue
		if not m.has("tone") and Vector2(pos.x - cp.x, pos.z - cp.z).length() > reach + 0.3:
			continue
		var sp := cam.unproject_position(pos)
		var joined := false
		for g in groups:
			if (g[0] as Vector2).distance_to(sp) < lim:
				(g[1] as Array).append(m)
				g[0] = (g[0] as Vector2).lerp(sp, 1.0 / float((g[1] as Array).size()))
				joined = true
				break
		if not joined:
			groups.append([sp, [m]])
	var out := {}
	for g in groups:
		var ms: Array = g[1]
		if ms.size() < 2:
			continue
		var k := "stack:%d" % _stack_groups.size()
		_stack_groups[k] = ms
		for m in ms:
			out[String(m["key"])] = true
		_draw_stack_mark(c, g[0], ms.size(), ms)
		_marks_drawn.append([k, g[0], r, true])
	return out


## seen from far off, the marks of the room he is in crowd each other (their names more than their discs): then the whole
## room is one mark, over the ship's top edge there, clear of him. [] while they all have room.
func _ship_crowd(cam: Camera3D, lim: float) -> Array:
	var ms: Array = main.ui_markers().filter(func(m): return m.has("tone") and not bool(m.get("small", false)) and not cam.is_position_behind(m["pos"]))
	var at := ms.map(func(m): return cam.unproject_position(m["pos"]))
	var tight := false
	for i in at.size():
		for j in i:
			if (at[i] as Vector2).distance_to(at[j]) < lim:
				tight = true
	if not tight:
		return []
	var mid := Vector2.ZERO
	var top := INF
	for q in at:
		mid += q / at.size()
		top = minf(top, q.y)
	return [Vector2(mid.x, top - V3Style.pt(22)), ms]


## the stack mark: the dark pad of a mark in reach, a second disc peeking out behind it (more than one), and the count
func _draw_stack_mark(c, at: Vector2, n: int, ms: Array) -> void:
	var pt := V3Style.pt(1)
	var pad := V3Style.pt(MARK_ICON * 0.82) + pt * 2
	var bob := sin(Time.get_ticks_msec() / 600.0) * pt * 0.8
	at += Vector2(0, bob)
	var worst := ""
	for m in ms:
		var tn := String(m.get("tone", ""))
		if tn == "bad" or (tn == "worn" and worst != "bad"):
			worst = tn
	var ship: bool = ms.all(func(m): return m.has("tone"))
	var rim := _tone_col(worst) if worst != "" else (V3Style.TEAL_LINE if ship else V3Style.AMBER)
	var back := at + Vector2(pt * 5, -pt * 4)
	c.draw_circle(back, pad, V3Style.a(V3Style.SMOKE, 0.55))
	c.draw_arc(back, pad, 0, TAU, 28, V3Style.a(rim, 0.55), maxf(1.0, pt), true)
	c.draw_circle(at, pad + pt * 2.5, V3Style.a(V3Style.SMOKE, 0.2))
	c.draw_circle(at, pad, V3Style.a(V3Style.SMOKE, 0.9))
	c.draw_arc(at, pad, 0, TAU, 32, rim, maxf(1.0, pt * 1.4), true)
	_flush(c)
	var s := str(n)
	var fs := V3Style.text_size(s, 14, 700)
	V3Style.text(c, at + Vector2(-fs.x * 0.5, fs.y * 0.32), s, 14, rim, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
	if ship:                               # the ship's marks all carry a name: so does the one they fold into
		var pr := V3ShipMarks.plate("SYSTEMS", at, false)
		V3ShipMarks.name_plate(c, "SYSTEMS", pr)


func _tone_col(tone: String) -> Color:
	return {"fine": V3Style.TEAL_LINE, "worn": V3Style.AMBER, "bad": V3Style.DANGER_LINE}.get(tone, V3Style.HAIRLINE)


## open the list for one of this frame's stack marks
func open_stack_marks(k: String) -> void:
	var ms: Array = _stack_groups.get(k, [])
	if ms.is_empty():
		return
	var rows := []
	for m in ms:
		rows.append(stack_entry(m))
	open_stack("On the " + main.sk.title if ms.all(func(m): return m.has("tone")) else "Things here", rows)


## a marker as a list row: its name (label > tag > name > the ring's title), icon, tone and state line
func stack_entry(m: Dictionary) -> Dictionary:
	var key := String(m["key"])
	var lb := String(m.get("label", m.get("tag", m.get("name", ""))))
	if lb == "" and main.has_method("target_name"):
		lb = main.target_name("m:" + key)
	if lb == "":
		lb = key.capitalize()
	return {"key": key, "label": lb, "icon": String(m.get("icon", "more")), "tone": String(m.get("tone", "")),
		"value": String(m.get("value", m.get("role", "")))}


## the shared list in the middle of the screen. entries: [{key, label, icon, tone, value, id}]; a row tap closes it and
## opens that marker's ring (m:key) as a single tap would, or presses its id when it has one
func open_stack(title: String, entries: Array) -> void:
	if entries.is_empty():
		return
	close_ring()
	stack_title = title
	stack_rows = entries
	stack_scroll = 0.0
	_stack_t = 0.0
	stack_open = true
	if Input.has_method("vibrate_handheld"):
		Input.vibrate_handheld(15)


func close_stack() -> void:
	stack_open = false
	stack_rows = []


## the sheet, the header and the rows' window (screen rects)
func stack_rects() -> Dictionary:
	var vs := vsize()
	var pt := V3Style.pt(1)
	var w := minf(vs.x - pt * 32, pt * 340)
	var head := pt * 46
	var rows_h := minf(stack_rows.size() * pt * STACK_ROW, maxf(vs.y * 0.62 - head, pt * STACK_ROW * 2.5))
	var h := head + rows_h + pt * 8
	var sheet := Rect2(Vector2((vs.x - w) * 0.5, clampf(vs.y * 0.47 - h * 0.5, safe_top + pt * 50, vs.y - h - pt * 20)), Vector2(w, h))
	return {"sheet": sheet, "head": Rect2(sheet.position, Vector2(w, head)),
		"rows": Rect2(sheet.position + Vector2(0, head), Vector2(w, rows_h)),
		"close": Rect2(Vector2(sheet.end.x - pt * 46, sheet.position.y), Vector2(pt * 46, head))}


func _stack_max_scroll() -> float:
	var rr: Rect2 = stack_rects()["rows"]
	return maxf(0.0, stack_rows.size() * V3Style.pt(STACK_ROW) - rr.size.y)


## a paint: its panel colour with a stripe of its detail colour
func _draw_swatch(c, at: Vector2, cols: Array, al: float) -> void:
	var pt := V3Style.pt(1)
	var r := Rect2(at - Vector2(12, 12) * pt, Vector2(24, 24) * pt)
	V3Style.panel(c, r, V3Style.a(cols[0], al), V3Style.a(V3Style.HAIRLINE, al), 6)
	c.draw_rect(Rect2(r.position + Vector2(1, 15) * pt, Vector2(22, 4) * pt), V3Style.a(cols[1], al))


## which row a screen point is on (-1 none)
func stack_row_at(p: Vector2) -> int:
	var rr: Rect2 = stack_rects()["rows"]
	if not rr.has_point(p):
		return -1
	var i := int(floor((p.y - rr.position.y + stack_scroll) / V3Style.pt(STACK_ROW)))
	return i if i >= 0 and i < stack_rows.size() else -1


func _stack_tap(p: Vector2) -> void:
	var rc := stack_rects()
	if (rc["close"] as Rect2).has_point(p) or not (rc["sheet"] as Rect2).has_point(p):
		close_stack()                      # tap outside closes (project rule), and the X
		return
	var i := stack_row_at(p)
	if i < 0:
		return
	var e: Dictionary = stack_rows[i]
	if not bool(e.get("locked", false)):
		close_stack()
	if e.has("id"):
		main.ui_press(String(e["id"]))
	elif String(e.get("key", "")) != "":
		_mark_open(String(e["key"]))


## what a tap on a mark does, on the land or as a row of the list
func _mark_open(k: String) -> void:
	if k.begins_with("idea_ask_"):                  # one of the squad is back with a question (V3Asks)
		main._play_press("asks:" + k.substr(9))
	elif k.begins_with("idea_"):                      # one thing to do there: straight to it, no ring (V3Ideas)
		main._play_press("idea:" + k.substr(5))
	elif k.begins_with("brk_"):                       # a broken part of a vehicle: it opens (V3Breakdowns)
		main._play_press("brk:open:%s:%s" % [k.get_slice("_", 1), k.substr(5 + k.get_slice("_", 1).length())])
	elif not _ship_mark_tap(k) and not _crew_mark_tap(k):
		open_ring("m:" + k)


func _draw_stack(c) -> void:
	_stack_t = minf(1.0, _stack_t + get_process_delta_time() / maxf(Engine.time_scale, 0.01) * 6.0)
	var al := _stack_t
	var vs := vsize()
	var pt := V3Style.pt(1)
	var rc := stack_rects()
	var sheet: Rect2 = rc["sheet"]
	var rr: Rect2 = rc["rows"]
	var rh := pt * STACK_ROW
	stack_scroll = clampf(stack_scroll, 0.0, _stack_max_scroll())
	c.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.02, 0.02, 0.03, 0.45 * al))
	V3Style.panel(c, sheet, V3Style.a(V3Style.SMOKE, V3Style.GLASS_SHEET * al), V3Style.a(V3Style.HAIRLINE, al), 10)
	c.draw_line(Vector2(sheet.position.x + pt * 12, rr.position.y), Vector2(sheet.end.x - pt * 12, rr.position.y), V3Style.a(V3Style.HAIRLINE, 0.8 * al), maxf(1.0, pt))
	# close X
	var xc: Vector2 = (rc["close"] as Rect2).get_center()
	c.draw_line(xc + Vector2(-pt * 6, -pt * 6), xc + Vector2(pt * 6, pt * 6), V3Style.a(V3Style.TEXT, 0.8 * al), maxf(1.0, pt * 1.6), true)
	c.draw_line(xc + Vector2(-pt * 6, pt * 6), xc + Vector2(pt * 6, -pt * 6), V3Style.a(V3Style.TEXT, 0.8 * al), maxf(1.0, pt * 1.6), true)
	# rows: each a clear button plate; one that crosses the window's edge fades out with how much of it is hidden
	var words := []
	for i in stack_rows.size():
		var y := rr.position.y + i * rh - stack_scroll
		if y + rh < rr.position.y or y > rr.end.y:
			continue
		var row := Rect2(Vector2(rr.position.x + pt * 8, y + pt * 4), Vector2(rr.size.x - pt * 16, rh - pt * 8))
		var vis := row.intersection(rr)
		var f := clampf(vis.size.y / row.size.y, 0.0, 1.0) if vis.has_area() else 0.0
		if f < 0.25:
			continue
		var ra := al * (f * f)
		var e: Dictionary = stack_rows[i]
		var tone := String(e.get("tone", ""))
		var edge := _tone_col(tone) if tone != "" else V3Style.HAIRLINE
		V3Style.panel(c, vis.grow_individual(0, 0, 0, 0), V3Style.a(V3Style.GLASS, 0.9 * ra), V3Style.a(edge, 0.9 * ra), 8)
		var ic := row.position + Vector2(pt * 22, row.size.y * 0.5)
		if e.has("swatch"):
			_draw_swatch(c, ic, e["swatch"], ra * (0.55 if e.get("locked", false) else 1.0))
		else:
			V3Style.icon(c, _mark_icon(String(e.get("icon", "more"))), ic, 16, V3Style.a(V3Style.AMBER, ra))
		if e.get("locked", false):
			V3Style.icon(c, "lock", Vector2(row.end.x - pt * 18, row.get_center().y), 14, V3Style.a(V3Style.DIM_TEXT, ra))
		if tone != "":
			c.draw_circle(Vector2(row.end.x - pt * 16, row.get_center().y), pt * 4, V3Style.a(_tone_col(tone), ra))
		words.append([e, row, ra])
	# scroll bar when it holds more than fits
	var mx := _stack_max_scroll()
	if mx > 0.0:
		var bh := rr.size.y * rr.size.y / (rr.size.y + mx)
		var by := rr.position.y + (rr.size.y - bh) * (stack_scroll / mx)
		c.draw_line(Vector2(sheet.end.x - pt * 3.5, by + pt * 3), Vector2(sheet.end.x - pt * 3.5, by + bh - pt * 3), V3Style.a(V3Style.TEXT, 0.45 * al), maxf(1.0, pt * 2.5), true)
	_flush(c)                                # plates first, then the words on them
	V3Style.caps(c, Vector2(sheet.position.x + pt * 16, sheet.position.y + pt * 28), stack_title, 12, V3Style.a(V3Style.TEXT, al), HORIZONTAL_ALIGNMENT_LEFT, sheet.size.x - pt * 70, 650)
	for wv in words:
		var e: Dictionary = wv[0]
		var row: Rect2 = wv[1]
		var ra: float = wv[2]
		var tx := row.position.x + pt * 42
		var tw := row.size.x - pt * 42 - pt * 30
		var val := String(e.get("value", ""))
		var ly := row.get_center().y + (pt * 4.5 if val == "" else -pt * 1.5)
		var lb := String(e.get("label", ""))
		if V3Style.caps_width(lb, 12, 600) <= tw:
			V3Style.caps(c, Vector2(tx, ly), lb, 12, V3Style.a(V3Style.DIM_TEXT if e.get("locked", false) else V3Style.TEXT, ra), HORIZONTAL_ALIGNMENT_LEFT, tw, 600)
		else:
			V3Style.caps_fit(c, Vector2(tx, ly), lb, 12, V3Style.a(V3Style.TEXT, ra), tw, 600)
		if val != "":
			var tone := String(e.get("tone", ""))
			V3Style.text(c, Vector2(tx, ly + pt * 14), val, 10, V3Style.a(_tone_col(tone) if tone != "" else V3Style.DIM_TEXT, ra), HORIZONTAL_ALIGNMENT_LEFT, tw)
	_flush(c)


## the out-of-reach look of a thing to use: "glint" (a small twinkle on it, now and then), "tick" (a short amber dash
## on the ground under it), or "badge" (the old round icon, always). Link marks=glint|tick|badge.
var mark_style := "tick"              # Grigor 12-24 06:20Z picked C: small icon + ground tick


func _quiet_mark(c, sp: Vector2, foot: Vector2, al: float, key: String) -> void:
	var pt := V3Style.pt(1)
	var col := V3Style.AMBER
	match mark_style:
		"tick":
			var w := pt * 8
			c.draw_line(foot + Vector2(-w - pt, 0), foot + Vector2(w + pt, 0), V3Style.a(V3Style.SMOKE, 0.85 * al), maxf(1.0, pt * 3.8))
			c.draw_line(foot + Vector2(-w, 0), foot + Vector2(w, 0), V3Style.a(col, minf(1.0, (1.1 if V3Style.dark else 0.9) * al)), maxf(1.0, pt * 2.0))
		_:
			# a glint: each thing twinkles on its own beat (every ~2.4 s, 0.5 s long), a faint spark the rest of the time
			var ph := fmod(Time.get_ticks_msec() / 1000.0 + float(key.hash() % 997) / 997.0 * 2.4, 2.4) / 0.5
			var k := sin(clampf(ph, 0.0, 1.0) * PI) if ph < 1.0 else 0.0
			var len := pt * (2.0 + 5.0 * k)
			var a := (0.35 + 0.65 * k) * maxf(al, 0.5)
			var wc := Color(1.0, 0.95, 0.8, a)
			c.draw_line(sp + Vector2(-len, 0), sp + Vector2(len, 0), wc, maxf(1.0, pt * 1.2))
			c.draw_line(sp + Vector2(0, -len), sp + Vector2(0, len), wc, maxf(1.0, pt * 1.2))
			c.draw_circle(sp, pt * 1.3, Color(1.0, 0.9, 0.6, minf(1.0, a + 0.2)))


## the gameplay's icon names on the interface's pixel icons
func _mark_icon(n: String) -> String:
	return {"scan": "scan", "torch": "lamp"}.get(n, n) if V3Style.ICONS.has(n) or n == "torch" else "more"


# ------------------------------------------------------------------ sneak / combat: thin sight cones (Grigor's V2 rule)
## each watcher's field of view as a very thin outline on the ground, fading with distance as their sight does;
## shown only when he is sneaking or fighting
func _draw_cones(c) -> void:
	var pl = main.get("play")
	if pl == null or pl.combat == null or ring_open or device.is_open():
		return
	var tac: bool = squad != null and squad.cmd
	if String(pl.combat.status) == "relaxed" and not tac:
		return
	var cam: Camera3D = main.rig.camera
	var w := maxf(1.0, V3Style.pt(1))
	var all_cones: Array = pl.combat.cones()
	if tac:
		all_cones += squad.tac_cones()          # TAC: every view cone, his and the squad's too (V2 sight lines)
	for cn in all_cones:
		var at: Vector3 = cn["pos"]
		var f: Vector2 = cn["facing"]
		if f.length() < 0.01:
			continue
		var base := atan2(f.y, f.x)
		var half := deg_to_rad(float(cn["half"]))
		var reach: float = cn["reach"]
		var col: Color = {"calm": V3Style.TEXT, "warn": V3Style.AMBER, "alert": V3Style.DANGER}.get(String(cn["state"]), V3Style.TEXT)
		if cn.get("squad", false):
			col = V3Style.TEAL.lightened(0.35)
		var a0 := 0.9 if cn["state"] != "calm" else 0.7
		if cn.get("squad", false) or cn.get("mine", false):
			a0 = 0.35                            # ours are only a hint (Grigor 12-22: cones too strong)
		var nt: float = float(cn.get("notice", 0.0))
		if cn["state"] == "calm" and nt > 0.02:
			col = col.lerp(V3Style.AMBER, clampf(nt, 0.0, 1.0))      # warming toward him: the outline turns amber
		var y := at.y + 0.15
		var g := func(ang: float, dist: float) -> Vector3: return Vector3(at.x + cos(ang) * dist, y, at.z + sin(ang) * dist)
		if cam.is_position_behind(at):
			continue
		# two edges, fading out along their length
		for sgn in [-1.0, 1.0]:
			var pts := PackedVector2Array()
			var cols := PackedColorArray()
			for k in 7:
				var t := k / 6.0
				pts.append(cam.unproject_position(g.call(base + half * sgn, reach * t)))
				cols.append(V3Style.a(col, a0 * (1.0 - t * 0.85)))
			# Grigor NOTE 12-24 04:42Z: cones "can't be seen on ground of the same colour". A smoke edge on both sides
			# of the line (not just a drop below) keeps it apart from any ground, light sand or green grass alike.
			var dark := PackedColorArray()
			for q in cols:
				dark.append(V3Style.a(V3Style.SMOKE, minf(1.0, q.a * 0.95)))
			c.draw_polyline_colors(pts, dark, w * 3.0, true)
			c.draw_polyline_colors(pts, cols, w * 1.3, true)
		# the far rim, faintest
		var rim := PackedVector2Array()
		for k in 13:
			rim.append(cam.unproject_position(g.call(base - half + 2.0 * half * k / 12.0, reach)))
		c.draw_polyline(rim, V3Style.a(V3Style.SMOKE, a0 * 0.3), w * 2.6, true)
		c.draw_polyline(rim, V3Style.a(col, a0 * 0.3), w, true)


## top right: his stance when it isn't relaxed, the gun's magazine in a fight, and no signal under rock
func _draw_status(c) -> void:
	var pl = main.get("play")
	if pl == null or device.is_open():
		return
	var vs := vsize()
	var x := vs.x - V3Style.pt(12)
	var y := safe_top + V3Style.pt(144)         # under the dial and the faint photo camera
	var lines := []
	if pl.combat != null and String(pl.combat.status) != "relaxed":
		var st := String(pl.combat.status)
		lines.append([st.to_upper(), "sneak" if st == "sneak" else "combat", V3Style.TEAL if st == "sneak" else V3Style.DANGER])
		if pl.combat.has_method("gun"):
			# the gun readout (gameplay G9): rounds / magazine size · spare magazines
			var g: Dictionary = pl.combat.gun()
			if bool(g.get("has", false)) and (st == "combat" or pl.combat.in_fight()):
				var txt := "RELOADING" if g.get("reloading", false) else "MAG %d/%d · %d" % [int(g.get("mag", 0)), int(g.get("max", 0)), int(g.get("spare", 0))]
				lines.append([txt, "mag", V3Style.AMBER if int(g.get("mag", 0)) <= 3 else V3Style.TEXT, float(g.get("mag", 0)) / maxf(1.0, float(g.get("max", 1)))])
		else:
			var fi: Dictionary = pl.combat.fight()
			if st == "combat" and bool(fi.get("gun", false)):
				lines.append(["RELOADING" if fi.get("reloading", false) else "MAG %d · %d" % [int(fi.get("mag", 0)), int(fi.get("mags", 0))], "mag", V3Style.TEXT])
	var sig_ok: bool = pl.cave == null or pl.cave.signal_ok()
	if sig_ok != _sig_was:
		_sig_was = sig_ok
		if not sig_ok:
			voice("Lost the signal. Too much rock.", "No signal down here.")
	if not sig_ok and String(main.opts.get("sigline", "0")) == "1":     # said by the crew now; link sigline=1 keeps the old line
		lines.append(["NO SIGNAL", "ping", V3Style.DIM_TEXT])
	lines.append_array(cave_meters())
	for l in lines:
		var tw := V3Style.caps_width(l[0], 8.5, 600)
		var r := Rect2(Vector2(x - tw - V3Style.pt(30), y), Vector2(tw + V3Style.pt(30), V3Style.pt(22)))
		V3Style.panel(c, r, V3Style.a(V3Style.SMOKE, 0.82), V3Style.a(l[2], 0.9), 5)
		V3Style.icon(c, l[1], Vector2(r.position.x + V3Style.pt(12), r.get_center().y), 11, l[2])
		V3Style.caps(c, Vector2(r.position.x + V3Style.pt(22), r.get_center().y + V3Style.pt(3.5)), l[0], 8.5, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
		if l.size() > 3:
			# a thin meter along the chip's bottom edge: what is left
			var bw := r.size.x - V3Style.pt(8)
			var by := r.end.y - V3Style.pt(3)
			c.draw_line(Vector2(r.position.x + V3Style.pt(4), by), Vector2(r.position.x + V3Style.pt(4) + bw, by), V3Style.a(V3Style.HAIRLINE, 0.7), maxf(1.0, V3Style.pt(1.5)))
			c.draw_line(Vector2(r.position.x + V3Style.pt(4), by), Vector2(r.position.x + V3Style.pt(4) + bw * clampf(float(l[3]), 0.0, 1.0), by), l[2], maxf(1.0, V3Style.pt(1.5)))
		y += V3Style.pt(26)


## cave round 8 (gameplay): the torch cell and his breath in the foul hall, shown only when they matter.
## [text, icon, colour, value 0..1]; the chip pulses red once it is serious
func cave_meters() -> Array:
	var out := []
	var pl = main.get("play")
	if pl == null or pl.cave == null or pl.cave.get("deep") == null:
		return out
	var dp = pl.cave.deep
	var pulse := 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.008)
	var air := float(dp.air)
	if float(dp.can_t) > 0.0 and bool(dp.in_bad_air):
		var s := int(ceil(float(dp.can_t)))
		out.append(["O2 MASK %d:%02d" % [s / 60, s % 60], "oxygen", V3Style.TEAL, clampf(float(dp.can_t) / 240.0, 0.0, 1.0)])
	elif air < 0.98 or bool(dp.in_bad_air):
		var bad := air < 0.55
		out.append(["BAD AIR · BREATH %d%%" % int(round(air * 100.0)) if bad else "BREATH %d%%" % int(round(air * 100.0)), "oxygen",
			V3Style.a(V3Style.DANGER, pulse) if bad else V3Style.AMBER, air])
	var cell := float(dp.cell)
	if cell < 0.25:
		out.append(["TORCH CELL FLAT" if cell <= 0.01 else "TORCH CELL %d%%" % int(round(cell * 100.0)), "bolt",
			V3Style.a(V3Style.DANGER, pulse) if cell < 0.1 else V3Style.AMBER, cell])
	return out



# ------------------------------------------------------------------ conversations (the window: v3_talk_window.gd)
var convo := {}                       # {who: Node3D, items: [[short, press id, his line, tag, crew, hint]]}: the town's own talk


## he is cutting a rock: the screen is the rock's (pixel/play/v3_mine.gd)
func mining() -> bool:
	return hands() != null


## what has the whole screen while his hands are in it: the rock (V3MineView), one of her machines or a part of a vehicle (ShipBenchView)
func hands():
	var pl = main.get("play") if main else null
	if pl == null:
		return null
	if pl.mine != null and pl.mine.on:
		return pl.mine.view
	if pl.rides != null and pl.rides.bench.on():
		return pl.rides.bench.view
	var bn = pl.wear.get("bench") if pl.wear != null else null
	if bn != null and bn.on():
		return bn.view
	return pl.breaks.bench.view if pl.breaks != null and pl.breaks.bench.on() else null


func talking() -> bool:
	return talk != null and talk.is_open()


## someone answered him: their line and what he can say next. info {id, name, role, kind}, more = the window's opts
func open_convo(who: Node3D, items: Array, line := "", info := {}, more := {}) -> void:
	convo = {"who": who, "items": items}
	bubbles = bubbles.filter(func(b): return typeof(b["who"]) != TYPE_OBJECT or b["who"] != who)     # the window has their words now
	if talk == null:
		talk = V3TalkWindow.new(self)
	var w: Dictionary = info.duplicate()
	w["node"] = who
	var rows := []
	for it in items:
		var words := String(it[2]) if it.size() > 2 and String(it[2]) != "" else String(it[0])
		rows.append([String(it[1]), words, String(it[3]) if it.size() > 3 else "", it.size() > 4 and bool(it[4]), String(it[1]).begins_with("bye:"), it[5] if it.size() > 5 else []])
	var o: Dictionary = more.duplicate()
	o["pick"] = func(id: String, words: String): main.convo_say(id, words)
	talk.open(w, line, rows, o)


func close_convo() -> void:
	convo = {}
	if talk != null:
		talk.close()


## the window goes when he walks off, a fight starts, or a ring or the wrist device opens
func _convo_tick(delta: float) -> void:
	if talk == null:
		return
	if talk.is_open():
		talk.tick(delta)
		var w = talk.who.get("node")
		var pl = main.get("play")
		var gone: bool = typeof(w) == TYPE_OBJECT and w != null and (not is_instance_valid(w) or not (w as Node3D).is_visible_in_tree())
		var far: bool = not gone and typeof(w) == TYPE_OBJECT and w != null and main.captain.visible \
			and (w as Node3D).global_position.distance_to(main.captain.global_position) > V3People.TALK_R + 3.0
		if gone or far or ring_open or device.is_open() or (squad != null and squad.cmd) \
				or (pl != null and pl.combat != null and pl.combat.in_fight()):
			close_convo()
	talk.view(main.rig, main.get("captain"), delta)


# ------------------------------------------------------------------ tap to go, altimeter, the way-arrow (Grigor 12-20 19:59Z)
func _ctl():
	return main.get("ctl")


func _go_finger() -> int:
	for i in _touch:
		if _touch[i]["role"] == "go":
			return i
	return -1


## the altimeter slider: the finger's height on the track = the height she goes to
func _alt_at(b: Dictionary, p: Vector2) -> void:
	var r: Rect2 = b["rect"]
	var inner := r.grow_individual(0, -V3Style.pt(14), 0, -V3Style.pt(14))
	var v := clampf((inner.end.y - p.y) / inner.size.y, 0.0, 1.0)
	_ctl().alt_set = V3Controls.alt_of(v)


## tests: set the slider to a height (m)
func set_alt(m: float) -> void:
	_ctl().alt_set = m


func _draw_alt(c, b: Dictionary) -> void:
	var r: Rect2 = b["rect"]
	var ct = _ctl()
	var inner := r.grow_individual(0, -V3Style.pt(14), 0, -V3Style.pt(14))
	var held := _btn_down.has("alt")
	V3Style.panel(c, r.grow(V3Style.pt(1)), Color(0, 0, 0, 0.22), Color(0, 0, 0, 0.0001), 22)
	V3Style.panel(c, r, V3Style.a(V3Style.SMOKE, V3Style.GLASS_OVER), V3Style.a(V3Style.AMBER if held else V3Style.HAIRLINE, 0.95), 22)
	var cx := r.position.x + r.size.x * 0.64
	var w := maxf(1.0, V3Style.pt(1))
	c.draw_line(Vector2(cx, inner.position.y), Vector2(cx, inner.end.y), V3Style.a(V3Style.HAIRLINE, 0.9), w)
	# marks: more room low down (square-root scale), where landing and hugging the land happen
	for m in [0, 10, 25, 50, 100, 200, 400]:
		var y := inner.end.y - V3Controls.v_of(m) * inner.size.y
		var big: bool = m in [0, 50, 200, 400]
		c.draw_line(Vector2(cx - V3Style.pt(7 if big else 4), y), Vector2(cx + V3Style.pt(7 if big else 4), y), V3Style.a(V3Style.HAIRLINE, 0.95), w)
		if big:
			V3Style.caps(c, Vector2(r.position.x + V3Style.pt(4), y + V3Style.pt(2.5)), str(m), 6.5, V3Style.a(V3Style.DIM_TEXT, 0.95), HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
	V3Style.caps(c, Vector2(r.position.x - V3Style.pt(14), r.position.y - V3Style.pt(5)), "SPACE LATER", 6.5, Color(0, 0, 0, 0.55), HORIZONTAL_ALIGNMENT_CENTER, r.size.x + V3Style.pt(28), 600)
	V3Style.caps(c, Vector2(r.position.x - V3Style.pt(14), r.position.y - V3Style.pt(6)), "SPACE LATER", 6.5, V3Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x + V3Style.pt(28), 600)
	# where she is now (a bright bar) and where she is going (the amber handle)
	var alt: float = float(main.flight.alt)
	var ny := inner.end.y - V3Controls.v_of(alt) * inner.size.y
	c.draw_line(Vector2(cx - V3Style.pt(12), ny), Vector2(cx + V3Style.pt(12), ny), V3Style.TEXT, maxf(2.0, V3Style.pt(2)))
	if ct.alt_set != null:
		var sy := inner.end.y - V3Controls.v_of(float(ct.alt_set)) * inner.size.y
		var hr := Rect2(Vector2(cx - V3Style.pt(13), sy - V3Style.pt(7)), Vector2(V3Style.pt(26), V3Style.pt(14)))
		c.draw_style_box(V3Style.box(V3Style.a(V3Style.AMBER, 0.95), Color(0, 0, 0, 0), 6), hr)
		c.draw_line(Vector2(cx - V3Style.pt(8), sy), Vector2(cx + V3Style.pt(8), sy), V3Style.SMOKE, w)
	# the number beside it, as on the rocker: now, and the set height under it
	var s := "%d" % int(round(alt))
	var ax := r.position.x - V3Style.pt(8)
	var ay := r.get_center().y
	var tw := V3Style.text_size(s, 20, 500).x
	V3Style.text(c, Vector2(ax - tw, ay + V3Style.pt(1)), s, 20, Color(0, 0, 0, 0.5), HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
	V3Style.text(c, Vector2(ax - tw, ay), s, 20, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
	var sub := "M ALT" if ct.alt_set == null else "TO %d M" % int(round(float(ct.alt_set)))
	var lw := V3Style.caps_width(sub, 7.5)
	V3Style.caps(c, Vector2(ax - lw, ay + V3Style.pt(13)), sub, 7.5, Color(0, 0, 0, 0.5))
	V3Style.caps(c, Vector2(ax - lw, ay + V3Style.pt(12)), sub, 7.5, V3Style.AMBER if ct.alt_set != null else V3Style.DIM_TEXT)


## tap-to-go: a small ring on the land where he is going (fades once he is there)
func _draw_goto(c) -> void:
	var ct = _ctl()
	if ct == null or ring_open or device.is_open() or ct.mover() == "foot":
		return                               # on foot only the half-second tap ring (V2: no markers in the live view)
	var al: float = ct.ring_alpha()
	if al <= 0.01:
		return
	var at: Vector3 = ct.ring_at()
	var cam: Camera3D = main.rig.camera
	if cam.is_position_behind(at):
		return
	var sp := cam.unproject_position(at)
	var air: bool = ct.mover() == "air"
	var rr := V3Style.pt(10 if not air else 18) * (1.0 + 0.35 * (1.0 - al))
	var pts := PackedVector2Array()
	for k in 25:
		var a := TAU * k / 24.0
		pts.append(sp + Vector2(cos(a) * rr, sin(a) * rr * 0.55))
	c.draw_polyline(pts, Color(0, 0, 0, 0.45 * al), maxf(2.0, V3Style.pt(2.5)))
	c.draw_polyline(pts, V3Style.a(V3Style.AMBER, 0.95 * al), maxf(1.0, V3Style.pt(1.3)))


## the way-arrow (Grigor 12-20 19:59Z: "the arrow to follow the screen in the direction I should be going"): a small
## amber chevron that circles him (or the ship) and points at the waypoint, the distance beside it. Hidden with no
## signal under the rock, and once he is there.
func nav_dir():
	var pl = main.get("play")
	var w = pl.world if pl != null and pl.get("world") != null else null
	var wp = w.waypoint if w != null else device.waypoint
	if wp == null:
		return null
	if pl != null and pl.cave != null and not pl.cave.signal_ok():
		return null
	var at := _focus_at()
	var d := Vector2(float(wp.x) - at.x, float(wp.y) - at.z)
	if d.length() < 25.0:
		return null
	return d


func _focus_at() -> Vector3:
	if main.flight.phase == "air":
		return main._fly_focus.global_position
	if main.aloft.on:
		return main.where()
	if main.wheels() != null:
		return main.wheels().global_position
	return main.captain.global_position


func _draw_nav(c) -> void:
	# Grigor 12-21 NOTE: "the indication and the 2 arrows and the distance are too intrusive": the distance under
	# the device button stays; the world arrows only with link nav=1
	if str(main.opts.get("nav", "0")) != "1":
		return
	if ring_open or device.is_open() or hidden_t > 0.0:
		return
	var d = nav_dir()
	if d == null:
		return
	var cam: Camera3D = main.rig.camera
	var at := _focus_at()
	var fp := cam.unproject_position(at + Vector3(0, 0.9, 0))
	var g = main.ground
	var wp3 := Vector3(at.x + d.x, 0, at.z + d.y)
	wp3.y = g.height_at(wp3.x, wp3.z)
	var sd: Vector2
	if cam.is_position_behind(wp3):
		var r := Vector2(cam.global_basis.x.x, cam.global_basis.x.z).normalized()
		var u := Vector2(-cam.global_basis.z.x, -cam.global_basis.z.z).normalized()
		var dn: Vector2 = (d as Vector2).normalized()
		sd = Vector2(dn.dot(r), -dn.dot(u)).normalized()
	else:
		sd = (cam.unproject_position(wp3) - fp).normalized()
	var R := V3Style.pt(78 if main.flight.phase == "air" else 50)
	var tip := fp + sd * R
	var side := Vector2(-sd.y, sd.x)
	var s := V3Style.pt(10)
	var chev := PackedVector2Array([tip - sd * s * 1.2 + side * s, tip, tip - sd * s * 1.2 - side * s])
	var back := PackedVector2Array([tip - sd * s * 2.0 + side * s, tip - sd * s * 0.8, tip - sd * s * 2.0 - side * s])
	var pulse := 0.75 + 0.25 * sin(_t * 3.0)
	for poly in [back, chev]:
		c.draw_polyline(poly, Color(0, 0, 0, 0.5), maxf(3.0, V3Style.pt(4)))
	c.draw_polyline(back, V3Style.a(V3Style.AMBER, 0.5 * pulse), maxf(2.0, V3Style.pt(2.6)))
	c.draw_polyline(chev, V3Style.a(V3Style.AMBER, pulse), maxf(2.0, V3Style.pt(3)))
	var dist: float = (d as Vector2).length()
	var txt := ("%.1f KM" % (dist / 1000.0)) if dist >= 1000.0 else ("%d M" % int(dist))
	var lp := fp + sd * (R + V3Style.pt(20))
	var tw := V3Style.caps_width(txt, 8.5, 600)
	V3Style.caps(c, Vector2(lp.x - tw * 0.5, lp.y + V3Style.pt(4.5)), txt, 8.5, Color(0, 0, 0, 0.7), HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
	V3Style.caps(c, Vector2(lp.x - tw * 0.5, lp.y + V3Style.pt(3.5)), txt, 8.5, V3Style.AMBER, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)


# ------------------------------------------------------------------ pinch: zoom in for detail (Grigor 12-20)
## today's view is the furthest out; the camera clamps (rig.zoom_by, f < 1 zooms in)
func _pinch_move() -> void:
	if _pinch.is_empty() or not _touch.has(_pinch["a"]) or not _touch.has(_pinch["b"]):
		return
	var pa: Vector2 = _touch[_pinch["a"]]["pos"]
	var pb: Vector2 = _touch[_pinch["b"]]["pos"]
	var nd := maxf(pa.distance_to(pb), 1.0)
	var f: float = float(_pinch["d"]) / nd
	_pinch["d"] = nd
	# both fingers moving together: drag the view to look ahead (Grigor 12-24 05:45Z), with the pinch in one move
	var mid := (pa + pb) * 0.5
	if not _pinch.has("m"):
		_pinch["m"] = mid
		_pinch["ms0"] = Time.get_ticks_msec()
		_pinch["go"] = 0.0
	var dm: Vector2 = mid - (_pinch["m"] as Vector2)
	_pinch["m"] = mid
	_pinch["go"] = float(_pinch["go"]) + dm.length()
	var rg = main.get("rig")
	if rg != null and rg.has_method("look_by") and dm.length() > 0.0 and float(_pinch["go"]) > V3Style.pt(10):
		rg.look_held = true
		var cam: Camera3D = rg.camera
		var w0 = _ground_at(cam, mid - dm)
		var w1 = _ground_at(cam, mid)
		if w0 != null and w1 != null:
			rg.look_by(w0 - w1)
	if absf(f - 1.0) > 0.0005:
		if main.has_method("view_zoom"):
			main.view_zoom(f)
		elif main.rig != null and main.rig.has_method("zoom_by"):
			main.rig.zoom_by(f)



## where a screen point meets the flat ground through his feet (good enough for dragging the view)
func _ground_at(cam: Camera3D, sp: Vector2):
	var o := cam.project_ray_origin(sp)
	var dir := cam.project_ray_normal(sp)
	var gy: float = main.captain.global_position.y if main.get("captain") != null else 0.0
	if absf(dir.y) < 0.001:
		return null
	var k := (gy - o.y) / dir.y
	return o + dir * k


# ------------------------------------------------------------------ driving: steer with one thumb, gas lever with the other
## the split controls (steer thumb + gas lever), only when the rover is set to the old non-directional stick
func driving() -> bool:
	return _driving_split()


## Grigor 12-23: the left stick aims her, the right lever (stays where he leaves it) is forward / stop / back
func lever_drive() -> bool:
	var rv = main.get("rover")
	return rv != null and bool(rv.aboard) and bool(rv.driving) and bool(rv.directional) and bool(rv.get("lever_mode"))


func _driving_split() -> bool:
	var rv = main.get("rover")
	return rv != null and bool(rv.aboard) and bool(rv.driving) and not bool(rv.directional)


## true while a thumb is on the stick or the gas lever (the keyboard must not overwrite them)
func controls_busy() -> bool:
	return stick_on or _btn_down.has("pedal")


func _pedal_at(b: Dictionary, p: Vector2) -> void:
	var r: Rect2 = b["rect"]
	var v := (r.get_center().y - p.y) / (r.size.y * 0.5 - V3Style.pt(10))
	v = clampf(v, -1.0, 1.0)
	pedal = 0.0 if absf(v) < 0.12 else signf(v) * (absf(v) - 0.12) / 0.88


func _drive_to_main() -> void:
	if lever_drive():
		main.rover.lever = pedal
		return
	if not driving():
		pedal = 0.0
		_btn_down.erase("pedal")
		return
	if controls_busy():
		main._stick_id = STICK_HELD
		main._stick = Vector2(stick_v.x if stick_on else 0.0, pedal if _btn_down.has("pedal") else 0.0)


func _draw_pedal(c, b: Dictionary) -> void:
	var r: Rect2 = b["rect"]
	V3Style.panel(c, r.grow(V3Style.pt(1)), Color(0, 0, 0, 0.22), Color(0, 0, 0, 0.0001), 26)
	V3Style.panel(c, r, V3Style.a(V3Style.SMOKE, V3Style.GLASS_OVER), V3Style.a(V3Style.HAIRLINE, 0.95), 26)
	var cy := r.get_center().y
	var half := r.size.y * 0.5 - V3Style.pt(10)
	# the fill from the middle toward the finger: amber gas, red-ish brake
	if pedal != 0.0:
		var y1 := cy - pedal * half
		var fr := Rect2(Vector2(r.position.x + V3Style.pt(5), minf(cy, y1)), Vector2(r.size.x - V3Style.pt(10), absf(y1 - cy)))
		c.draw_rect(fr, V3Style.a(V3Style.AMBER if pedal > 0.0 else V3Style.DANGER, 0.85))
	c.draw_line(Vector2(r.position.x + V3Style.pt(8), cy), Vector2(r.end.x - V3Style.pt(8), cy), V3Style.a(V3Style.HAIRLINE, 0.9), maxf(1.0, V3Style.pt(1)))
	V3Style.icon(c, "up", Vector2(r.get_center().x, r.position.y + V3Style.pt(18)), 16, V3Style.TEXT)
	if lever_drive():
		V3Style.caps(c, Vector2(r.position.x, cy - V3Style.pt(5)), "STOP", 6, V3Style.a(V3Style.DIM_TEXT, 0.9 if absf(pedal) < 0.01 else 0.45), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 600)
	V3Style.caps(c, Vector2(r.position.x, r.position.y + V3Style.pt(38)), "FWD" if lever_drive() else "GAS", 7, V3Style.DIM_TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 600)
	V3Style.icon(c, "down", Vector2(r.get_center().x, r.end.y - V3Style.pt(18)), 16, V3Style.TEXT)
	V3Style.caps(c, Vector2(r.position.x, r.end.y - V3Style.pt(30)), "BACK", 7, V3Style.DIM_TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 600)
	# the speed beside it, the one number a driver needs
	var rv = main.get("rover")
	var kmh: int = int(round(absf(float(rv.speed)) * 3.6)) if rv != null else 0
	var s := "%d" % kmh
	var ax := r.position.x - V3Style.pt(8)
	var w := V3Style.text_size(s, 20, 500).x
	var e := maxf(1.0, V3Style.pt(1))
	for o in [Vector2(e, 0), Vector2(-e, 0), Vector2(0, e), Vector2(0, -e)]:      # smoke edge: reads on sand
		V3Style.text(c, Vector2(ax - w, cy) + o, s, 20, V3Style.a(V3Style.SMOKE, 0.8), HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
	V3Style.text(c, Vector2(ax - w, cy), s, 20, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
	var lw := V3Style.caps_width("KM/H", 10)
	for o in [Vector2(e, 0), Vector2(-e, 0), Vector2(0, e), Vector2(0, -e)]:
		V3Style.caps(c, Vector2(ax - lw, cy + V3Style.pt(14)) + o, "KM/H", 10, V3Style.a(V3Style.SMOKE, 0.8))
	V3Style.caps(c, Vector2(ax - lw, cy + V3Style.pt(14)), "KM/H", 10, V3Style.TEXT)



## driving: the left thumb's stick is a steering bar (left / right only)
func _draw_steer(c, R: float) -> void:
	var vs := vsize()
	var o := stick_o if stick_on else Vector2(side + V3Style.pt(36) + R, vs.y - safe_bottom - V3Style.pt(40) - R * 0.5)
	var al := 1.0 if stick_on else 0.55
	var h := V3Style.pt(40)
	var bar := Rect2(o - Vector2(R * 1.1, h * 0.5), Vector2(R * 2.2, h))
	V3Style.panel(c, bar, Color(0.11, 0.125, 0.14, 0.34 * al), V3Style.a(V3Style.TEXT, 0.5 * al), 20)
	for sx in [-1.0, 1.0]:
		V3Style.icon(c, "back" if sx < 0.0 else "enter", o + Vector2(sx * R * 0.82, 0), 11, V3Style.a(V3Style.TEXT, 0.45 * al))
	var kp := o + Vector2(stick_v.x * R, 0)
	c.draw_circle(kp, V3Style.pt(19), V3Style.a(V3Style.TEXT, 0.42 * al))
	c.draw_arc(kp, V3Style.pt(19), 0, TAU, 40, V3Style.a(V3Style.TEXT, 0.85 * al), maxf(1.0, V3Style.pt(1.2)), true)
	if not stick_on:
		V3Style.caps(c, Vector2(bar.position.x, bar.end.y + V3Style.pt(14)), "STEER", 8, V3Style.a(V3Style.TEXT, 0.6), HORIZONTAL_ALIGNMENT_CENTER, bar.size.x)
