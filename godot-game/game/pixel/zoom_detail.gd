class_name ZoomDetail
extends RefCounted
## Detail by zoom, for the whole game (Grigor 12-31: "when you zoomed out, it's a lower detail so you can see more and it doesn't
## impact performance so much, but when you zoom in, you see more details" ... "a logic for the whole game in general").
##
## One measure decides everything: how much ground one art pixel covers (art_m). It is small when he zooms in, large when he
## zooms out, whatever the phone. From it:
##   - the pictures: a place's fine ones (3 times finer) come in under FINE_AT[0], mixed, and are gone over FINE_AT[1]
##   - the memory: fine pictures are only held while they show; meanwhile what lies far outside the small view is let go
##     (PixelPieces.close_r), so the close view is not heavier than the wide one was
##   - the art pixels themselves grow in four steps as he zooms out (PixelLook.STEP_AT)
## Three kinds of entry: a spot ("at" + "half"), a land ("land"), and what goes with something ("with": an atlas's name).
## A place joins by a line in pixel/zoom/zoom.json and its page of pictures (blender/zoom/pack_fine.py); no code of its own.

const FINE_AT := [0.062, 0.080]        # metres an art pixel covers: all fine under the first (a 53 m view), all coarse over the
                                       # second (68 m), where a coarse picture's own dot is as small as the screen's
const KEEP_S := 3.0                    # zoomed out this long: the fine pictures leave video memory
const TAB_MB := 10.0                   # a browser tab holds at most this much of them at once, the nearest things' first (an app: all)
const MIX_S := 0.45                    # the quickest the two are ever mixed over
const BOOK := "res://pixel/zoom/zoom.json"

## a place can also be a kind of land, wherever it lies ("land": "forest" in the book instead of at and half). Whoever knows the
## lands sets this: (x, z) -> the land's id. A place with a middle comes first
static var land_at := Callable()

var main: Node3D
var places := {}
var on := ""                           # the place (or land) whose fine pictures are held
var k := 0.0                           # 0 coarse .. 1 fine, of that place
## what is held now: name -> {k, asked (s it has been wanted), away (s it has not), page}. One place or land at a time, and beside
## it whatever goes where it goes: an entry with "with" (an atlas's name) comes whenever that atlas is out, in any place: a
## building style's own ("look_forest"), his own camp, a ship
var held := {}
var _page: Texture2D:
	get: return held[on]["page"] if held.has(on) else null


func _init(m: Node3D) -> void:
	main = m
	if usable():
		places = JSON.parse_string(FileAccess.get_file_as_string(BOOK))["places"]


## metres of ground one art pixel covers now
static func art_m(m: Node) -> float:
	return m.rig.camera.size / m.pixel.low_size().y if m.pixel != null and m.pixel.pix != 0 else 0.01


## how fine the pictures should be at this zoom: 0 coarse .. 1 fine
static func want(m: Node) -> float:
	return 1.0 - smoothstep(FINE_AT[0], FINE_AT[1], art_m(m))


static func step_k(now: float, to: float, dt: float) -> float:
	return move_toward(now, to, dt / MIX_S)


## the fine pictures are kept in the phone's own packed format (ETC2, a quarter of the memory). A screen that can't read it
## stays with the coarse ones. In a browser the engine takes it for granted, so the page is asked, once. fine=1 = tests
static var _can := -1
static func usable() -> bool:
	if _can < 0:
		if OS.get_cmdline_user_args().has("fine=1"):
			_can = 1
		elif OS.has_feature("web"):
			_can = int(str(JavaScriptBridge.eval("(function(){try{var g=document.createElement('canvas').getContext('webgl2');var y=!!(g&&g.getExtension('WEBGL_compressed_texture_etc'));var l=g&&g.getExtension('WEBGL_lose_context');if(l)l.loseContext();return y?'1':'0'}catch(e){return '0'}})()", true)) == "1")
		else:
			_can = int(RenderingServer.has_os_feature("etc2"))
	return _can == 1


## the place the view stands in ("" = none)
func here() -> String:
	var p: Vector3 = main.captain.position if main.captain.visible else main.rig.target.global_position
	var pl = main.ground.get("planet")
	var home: Vector2 = pl.home_at() if pl != null else Vector2.ZERO
	for n in places:
		var e: Dictionary = places[n]
		if e.has("at") and absf(p.x - home.x - float(e["at"][0])) < float(e["half"][0]) and absf(p.z - home.y - float(e["at"][1])) < float(e["half"][1]):
			return n
	if land_at.is_valid():
		var land := str(land_at.call(p.x, p.z))
		for n in places:
			if land != "" and places[n].get("land", "") == land:
				return n
	return ""


