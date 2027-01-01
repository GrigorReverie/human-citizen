class_name AppStart
extends RefCounted
## The phone prepares every drawing program the first time the app starts, and the ground's is by far the biggest (a phone
## without a graphics chip, the simulated one, never got it ready). If a start ends before its first picture, the next one
## takes the plainest drawing (flat ground, no light), so that the app always opens; the one after tries the real ground again. Twice in vain = flat
## until the next version. Only in the iPhone app; plainground=1 on the command line = always flat (checks).

const FILE := "user://app_start.json"

static var flat := false
static var note := ""                  # for the bug reports


static func begin() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("plainground=1"):
		flat = true
		_plain()
		return
	AppGraphics.begin()
	if MetalLook.on():
		return                         # (a Metal start that fails goes back to the way before, AppGraphics, not to flat ground)
	if not OS.has_feature("ios") and not args.has("startcheck=1"):
		return
	var build := FileAccess.get_file_as_string("res://pixel/build.txt").strip_edges()
	var d = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
	if not d is Dictionary or d.get("build") != build:
		d = {"build": build, "fails": 0, "open": false}
	if d["open"]:                      # the last start never showed a picture
		d["fails"] = int(d["fails"]) + 1
		flat = true
		note = "start %d of this version ended before its first picture" % int(d["fails"])
	elif int(d["fails"]) >= 2:
		flat = true
	d["open"] = not flat               # (a flat start proves nothing about the real one)
	_write(d)
	if flat:
		_plain()


## everything that is lit pixel by pixel, in its plainest form: same pictures, no light or shadow
const LIT := ["res://pixel/piece.gdshader", "res://pixel/piece_cut.gdshader", "res://pixel/piece_town.gdshader", "res://pixel/rover/piece_rig.gdshader",
	"res://shaders/sprite.gdshader"]
static var _kept: Array = []


static func _plain() -> void:
	for p in LIT:
		var s: Shader = load(p)
		s.code = s.code.replace("shader_type spatial;", "shader_type spatial;\n#define PLAIN")
		_kept.append(s)
	var g: Shader = load("res://pixel/ground.gdshader")
	var c := g.code
	g.code = c.left(c.rfind("void fragment()")) + "void fragment() {\n\tALBEDO = vec3(0.50, 0.36, 0.24);\n}\n"
	_kept.append(g)


static func shown() -> void:
	AppGraphics.shown()
	if MetalLook.on():
		return
	if flat or not FileAccess.file_exists(FILE):
		return
	_write({"build": FileAccess.get_file_as_string("res://pixel/build.txt").strip_edges(), "fails": 0, "open": false})


static func _write(d: Dictionary) -> void:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))
