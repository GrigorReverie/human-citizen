extends Node3D
class_name BeatWalker
## A background person who walks a beat and stops a while at each point (NPC tier 2, greybox body until their
## 8-direction sprites exist). Everything that happens to them comes from the shared mechanics library through
## BodyDriver: they wade and swim through any water body, a current carries them, they plough through snow and
## drag through mud, lean into wind, duck when the engine blast arrives and then stand braced with their back to
## it. Prints and wakes come from Fx like the captain's (fx.follow).
##
##   var w := BeatWalker.new(); w.main = place_with_toon(); w.fx = fx; w.beat = [Vector3(...), ...]
##   add_child(w); waters.add_mover(w)

var main: Node                  # anything with toon(col, emission, grain) -> Material (the greybox paint)
var fx: Fx
var beat: Array = []            # Vector3 points (y is ignored: the ground decides)
var wait_range := Vector2(2.0, 5.0)
var walk := 1.4
var suit := Color("6d6152")
var sky_fn := Callable()        # () -> {"dust": 0..1, "hail": bool} from the place's weather (optional)
var drv := BodyDriver.new()
var feet: FxFeet
var speed := 0.0
var _i := 0
var _wait := 1.0
var _body: Node3D


func _ready() -> void:
	_body = Body.make(main, suit, Color("8a7a5c"))
	add_child(_body)
	drv.body = _body
	if beat.size() > 0:
		global_position = Vector3(beat[0].x, fx.ground_y(beat[0]) if fx else 0.0, beat[0].z)
	if fx:
		feet = fx.follow(self)


func _physics_process(delta: float) -> void:
	var wish := Vector3.ZERO
	if _wait > 0.0:
		_wait -= delta
	elif beat.size() > 1:
		var goal: Vector3 = beat[_i]
		var d := goal - global_position
		d.y = 0.0
		if d.length() < 0.5:
			_i = (_i + 1) % beat.size()
			_wait = randf_range(wait_range.x, wait_range.y)
		else:
			wish = d.normalized() * walk
			rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), minf(1.0, 6.0 * delta))
	var moving := wish.length() > 0.01
	var sky: Dictionary = sky_fn.call() if sky_fn.is_valid() else {}
	drv.sense(delta, fx, global_position, Vector2(-sin(rotation.y), -cos(rotation.y)), speed, sky)
	var top := drv.cap(walk) if moving else 0.0
	speed = move_toward(speed, top, 6.0 * delta)
	var v := (wish.normalized() * speed if moving else Vector3.ZERO) + drv.drift()
	global_position += Vector3(v.x, 0.0, v.z) * delta
	if fx:
		var y := drv.feet_y(fx, global_position, wish, moving)
		global_position.y = move_toward(global_position.y, y, 1.5 * delta) if drv.state.water.swimming else y
	rotation.y = drv.brace_yaw(rotation.y, delta, moving)
	if drv.state.water.swimming and fx:
		drv.state.water.strokes(fx, global_position, Vector2(-sin(rotation.y), -cos(rotation.y)), speed, delta)
	drv.water_sink(fx, global_position)
	if feet:
		feet.stance = 0
	drv.animate(delta, speed)
