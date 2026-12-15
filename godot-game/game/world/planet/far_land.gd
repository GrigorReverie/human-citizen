class_name FarLand
extends Node3D
## The planet's land beyond the streamed 3D patch (Grigor 12-15: "preset a lot, only the visuals live"): four nested
## rings of a 64 x 64 grid (48 / 192 / 768 / 3072 m cells, out to ~98 km) that follow the ship, snapped to their own
## cells so nothing swims. Heights + colours come from the baked planet maps; the work is all in the vertex shader.
## The streamed ground (PlanetStream) covers the middle; the first ring leaves a hole for it.

const SHADER := preload("res://shaders/far_land.gdshader")
const H_TEX := preload("res://world/planet/baked/planet_h.png")
const C_TEX := preload("res://world/planet/baked/planet_c.png")
const N := 64
const CELLS := [48.0, 192.0, 768.0, 3072.0]

var main: Node3D
var place
var mats: Array[ShaderMaterial] = []
var enabled := false


func setup(m: Node3D, pl) -> void:
	main = m
	place = pl
	if pl.map == null or pl.map.seed_value != 7:
		return                            # only the default seed is baked
	enabled = true
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.0, 1.0)
	pm.subdivide_width = N - 1
	pm.subdivide_depth = N - 1
	for i in CELLS.size():
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("hmap", H_TEX)
		mat.set_shader_parameter("cmap", C_TEX)
		mat.set_shader_parameter("anchor", pl.anchor)
		mat.set_shader_parameter("h0", pl.h0)
		mat.set_shader_parameter("width", CELLS[i] * N)
		mat.set_shader_parameter("lvl", float(i))
		mat.render_priority = -1
		mats.append(mat)
		var mi := MeshInstance3D.new()
		mi.name = "Ring%d" % i
		mi.mesh = pm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 1.0e6
		mi.custom_aabb = AABB(Vector3(-1.0e6, -1.0e4, -1.0e6), Vector3(2.0e6, 2.0e4, 2.0e6))
		add_child(mi)


func _process(_dt: float) -> void:
	if not enabled:
		return
	var f: Vector3 = place.focus.global_position if place.focus != null else Vector3.ZERO
	var fxz := Vector2(f.x, f.z)
	var prev := Vector3.ZERO
	for i in CELLS.size():
		var c: float = CELLS[i]
		var ctr := Vector2(roundf(fxz.x / c) * c, roundf(fxz.y / c) * c)
		var mat := mats[i]
		mat.set_shader_parameter("centre", ctr)
		mat.set_shader_parameter("focus", fxz)
		mat.set_shader_parameter("prev", prev)
		mat.set_shader_parameter("hole", maxf(place.coarse_r * 0.86, 0.0))
		prev = Vector3(ctr.x, ctr.y, c * N * 0.5)
