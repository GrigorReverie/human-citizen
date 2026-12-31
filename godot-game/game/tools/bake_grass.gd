extends SceneTree
## Bakes where long grass stands in the valley (pixel/plants/grass_mask.png, 4 m a texel, the valley's own rect):
##   R how thick and tall (0 none .. 1 a full stand), G how green (0 straw gold .. 1 fresh green)
## The meadow in the clearing, the creek's and the pool's banks, glades at the forest's edge, and a few golden stands on the
## dry floor. Kept off paths, Halden, the pad, the wreck, camps, landmarks, mud, rock and water.
## Run again after tools/bake_paths.gd.
## godot --headless --path . -s res://tools/bake_grass.gd
const TX := 4.0

func _initialize() -> void:
	var g := PixelGround.new()
	g.setup("res://pixel/valley/valley_h.png", "res://pixel/valley/valley_k.png", Vector4(ValleyMap.X0, ValleyMap.Z0, ValleyMap.W, ValleyMap.D), Vector2(ValleyMap.H0, ValleyMap.H1))
	var s := ValleyScatter.new(g, null)
	var roads := Roads.new()
	var slow := FastNoiseLite.new()          # where the swathes lie (~90 m across)
	slow.seed = 91
	slow.frequency = 1.0 / 95.0
	slow.fractal_octaves = 3
	var tone := FastNoiseLite.new()
	tone.seed = 17
	tone.frequency = 1.0 / 38.0
	tone.fractal_octaves = 2
	var w := int(ValleyMap.W / TX)
	var d := int(ValleyMap.D / TX)
	var img := Image.create(w, d, false, Image.FORMAT_RGB8)
	var grown := 0
	var fire := ValleyScatter.camp_fire()
	for j in d:
		for i in w:
			var x := ValleyMap.X0 + (i + 0.5) * TX
			var z := ValleyMap.Z0 + (j + 0.5) * TX
			var q := Vector2(x, z)
			var k := g.kinds_at(x, z)
			var dc := q.distance_to(ValleyMap.CLEARING)
			var meadow := dc < ValleyMap.CLEARING_R + 8.0
			if q.distance_to(Vector2(1185, -150)) < 30.0:      # the raiders' camp (V3Combat.CAMP)
				continue
			if k.g > 0.01 or not s._ok(x, z, 0.0 if meadow else 2.0):
				continue
			var n := slow.get_noise_2d(x, z)
			var t := tone.get_noise_2d(x, z)
			var r := 0.0
			var green := 0.0
			# the dry floor stays bare sand; dry golden grass in small stands, more of them where the creek is not far
			var dz := absf(z - ValleyMap.creek_z(x)) if ValleyMap.creek_on(x) else 999.0
			r = smoothstep(0.36, 0.58, n + 0.20 * (1.0 - smoothstep(30.0, 130.0, dz))) * (1.0 - smoothstep(0.2, 0.45, k.r))
			green = 0.06 + 0.12 * t
			# the banks of the creek and the pool
			var e := dz - 7.5 - 2.0 * sin(x * 0.03)
			e = minf(e, q.distance_to(ValleyMap.POOL) - 47.0)
			var bank := smoothstep(0.5, 3.0, e) * (1.0 - smoothstep(9.0, 17.0, e + t * 8.0)) * smoothstep(-0.35, 0.05, t + n * 0.5)
			if bank > r:
				r = bank
				green = 0.45 + 0.3 * t
			# glades and the forest's edge
			var gl := smoothstep(0.2, 0.4, k.r) * (1.0 - s.grove_at(x, z)) * 0.8 * smoothstep(-0.15, 0.2, t)
			if gl > r:
				r = gl
				green = 0.7 + 0.3 * t
			if meadow:
				# open round the fire and the lamps, waist high towards the trees, with lower lawns between
				r = smoothstep(7.0, 26.0, dc) * (0.55 + 0.75 * smoothstep(-0.25, 0.25, t)) * (1.0 - smoothstep(ValleyMap.CLEARING_R, ValleyMap.CLEARING_R + 8.0, dc) * 0.5)
				r *= smoothstep(3.5, 7.0, q.distance_to(fire))
				green = 0.82 + 0.4 * t
			r *= 1.0 - smoothstep(0.1, 0.4, k.a)                  # the worn path stays a path
			r *= 1.0 - smoothstep(0.1, 0.3, k.b)
			r *= 1.0 - smoothstep(0.05, 0.3, ValleyMap.mud(x, z, 0.4))
			r *= 1.0 - smoothstep(0.10, 0.22, 1.0 - g.normal_at(x, z).y)
			r *= smoothstep(1.0, 4.5, roads.off(q) - 3.0) * smoothstep(0.0, 1.6, roads.edge(q))      # and the road stays a road
			if r > 0.02:
				grown += 1
			img.set_pixel(i, j, Color(roundf(clampf(r, 0.0, 1.0) * 15.0) / 15.0, roundf(clampf(green, 0.0, 1.0) * 7.0) / 7.0 if r > 0.02 else 0.0, 0.0))      # (few steps: a small file; it is read smoothly)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://pixel/plants"))
	img.save_png(ProjectSettings.globalize_path("res://pixel/plants/grass_mask.png"))
	print("grass on %.1f %% of the valley" % (100.0 * grown / (w * d)))
	quit()
