extends Node3D
class_name EngineFx
## What the four burners do to the world (Grigor 2026-12-12: "see the effects of how the engines blow and glow"):
##  - a plume out of each nozzle, longer and hotter with power, throbbing; it follows the pod as it swings
##  - a warm pool of light on the ground under each pod (much stronger at night)
##  - heat shimmer under the jets
##  - the blast near the ground: hard dust (the fx thread's wash: dashes, rolling clouds, grit, swept rings),
##    the pad's drifted dust film lifts off the paving; prints under the ship are wiped
##  - at touchdown: the pads press prints into soft ground and throw a puff
## Power comes from flight.engine_power (smoothed) times each pod's thrust (a dead pod stays dark and cold).

const PLUME := preload("res://shaders/plume.gdshader")
const GLOW := preload("res://shaders/ground_glow.gdshader")
const HEAT := preload("res://shaders/heat.gdshader")
const REACH := 28.0          # m, how far below a nozzle the blast still lifts dust and lights the ground

var main: Node3D
var pods := []               # per pod: {pivot, nozzle (local centre), h, w, plume, pm, glow, gm, heat, hm}
var shimmer := true          # heat shimmer cards (screen copy); off on slow phones if needed
var blast_power := 0.0       # strongest ground blast this frame (tests read it)
var _built := false


func _ready() -> void:
	main.flight.touched_down.connect(_on_touchdown)
	if main.fx:
		main.fx.blast_film = &"dust"     # the desert pad gathers drifted dust; the blast lifts it off the paving


func _build() -> void:
	_built = true
	var ship: Brask = main.ship
	for i in range(1, 5):
		var pv: Node3D = ship.pivots.get("tilt_pod_%d" % i)
		if pv == null:
			continue
		# the nozzle: the burner-glow faces of this pod, in the pod pivot's own frame (exhaust points along -X)
		var inv := pv.global_transform.affine_inverse()
		var box := AABB()
		var first := true
		for mi in pv.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				var m: Material = mi.get_surface_override_material(s)
				if m and ship.glow_mats.get("fire%d" % i, []).has(m):
					var a: AABB = inv * mi.global_transform * mi.get_aabb()
					box = a if first else box.merge(a)
					first = false
		if first:
			continue
		var d := {"pivot": pv, "pod": str(i)}
		d["nozzle"] = Vector3(box.position.x, box.get_center().y, box.get_center().z)
		d["h"] = box.size.y
		d["w"] = box.size.z
		# plume
		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.35         # the painted flame flares out, then the shader tapers it to tips
		cyl.bottom_radius = 0.5
		cyl.height = 1.0
		cyl.radial_segments = 20
		cyl.rings = 1
		cyl.cap_top = false
		cyl.cap_bottom = false
		var plume := MeshInstance3D.new()
		plume.mesh = cyl
		var pm := ShaderMaterial.new()
		pm.shader = PLUME
		pm.set_shader_parameter("seed", float(i) * 1.7)
		pm.render_priority = 6          # after the pad's see-through layers (the plume writes no depth)
		plume.material_override = pm
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plume.layers = 1
		plume.extra_cull_margin = 20.0
		pv.add_child(plume)
		d["plume"] = plume
		d["pm"] = pm
		# ground glow (world space, follows the jet's ground spot)
		var q := PlaneMesh.new()
		q.size = Vector2(1, 1)
		var glow := MeshInstance3D.new()
		glow.mesh = q
		var gm := ShaderMaterial.new()
		gm.shader = GLOW
		gm.render_priority = 2
		glow.material_override = gm
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glow.layers = 1
		glow.top_level = true
		add_child(glow)
		d["glow"] = glow
		d["gm"] = gm
		# heat shimmer
		var hq := QuadMesh.new()
		hq.size = Vector2(1, 1)
		var heat := MeshInstance3D.new()
		heat.mesh = hq
		var hm := ShaderMaterial.new()
		hm.shader = HEAT
		hm.set_shader_parameter("seed", float(i) * 3.1)
		hm.render_priority = -2         # first of the see-through layers: it bends the opaque picture, the rest draws over it
		heat.material_override = hm
		heat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		heat.layers = 1
		heat.top_level = true
		heat.extra_cull_margin = 20.0
		add_child(heat)
		d["heat"] = heat
		d["hm"] = hm
		pods.append(d)


