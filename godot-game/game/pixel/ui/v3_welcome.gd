class_name V3Welcome
extends CanvasLayer
## Start screen, first minutes, settings and help (12-29, "Welcome new players"). The start screen is a scenic
## view, Halden Flats at sunset, no people: Grigor 12-30 22:33Z about the captain-and-squad poster before it "it looks kind
## of bad ... they're using basically the 3D ... maybe just use a nice, similar to the loading screens where you have a view,
## a scenic view. Just use those scenic views instead."
##
## THE POSTER (that view) is pixel/ui/start/poster.webp (upright) and poster_wide.webp (sideways), any size of that shape;
## CLEAR says how far down the hills start, so the title never covers them. The page shows the same picture while the game loads
## (tools/poster_page.py puts it there) and lets go when this one is drawn. SCENES are the pictures of places for the few
## moments a place has to load. After START the poster fades into the view from above, which sweeps down to him.
##
## THE VIEW FROM ABOVE IS ONE FILE: pixel/ui/start/opening.json (which picture, where its camera stood, its scale, which spot
## is in the middle). Any picture taken with the game's own camera angle works: swap the file, nothing here changes.
##
## Title: the poster covers the screen, the live land loads unseen under it (nothing 3D is drawn then: the phone stays
## cool), nobody can be hurt, the clock stands still and a new game isn't saved until he presses START. START: the
## picture closes in on the captain, at LIVE_M metres of view the live land fades in at the same scale, down to the
## game's own 50 m.
##
## TWO WAYS TO START A NEW GAME (Grigor 12-31 06:52Z "I don't always want to start as new player and have to do the mission.
## I want to start as "free roam" as well where I can just start doing whatever I want"): New player = the first minutes
## below; Free roam = the same morning, place, crew and board, with every button there and nobody sending him anywhere. The
## start screen shows both when nothing is saved; "New game" (start screen, Settings) asks which, and wipes the old captain.
##
## First minutes (New player only): morning, the crew on the radio, the screen starts empty. One thing at a time, said by a
## crew member; each button shows when it is first useful. got(id) says which buttons he has. No step can block him: each
## gives up after a while and hands its button over. Saved in the game's save ("welcome"); older saves have everything.
##
## Scripted tests, photo links (at=, t=, fly= ...) skip all of it unless the link has welcome=1; welcome=0 = never.

const OPENING := "res://pixel/ui/start/opening.json"
const POSTER := "res://pixel/ui/start/poster%s.webp"
const CLEAR := 0.47                # the hills and the sun start this far down the upright poster
const POSTER_FADE := 0.8           # s: poster (or a place's picture) into the game
const SCENES := {"halden": ["res://pixel/ui/start/load_halden%s.webp", "Halden Flats", "Early morning"]}   # place -> picture, name, line
const CFG := "user://v3_settings.cfg"
const LIVE_M := 110.0              # metres of screen height where the live land takes over from the picture
const FADE_M := 82.0               # ... and where the picture is gone
const GAME_M := 50.0               # the game's own view on foot
const SWEEP_A := 2.3               # s: picture only
const SWEEP_B := 1.6               # s: the live view
const START_AT := Vector2(34.5, 10.5)
const START_ROVER := Vector2(41.0, 18.0)
const START_HOUR := 8.2
const COOL_FPS := 20.0
const STEPS := ["walk", "run", "reach", "meet", "wrist", "squad", "free", "done"]
const WAYS := [["new", "New player", "The crew shows you round"], ["roam", "Free roam", "Everything open, go anywhere"]]
const BUTTONS := ["device", "squad", "items", "mode", "extras", "ride"]

static var go_now := false         # NEW GAME reloads the valley and goes straight down to him
static var go_roam := false        # ... into free roam
static var volume := 2             # 0 off, 1 low, 2 full
static var tips := true
static var cool := false
static var fast := false            # the app only (01-01): up to 60 pictures a second instead of 30, as far as the phone keeps up
static var _cap0 := -1.0
static var _idle0 := -1.0

var main: Node3D
var hud
var help                            # the moving help pictures (v3_help.gd)
var phase := "off"                  # title | sweep | loading | off
var sheet := ""                     # "" | settings | help | sure
var step := "done"
var have := {}                      # button id -> true
var _new := false
var _roam := false                  # this game was just begun as free roam
var _t := 0.0
var _phase_t := 0.0
var _step_t := 0.0
var _free_t := 0.0
var _o := {}
var _tex: Texture2D                 # the view from above
var _poster: Texture2D              # the poster, or a place's picture while it loads
var _poster_wide := false
var _scene := ""                    # place whose picture is up instead of the poster
var _load_n := -1                   # frames drawn since the loading picture came up
var _frames := 0
var _pic: Control
var _cv: Control
var _clip: Control                  # the open sheet's body: cuts what scrolls out of it
var _in: Control                    # ... and what draws inside it (in screen places)
var _on: Control                    # the canvas the helpers draw on
var _mat: ShaderMaterial
var _pic_a := 1.0
var _view_h := 690.0
var _view_c := Vector2.ZERO         # the picture view's middle, in camera metres (right, up)
var _from_c := Vector2.ZERO
var _from_h := 690.0
var _live := false                  # the sweep ends in the on-foot view (not flying, driving or far off the picture)
var _hits: Array = []               # [Rect2, id]
var _press := ""
var _finger := -999
var _drag_y := 0.0
var _drag_from := Vector2.ZERO
var _dragged := false
var _scroll := 0.0
var _room := 0.0
var _body := Rect2()
var _sheet_t := 0.0
var _seen_touch := false
var _walked := 0.0
var tip_box := Rect2()            # where the hint was drawn last (tests)
var _hid := false                 # the buttons are away because of the start screen
var _ran := 0.0
var _last := Vector3.INF
var _run_t := 0.0
var _tip := ""
var _tip_kind := ""
var _nudged := false
var _pop := {}                      # button id -> when it came (a short ring round it)
var _queue: Array = []              # [seconds, Callable]
var _pack0 := -1
var _shouted := false
var _picking := false               # the squad step is still at "who comes?"
var _time_was := true
var _save_was := false


# ------------------------------------------------------------------ before the valley is built
static func wanted(opts: Dictionary, tree: SceneTree) -> bool:
	var w := str(opts.get("welcome", ""))
	if w != "":
		return w == "1"
	if tree.get_script() != null:
		return false
	for k in PlaySave.PLACING:
		if opts.has(k):
			return false
	return true


## a new game stands him on the pad's town side in the morning, the rover beside him, the crew aboard the ship
## (Grigor 12-31: "the squad isn't automatically assigned to me. The squad is whoever I say comes with me")
static func pre(opts: Dictionary, save: PlaySave, tree: SceneTree) -> bool:
	if save != null and not save.loaded.is_empty() or not wanted(opts, tree):
		return false
	if not opts.has("at"):
		opts["at"] = "%f,%f" % [START_AT.x, START_AT.y]
	if not opts.has("t"):
		opts["t"] = str(START_HOUR)
	if not opts.has("rover_at"):
		opts["rover_at"] = "%f,%f" % [START_ROVER.x, START_ROVER.y]
	return true


