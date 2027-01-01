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
## A place joins by a line in pixel/zoom/zoom.json and its page of pictures (blender/zoom/pack_fine.py); no code of its own.

const FINE_AT := [0.040, 0.062]        # metres an art pixel covers: all fine under the first, all coarse over the second
const KEEP_S := 3.0                    # zoomed out this long: the fine pictures leave video memory
const MIX_S := 0.45                    # the quickest the two are ever mixed over
const BOOK := "res://pixel/zoom/zoom.json"

## a place can also be a kind of land, wherever it lies ("land": "forest" in the book instead of at and half). Whoever knows the
## lands sets this: (x, z) -> the land's id. A place with a middle comes first
static var land_at := Callable()

var main: Node3D
var places := {}
var on := ""                           # the place whose fine pictures are held
var k := 0.0                           # 0 coarse .. 1 fine
var _asked := 0.0                      # how long they have been wanted
var _away := 0.0                       # how long they have not been wanted
var _page: Texture2D = null             # all its fine pictures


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
	var to := want(main) if at != "" else 0.0
	_asked = _asked + dt if to > 0.0 else 0.0
	if _asked < 0.25 and k <= 0.0:
		to = 0.0                       # (a passing glance, or the first frame of all, fetches nothing)
	main.pieces.close_r = main.rig.camera.size * 1.5 + 35.0 if to > 0.0 and at != "" else 0.0
	if at != "" and at != on and to > 0.0 and k <= 0.0:
		_drop()
		on = at
	_away = 0.0 if to > 0.0 and at == on else _away + dt
	var ready := on != "" and _ready_page(to > 0.0 and at == on)
	k = step_k(k, to if ready and at == on else 0.0, dt)
	for a in _atlases():
		(main.pieces.mats[a] as ShaderMaterial).set_shader_parameter("fine_k", k if ready else 0.0)
	if on != "" and k <= 0.0 and _away > (120.0 if AppBuild.on() else KEEP_S):
		_drop()


func _atlases() -> Array:
	return places[on]["atlases"].keys().filter(func(a): return main.pieces.mats.has(a)) if on != "" else []


## true once the place's page is here; not asked for before the far things made room
func _ready_page(ask: bool) -> bool:
	if _page != null:
		return true
	if not ask or main.pieces.making_room():
		return false
	var path := "res://pixel/zoom/art/%s_page.res" % on
	if not OutfitPack.fetch(String(places[on]["pack"]), path):
		return false
	_page = load(path)
	for a in _atlases():
		var e: Dictionary = places[on]["atlases"][a]
		var m: ShaderMaterial = main.pieces.mats[a]
		m.set_shader_parameter("fine", _page)
		m.set_shader_parameter("fine_box", Vector4(e["box"][0], e["box"][1], e["box"][2], e["box"][3]))
		m.set_shader_parameter("fine_map", Vector2(e["map"][0], e["map"][1]))
	return true


func _drop() -> void:
	for a in _atlases():
		var m: ShaderMaterial = main.pieces.mats[a]
		m.set_shader_parameter("fine_k", 0.0)
		m.set_shader_parameter("fine_box", Vector4.ZERO)
		m.set_shader_parameter("fine", null)
	_page = null
	on = ""
	k = 0.0
