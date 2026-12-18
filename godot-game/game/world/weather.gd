extends Node3D
class_name Weather
## Weather for a place. One state (wind, rain, dust, fog, storm, cloud, dust devils, sandstorm wall) that eases
## from kind to kind, and everything else reads it:
##  - shader globals: wind_vec (plants sway, sand blows), wx_a / wx_b (rain, dust, fog, storm, wetness, flash,
##    cloud), wx_front (the sandstorm wall), wx_focus
##  - the sun and fill colours (overcast, storm blue, dust orange, lightning)
##  - gameplay: wind01(), sight_factor(), sound_mask() for the cover rules
## Halden never changes season (project rule): this is weather only.

const POST := preload("res://shaders/weather_post.gdshader")
const DEVIL := preload("res://shaders/devil.gdshader")
## wind in m/s, the rest 0..1
const KINDS := {
	"clear": {"label": "Clear", "wind": 2.0, "rain": 0.0, "dust": 0.0, "fog": 0.0, "storm": 0.0, "cloud": 0.08, "devils": 0.0, "wall": 0.0},
	"breeze": {"label": "Breeze", "wind": 7.0, "rain": 0.0, "dust": 0.0, "fog": 0.0, "storm": 0.0, "cloud": 0.5, "devils": 0.0, "wall": 0.0},
	"gale": {"label": "Gale", "wind": 19.0, "rain": 0.0, "dust": 0.14, "fog": 0.0, "storm": 0.0, "cloud": 0.35, "devils": 0.0, "wall": 0.0},
	"rain": {"label": "Rain", "wind": 6.0, "rain": 0.6, "dust": 0.0, "fog": 0.0, "storm": 0.0, "cloud": 0.92, "devils": 0.0, "wall": 0.0},
	"storm": {"label": "Thunderstorm", "wind": 17.0, "rain": 1.0, "dust": 0.0, "fog": 0.0, "storm": 1.0, "cloud": 1.0, "devils": 0.0, "wall": 0.0},
	"sandstorm": {"label": "Sandstorm", "wind": 23.0, "rain": 0.0, "dust": 0.2, "fog": 0.0, "storm": 0.0, "cloud": 0.2, "devils": 0.0, "wall": 1.0},
	"devils": {"label": "Dust devils", "wind": 4.0, "rain": 0.0, "dust": 0.0, "fog": 0.0, "storm": 0.0, "cloud": 0.05, "devils": 1.0, "wall": 0.0},
	"fog": {"label": "Ground fog", "wind": 0.8, "rain": 0.0, "dust": 0.0, "fog": 1.0, "storm": 0.0, "cloud": 0.6, "devils": 0.0, "wall": 0.0},
	# more ways to try (the old game's picker had snow, hot sun and cold too); a key left out means 0
	"overcast": {"label": "Overcast", "wind": 3.0, "cloud": 1.0},
	"drizzle": {"label": "Drizzle", "wind": 4.0, "rain": 0.22, "cloud": 0.8},
	"downpour": {"label": "Downpour", "wind": 10.0, "rain": 1.0, "cloud": 1.0},
	"mist": {"label": "Mist", "wind": 1.5, "fog": 0.4, "cloud": 0.4},
	"dust": {"label": "Blowing dust", "wind": 14.0, "dust": 0.35, "cloud": 0.15},
	"snow": {"label": "Snow", "wind": 5.0, "snow": 0.7, "cloud": 0.9, "tempd": -33.0},
	"blizzard": {"label": "Blizzard", "wind": 22.0, "snow": 1.0, "cloud": 1.0, "tempd": -42.0},
	"hot": {"label": "Hot sun", "wind": 2.0, "cloud": 0.0, "tempd": 13.0},
	"cold": {"label": "Cold clear", "wind": 6.0, "cloud": 0.1, "tempd": -45.0},
}
const ORDER := ["clear", "breeze", "gale", "overcast", "drizzle", "rain", "downpour", "storm", "mist", "fog", "dust", "sandstorm", "devils", "snow", "blizzard", "hot", "cold"]
## how often each kind comes up when the weather runs by itself (Halden: dry desert, about 23 C)
const LIVE_WEIGHT := {"clear": 5.0, "breeze": 4.0, "gale": 1.5, "rain": 0.8, "storm": 0.6, "sandstorm": 0.8, "devils": 1.5, "fog": 0.8, "overcast": 1.0, "drizzle": 0.6, "mist": 0.4, "dust": 0.8}