# ------------------------------------------------------------------ setup (last in valley_main._ready)
func setup(m: Node3D, fresh: bool, tree: SceneTree, asked: Dictionary) -> void:
	main = m
	hud = m.hud
	name = "Welcome"
	layer = 20
	_new = fresh
	_pic = Control.new()
	_pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic.draw.connect(_draw_pic)
	_pic.visible = false
	add_child(_pic)
	_cv = Control.new()
	_cv.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cv.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cv.draw.connect(_draw_ui)
	add_child(_cv)
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.visible = false
	add_child(_clip)
	_in = Control.new()
	_in.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_in.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_in.draw.connect(_draw_body)
	_clip.add_child(_in)
	help = (load("res://pixel/ui/v3_help.gd") as GDScript).new()
	if tree.get_script() == null or asked.get("welcome", "0") == "1":
		_load_cfg()
		_apply_cfg()
	step = "walk" if fresh and tips else "done"
	if step == "done":
		_give_all()
	m.play.save.register("welcome", func(): return {"step": step, "have": have.keys()}, _load_state)
	if wanted(asked, tree):
		if go_now:
			go_now = false
			_scene = "halden"
			_title()
			_begin(go_roam)
		else:
			_title()
	elif step != "done":
		_give_all()
		step = "done"


func _load_state(d) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	step = String(d.get("step", "done"))
	if not step in STEPS or not tips:
		step = "done"
	have = {}
	if step == "done":
		_give_all()
		return
	for k in d.get("have", []):
		have[String(k)] = true


func _give_all() -> void:
	for k in BUTTONS:
		have[k] = true


## has this button come yet? (the HUD asks before it lays one out)
func got(id: String) -> bool:
	return have.has(id)


func give(id: String) -> void:
	if have.has(id):
		return
	have[id] = true
	_pop[id] = _t


func covers() -> bool:
	return phase != "off" or sheet != ""


# ------------------------------------------------------------------ title and sweep
func _title() -> void:
	phase = "title"
	_phase_t = 0.0
	_o = JSON.parse_string(FileAccess.get_file_as_string(OPENING))
	_pic.visible = true
	hud.visible = false
	_hid = true
	_time_was = main.time_run
	main.time_run = false
	_save_was = main.play.save.on
	if _new:
		main.play.save.on = false          # closing the page on the title is not a game begun
	_hold(true)


## nobody gets hurt or thirsty while the title is up
func _hold(on: bool) -> void:
	for n in [main.play.combat, main.play.body, main.storm]:
		if n != null:
			n.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


## a new game, one of the two ways
func _begin(free: bool) -> void:
	if phase != "title":
		return
	_roam = free
	if free:
		step = "done"
		_give_all()
	else:
		if not tips:                       # he asks to be shown: the crew's tips come back on
			tips = true
			_save_cfg()
		step = "walk"
		have = {}
	_go()


func _go() -> void:
	if phase != "title":
		return
	phase = "sweep"
	_phase_t = 0.0
	sheet = ""
	_tex = load(String(_o["picture"]))
	_pic_a = 1.0
	_view_c = _pic_c()
	_view_h = _title_h()
	_from_c = _view_c
	_from_h = _view_h
	get_viewport().disable_3d = false
	var r = main.rover
	_live = main.flight.phase == "ground" and main.captain.visible and not (r != null and r.aboard) \
		and main.rig.view_mix < 0.01 and _on_picture(_cam2(main.captain.global_position))
	if _live:
		main.rig.zoom_max = LIVE_M
		main.rig._goal = LIVE_M
		main.rig.snap()
	else:
		_tex = null                        # the poster fades straight into where he is


func _end_sweep() -> void:
	phase = "off"
	_pic.visible = false
	_tex = null                            # the pictures' memory goes back
	_poster = null
	_scene = ""
	if _live:
		main.rig.size = GAME_M
		main.rig._goal = GAME_M
		main.rig.zoom_max = GAME_M
	main.time_run = _time_was
	main.play.save.on = _save_was
	_hold(false)
	_last = main.captain.global_position
	if _new and _save_was:
		main.play.save_now()
	if step != "done" or _roam:
		main.ctl.hint_done = true          # the crew says it instead of the hint line
	_enter(step)


## a world point in the fixed camera's own flat metres: x to the right, y up the screen
func _cam2(p: Vector3) -> Vector2:
	var b: Basis = main.rig.camera.global_basis
	return Vector2(p.dot(b.x), p.dot(b.y))


## the middle of the picture (asked when needed: the camera turns to its angle a frame after the start)
func _pic_c() -> Vector2:
	return _cam2(Vector3(float(_o["cam"][0]), float(_o["cam"][1]), float(_o["cam"][2])))


func _pic_size() -> Vector2:
	return _tex.get_size() / float(_o["ppm"]) if _tex != null else Vector2(400, 600)


func _aspect() -> float:
	var vs := _vs()
	return vs.x / maxf(vs.y, 1.0)


func _title_h() -> float:
	var ps := _pic_size()
	return minf(float(_o.get("tall", 600)), minf(ps.y, ps.x / _aspect()) * 0.98)


func _on_picture(c: Vector2) -> bool:
	var d := (c - _pic_c()).abs()
	var ps := _pic_size() * 0.5
	return d.x < ps.x - LIVE_M * _aspect() * 0.5 and d.y < ps.y - LIVE_M * 0.5


func _sweep(delta: float) -> void:
	_phase_t += delta
	var cam: Camera3D = main.rig.camera
	if not _live:
		# he is somewhere the view from above doesn't show (the forest, in the air): the poster fades into the live land
		if _phase_t >= POSTER_FADE:
			_end_sweep()
		return
	if _phase_t < SWEEP_A:
		main.rig.size = LIVE_M
		main.rig._goal = LIVE_M
		var k := smoothstep(0.0, 1.0, _phase_t / SWEEP_A)
		_view_h = _from_h * pow(LIVE_M / _from_h, k)
		# the middle travels with the closing view, so he slides to the centre instead of jumping there
		var w := (_from_h - _view_h) / maxf(_from_h - LIVE_M, 1.0)
		_view_c = _from_c.lerp(_cam2(cam.global_position), w)
		return
	var k2 := clampf((_phase_t - SWEEP_A) / SWEEP_B, 0.0, 1.0)
	var h := LIVE_M * pow(GAME_M / LIVE_M, ease(k2, -1.8))
	main.rig.size = h
	main.rig._goal = h
	_view_h = h
	_view_c = _cam2(cam.global_position)
	_pic_a = clampf(inverse_lerp(FADE_M, LIVE_M, h), 0.0, 1.0)
	if k2 >= 1.0:
		_end_sweep()


# ------------------------------------------------------------------ per frame
func _vs() -> Vector2:
	return _cv.get_viewport_rect().size