func tick(dt: float) -> void:
	if places.is_empty() or main.rig == null or main.rig.target == null:
		return
	var at := here() if main.pieces.close_cam == null else ""          # (in a ship's rooms: they make room their own way)
	var to := want(main)
	var wanted := {}
	if at != "" and to > 0.0:
		wanted[at] = true
	if to > 0.0:
		for n in places:
			if places[n].has("with") and main.pieces._atlas_on.get(places[n]["with"], false) and not (at != "" and _shares(n, at)):
				wanted[n] = true           # (a place that has that atlas's things on its own page goes before)
	if not AppBuild.on():
		_fit(wanted, at)
	main.pieces.close_r = main.rig.camera.size * 1.5 + 35.0 if not wanted.is_empty() and main.pieces.close_cam == null else 0.0
	# one place at a time, and one page an atlas: the last one's pictures fade out and go before the next one's come
	for n in wanted:
		var busy := false
		for o in held.keys():
			if o != n and not wanted.has(o) and (_shares(o, n) or not places[n].has("with") and not places[o].has("with")):
				if float(held[o]["k"]) > 0.0:
					busy = true
				else:
					_drop(o)
		if not held.has(n) and not busy:
			held[n] = {"k": 0.0, "asked": 0.0, "away": 0.0, "page": null}
	for n in held.keys():
		var h: Dictionary = held[n]
		var w: bool = wanted.has(n)
		h["asked"] = h["asked"] + dt if w else 0.0
		h["away"] = 0.0 if w else h["away"] + dt
		# (a passing glance, or the first frame of all, fetches nothing)
		var go: bool = w and (h["asked"] >= 0.25 or h["k"] > 0.0)
		var ready := _ready_page(n, go)
		h["k"] = step_k(h["k"], to if ready and go else 0.0, dt)
		for a in _atlases(n):
			(main.pieces.mats[a] as ShaderMaterial).set_shader_parameter("fine_k", h["k"] if ready else 0.0)
		if h["k"] <= 0.0 and h["away"] > (120.0 if AppBuild.on() else KEEP_S):
			_drop(n)
	on = ""
	k = 0.0
	for n in held:
		if not places[n].has("with"):
			on = n
			k = held[n]["k"]


## a tab has little room: the place's own page always, then what is his and what makes this place look like itself (rooms, ships,
## camp, a building style, a land), then the common town kit, then the small ones, as long as they fit
func _fit(wanted: Dictionary, at: String) -> void:
	if main.city != null and not main.city._fine.is_empty():          # (the city street's own fine pictures take the room)
		wanted.clear()
		return
	var sum := 0.0
	var line := wanted.keys()
	var styled := line.any(func(n): return String(n).begins_with("look_"))        # (a town with a style of its own: not open desert)
	var rank := func(n: String) -> float:
		var mb: float = places[n].get("mb", 4.0)
		return -1.0 if n == at else mb * 0.01 if n.ends_with("_cut") or ["look", "land", "bras", "mule", "camp"].has(n.left(4)) else (0.9 if n == "desert" and not styled else 1.0 if n == "town" else 2.0 + mb)
	line.sort_custom(func(a, b): return rank.call(a) < rank.call(b))
	for n in line:
		sum += places[n].get("mb", 4.0)
		if sum > TAB_MB and n != line[0]:
			sum -= places[n].get("mb", 4.0)
			wanted.erase(n)


func _shares(a: String, b: String) -> bool:
	return places[a].get("atlases", {}).keys().any(func(x): return places[b].get("atlases", {}).has(x))


func _atlases(n: String) -> Array:
	return places[n].get("atlases", {}).keys().filter(func(a): return main.pieces.mats.has(a))


## true once its page is here; not asked for before the far things made room
func _ready_page(n: String, ask: bool) -> bool:
	if held[n]["page"] != null:
		return true
	if not ask or main.pieces.making_room():
		return false
	var path := "res://pixel/zoom/art/%s_page.res" % n
	if not OutfitPack.fetch(String(places[n]["pack"]), path):
		return false
	held[n]["page"] = load(path)
	for a in _atlases(n):
		var e: Dictionary = places[n]["atlases"][a]
		var m: ShaderMaterial = main.pieces.mats[a]
		m.set_shader_parameter("fine", held[n]["page"])
		m.set_shader_parameter("fine_box", Vector4(e["box"][0], e["box"][1], e["box"][2], e["box"][3]))
		m.set_shader_parameter("fine_map", Vector2(e["map"][0], e["map"][1]))
	return true


func _drop(n: String) -> void:
	for a in _atlases(n):
		var m: ShaderMaterial = main.pieces.mats[a]
		if held[n]["page"] != null and m.get_shader_parameter("fine") == held[n]["page"]:
			m.set_shader_parameter("fine_k", 0.0)
			m.set_shader_parameter("fine_box", Vector4.ZERO)
			m.set_shader_parameter("fine", null)
	held.erase(n)