## what the land under the player allows (Grigor: no dust devils on snow). weights per kind; a missing kind never happens there.
## dust = how much dust a gale lifts. Used when a place sets biome_fn (the planet); forest and Halden keep live_weight.
const BIOME_WEIGHT := {
	&"desert": {"clear": 5.0, "breeze": 4.0, "gale": 1.5, "overcast": 0.6, "rain": 0.4, "storm": 0.3, "sandstorm": 0.8, "devils": 1.5, "dust": 0.8, "hot": 0.4},
	&"scrub": {"clear": 5.0, "breeze": 4.0, "gale": 1.5, "overcast": 1.0, "drizzle": 0.4, "rain": 0.9, "storm": 0.5, "sandstorm": 0.4, "devils": 0.9, "dust": 0.6, "fog": 0.3},
	&"canyon": {"clear": 5.0, "breeze": 3.0, "gale": 1.5, "overcast": 0.6, "rain": 0.7, "storm": 0.8, "sandstorm": 0.5, "devils": 0.8, "dust": 0.8, "hot": 0.4},
	&"salt_pan": {"clear": 5.0, "breeze": 4.0, "gale": 1.5, "overcast": 0.4, "devils": 1.2, "dust": 0.6, "mist": 0.4, "hot": 0.5},
	&"cold_desert": {"clear": 4.0, "breeze": 4.0, "gale": 1.5, "overcast": 1.0, "dust": 0.5, "fog": 0.4, "snow": 0.6, "cold": 0.8},
	&"forest": {"clear": 3.0, "breeze": 3.0, "gale": 1.0, "overcast": 1.5, "drizzle": 1.5, "rain": 3.0, "downpour": 0.6, "storm": 1.0, "mist": 1.2, "fog": 3.0},
	&"lake": {"clear": 4.0, "breeze": 3.0, "gale": 1.0, "overcast": 1.0, "drizzle": 1.0, "rain": 1.5, "storm": 0.6, "mist": 1.0, "fog": 1.5},
	&"snow": {"clear": 3.0, "breeze": 2.0, "gale": 1.0, "overcast": 2.0, "snow": 3.0, "blizzard": 1.0, "cold": 1.5, "mist": 0.4, "fog": 1.0},
}
const BIOME_DUST := {&"desert": 1.0, &"scrub": 0.7, &"canyon": 1.0, &"salt_pan": 0.8, &"cold_desert": 0.4, &"forest": 0.0, &"lake": 0.0, &"snow": 0.0}
var biome_fn := Callable()      # () -> the biome under the player (the planet sets it)
var _biome: StringName = &""
var _biome_t := 0.0

