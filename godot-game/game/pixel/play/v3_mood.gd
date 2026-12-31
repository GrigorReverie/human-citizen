class_name V3Mood
extends Node
## The mood of the land he is in (12-31, Grigor: "a little bit of overall mood setting for the different places ... imply
## temperature through some interesting camera effects"; he picked "Temperature"). What each land's air is like: LandMoods.
## Here: whose air it is, slowly passing from one to the next, and what the day, the weather, a roof and height do to it.
## - the two lights take the land's tint (valley_main._day), so everything in the picture follows and lamps do not
## - haze, mist, embers and frost are one pass over the picture (pixel/fx/mood.gdshader), under the buttons
## - hot ground swims a little (ground.gdshader "heat"); people, plants and ships stay sharp
## Link mood=0: none of it. mood=<land>: that land's air wherever he is (for pictures).

const STEP := 0.4                 # seconds between looks at the land
const REACH := 420.0              # metres round him whose lands count
const PASS := 5.0                 # seconds to pass from one air into another
const HIGH := Vector2(170.0, 620.0)     # metres of picture: from here the air thins, and here it is gone
const FROST_AIR := Vector2(4.0, -8.0)   # C: first ice at the edges, all of it
const HEAT_AIR := Vector2(20.0, 32.0)   # C: the ground begins to swim, all of it
const ICE_IN := 14.0              # seconds for the frost to grow
const ICE_OUT := 5.0              # and to thaw

var main
var on := true
var now := {}                     # the air he is in (LandMoods' keys)
var open := 1.0                   # 0 under a roof, in a ship, in a cave
var high := 1.0                   # 0 high up
var frost := 0.0
var heat := 0.0
var _goal := {}
var _t := 0.0
var _clock := 0.0
var _q: MeshInstance3D
var _m: ShaderMaterial
var _pin := Vector2.ZERO
var _last := Vector3.INF
var _only := ""


func setup(m) -> void:
	main = m
	name = "Mood"
	var o := String(m.opts.get("mood", "1"))
	on = o != "0"
	_only = o if LandMoods.OF.has(o) else ""
	now = LandMoods.mix({})


## what the sun and the sky are multiplied by, for valley_main._day
func tint(what: String) -> Color:
	if not on or now.is_empty():
		return Color.WHITE
	var v: Vector3 = Vector3.ONE.lerp(now[what], high)
	return Color(v.x, v.y, v.z)


## the lands round a spot and their shares
func lands(p: Vector3) -> Dictionary:
	if _only != "":
		return {_only: 1.0}
	var out := {}
	var g = main.ground
	for d in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var x: float = p.x + d.x * REACH
		var z: float = p.z + d.y * REACH
		var part := 2.0 if d == Vector2.ZERO else 1.0
		var w: float = g.planet_w(x, z)
		if w > 0.0:
			var id := String(g.planet.land_at(x, z)["id"])
			out[id] = float(out.get(id, 0.0)) + part * w
		if w < 1.0:
			# the first map round Halden has its own woods, red rock and salt
			var t: float = g.tint_at(x, z)
			var wood := smoothstep(0.25, 0.8, float(g.kinds_at(x, z).r))
			var parts := {"forest": wood, "canyon": smoothstep(0.3, 0.9, -t) * (1.0 - wood), "salt": smoothstep(0.3, 0.9, t) * (1.0 - wood)}
			var rest := 1.0
			for id in parts:
				rest -= parts[id]
				if parts[id] > 0.0:
					out[id] = float(out.get(id, 0.0)) + part * (1.0 - w) * parts[id]
			out["home"] = float(out.get("home", 0.0)) + part * (1.0 - w) * maxf(rest, 0.0)
	return out