## Grigor NOTE 12-30 r1798613270076 "Seems like I lost buttons" (10 min into a new game): however the first steps go,
## every button is his after BUTTONS_BY seconds of play
const BUTTONS_BY := 240.0
var _play_t := 0.0


func _process(delta: float) -> void:
	delta /= maxf(Engine.time_scale, 0.01)
	_t += delta
	_frames += 1
	if _frames == 3 and OS.has_feature("web"):
		JavaScriptBridge.eval("window.hcPosterGone && window.hcPosterGone()", true)      # the page's own poster lets go
	if phase == "off":
		_play_t += delta
		if _play_t > BUTTONS_BY and have.size() < BUTTONS.size():
			_give_all()
	_sheet_t = move_toward(_sheet_t, 1.0 if sheet != "" else 0.0, delta * 7.0)
	match phase:
		"title":
			_phase_t += delta
			hud._measure()                 # the HUD is off: keep the point size right
			# after the land under it has been drawn once, nothing 3D is drawn until START
			if _phase_t > 3.0 and not get_viewport().disable_3d:
				get_viewport().disable_3d = true
			_pic.queue_redraw()
		"sweep":
			_sweep(delta)
			_pic.queue_redraw()
		"loading":
			# the picture has to be on the screen before the valley is built again: nothing is drawn while that runs
			_pic.queue_redraw()
			_load_n += 1
			if _load_n == 4:
				main.play.press("new_game")
		_:
			if _hid and main.play != null and not main.play.photo:     # only what this screen hid: the plan map and link hud=0 hide it too
				_hid = false
				hud.visible = true
			if sheet == "":
				_story(delta)
	for q in _queue:
		q[0] -= delta
	for q in _queue.filter(func(e): return e[0] <= 0.0):
		_queue.erase(q)
		(q[1] as Callable).call()
	if covers() or _sheet_t > 0.0 or _tip != "" or not _pop.is_empty() or not _hits.is_empty():
		_cv.queue_redraw()
	if sheet == "help" and help != null:
		help.tick(delta)
	elif _sheet_t <= 0.0 and help != null:
		help.drop()


func _exit_tree() -> void:
	if get_viewport() != null:
		get_viewport().disable_3d = false


# ------------------------------------------------------------------ the first minutes
func _later(s: float, f: Callable) -> void:
	_queue.append([s, f])


## a crew member says it: over their head when they are on the screen, else over the radio (a line at the top)
func _crew(n: String, text: String) -> void:
	var cr = main.rover.crew if main.rover != null else {}
	var nd: Node3D = cr[n]["node"] if cr.has(n) else null
	if nd != null and nd.is_visible_in_tree():
		var vs := _vs()
		var sp: Vector2 = main.rig.camera.unproject_position(nd.global_position + Vector3(0, 1.8, 0))
		if Rect2(Vector2.ZERO, vs).grow(-V3Style.pt(50)).has_point(sp):
			hud.say(nd, n, text, 5.0)
			return
	hud.toast("%s: %s" % [n, text], 4.0)


func _rhea() -> Node3D:
	var ppl = main.play.people
	return ppl.node_of(ppl.by_id["rhea"]) if ppl.by_id.has("rhea") else null


func _way(to: Vector3) -> String:
	var c: Vector3 = main.captain.global_position
	return main.play.screen_way(Vector2(to.x - c.x, to.z - c.z))


## nobody of the crew is with him: they are aboard until he picks someone
func _alone() -> bool:
	return main.play.crew == null or main.play.crew.members().is_empty()


func _job() -> bool:
	return not main.play.jobs.active.is_empty()


func _enter(s: String) -> void:
	step = s
	_step_t = 0.0
	_nudged = false
	_say_tip("", "")
	var tap: bool = main.ctl == null or main.ctl.tap_mode()
	match s:
		"walk":
			_walked = 0.0
			var rh := _rhea()
			_later(0.5, func(): _crew("Kaia", "Morning, Captain. Rhea wants you. She's by the road lamp, %s." % _way(rh.global_position) if rh != null else "Morning, Captain."))
			_later(1.6, func(): if step == "walk": _say_tip("Tap the ground to walk" if tap else "Slide your left thumb to walk", "tap"))
		"run":
			_ran = 0.0
			_later(0.4, func(): _crew("Kaia", "Rhea doesn't like waiting."))
			_say_tip("Tap twice to run" if tap else "Push further to run", "two" if tap else "tap")
		"reach":
			pass
		"meet":
			_crew("Kaia", "That should be her, under the lamp.")
			main.play.people.extra_lines["rhea"] = ["You took your time, Captain. I've got work, if you've got a ship."]
			_say_tip("Tap Rhea to talk", "tap")
		"wrist":
			main.play.people.extra_lines.erase("rhea")
			_later(1.2, func():
				give("device")
				hud.device.tab = "jobs"
				_crew("Kaia", "It's on your wrist, Captain. Have a look.")
				_say_tip("Tap your wrist device, top left", "tap"))
		"squad":
			_shouted = false
			_picking = _alone()
			_later(0.8, func():
				give("squad")
				if _alone():
					_crew("Rook", "Long way to that ledge. Take who you like.")
					_say_tip("Tap SQUAD and pick who comes", "tap")
				else:
					_crew("Rook", "Long way to that ledge. Hold SQUAD and we'll fall in.")
					_say_tip("Hold SQUAD, slide to an order, let go", "hold"))
		"free":
			_free_t = 0.0
			_pack0 = -1
			give("ride")
			give("extras")
		"done":
			_give_all()


func _say_tip(t: String, kind: String) -> void:
	_tip = t
	_tip_kind = kind
	_cv.queue_redraw()


func _next(to: String) -> void:
	_queue.clear()
	_enter(to)