var main: Node3D
var foliage: Foliage
## a place can set its own mix (forest round 1: no sandstorms or dust devils in a wet mountain valley)
var live_weight: Dictionary = LIVE_WEIGHT
## the place's air: dust a gale lifts (desert 1, wet forest 0)
var dust_k := 1.0
var rain_draw := 1.0  ## 0..1: how much of the rain the screen pass draws as streaks (a cold place sets 0 where it falls as snow)
var height_at: Callable
var kind := "clear"
var live := false
var rate := 0.5                  # share of the full range per second (menu picks); live weather uses 0.05
var cur: Dictionary[String, float] = {"wind": 2.0, "rain": 0.0, "dust": 0.0, "fog": 0.0, "storm": 0.0, "cloud": 0.08, "devils": 0.0, "wall": 0.0, "snow": 0.0, "tempd": 0.0}
var wind_dir := Vector2(0.9, 0.44).normalized()     # blows towards (x, z)
var wind_now := 2.0              # m/s with gusts
var phase := 0.0
var wetness := 0.0
var flash := 0.0
var bolt_at := Vector3.ZERO           # where the last lightning struck
var bolt_seq := 0                      # +1 per strike (a strike flashes 2-4 times)
var front := 0.0
var front_on := false
var dust_here := 0.0
var base_sun := Color(1.0, 0.93, 0.8)
var base_sky := Color(0.56, 0.6, 0.72)
var base_shade := Color(0.42, 0.38, 0.56)
var base_bounce := Color(0.5, 0.41, 0.33)
var _post: MeshInstance3D
var _cam: Camera3D
## rain + snow are drawn in screen space; this shifts them with the ground as the camera moves, so you walk
## and fly through the rain instead of it riding along with you (Grigor 2026-12-18)
var _air_off := Vector2.ZERO
var _air_last := Vector3.INF
var _t := 0.0
var _live_t := 20.0
var _bolt_t := 3.0
var _flashes: Array = []
var _bolt: MeshInstance3D
var _bolt_life := 0.0
var _devils: Array = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 77
	_bolt = MeshInstance3D.new()
	_bolt.mesh = ImmediateMesh.new()
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(1.0, 0.98, 0.9)
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_bolt.material_override = bm
	_bolt.visible = false
	add_child(_bolt)
	for i in 3:
		var d := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 3.4
		cm.bottom_radius = 0.6
		cm.height = 22.0
		cm.radial_segments = 20
		cm.rings = 10
		cm.cap_top = false
		cm.cap_bottom = false
		d.mesh = cm
		var sm := ShaderMaterial.new()
		sm.shader = DEVIL
		sm.set_shader_parameter("seed", float(i) * 3.7)
		sm.set_shader_parameter("strength", 0.0)
		d.material_override = sm
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		d.visible = false
		add_child(d)
		_devils.append({"node": d, "pos": Vector3.ZERO, "head": _rng.randf() * TAU, "born": false, "scale": _rng.randf_range(0.7, 1.15)})


## the full-screen weather pass rides on the game camera, drawn after the thin lines
func attach(camera: Camera3D) -> void:
	_post = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_post.mesh = q
	var m := ShaderMaterial.new()
	m.shader = POST
	m.render_priority = 110
	_post.material_override = m
	_post.extra_cull_margin = 16384.0
	_post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cam = camera
	camera.add_child(_post)
	_post.position = Vector3(0, 0, -2)


func set_kind(k: String, fast := true) -> void:
	if not KINDS.has(k):
		return
	kind = k
	rate = 0.5 if fast else 0.05
	if k == "sandstorm" and not front_on:
		front_on = true
		front = _focus2().dot(wind_dir) - 230.0


func set_live(on: bool) -> void:
	live = on
	_live_t = 6.0


## jump straight to a kind with everything settled (tests and stills)
func snap(k: String) -> void:
	set_kind(k)
	for key in cur:
		cur[key] = float(KINDS[k].get(key, 0.0)) * (dust_k if key == "dust" else 1.0)
	wetness = clampf(cur["rain"] * 1.6, 0.0, 1.0)
	if k == "sandstorm":
		front = _focus2().dot(wind_dir) + 120.0


func set_wind_from(deg: float) -> void:
	var a := deg_to_rad(deg)
	wind_dir = Vector2(cos(a), sin(a))


func wind01() -> float:
	return clampf(wind_now / 25.0, 0.0, 1.2)