func _process(delta: float) -> void:
	if not _built:
		_build()
	var fl: Flight = main.flight
	var ship: Brask = main.ship
	var thrust: Dictionary = ship.state()["thrust"]
	var night: float = main.night
	var inside := fl.inside >= 0.999
	blast_power = 0.0
	var belly := 0.0
	for d in pods:
		var pv: Node3D = d["pivot"]
		var p: float = fl.engine_power * clampf(float(thrust.get(d["pod"], 1.0)), 0.0, 1.0)
		var on := p > 0.02 and ship.visible
		var plume: MeshInstance3D = d["plume"]
		plume.visible = on and not inside
		var glow: MeshInstance3D = d["glow"]
		var heat: MeshInstance3D = d["heat"]
		if not on:
			glow.visible = false
			heat.visible = false
			continue
		var hover: bool = ship.tilt > 0.5
		var L := (2.5 + 8.0 * p) if hover else (3.0 + 10.0 * p)
		var hgt: float = d["h"]
		var wid: float = d["w"]
		var n: Vector3 = d["nozzle"]
		plume.transform = Transform3D(Basis(Vector3(0, hgt * 1.25, 0), Vector3(-L, 0, 0), Vector3(0, 0, wid * 1.25)), n + Vector3(-L * 0.5, 0, 0))
		d["pm"].set_shader_parameter("power", minf(1.0, 0.35 + 0.75 * p) * (1.0 + 0.35 * night))
		# where the jet meets the ground
		var gx := pv.global_transform
		var pn: Vector3 = gx * n
		var dir: Vector3 = (gx.basis * Vector3(-1, 0, 0)).normalized()
		var gy: float = main.ground_height(pn.x, pn.z)
		var gp := 0.0
		var hit := pn
		var dist := 99.0
		if dir.y < -0.08:
			dist = (pn.y - gy) / -dir.y          # tipped jets reach the ground further back, weaker
			hit = pn + dir * dist
			hit.y = gy
			gp = p * clampf(1.0 - dist / REACH, 0.0, 1.0)
		glow.visible = gp > 0.01 and not inside
		if glow.visible:
			var sz := 5.0 + dist * 0.55
			glow.global_transform = Transform3D(Basis().scaled(Vector3(sz, 1, sz)), hit + Vector3(0, 0.06, 0))
			d["gm"].set_shader_parameter("glow", gp * lerpf(0.22, 1.25, night))
		heat.visible = shimmer and not inside and p > 0.15
		if heat.visible:
			var hl := minf(L * 1.4 + 2.0, dist if dist < 99.0 else L * 1.6)
			heat.global_transform = Transform3D(Basis().scaled(Vector3(wid * 1.5 + 1.0, maxf(2.0, hl), 1.0)), pn + dir * (L + hl * 0.35))
			d["hm"].set_shader_parameter("strength", p)
		# the blast on the ground
		if gp > 0.02 and main.fx and not inside:
			main.fx.wash(hit, 7.0 + dist * 0.4, gp * 0.6, delta, dir)
			blast_power = maxf(blast_power, gp)
			belly += gp * 0.25
	if belly > 0.0 and main.fx:
		var c: Vector3 = ship.global_position
		main.fx.scour(Vector3(c.x, main.ground_height(c.x, c.z), c.z), 30.0, belly * delta * 0.5)


## the pads press into soft ground and throw a puff of what lay there
func _on_touchdown() -> void:
	if main.fx == null:
		return
	var ship: Brask = main.ship
	var yaw: float = ship.global_rotation.y
	for box in ship.gear_pads():
		var c: Vector3 = box.get_center()
		var p := Vector3(c.x, main.ground_height(c.x, c.z), c.z)
		var key: StringName = main.fx.surface_at(p)
		var size := Vector2(box.size.x, box.size.z) + Vector2(0.3, 0.3)
		main.fx.stamp_gear(p, yaw, size)
		main.fx.puff(p, Vector3.ZERO, 4.0, key if key != &"hard" else main.fx.blast_film, false, 2.0)