func _story(delta: float) -> void:
	if step == "done":
		return
	var c: Vector3 = main.captain.global_position
	var d := 0.0
	if _last != Vector3.INF:
		d = Vector2(c.x - _last.x, c.z - _last.z).length()
		if d > 3.0:
			d = 0.0                         # a load or a seat: not a step
	_last = c
	_walked += d
	if delta > 0.0 and d / delta > 2.6:
		_ran += d
	_step_t += delta
	if main.play.combat.in_fight():             # a fight waits for nobody: everything he may need, now
		_give_all()
		_say_tip("", "")
	var rh := _rhea()
	var near := 1.0e9
	if rh != null:
		near = Vector2(c.x - rh.global_position.x, c.z - rh.global_position.z).length()
	var early: bool = step in ["walk", "run", "reach", "meet"]
	if early and _job():
		_next("wrist")
		return
	match step:
		"walk":
			if _walked > 5.0:
				_next("run")
			elif _step_t > 16.0 and not _nudged:
				_nudged = true
				_crew("Rook", "Tap the ground, up toward the road." if main.ctl.tap_mode() else "Left thumb, Captain. Up toward the road.")
			elif _step_t > 90.0:
				_next("run")
		"run":
			if near < 14.0:
				_next("meet")
			elif _ran > 4.0 or _step_t > 14.0:
				_next("reach")
		"reach":
			if near < 14.0:
				_next("meet")
			elif _step_t > 25.0 and not _nudged and rh != null:
				_nudged = true
				_crew("Kaia", "Rhea's %s, under the road lamp." % _way(rh.global_position))
			elif _step_t > 120.0:             # he'd rather look around: fine, everything is his
				_crew("Kaia", "Rhea can wait. Have a look around, Captain.")
				_next("free")
				give("device")
				give("squad")
		"meet":
			var talking: bool = not hud.convo.is_empty() or _talk_window()
			if talking and _tip != "":
				_say_tip("", "")
				hud._toasts.clear()                 # sideways the window sits where the radio lines are
			if near > 45.0 or (_step_t > 120.0 and not talking):
				_next("free")
				give("device")
				give("squad")
		"wrist":
			if hud.device.is_open():
				_say_tip("", "")
				_nudged = true
			elif _nudged:
				_next("squad")
			elif _step_t > 45.0:
				_next("squad")
		"squad":
			# nobody comes along until he says so: first who, then the orders (the squad's own list and fan)
			if _picking:
				if hud.stack_open:
					_say_tip("", "")
					hud._toasts.clear()             # the radio lines would cover the list's title
				elif not _alone():
					_picking = false
					_step_t = 0.0
					_say_tip("Hold SQUAD, slide to an order, let go", "hold")
				elif have.has("squad") and _tip == "" and _step_t > 2.0:
					_say_tip("Tap SQUAD and pick who comes", "tap")      # closed without a pick
				if _picking and _step_t > 60.0 and not hud.stack_open:
					_next("free")
			elif hud.squad != null and hud.squad.shout:
				_shouted = true
				_say_tip("", "")
			elif _shouted or _step_t > 45.0:
				_next("free")
		"free":
			_free_t += delta
			var n: int = main.play.kit.pack.used() if main.play.kit.pack.has_method("used") else 0
			if _pack0 < 0:
				_pack0 = n
			if not have.has("items") and (n > _pack0 or _free_t > 45.0 or float(main.play.body_status().get("water", 1.0)) < 0.6):
				give("items")
				_crew("Sefu", "Water's in your pack. Hold ITEMS when you're dry.")
			if not have.has("mode") and _free_t > 100.0:
				give("mode")
				_crew("Rook", "If it gets rough out here, hold MODE and go quiet." if _alone() else "If it gets rough out here, hold MODE. We'll go quiet with you.")
			if have.has("items") and have.has("mode") and _free_t > 110.0:
				step = "done"
				_give_all()


## the bottom dialogue window, once it is in the build (its own thread makes it)
func _talk_window() -> bool:
	var w = hud.get("talk")
	return w != null and w.has_method("is_open") and w.is_open()


# ------------------------------------------------------------------ settings
func _load_cfg() -> void:
	var c := ConfigFile.new()
	if c.load(CFG) == OK:
		volume = clampi(int(c.get_value("s", "volume", 2)), 0, 2)
		tips = bool(c.get_value("s", "tips", true))
		cool = bool(c.get_value("s", "cool", false))
		# 01-01: the app aims at 60 unless he picks 30 himself (an older file's "fast" = false only meant the old default)
		fast = AppBuild.on() and not cool and (int(c.get_value("s", "pace", 2)) == 2)
	else:
		fast = AppBuild.on()


func _save_cfg() -> void:
	var c := ConfigFile.new()
	c.set_value("s", "volume", volume)
	c.set_value("s", "tips", tips)
	c.set_value("s", "cool", cool)
	c.set_value("s", "fast", fast)
	c.set_value("s", "pace", 0 if cool else 2 if fast else 1)
	c.save(CFG)
	_apply_cfg()


func _apply_cfg() -> void:
	AudioServer.set_bus_volume_db(0, [-80.0, -13.0, 0.0][volume])
	if _cap0 < 0.0 and FrameCap.cap_fps > 0.0:
		_cap0 = FrameCap.cap_fps
		_idle0 = FrameCap.idle_fps
	if _cap0 > 0.0:
		FrameCap.cap_fps = minf(COOL_FPS, _cap0) if cool else maxf(60.0, _cap0) if fast else _cap0
		FrameCap.idle_fps = 12.0 if cool else _idle0


## [heading] or [id, label, [choices], which]
func rows() -> Array:
	var ct = main.ctl
	var out := [["Sound"], ["volume", "Volume", ["Off", "Low", "Full"], volume],
		["Moving"], ["move", "On foot", ["Tap", "Stick"], 0 if ct.tap_mode() else 1],
		["alt", "Flying height", ["Stick", "Slider", "Buttons"], V3Controls.ALT_MODES.find(ct.alt_mode)],
		["ring", "Flight ring", ["Off", "On"], int(main.flight_ring_on)],
		["Reading"], ["text", "Text", ["Normal", "Bigger"], int(ct.big_text)],
		["crew", "Crew colour", ["Teal", "Blue"], int(ct.blue_crew)],
		["Help"], ["tips", "Crew tips", ["Off", "On"], int(tips)]]
	if step != "done":
		out.append(["every", "Show every button", ["No", "Yes"], int(BUTTONS.all(func(b): return have.has(b)))])
	if _cap0 > 0.0:
		out += [["Phone"], ["pace", "Smoothness", ["Cooler", "30 a second", "Up to 60"], 0 if cool else 2 if fast else 1] if AppBuild.on() \
			else ["cool", "Cooler phone", ["Off", "On"], int(cool)]]
	if AppGraphics.here():
		var w := AppGraphics.next()
		out += [["gfx", "Graphics" if w == AppGraphics.way() else "Restart the app", ["Before", "Metal"], int(w == "metal")]]
	return out


func _choose(id: String, i: int) -> void:
	var ct = main.ctl
	match id:
		"volume":
			volume = i
			if i > 0 and main.play.sound.muted:
				main.play.press("unmute")          # an old save's Sound: Off
			_save_cfg()
		"move":
			if (i == 0) != ct.tap_mode():
				main.ui_press("move_mode")
		"alt":
			if ct.alt_mode != V3Controls.ALT_MODES[i]:
				main.ui_press("alt_mode:" + V3Controls.ALT_MODES[i])
		"ring":
			main.flight_ring_on = i == 1
		"text":
			if ct.big_text != (i == 1):
				ct.toggle_option("big_text")
		"crew":
			if ct.blue_crew != (i == 1):
				ct.toggle_option("blue_crew")
		"tips":
			tips = i == 1
			_save_cfg()
			if not tips and step != "done":
				_queue.clear()
				_enter("done")
			elif tips and phase == "title" and _new and step == "done":
				step = "walk"
				have = {}
		"every":
			if i == 1:
				_give_all()
		"pace":
			cool = i == 0
			fast = i == 2
			_save_cfg()
		"cool":
			cool = i == 1
			_save_cfg()
		"gfx":
			AppGraphics.choose("metal" if i == 1 else "before")