## how far you can see, as a share of clear weather
func sight_factor(_pos := Vector3.ZERO) -> float:
	return clampf((1.0 - 0.35 * cur["rain"]) * (1.0 - 0.45 * cur["snow"]) * (1.0 - 0.7 * cur["fog"]) * (1.0 - 0.85 * dust_here) * (1.0 - 0.15 * cur["storm"]), 0.1, 1.0)


## how much of a sound gets through (1 = still air, low = drowned by wind and rain)
func sound_mask() -> float:
	return 1.0 - clampf(0.5 * cur["rain"] + 0.25 * cur["snow"] + 0.6 * wind01() + 0.25 * cur["storm"], 0.0, 0.85)


func label() -> String:
	return KINDS[kind]["label"]


func readout() -> String:
	return "%s. Wind %d m/s. Rain %d%%, snow %d%%, ground wet %d%%. Dust %d%%, fog %d%%. Sight %d%%, sound carries %d%%." % [
		label(), roundi(wind_now), roundi(cur["rain"] * 100.0), roundi(cur["snow"] * 100.0), roundi(wetness * 100.0), roundi(dust_here * 100.0),
		roundi(cur["fog"] * 100.0), roundi(sight_factor() * 100.0), roundi(sound_mask() * 100.0)]


func _focus2() -> Vector2:
	var f: Vector3 = main.rig._focus if main and main.rig else Vector3.ZERO
	return Vector2(f.x, f.z)


func _weights() -> Dictionary:
	if _biome != &"" and BIOME_WEIGHT.has(_biome):
		return BIOME_WEIGHT[_biome]
	return live_weight


## the land changed under him: dust and the live mix follow it, and weather that does not belong there gives way at once
func _follow_biome(delta: float) -> void:
	if not biome_fn.is_valid():
		return
	_biome_t -= delta
	if _biome_t > 0.0:
		return
	_biome_t = 1.5
	var b: StringName = biome_fn.call()
	if b == _biome:
		return
	_biome = b
	dust_k = float(BIOME_DUST.get(b, 1.0))
	if live and float(_weights().get(kind, 0.0)) <= 0.0:
		_live_t = 0.0


func _process(delta: float) -> void:
	_t += delta
	_follow_biome(delta)
	if live:
		_live_t -= delta
		if _live_t <= 0.0:
			_live_t = _rng.randf_range(45.0, 110.0)
			var lw := _weights()
			var total := 0.0
			for k in lw:
				total += lw[k]
			var pick := _rng.randf() * total
			for k in ORDER:
				pick -= float(lw.get(k, 0.0))
				if pick <= 0.0:
					set_kind(k, false)
					break
	var tgt: Dictionary = KINDS[kind]
	for key in cur:
		var span := 25.0 if key == "wind" else (40.0 if key == "tempd" else 1.0)
		cur[key] = move_toward(cur[key], float(tgt.get(key, 0.0)) * (dust_k if key == "dust" else 1.0), rate * span * delta)
	# gusts: slow swell plus short bursts, harder in storms
	var g: float = 0.82 + 0.26 * sin(_t * 0.37) + 0.14 * sin(_t * 1.13 + 1.7) + 0.1 * cur["storm"] * sin(_t * 2.9)
	wind_now = cur["wind"] * g
	var s := wind01()
	phase += delta * (0.45 + s * 2.6)
	# the ground gets wet in rain and dries in sun and wind
	var wet_goal: float = clampf(cur["rain"] * 1.6, 0.0, 1.0)
	if wet_goal > wetness:
		wetness = move_toward(wetness, wet_goal, delta * (0.03 + 0.09 * cur["rain"]) * minf(rate / 0.05, 4.0))
	else:
		wetness = move_toward(wetness, wet_goal, delta * 0.012 * (1.0 + 2.0 * s) * minf(rate / 0.05, 4.0))
	# sandstorm wall: rolls in along the wind, passes over, and thins out when the weather changes
	var f2 := _focus2()
	if front_on:
		front += maxf(wind_now * 0.85, 11.0) * delta
		if cur["wall"] <= 0.001 and kind != "sandstorm":
			front_on = false
	var behind := front - f2.dot(wind_dir)
	dust_here = clampf(cur["dust"] + (smoothstep(-5.0, 45.0, behind) * cur["wall"] if front_on else 0.0), 0.0, 1.0)
	_lightning(delta, f2)
	_step_devils(delta, f2)
	RenderingServer.global_shader_parameter_set("wind_vec", Vector4(wind_dir.x, wind_dir.y, s, phase))
	RenderingServer.global_shader_parameter_set("wx_a", Vector4(cur["rain"] * rain_draw, cur["dust"], cur["fog"], cur["storm"]))
	RenderingServer.global_shader_parameter_set("wx_b", Vector4(wetness, flash, cur["cloud"], cur["rain"] * (1.0 - rain_draw) + cur["snow"]))
	RenderingServer.global_shader_parameter_set("wx_front", Vector4(wind_dir.x, wind_dir.y, front, cur["wall"] if front_on else 0.0))
	var f3: Vector3 = main.rig._focus if main and main.rig else Vector3.ZERO
	RenderingServer.global_shader_parameter_set("wx_focus", Vector4(f3.x, f3.y, f3.z, 0.0))
	if _post and main and main.rig:
		var right := Vector3(1, 0, 0).rotated(Vector3.UP, main.rig.yaw)
		var back := Vector3(0, 0, 1).rotated(Vector3.UP, main.rig.yaw)
		var w3 := Vector3(wind_dir.x, 0, wind_dir.y)
		_post.material_override.set_shader_parameter("wind_screen", Vector2(w3.dot(right), w3.dot(back)))
		_anchor_air(f3)