func _process(delta: float) -> void:
	if not on or main == null or main.rig == null or main.storm == null or main.play == null:
		return
	delta = minf(delta, 0.1)
	_clock = fmod(_clock + delta, 900.0)
	var p: Vector3 = main.storm.focus()
	_t -= delta
	if _t <= 0.0:
		_t = STEP
		var first := _goal.is_empty()
		_goal = LandMoods.mix(lands(p))
		if first:
			now = _goal.duplicate()
	var e := 1.0 - exp(-delta * 3.0 / PASS)
	for k in now:
		now[k] = lerp(now[k], _goal[k], e)
	var view: float = main.rig.camera.size
	high = 1.0 - smoothstep(HIGH.x, HIGH.y, view)
	var shut: bool = main.captain.visible and main.storm.rain_node.roofed(main.captain.global_position)
	open = move_toward(open, 0.0 if shut else 1.0, delta / 0.8)
	var night: float = main.night
	var air: float = _air()
	var wet: float = main.storm.rain_node.rain()
	var fog: float = main.storm.rain_node.fog()
	var dust: float = main.storm.here() if main.storm.on else 0.0
	var ice: float = smoothstep(FROST_AIR.x, FROST_AIR.y, air) * (1.0 - smoothstep(110.0, 260.0, view)) if not shut else 0.0
	frost = move_toward(frost, ice, delta / (ICE_IN if ice > frost else ICE_OUT))
	heat = smoothstep(HEAT_AIR.x, HEAT_AIR.y, air) * float(now["dry"]) * (1.0 - night) * (1.0 - wet) * (1.0 - fog) * high * open
	_ground_heat(view, p)
	var thin: float = high * open * (1.0 - 0.85 * dust)
	var k4 := Vector4(float(now["veil"]) * (1.0 - 0.5 * night), float(now["mist"]) * (1.0 - fog), float(now["ember"]) * (1.0 - 0.8 * wet) * (1.0 - smoothstep(90.0, 220.0, view)), 0.0) * thin
	k4.w = frost
	_draw(k4, p, view, night)


func _air() -> float:
	return main.play.surface._air()


var _hot := false
func _ground_heat(view: float, p: Vector3) -> void:
	var hot := heat > 0.02
	if not hot and not _hot:
		return
	_hot = hot
	var px: float = view / _tall()
	for m in main.ground.materials():
		m.set_shader_parameter("heat", Vector4(heat * 2.4 if hot else 0.0, px, _clock, view))
		m.set_shader_parameter("heat_at", Vector2(p.x, p.z))


## art pixels the picture is high
func _tall() -> float:
	return float(main.rig.camera.get_viewport().get_visible_rect().size.y) if main.pixel == null or main.pixel.pix == 0 else float(main.pixel.low_size().y)


func _draw(k4: Vector4, p: Vector3, view: float, night: float) -> void:
	var seen := maxf(maxf(k4.x, k4.y), maxf(k4.z, k4.w)) > 0.004
	if _q == null:
		if not seen:
			return
		_make()
	_q.visible = seen
	if not seen:
		return
	var px: float = view / _tall()
	var cam: Camera3D = main.rig.camera
	if _last != Vector3.INF and _last.distance_to(p) < 200.0:
		var d: Vector3 = p - _last
		_pin += Vector2(d.dot(cam.global_basis.x), d.dot(cam.global_basis.y)) / px
	_last = p
	_pin = _pin.posmod(8192.0)
	var day := 1.0 - 0.78 * night
	_m.set_shader_parameter("k", k4)
	_m.set_shader_parameter("haze", now["haze"])
	_m.set_shader_parameter("light", Vector3(day, day, lerpf(day, 1.0, 0.14 * night)))
	_m.set_shader_parameter("him", p + Vector3(0, 1.0, 0))
	_m.set_shader_parameter("st", _clock)
	_m.set_shader_parameter("px", px)
	_m.set_shader_parameter("pin", _pin.floor())


func _make() -> void:
	_q = MeshInstance3D.new()
	_q.name = "MoodAir"
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_q.mesh = q
	_m = ShaderMaterial.new()
	_m.shader = load("res://pixel/fx/mood.gdshader")
	_m.render_priority = 108                       # after the long grass; under snowfall, fog and dust (109 on)
	_m.set_shader_parameter("noise_tex", V3Storm.NOISE)
	_q.material_override = _m
	_q.extra_cull_margin = 16384.0
	_q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	main.rig.camera.add_child(_q)
	_q.position = Vector3(0, 0, -2)
