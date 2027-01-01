class_name Critters
extends Node3D
## Pixel pivot: live animals as 8-direction Blender sheets (blender/pixel_critters/critters.py) drawn through the
## pieces shader, so they take the same sun, shadows, lamps and see-through as every other piece. One MultiMesh per
## species = one draw for a whole herd or flock.
## Grazers: small herds that graze, look up, wander a few metres and bolt when the captain walks close or the ship
## comes in low (the whole herd goes when one does). Each casts a small height-buffer dome, so the sun gives them
## real shadows (the buffer redraws a few times a second while they move).
## Birds: wreck crows circling high over the wreck (a world trail: seen from far off, they lead you to it), flapping
## and gliding in turns.

const SHADER := preload("res://pixel/piece.gdshader")
const SHADOW := preload("res://pixel/critter_shadow.gdshader")
const SPECIES := ["grazer", "bird"]
const SCARE_WALK := 15.0        # m: the captain this close sets a herd off
const SCARE_SHIP := 75.0        # m: the ship this close and under 60 m up
const PANIC_R := 22.0           # m: a bolting animal takes everyone this close with it

var main: Node                  # the valley (ground, captain, ship, rig, hf)
var sheets := {}                # species -> {"meta", "mm", "mat", "W", "H"}
var animals := []               # grazers: {pos, face, state, t, goal, herd, frame, row, speed}
var birds := []                 # {centre, r, h, ang, spd, t, flap}
var herds := []                 # {centre: Vector2, calm: float}
var _rng := RandomNumberGenerator.new()