## keep the falling rain/snow pattern pinned to the ground: move it by how far the focus point slid on screen
func _anchor_air(f3: Vector3) -> void:
	if _cam == null or not _cam.is_inside_tree():
		return
	if _air_last != Vector3.INF and f3.distance_to(_air_last) < 200.0:
		var vh: float = maxf(_cam.get_viewport().get_visible_rect().size.y, 1.0)
		var a: Vector2 = _cam.unproject_position(_air_last)
		var b: Vector2 = _cam.unproject_position(f3)
		# the ground under the old focus point is now drawn (a - b) further along; move the rain the same way
		_air_off += (a - b) / vh
		_air_off = Vector2(fposmod(_air_off.x, 512.0), fposmod(_air_off.y, 512.0))
	_air_last = f3
	_post.material_override.set_shader_parameter("air_off", _air_off)
	_apply_light()


func _apply_light() -> void:
	var over: float = smoothstep(0.55, 1.0, cur["cloud"])
	var dim: float = (1.0 - 0.42 * over) * (1.0 - 0.2 * cur["storm"]) * (1.0 - 0.45 * dust_here) * (1.0 - 0.25 * cur["fog"])
	var sun := base_sun.lerp(Color(0.78, 0.82, 0.92), 0.6 * over).lerp(Color(1.0, 0.72, 0.46), 0.7 * dust_here) * dim
	sun += Color(1.0, 1.0, 1.0) * flash * 1.2
	var sky := base_sky.lerp(Color(0.52, 0.55, 0.62), 0.6 * over).lerp(Color(0.34, 0.38, 0.5), 0.5 * cur["storm"]).lerp(Color(0.78, 0.62, 0.46), 0.65 * dust_here)
	sky = sky * (1.0 + 0.35 * over) + Color(0.5, 0.5, 0.55) * flash
	var shade := base_shade.lerp(Color(0.4, 0.42, 0.52), 0.5 * over).lerp(Color(0.6, 0.46, 0.36), 0.6 * dust_here)
	RenderingServer.global_shader_parameter_set("sun_color", sun)
	RenderingServer.global_shader_parameter_set("sky_color", sky)
	RenderingServer.global_shader_parameter_set("shade_color", shade)
	RenderingServer.global_shader_parameter_set("bounce_color", base_bounce.lerp(Color(0.4, 0.4, 0.42), 0.5 * over))