# ------------------------------------------------------------------ sheets
func open(which: String) -> void:
	sheet = which
	_scroll = 0.0
	hud.release_all()
	hud.device.close()
	_cv.queue_redraw()


func close() -> void:
	sheet = ""


## stuck anywhere on foot: back beside the ship, the crew with him
func unstick() -> void:
	close()
	var m = main
	if m.flight.phase != "ground" or not m.captain.visible or (m.rover != null and m.rover.aboard):
		hud.toast("Get out first, then ask again.")
		return
	if m.play.combat.in_fight():
		hud.toast("Not in the middle of a fight.")
		return
	BugReports.tell("said: I'm stuck", "at %s" % str(m.captain.position.round()))
	var at: Vector3 = m.play.kit.ramp() + Vector3(-1.5, 0, 1.5)
	m.captain.position = Vector3(at.x, m.ground.height_at(at.x, at.z), at.z)
	m.ctl.goto = null
	m.rig.snap()
	_last = m.captain.position
	hud.toast("Back at the ship.")


func _tap(id: String) -> void:
	if id.begins_with("set:"):
		var b := id.split(":")
		_choose(b[1], int(b[2]))
		return
	if id.begins_with("over:"):
		go_now = true
		go_roam = id == "over:roam"
		sheet = ""
		_scene = "halden"                  # a new game starts there
		_poster = null
		_pic.visible = true
		hud.visible = false
		phase = "loading"
		_load_n = 0
		get_viewport().disable_3d = false
		return
	match id:
		"go":
			_go()
		"new", "roam":
			_begin(id == "roam")
		"settings", "help", "sure":
			open(id)
		"close", "no":
			close()
		"stuck":
			unstick()


# ------------------------------------------------------------------ touch (this node is last in the tree, so it hears first)
func _input(e: InputEvent) -> void:
	if not covers():
		return
	if e is InputEventScreenTouch:
		_seen_touch = true
		if e.pressed:
			_down(e.index, e.position)
		else:
			_up(e.index, e.position)
	elif e is InputEventScreenDrag:
		_move(e.index, e.position)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.device != InputEvent.DEVICE_ID_EMULATION and not _seen_touch:
			if e.pressed:
				_down(-2, e.position)
			else:
				_up(-2, e.position)
	elif e is InputEventMouseMotion:
		if e.device != InputEvent.DEVICE_ID_EMULATION and not _seen_touch:
			_move(-2, e.position)
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_scroll = clampf(_scroll + V3Style.pt(40) * (-1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0), 0.0, _room)
	elif not e is InputEventKey:
		return
	get_viewport().set_input_as_handled()


func _hit(p: Vector2) -> String:
	var k := V3Style.pick(_hits.map(func(h): return h[0]), p)
	return String(_hits[k][1]) if k >= 0 else ""


func _down(i: int, p: Vector2) -> void:
	if _finger != -999:
		return
	_finger = i
	_press = _hit(p)
	_drag_from = p
	_drag_y = p.y
	_dragged = false


func _move(i: int, p: Vector2) -> void:
	if i != _finger:
		return
	if p.distance_to(_drag_from) > V3Style.pt(9):
		_dragged = true
	if _dragged and sheet != "":
		_scroll = clampf(_scroll - (p.y - _drag_y), 0.0, _room)
	_drag_y = p.y


func _up(i: int, p: Vector2) -> void:
	if i != _finger:
		return
	_finger = -999
	var id := _press
	_press = ""
	if _dragged and sheet != "" or phase in ["sweep", "loading"]:
		return
	if id != "" and _hit(p) == id:
		_tap(id)
	elif id == "" and sheet != "" and not _sheet_rect().has_point(p):
		close()                             # his rule: a tap outside closes every card


# ------------------------------------------------------------------ drawing
## how the picture's morning looks at the hour he left off
func _tint() -> Color:
	var h: float = main.hour
	var night := Color(0.17, 0.27, 0.56)
	var day := Color(1.0, 1.0, 1.0)
	var dusk := Color(0.95, 0.74, 0.66)
	if h < 5.0 or h >= 21.0:
		return night
	if h < 6.5:
		return night.lerp(day, (h - 5.0) / 1.5)
	if h < 17.5:
		return day
	if h < 19.0:
		return day.lerp(dusk, (h - 17.5) / 1.5)
	return dusk.lerp(night, (h - 19.0) / 2.0)


func _is_wide() -> bool:
	var vs := _vs()
	return vs.x > vs.y * 1.1


## where a poster stands: it covers the screen; upright it slides up when the screen is short, so the hills stay
## clear of the title (tools/poster_page.py does the same sum for the page)
static func poster_rect(vs: Vector2, sz: Vector2, pt: float, scene: bool) -> Rect2:
	var k := maxf(vs.x / sz.x, vs.y / sz.y)
	var s := sz * k
	var y := (vs.y - s.y) * 0.15
	if scene:
		y = (vs.y - s.y) * 0.6
	elif vs.x <= vs.y * 1.1:
		y = clampf(title_low(vs, pt) + pt * 14 - CLEAR * s.y, vs.y - s.y, 0.0)
	return Rect2(Vector2((vs.x - s.x) * 0.5, y), s)


## the upright title's type size, and where its second line ends
static func title_size(vs: Vector2, pt: float) -> float:
	return minf(pt * 52, (vs.x - pt * 48) / 6.4)


static func title_low(vs: Vector2, pt: float) -> float:
	return pt * 34 + title_size(vs, pt) * 1.94


func _draw_pic() -> void:
	var vs := _vs()
	var pa := 1.0 if phase != "sweep" else 1.0 - smoothstep(0.0, 1.0, _phase_t / POSTER_FADE)
	if _tex != null and _pic_a > 0.0:
		var k := vs.y / _view_h
		var c0 := _pic_c()
		var sz := _pic_size() * k
		var mid := vs * 0.5 + Vector2(c0.x - _view_c.x, _view_c.y - c0.y) * k
		var t := _tint()
		if _pic_a >= 1.0:
			_pic.draw_rect(Rect2(Vector2.ZERO, vs), Color("b5643c") * Color(t.r, t.g, t.b))
		_pic.draw_texture_rect(_tex, Rect2(mid - sz * 0.5, sz), false, Color(t.r, t.g, t.b, _pic_a))
	if pa <= 0.0:
		return
	if _poster == null or _poster_wide != _is_wide():       # turned on its side: the other picture
		_poster_wide = _is_wide()
		_poster = load(String(SCENES[_scene][0] if _scene != "" else POSTER) % ("_wide" if _poster_wide else ""))
	var r := poster_rect(vs, _poster.get_size(), V3Style.unit, _scene != "")
	if phase == "sweep":                                     # it opens a little as it goes
		var g := 1.0 + 0.06 * smoothstep(0.0, 1.0, _phase_t / POSTER_FADE)
		r = Rect2(vs * 0.5 + (r.position - vs * 0.5) * g, r.size * g)
	_pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if pa >= 1.0 else CanvasItem.TEXTURE_FILTER_LINEAR
	_pic.draw_texture_rect(_poster, r, false, Color(1, 1, 1, pa))