func setup(valley: Node, herd_spots: Array, wreck: Vector2, n_birds := 6) -> void:
	main = valley
	_rng.seed = 77
	for s in SPECIES:
		var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/critters/%s.json" % s))
		var col: Texture2D = load("res://pixel/critters/%s_col.png" % s)
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("col", col)
		mat.set_shader_parameter("nh", load("res://pixel/critters/%s_nh.png" % s))
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		q.center_offset = Vector3(0, 0.5, 0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = q
		var mi := MultiMeshInstance3D.new()
		mi.name = s.capitalize()
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 4000.0         # instances move every frame; never culled as a whole
		add_child(mi)
		sheets[s] = {"meta": meta, "mm": mm, "mi": mi, "mat": mat, "W": float(col.get_width()), "H": float(col.get_height())}
		if s == "grazer":
			# their shadows: the same instances drawn again, laid on the ground away from the sun
			var smat := ShaderMaterial.new()
			smat.shader = SHADOW
			smat.set_shader_parameter("col", col)
			var si := MultiMeshInstance3D.new()
			si.name = "GrazerShadows"
			si.multimesh = mm
			si.material_override = smat
			si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			si.extra_cull_margin = 4000.0
			add_child(si)
			sheets[s]["smat"] = smat
			sheets[s]["si"] = si
	# herds: [Vector2 centre, count]
	for hs in herd_spots:
		var hi := herds.size()
		herds.append({"centre": hs[0], "calm": 0.0})
		for i in int(hs[1]):
			var p: Vector2 = hs[0] + Vector2(_rng.randf_range(-9, 9), _rng.randf_range(-9, 9))
			var a := _rng.randf() * TAU
			animals.append({"pos": Vector3(p.x, _h(p), p.y), "face": Vector2(cos(a), sin(a)), "state": "graze",
				"t": _rng.randf_range(1.0, 6.0), "goal": p, "herd": hi, "frame": _rng.randf() * 6.0, "speed": 0.0})
	for i in n_birds:
		birds.append({"centre": wreck + Vector2(_rng.randf_range(-12, 12), _rng.randf_range(-12, 12)),
			"r": _rng.randf_range(14, 34), "h": _rng.randf_range(32, 52), "ang": _rng.randf() * TAU,
			"spd": _rng.randf_range(0.18, 0.3) * (1.0 if i % 3 else -1.0), "t": _rng.randf() * 5.0, "frame": 0.0})
	sheets["grazer"]["mm"].instance_count = animals.size()
	sheets["bird"]["mm"].instance_count = birds.size()
	_draw(0.0)


func _h(p: Vector2) -> float:
	return main.ground.height_at(p.x, p.y)


func _ok_spot(p: Vector2) -> bool:
	# not on the pad, not in the creek
	if absf(p.x) < 44.0 and absf(p.y) < 44.0:
		return false
	if ValleyMap.creek_on(p.x) and absf(p.y - ValleyMap.creek_z(p.x)) < 9.0:
		return false
	return true


func _threat(a: Dictionary) -> Vector2:
	## where the danger is (Vector2.INF = none)
	var p := Vector2(a["pos"].x, a["pos"].z)
	var cap: Node3D = main.captain
	if cap and cap.visible:
		var c := Vector2(cap.global_position.x, cap.global_position.z)
		if p.distance_to(c) < SCARE_WALK:
			return c
	var sh: Node3D = main.ship
	if sh:
		var s := Vector2(sh.global_position.x, sh.global_position.z)
		if p.distance_to(s) < SCARE_SHIP and sh.global_position.y - a["pos"].y < 60.0:
			return s
	return Vector2.INF


func _process(delta: float) -> void:
	if main == null:
		return
	_think(delta)
	_draw(delta)


func _think(delta: float) -> void:
	for hd in herds:
		hd["calm"] = maxf(0.0, hd["calm"] - delta)
	for a in animals:
		var p := Vector2(a["pos"].x, a["pos"].z)
		var th := _threat(a)
		if th != Vector2.INF:
			_bolt(a, th)
		a["t"] -= delta
		match a["state"]:
			"graze", "idle":
				a["speed"] = 0.0
				if a["t"] <= 0.0:
					if _rng.randf() < 0.45:
						# wander a few metres, staying near the herd
						var hc: Vector2 = herds[a["herd"]]["centre"]
						for k in 6:
							var g := hc + Vector2(_rng.randf_range(-14, 14), _rng.randf_range(-14, 14))
							if _ok_spot(g):
								a["goal"] = g
								a["state"] = "walk"
								a["t"] = 12.0
								break
					else:
						a["state"] = "idle" if a["state"] == "graze" else "graze"
						a["t"] = _rng.randf_range(1.5, 4.0) if a["state"] == "idle" else _rng.randf_range(4.0, 11.0)
			"walk", "flee":
				var g: Vector2 = a["goal"]
				var d := g - p
				var sp := 1.1 if a["state"] == "walk" else 7.5
				a["speed"] = sp
				if d.length() < 0.6 or a["t"] <= 0.0:
					a["state"] = "idle"                  # stop and look round (after a bolt: alert a while)
					a["t"] = _rng.randf_range(2.0, 4.0)
					if herds[a["herd"]]["calm"] > 0.0:
						herds[a["herd"]]["centre"] = p
				else:
					var dir := d.normalized()
					var f: Vector2 = a["face"]
					var turn := 3.5 if a["state"] == "walk" else 7.0
					f = f.slerp(dir, clampf(turn * delta, 0.0, 1.0)).normalized()
					a["face"] = f
					var np := p + f * sp * delta * clampf(f.dot(dir), 0.2, 1.0)
					if not _ok_spot(np) and _ok_spot(p):
						np = p + Vector2(f.y, -f.x) * sp * delta    # step round the pad / creek
					a["pos"] = Vector3(np.x, _h(np), np.y)
					# Grigor 12-24 ("animals should leave footprints"): cloven prints in the trail map
					var tmap = main.get("trail")
					if tmap != null and main.opts.get("ruts", "1") != "0":
						tmap.hooves("an_%d" % animals.find(a), a["pos"], 0.55 if a["state"] == "walk" else 1.4)


func _bolt(a: Dictionary, from: Vector2) -> void:
	var hd: Dictionary = herds[a["herd"]]
	hd["calm"] = 6.0
	for b in animals:
		if b["herd"] != a["herd"] or b["state"] == "flee":
			continue
		var bp := Vector2(b["pos"].x, b["pos"].z)
		if b != a and bp.distance_to(Vector2(a["pos"].x, a["pos"].z)) > PANIC_R:
			continue
		var away := (bp - from).normalized()
		if away == Vector2.ZERO:
			away = Vector2.RIGHT
		away = away.rotated(_rng.randf_range(-0.35, 0.35))
		var g := bp + away * _rng.randf_range(34.0, 48.0)
		for k in 4:
			if _ok_spot(g):
				break
			g = bp + away.rotated(0.6 * (k + 1)) * 40.0
		b["goal"] = g
		b["state"] = "flee"
		b["t"] = 9.0
		b["frame"] = _rng.randf() * 6.0


func _row(face: Vector2) -> int:
	var cam: Camera3D = main.rig.camera if main.rig else null
	var cb := cam.global_basis if cam else Basis(Vector3.UP, deg_to_rad(-45.0)) * Basis(Vector3.RIGHT, deg_to_rad(-35.0))
	var right := Vector3(cb.x.x, 0, cb.x.z).normalized()
	var fwd := Vector3(-cb.z.x, 0, -cb.z.z).normalized()
	var d3 := Vector3(face.x, 0, face.y)
	return posmod(roundi(atan2(-d3.dot(right), -d3.dot(fwd)) / (PI / 4.0)), 8)


func _cell(s: Dictionary, mv: String, f: float, row: int) -> Color:
	var meta: Dictionary = s["meta"]
	var m: Array = meta["moves"][mv]
	var n := int(m[1])
	var fi := int(f)
	if String(m[3]) == "pingpong" and n > 1:
		var k := fi % (2 * n - 2)
		fi = k if k < n else 2 * n - 2 - k
	else:
		fi = fi % n
	var cw := float(meta["cw"])
	var ch := float(meta["ch"])
	return Color((int(m[0]) + fi) * cw / s["W"], row * ch / s["H"], cw / s["W"], ch / s["H"])


## 12-30: the herds' pictures (6 MB) are in video memory only while a herd is within reach of the view
var _herd_on := true
var _herd_t := 0.0
func _herds_near(delta: float) -> bool:
	_herd_t -= delta
	if _herd_t > 0.0 or AppBuild.on() and _herd_on or main.rig == null or main.rig.target == null:
		return _herd_on
	_herd_t = 0.5
	var c := Vector2(main.rig.target.global_position.x, main.rig.target.global_position.z)
	var reach: float = maxf(main.rig.size * 1.4, 110.0) + (330.0 if _herd_on else 230.0)
	if main.flight.phase != "air":         # on foot and on wheels the herd is fetched as it comes near the view's edge
		reach = maxf(main.rig.size, main.rig._goal) * 1.4 + (45.0 if _herd_on else 30.0) + (25.0 if main.rover != null and main.rover.aboard else 0.0)
	if main.pieces.close_r > 0.0:
		reach = main.pieces.close_r + (45.0 if _herd_on else 20.0)          # (the close view: ZoomDetail)
	if main.pieces.close_cam != null:      # he is in a ship's rooms, the camera close: only what could walk into view
		reach = main.rig.size * 1.2 + (40.0 if _herd_on else 25.0)
	var near: bool = not main.pieces.deep and animals.any(func(a): return Vector2(a["pos"].x, a["pos"].z).distance_to(c) < reach)
	if near != _herd_on:
		_herd_on = near
		var g: Dictionary = sheets["grazer"]
		var col: Texture2D = load("res://pixel/critters/grazer_col.png") if near else null
		g["mat"].set_shader_parameter("col", col)
		g["mat"].set_shader_parameter("nh", load("res://pixel/critters/grazer_nh.png") if near else null)
		g["smat"].set_shader_parameter("col", col)
		g["mi"].visible = near
		if not near:
			g["si"].visible = false
	return _herd_on


func _draw(delta: float) -> void:
	if _herds_near(delta):
		_draw_herds(delta)
	_draw_birds(delta)


func _draw_herds(delta: float) -> void:
	var g: Dictionary = sheets["grazer"]
	var gm: Dictionary = g["meta"]
	var w := float(gm["cw"]) * float(gm["m_per_px"])
	var hp := float(gm["ch"]) * float(gm["m_per_px"])
	var anchor := float(gm["anchor_px"]) / float(gm["ch"])
	var colr := Color(0.0, 0.0, anchor, float(gm["hgt"]) / 64.0)
	var b := Basis(Vector3(w, 0, 0), Vector3(0, hp, 0), Vector3(0, 0, 1))
	for i in animals.size():
		var a: Dictionary = animals[i]
		var mv: String = a["state"]
		var fps := float(gm["moves"][mv][2])
		a["frame"] += delta * fps
		var mm: MultiMesh = g["mm"]
		mm.set_instance_transform(i, Transform3D(b, a["pos"]))
		mm.set_instance_color(i, colr)
		mm.set_instance_custom_data(i, _cell(g, mv, a["frame"], _row(a["face"])))
	# shadows: their own frames on the ground (pixel/critter_shadow.gdshader), as strong as people's
	var kk: float = CaptainSprite.sun_k if CaptainSprite.sun.y > 0.06 else 0.0
	g["smat"].set_shader_parameter("k", kk)
	g["si"].visible = kk > 0.03


func _draw_birds(delta: float) -> void:
	var bs: Dictionary = sheets["bird"]
	var bmeta: Dictionary = bs["meta"]
	var bw := float(bmeta["cw"]) * float(bmeta["m_per_px"])
	var bh := float(bmeta["ch"]) * float(bmeta["m_per_px"])
	var bcol := Color(0.0, 0.0, float(bmeta["anchor_px"]) / float(bmeta["ch"]), float(bmeta["hgt"]) / 64.0)
	var bb := Basis(Vector3(bw, 0, 0), Vector3(0, bh, 0), Vector3(0, 0, 1))
	for i in birds.size():
		var d: Dictionary = birds[i]
		d["ang"] += d["spd"] * delta
		d["t"] += delta
		var c: Vector2 = d["centre"]
		var ang: float = d["ang"]
		var p := c + Vector2(cos(ang), sin(ang)) * float(d["r"])
		var tang := Vector2(-sin(ang), cos(ang)) * signf(d["spd"])
		var y := _h(c) + float(d["h"]) + 1.5 * sin(d["t"] * 0.7)
		# flap a couple of seconds, then glide a few
		var cyc := fmod(float(d["t"]), 6.5)
		var mv := "flap" if cyc < 2.2 else "glide"
		d["frame"] += delta * float(bmeta["moves"][mv][2])
		var mm2: MultiMesh = bs["mm"]
		mm2.set_instance_transform(i, Transform3D(bb, Vector3(p.x, y, p.y)))
		mm2.set_instance_color(i, bcol)
		mm2.set_instance_custom_data(i, _cell(bs, mv, d["frame"], _row(tang)))


## test hook: positions + states
func herd_state() -> Array:
	var out := []
	for a in animals:
		out.append([a["state"], a["pos"]])
	return out