func _lightning(delta: float, f2: Vector2) -> void:
	flash = maxf(0.0, flash - delta * 6.0)
	for i in range(_flashes.size() - 1, -1, -1):
		_flashes[i][0] -= delta
		if _flashes[i][0] <= 0.0:
			flash = maxf(flash, _flashes[i][1])
			_flashes.remove_at(i)
	if _bolt_life > 0.0:
		_bolt_life -= delta
		_bolt.visible = _bolt_life > 0.0
	if cur["storm"] < 0.6:
		return
	_bolt_t -= delta
	if _bolt_t > 0.0:
		return
	_bolt_t = _rng.randf_range(3.5, 10.0)
	_flashes = [[0.0, 1.0], [0.09, 0.35], [0.16, 0.85], [0.3, 0.4]]
	# the strike lands somewhere on screen, mostly up-screen of the captain
	var yaw: float = main.rig.yaw if main and main.rig else 0.0
	var up := Vector3(0, 0, -1).rotated(Vector3.UP, yaw)
	var right := Vector3(1, 0, 0).rotated(Vector3.UP, yaw)
	var hit := Vector3(f2.x, 0, f2.y) + up * _rng.randf_range(25.0, 110.0) + right * _rng.randf_range(-70.0, 70.0)
	if height_at.is_valid():
		hit.y = height_at.call(hit.x, hit.z)
	bolt_at = hit
	bolt_seq += 1
	var im: ImmediateMesh = _bolt.mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var p := hit
	var n := 26
	for i in n + 1:
		var w := 0.28 * (1.0 - 0.5 * float(i) / n)
		im.surface_add_vertex(p - right * w)
		im.surface_add_vertex(p + right * w)
		p += Vector3(0, 7.0, 0) + right * _rng.randf_range(-2.6, 2.6) + up * _rng.randf_range(-1.5, 1.5)
	im.surface_end()
	_bolt.visible = true
	_bolt_life = 0.22
	if foliage:
		foliage.shake_at(hit, 12.0, 1.0)


func _step_devils(delta: float, f2: Vector2) -> void:
	for d in _devils:
		var node: MeshInstance3D = d["node"]
		var st: float = node.material_override.get_shader_parameter("strength")
		st = move_toward(st, cur["devils"], delta * 0.4)
		node.material_override.set_shader_parameter("strength", st)
		node.visible = st > 0.01
		if not node.visible:
			d["born"] = false
			continue
		var pos: Vector3 = d["pos"]
		var off := Vector2(pos.x, pos.z) - f2
		if not d["born"] or off.length() > 120.0:
			var a := _rng.randf() * TAU
			var r := _rng.randf_range(35.0, 80.0)
			pos = Vector3(f2.x + cos(a) * r, 0, f2.y + sin(a) * r)
			d["born"] = true
		d["head"] += _rng.randf_range(-1.0, 1.0) * delta * 0.9
		var v := wind_dir * 1.6 + Vector2(cos(d["head"]), sin(d["head"])) * 2.6
		pos.x += v.x * delta
		pos.z += v.y * delta
		pos.y = height_at.call(pos.x, pos.z) if height_at.is_valid() else 0.0
		d["pos"] = pos
		node.global_position = pos + Vector3(0, 11.0 * d["scale"], 0)
		node.scale = Vector3.ONE * d["scale"]
		if foliage:
			foliage.shake_at(pos, 4.5 * d["scale"], st)


## for the cover rules and tests: is this spot inside a dust devil?
func devil_at(pos: Vector3) -> bool:
	for d in _devils:
		if d["node"].visible and Vector2(d["pos"].x - pos.x, d["pos"].z - pos.z).length() < 3.0 * d["scale"]:
			return true
	return false