func _shade(r: Rect2, top: Color, bottom: Color) -> void:
	_on.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))


func _draw_ui() -> void:
	_hits.clear()
	_on = _cv
	_clip.visible = _sheet_t > 0.0
	if _scene != "" and phase != "off":
		_draw_scene()
	elif phase == "title" or phase == "sweep":
		_draw_title()
	elif phase == "off":
		_draw_tip()
	if _sheet_t > 0.0:
		_draw_sheet()


func _button(r: Rect2, id: String, label: String, note := "", main_one := false) -> void:
	var c := _on
	var down := _press == id
	var pt := V3Style.unit
	var ink := V3Style.TEXT
	if main_one:
		ink = V3Style.SMOKE
		c.draw_style_box(V3Style.box(V3Style.AMBER_DOWN if down else V3Style.AMBER, Color(0, 0, 0, 0), 6), r)
	else:
		c.draw_style_box(V3Style.box(V3Style.a(V3Style.GLASS if down else V3Style.SMOKE, 0.82), V3Style.a(V3Style.DAY_TEXT, 0.5), 6), r)
	var fs := V3Style.pt(V3Style.size_of(20 if main_one else 14))
	var y := r.get_center().y + fs * 0.36
	if main_one:
		V3Style.caps(c, Vector2(r.position.x + pt * 18, y), label, 20, ink, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
		if note != "":
			var w := V3Style.text_size(note, 14, 500).x
			if w < r.size.x - V3Style.caps_width(label, 20, 700) - pt * 48:
				V3Style.text(c, Vector2(r.end.x - pt * 18 - w, y - pt), note, 14, ink, HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
	else:
		if note != "":
			y -= pt * 9
			V3Style.text(c, Vector2(r.get_center().x - V3Style.text_size(note, 12, 500).x * 0.5, r.get_center().y + pt * 17), note, 12, V3Style.DIM_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
		var w2 := V3Style.text_size(label, 14, 500).x
		V3Style.text(c, Vector2(r.get_center().x - w2 * 0.5, y), label, 14, ink, HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
	_hits.append([r, id])


func _draw_title() -> void:
	var c := _cv
	var vs := _vs()
	var pt := V3Style.unit
	var al := 1.0
	if phase == "sweep":
		al = clampf(1.0 - _phase_t / 0.45, 0.0, 1.0)
		if al <= 0.0:
			return
	c.modulate.a = 1.0
	var dark := Color(0.028, 0.035, 0.071, 0.60 * al)
	var clear := Color(0.028, 0.035, 0.071, 0.0)
	_shade(Rect2(0, 0, vs.x, vs.y * 0.30), dark, clear)
	var wide := _is_wide()
	var m: float = pt * 24 + (hud.side if wide else 0.0)
	var fs := int(round(title_size(vs, pt) if not wide else pt * 34))
	var f := V3Style.font(700, 118.0, fs * 0.05)
	var col := V3Style.a(V3Style.DAY_TEXT, al)
	if wide:
		_shade(Rect2(0, vs.y * 0.6, vs.x, vs.y * 0.4), clear, dark)
		c.draw_string(f, Vector2(m, hud.safe_top + pt * 12 + fs), "HUMAN CITIZEN", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	else:
		for i in 2:
			var word: String = ["HUMAN", "CITIZEN"][i]
			var ww := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x - fs * 0.05
			var at := Vector2((vs.x - ww) * 0.5, hud.safe_top + pt * 26 + fs * (1.0 + 0.94 * i))
			for o in 12:       # a soft dark edge (on a short screen the sun is behind it), from the same letters: an outline
				var off := Vector2.from_angle(TAU * o / 6.0) * pt * (1.5 if o < 6 else 3.5)        # costs a font sheet of its own
				c.draw_string(f, at + off + Vector2(0, pt), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.10, 0.03, 0.07, 0.10 * al))
			c.draw_string(f, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	if phase == "sweep":
		return
	# the way in, in the middle (on the left when the phone lies on its side), two quiet words below it
	var w := minf(vs.x - m * 2, pt * 236)
	var x := m if wide else (vs.x - w) * 0.5
	var bot: float = vs.y - hud.safe_bottom - pt * (16 if not wide else 0)
	var y1 := bot - pt * 44
	var bh := pt * 66
	var by := y1 - pt * 6 - bh
	if not _new:
		_pill(Rect2(x, by, w, bh), "go", "Continue", "%s, day %d" % [main.place_name(), main.play.day])
	elif wide:                              # side by side: the view stays clear
		w = minf(w, (vs.x - m * 2 - pt * 12) * 0.5)
		_pill(Rect2(x, by, w, bh), "new", WAYS[0][1], WAYS[0][2])
		_pill(Rect2(x + w + pt * 12, by, w, bh), "roam", WAYS[1][1], WAYS[1][2])
	else:
		_pill(Rect2(x, by - bh - pt * 10, w, bh), "new", WAYS[0][1], WAYS[0][2])
		_pill(Rect2(x, by, w, bh), "roam", WAYS[1][1], WAYS[1][2])
	var half := w * 0.5
	_word(Rect2(x, y1, half, pt * 44), "help" if _new else "sure", "How to play" if _new else "New game")
	_word(Rect2(x + half, y1, half, pt * 44), "settings", "Settings")


func _pill(r: Rect2, id: String, label: String, note: String) -> void:
	var pt := V3Style.unit
	_on.draw_style_box(V3Style.box(V3Style.a(V3Style.GLASS if _press == id else V3Style.SMOKE, 0.78), V3Style.a(V3Style.DAY_TEXT, 0.75), 28), r)
	var up := pt * 9 if note != "" else 0.0
	var fs := V3Style.pt(V3Style.size_of(20))
	var lw := V3Style.caps_width(label, 20, 700)
	V3Style.caps(_on, Vector2(r.get_center().x - lw * 0.5, r.get_center().y + fs * 0.36 - up), label, 20, V3Style.DAY_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
	if note != "":
		var nw := V3Style.text_size(note, 13, 500).x
		V3Style.text(_on, Vector2(r.get_center().x - nw * 0.5, r.get_center().y + pt * 21), note, 13, V3Style.a(V3Style.DAY_TEXT, 0.85), HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
	_hits.append([r, id])


func _word(r: Rect2, id: String, label: String) -> void:
	var w := V3Style.text_size(label, 14, 500).x
	var at := Vector2(r.get_center().x - w * 0.5, r.get_center().y + V3Style.pt(V3Style.size_of(14)) * 0.36)
	V3Style.text(_on, at + Vector2(0, V3Style.unit), label, 14, Color(0, 0, 0, 0.6), HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
	V3Style.text(_on, at, label, 14, V3Style.AMBER if _press == id else V3Style.DAY_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
	_hits.append([r, id])


## a place's picture while it loads: its name and one line, bottom left
func _draw_scene() -> void:
	var vs := _vs()
	var pt := V3Style.unit
	var al := 1.0 if phase == "loading" else clampf(1.0 - _phase_t / 0.45, 0.0, 1.0)
	if al <= 0.0:
		return
	_shade(Rect2(0, vs.y * 0.7, vs.x, vs.y * 0.3), Color(0.028, 0.035, 0.071, 0.0), Color(0.028, 0.035, 0.071, 0.7 * al))
	var at := Vector2(hud.side + pt * 28, vs.y - hud.safe_bottom - pt * 40)
	V3Style.text(_cv, at, SCENES[_scene][1], 22, V3Style.a(V3Style.DAY_TEXT, al), HORIZONTAL_ALIGNMENT_LEFT, -1, 650)
	V3Style.text(_cv, at + Vector2(0, pt * 22), SCENES[_scene][2], 14, V3Style.a(V3Style.DAY_TEXT, 0.85 * al), HORIZONTAL_ALIGNMENT_LEFT, -1, 500)


## one short line at the bottom with a finger showing the touch; gone once he has done it
func _draw_tip() -> void:
	var c := _cv
	var pt := V3Style.unit
	var vs := _vs()
	for id in _pop.keys():
		var age: float = _t - float(_pop[id])
		if age > 6.0:
			_pop.erase(id)
			continue
		var at := Vector2.ZERO
		var r := pt * 24
		match id:
			"device":
				for b in hud._buttons:
					if b["id"] == "device":
						at = b["c"]
			"squad":
				if hud.squad != null and hud.squad.btn_r > 0.0:
					at = hud.squad.btn_c
					r = hud.squad.btn_r
			_:
				if hud.holds != null:
					for b in hud.holds.btns:
						if b["id"] == id:
							at = b["c"]
							r = b["r"]
		if at != Vector2.ZERO:
			var k := fmod(age, 1.2) / 1.2
			c.draw_arc(at, r + pt * (2 + 12 * k), 0, TAU, 40, V3Style.a(V3Style.DAY_TEXT, 0.8 * (1.0 - k)), maxf(1.0, pt * 1.6), true)
	if _tip == "" or hud.device.is_open() or hud.ring_open or hud.hidden_t > 0.0 or not hud.visible or hud.talking():
		return
	var tw := V3Style.text_size(_tip, 14, 500).x
	var h := pt * 44
	var w := tw + pt * 58
	var foot_y: float = vs.y - hud.safe_bottom - pt * 26
	if hud.foot != null and hud.foot.sw_r > 0.0:      # above the move switch and its bar, never on them
		foot_y = minf(minf(hud.foot.sw_c.y - hud.foot.sw_r, hud.foot.bar_top) - pt * 8, foot_y)
	var r2 := Rect2(Vector2((vs.x - w) * 0.5, foot_y - h), Vector2(w, h))
	tip_box = r2
	c.draw_style_box(V3Style.box(V3Style.a(V3Style.SMOKE, 0.9), V3Style.a(V3Style.HAIRLINE, 0.9), 6), r2)
	draw_finger(c, r2.position + Vector2(pt * 24, h * 0.5), _tip_kind, _t, pt)
	V3Style.text(c, Vector2(r2.position.x + pt * 44, r2.get_center().y + V3Style.pt(V3Style.size_of(14)) * 0.36), _tip, 14, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 500)


## a fingertip: tap | two (a double tap) | hold
static func draw_finger(c: CanvasItem, at: Vector2, kind: String, t: float, pt: float, size := 1.0) -> void:
	var col := V3Style.DAY_TEXT
	c.draw_circle(at, pt * 5.6 * size, V3Style.a(V3Style.SMOKE, 0.9))
	c.draw_circle(at, pt * 4.6 * size, col)
	var k := fmod(t, 1.5) / 1.5
	if kind == "hold":
		var g := clampf(k / 0.65, 0.0, 1.0)
		c.draw_arc(at, pt * 10.0 * size, -PI * 0.5, -PI * 0.5 + TAU * g, 32, col, maxf(1.0, pt * 1.8 * size), true)
		return
	for o in ([0.0, 0.24] if kind == "two" else [0.0]):
		var u: float = (k - 0.1 - o) / 0.45
		if u > 0.0 and u < 1.0:
			c.draw_arc(at, pt * (5.0 + 8.0 * u) * size, 0, TAU, 32, V3Style.a(col, 1.0 - u), maxf(1.0, pt * 1.6 * size), true)


# ------------------------------------------------------------------ the sheets
func _sheet_rect() -> Rect2:
	var vs := _vs()
	var pt := V3Style.unit
	var w := minf(vs.x - pt * 16, pt * 460)
	var h: float = minf(vs.y * 0.84, vs.y - hud.safe_top - pt * 40)
	if vs.x > vs.y * 1.1:
		h = vs.y - hud.safe_top - pt * 16
	if sheet == "sure" or (sheet == "" and _last_sheet == "sure"):
		h = pt * 328 * lerpf(1.0, V3Style.text_scale, 0.6)
	return Rect2(Vector2((vs.x - w) * 0.5, vs.y - pt * 8 - h), Vector2(w, h))


var _last_sheet := ""
func _draw_sheet() -> void:
	if sheet != "":
		_last_sheet = sheet
	var c := _cv
	var pt := V3Style.unit
	var vs := _vs()
	_hits.clear()                           # what is under a sheet can't be pressed
	var k := ease(_sheet_t, -1.8)
	c.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.06, 0.07, 0.08, 0.5 * k))
	var s := _sheet_rect()
	s.position.y += (1.0 - k) * (s.size.y + pt * 20)
	c.draw_style_box(V3Style.box(V3Style.a(V3Style.SMOKE, V3Style.GLASS_SHEET), V3Style.HAIRLINE, 14), s)
	var hh := pt * 54
	var title: String = {"settings": "Settings", "help": "Ask the crew", "sure": "New game"}.get(_last_sheet, "")
	_body = Rect2(Vector2(s.position.x + pt * 14, s.position.y + hh + pt), Vector2(s.size.x - pt * 28, s.size.y - hh - pt * 8))
	c.draw_line(Vector2(s.position.x, s.position.y + hh), Vector2(s.end.x, s.position.y + hh), V3Style.HAIRLINE, maxf(1.0, pt))
	var my := s.position.y + hh * 0.5
	V3Style.caps(c, Vector2(s.position.x + pt * 18, my + V3Style.pt(V3Style.size_of(14)) * 0.36), title, 14, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
	var xr := Rect2(Vector2(s.end.x - pt * 46, my - pt * 18), Vector2(pt * 36, pt * 36))
	c.draw_style_box(V3Style.box(V3Style.a(V3Style.GLASS, 0.7), V3Style.a(V3Style.HAIRLINE, 0.9), 6), xr)
	V3Style.icon(c, "close", xr.get_center(), 13, V3Style.TEXT)
	_hits.append([xr, "close"])
	_clip.position = _body.position
	_clip.size = _body.size
	_in.position = -_body.position
	_in.size = vs
	_in.queue_redraw()


## what is inside the sheet (after _draw_sheet, on its own cut-off canvas)
func _draw_body() -> void:
	if _sheet_t <= 0.0 or _hits.size() != 1:
		return
	_on = _in
	var pt := V3Style.unit
	var y := _body.position.y + pt * 8 - _scroll
	match _last_sheet:
		"settings":
			y = _draw_settings(y)
		"help":
			y = _draw_help(y)
		"sure":
			y = _draw_sure(y)
	_room = maxf(0.0, y + _scroll - _body.end.y + pt * 6)
	_scroll = minf(_scroll, _room)
	var seen := []
	for h in _hits:                         # half scrolled away: only the part that shows can be pressed
		var r: Rect2 = h[0]
		if h[1] != "close":
			r = r.intersection(_body)
		if r.size.y > pt * 14:
			seen.append([r, h[1]])
	_hits = seen
	if _room > pt and _scroll < _room - pt * 4:
		_shade(Rect2(_body.position.x, _body.end.y - pt * 40, _body.size.x, pt * 41), V3Style.a(V3Style.SMOKE, 0.0), V3Style.SMOKE)
		var cx := _body.get_center().x
		_in.draw_polyline(PackedVector2Array([Vector2(cx - pt * 7, _body.end.y - pt * 11), Vector2(cx, _body.end.y - pt * 5), Vector2(cx + pt * 7, _body.end.y - pt * 11)]), V3Style.TEXT, maxf(1.0, pt * 1.5))


func _seen(y: float, h: float) -> bool:
	return y + h > _body.position.y and y < _body.end.y + V3Style.pt(6)


func _draw_settings(y: float) -> float:
	var c := _on
	var pt := V3Style.unit
	var fs := V3Style.pt(V3Style.size_of(14))
	for row in rows():
		if row.size() == 1:
			if _seen(y, pt * 34) and y > _body.position.y - pt * 20:
				V3Style.text(c, Vector2(_body.position.x + pt * 4, y + pt * 25), row[0], 12, V3Style.DIM_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
			y += pt * 34
			continue
		var h := pt * 54
		if _seen(y, h):
			c.draw_line(Vector2(_body.position.x, y), Vector2(_body.end.x, y), V3Style.a(V3Style.HAIRLINE, 0.45), maxf(1.0, pt))
			var ws := []
			var tot := pt * 4
			for o in row[2]:
				var w := maxf(pt * 52, V3Style.text_size(o, 14, 500).x + pt * 20)
				ws.append(w)
				tot += w
			var over: float = tot + V3Style.text_size(row[1], 14, 500).x + pt * 16 - _body.size.x
			if over > 0.0:                       # bigger text on a narrow phone: tighter choices, same letters
				for i in ws.size():
					ws[i] -= over / ws.size()
				tot -= over
			V3Style.text(c, Vector2(_body.position.x + pt * 4, y + h * 0.5 + fs * 0.36), row[1], 14, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
			var box := Rect2(Vector2(_body.end.x - tot, y + pt * 5), Vector2(tot, h - pt * 10))
			c.draw_style_box(V3Style.box(Color("12161a"), Color(0, 0, 0, 0), 6), box)
			var x := box.position.x + pt * 2
			for i in row[2].size():
				var r := Rect2(Vector2(x, box.position.y + pt * 2), Vector2(ws[i], box.size.y - pt * 4))
				var on: bool = i == int(row[3])
				if on:
					c.draw_style_box(V3Style.box(V3Style.GLASS, Color(0, 0, 0, 0), 5), r)
					c.draw_rect(Rect2(r.position.x + pt * 5, r.end.y - pt * 3, r.size.x - pt * 10, pt * 2), V3Style.TEAL_LINE)
				var tw := V3Style.text_size(row[2][i], 14, 500).x
				V3Style.text(c, Vector2(r.get_center().x - tw * 0.5, r.get_center().y + fs * 0.36), row[2][i], 14, V3Style.TEXT if on else V3Style.DIM_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
				_hits.append([r, "set:%s:%d" % [row[0], i]])
				x += ws[i]
		y += h
	if phase == "off":
		y += pt * 14
		if _seen(y, pt * 48):
			_button(Rect2(_body.position.x, y, _body.size.x, pt * 48), "sure", "New game")
		y += pt * 56
	return y


func _wrap(at: Vector2, w: float, s: String, size := 14, col := V3Style.TEXT) -> float:
	var f := V3Style.font(400, 100.0, 0.0)
	var fs := int(round(V3Style.pt(V3Style.size_of(size))))
	_on.draw_multiline_string(f, at + Vector2(0, fs), s, HORIZONTAL_ALIGNMENT_LEFT, w, fs, -1, col)
	return f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, w, fs).y


func _draw_sure(y: float) -> float:
	var pt := V3Style.unit
	y += _wrap(Vector2(_body.position.x + pt * 4, y), _body.size.x - pt * 8, "Starting one wipes this captain's days, jobs and gear. Settings stay.") + pt * 14
	for way in WAYS:
		_button(Rect2(_body.position.x, y, _body.size.x, pt * 58), "over:" + way[0], way[1], way[2])
		y += pt * 66
	_button(Rect2(_body.position.x, y, _body.size.x, pt * 48), "no", "Keep playing" if phase == "off" else "Keep this captain")
	return y + pt * 48


func _draw_help(y: float) -> float:
	var pt := V3Style.unit
	var c := _on
	var n := 2 if _body.size.x < pt * 420 else 4
	var gap := pt * 12
	var w := (_body.size.x - gap * (n - 1)) / n
	var ph := w * 0.8
	var fs := V3Style.pt(V3Style.size_of(14))
	var th := fs * 2.6
	var i := 0
	y += pt * 4
	for t in help.TILES:
		var at := Vector2(_body.position.x + (i % n) * (w + gap), y + (i / n) * (ph + th + pt * 10))
		if _seen(at.y, ph + th):
			help.draw(c, Rect2(at, Vector2(w, ph)), t[0], main)
			_wrap(at + Vector2(0, ph + pt * 3), w, t[1] if main.ctl.tap_mode() or not t.size() > 2 else t[2])
		i += 1
	y += ceilf(float(i) / n) * (ph + th + pt * 10)
	if phase == "off":
		c.draw_line(Vector2(_body.position.x, y), Vector2(_body.end.x, y), V3Style.a(V3Style.HAIRLINE, 0.45), maxf(1.0, pt))
		y += pt * 12
		if _seen(y, pt * 48):
			_button(Rect2(_body.position.x, y, _body.size.x, pt * 48), "stuck", "I'm stuck. Take me back to the ship")
		y += pt * 56
	return y
