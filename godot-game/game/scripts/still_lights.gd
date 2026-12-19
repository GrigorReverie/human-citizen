extends Node
class_name StillLights
## Speed round 1, the free effect (Grigor 12-18: "utilize the pixel art idea to increase visual effects but also FPS").
## The world is lit once per ART pixel (about 250 rows down the screen, ~1/9 of the phone's own pixels), so a light now
## costs about a ninth of what it would have: the pad's lamp posts and the towns' lamp masts and camp fires can all light
## the ground at night. These are still lights: no shadow ray (that stays for the 4 moving lamps, MovingLights), just a
## soft round pool. Pixel-art touches, both switchable:
##   bands:   the pool falls off in 4 even steps (a classic pixel-art light ring) instead of a smooth gradient
##   flicker: fires step between 3 brightness levels a few times a second, like palette cycling; lamps hum very slightly
## Up to MAX of the nearest lights that could reach the view are handed to the shaders (pl_on, pl0..7, pc0..7) every 0.2 s.
## Link options: still=0 turns them off, bands=0 smooth pools, flick=0 no flicker.

const MAX := 8
const REFRESH := 0.2
## kinds: reach (m), colour x power, flicker (0 steady .. 1 fire)
const KINDS := {
	"pad_lamp": [14.0, Color(1.0, 0.76, 0.42) * 0.85, 0.08],
	"lamp": [10.0, Color(1.0, 0.74, 0.4) * 0.8, 0.08],
	"fire": [8.0, Color(1.0, 0.5, 0.18) * 1.1, 1.0],
}

static var _marks: Array = []        # [Node3D (lifetime + position), kind]
var main: Node
var enabled := true
var bands := true
var flicker := true
var used := 0                        # tests
var _t := 0.0
var _night := 0.0


## a light at a node (it goes when the node goes: a streamed town chunk takes its lamps with it)
static func mark(n: Node3D, kind: String) -> void:
	_marks.append([n, kind])


## a light at a point under a parent node
static func mark_at(parent: Node, pos: Vector3, kind: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Light_" + kind
	parent.add_child(n)
	n.position = pos
	mark(n, kind)
	return n


func setup(m: Node, opts: Dictionary) -> void:
	main = m
	enabled = str(opts.get("still", "1")) != "0"
	bands = str(opts.get("bands", "1")) != "0"
	flicker = str(opts.get("flick", "1")) != "0"
	process_priority = 900
	_push([])


func count() -> int:
	_marks = _marks.filter(func(e): return is_instance_valid(e[0]))
	return _marks.size()


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = REFRESH
	_marks = _marks.filter(func(e): return is_instance_valid(e[0]))
	# night: the same switch the flashlight and landing lights use (main.night 0..1, the day cycle's darkness)
	var nt: float = float(main.get("night")) if main != null and main.get("night") != null else 0.0
	_night = nt
	if not enabled or nt < 0.15 or main.get("rig") == null:
		_push([])
		return
	var cam: Camera3D = main.rig.camera
	var foc: Vector3 = main.rig.global_position if main.rig is Node3D else cam.global_position
	var vs := Vector2(get_viewport().size)
	# the view's half-diagonal on the ground (35 deg look-down), plus the light's own reach
	var half := Vector2(cam.size * vs.x / maxf(vs.y, 1.0) * 0.5, cam.size * 0.5 / 0.574).length()
	var cand := []
	for e in _marks:
		var n: Node3D = e[0]
		if not n.is_visible_in_tree():
			continue
		var k: Array = KINDS.get(e[1], KINDS["lamp"])
		var p := n.global_position
		var d := Vector2(p.x - foc.x, p.z - foc.z).length()
		if d < half + float(k[0]):
			cand.append([d, p, k])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	_push(cand.slice(0, MAX))


func _push(lights: Array) -> void:
	used = lights.size()
	var on := 1.0 if (bands and enabled) else 0.0
	RenderingServer.global_shader_parameter_set("pl_on", Vector4(used, on, 1.0 if flicker else 0.0, clampf(_night, 0.0, 1.0)))
	for i in MAX:
		var p := Vector4.ZERO
		var c := Vector4.ZERO
		if i < used:
			var l: Array = lights[i]
			var k: Array = l[2]
			p = Vector4(l[1].x, l[1].y, l[1].z, k[0])
			var col: Color = k[1]
			c = Vector4(col.r, col.g, col.b, k[2])
		RenderingServer.global_shader_parameter_set("pl%d" % i, p)
		RenderingServer.global_shader_parameter_set("pc%d" % i, c)


func readout() -> String:
	if not enabled:
		return "still lights off"
	return "still lights: %d lit of %d (night %.0f%%)  ·  %s  ·  %s" % [used, count(), _night * 100.0, "4-step pools" if bands else "smooth pools", "fire flicker" if flicker else "no flicker"]
