class_name TurretPart
extends RefCounted
## A turret any vehicle (or a ship, a wall, a tower) can carry: it turns where the right stick points, with one tool in it at
## a time: gun, scanner or light. The carrier says where it is and does the scanning; everything else is here.
##   var turret := TurretPart.new(main, self); turret.at = Vector3(1.1, 3.2, 0) ... turret.step(delta) every frame
## The carrier has: position, heading, speed, aboard, scan(), and muzzle() (where a round leaves it).

var main
var car: Node3D
var tools: Array = ["gun", "scan", "light"]
var reach := 24.0                    # m
var half_deg := 9.0                  # degrees either side of the barrel it picks somebody up in
var burst := 4                       # rounds a press
var gap := 0.11                      # s between two rounds
var turn := 3.4                      # rad/s
var idle_s := 7.0                    # s after which it looks ahead again
var scare := 110.0                   # animals bolt this far round a shot
var at := Vector3(1.1, 3.2, 0.0)     # the light: how far out along the barrel, how high
var quiet: Array = [ValleyMap.OUTPOST.grow(6.0)]      # no shooting in here

var tool := "gun"
var light_on := false
var aim := PI                        # where the barrel points, and where he wants it (world)
var aim_want := PI
var kick := 0.0
var _aim_t := 99.0
var _shots := 0                      # rounds left in this burst
var _shot_t := 0.0
var spot: Lamp


func _init(m, c: Node3D) -> void:
	main = m
	car = c


func face(h: float) -> void:
	aim = h
	aim_want = h


## its lamp, a child of the carrier (call it from the carrier's _ready)
func add_light() -> void:
	spot = Lamp.new()
	spot.name = "TurretLight"
	spot.on = false
	spot.reach = 52.0
	spot.cone_deg = 20.0
	spot.core = 0.55
	spot.power = 1.7
	spot.color = Color(0.93, 0.96, 1.0)
	spot.top_level = true
	car.add_child(spot)


func step(delta: float) -> void:
	kick = move_toward(kick, 0.0, delta * 9.0)
	var hs := Vector2.ZERO
	if car.aboard and main.get("hud") != null:
		hs = main.hud.hstick_raw
	if hs.length() > 0.25:
		var cam: Camera3D = main.rig.camera
		var r := Vector3(cam.global_basis.x.x, 0, cam.global_basis.x.z).normalized()
		var u := Vector3(-cam.global_basis.z.x, 0, -cam.global_basis.z.z).normalized()
		var w := r * hs.x + u * hs.y
		aim_want = atan2(-w.z, w.x)
		_aim_t = 0.0
	else:
		_aim_t += delta
		if _aim_t > (idle_s if car.aboard else 1.5) and _shots == 0 and not light_on:
			aim_want = car.heading               # nobody aiming: it looks where she goes
	aim = rotate_toward(aim, aim_want, delta * turn)
	if _shots > 0:
		_shot_t -= delta
		if _shot_t <= 0.0:
			_shot_t = gap
			_shots -= 1
			_round()
	if spot == null:
		return
	spot.on = light_on and tool == "light"
	if spot.on:
		spot.power = lerpf(0.35, 1.7, clampf(float(main.get("night")) if main.get("night") != null else 0.0, 0.0, 1.0))
		var d := Vector3(cos(aim), -0.24, -sin(aim)).normalized()
		spot.global_transform = Transform3D(Basis.looking_at(d, Vector3.UP), car.position + Vector3(cos(aim) * at.x, at.y, -sin(aim) * at.x))


func next_tool() -> void:
	tool = tools[(tools.find(tool) + 1) % tools.size()]
	light_on = tool == "light"
	_shots = 0


func label() -> String:
	return {"gun": "Fire", "scan": "Scan", "light": "Light off" if light_on else "Light on"}[tool]


## the button (never the stick: "Aim-then-fire")
func fire() -> void:
	match tool:
		"scan":
			car.scan()
		"light":
			light_on = not light_on
		"gun":
			for q in quiet:
				if (q as Rect2).has_point(Vector2(car.position.x, car.position.z)):
					main.hud.toast("Not in town, Captain. The gun stays quiet here.")
					return
			if _shots == 0:
				_shot_t = 0.0
			_shots = mini(_shots + burst, burst * 2)
			_aim_t = 0.0


func _round() -> void:
	kick = 1.0
	var pc = main.get("play")
	var cb = pc.get("combat") if pc != null else null
	if cb != null and cb.has_method("rover_shot"):
		var r: Dictionary = cb.rover_shot(car.muzzle(), Vector2(cos(aim), -sin(aim)), reach, half_deg)
		r["car"] = Vector3(cos(car.heading), 0, -sin(car.heading)) * car.speed
	if main.critters != null:
		var rp := Vector2(car.position.x, car.position.z)
		for a in main.critters.animals:
			var ap: Vector3 = a["pos"]
			if a["state"] != "flee" and Vector2(ap.x, ap.z).distance_to(rp) < scare:
				main.critters._bolt(a, rp)
	if main.get("fauna") != null:
		main.fauna.scare(Vector2(car.position.x, car.position.z), scare)
