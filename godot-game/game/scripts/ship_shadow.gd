extends Node
class_name ShipShadow
## Ship shadow LOD (round 17, Grigor 2026-12-13: "as I climb the shadow should lose detail and get softer, objects
## must not lose their shadows and pop back, and up high it can be cheaper but still implied").
##
## A ship on the ground (or within 3 m of it) stays in the global height buffer, as before: crisp contact shadows,
## self-shadow, the ground under the hull. Once it lifts off it leaves the buffer and casts from its own small
## sun-view map instead:
##   L0   the ship seen from the sun (sharp, heights in R+G, coverage in B), drawn every frame it flies
##   L1.. L5  each half the size of the one before = the same silhouette, blurrier each time (like LOD for shadows)
## The ground reads the two levels that match the ship's height, blended, so the shadow softens smoothly as it climbs:
## small parts melt first, then the wings, and up high only a soft ship-shaped shade is left (lighter, never gone).
## The ground buffer no longer grows or moves with the ship's altitude, so small things never lose their shadows.

const LEVELS := 6
const SOFT := 0.035           # blur width per metre between ship and ground (a painted sun about 2 degrees across)
const LIFT_A := 0.3           # map shadow fades in from here (m above the ground)...
const LIFT_B := 2.5           # ...to full here
const LEAVE_BUFFER := 3.0     # above this the ship is out of the ground buffer
const MARGIN := 12.0          # room round the ship for the widest blur (m)
const DOWN := preload("res://shaders/ship_shadow_down.gdshader")

var main
var hf: HeightField
var n0 := 512
var vps: Array[SubViewport] = []
var cam: Camera3D
var ships: Array[Node3D] = []
var _copies := {}             # ship -> Array of its height-buffer copies
var _box := {}                # ship -> AABB in ship space
var _inbuf := {}              # ship -> bool (copies in the ground buffer)
var _last := {}               # ship -> last transform (a ship moving inside the buffer redraws it)
var active: Node3D = null
var level := 0.0              # blur level in use (tests read it)
var strength := 0.0
var redraws := 0
var _sig := PackedFloat32Array()
var _sig_ship: Node3D = null


func _ready() -> void:
	if OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile"):
		n0 = 256
	# nested: L5 holds L4 ... holds L0, so the sharp map is drawn first each frame and every blur level reads a
	# fresh one (sub-viewports draw before the viewport they sit in)
	var parent: Node = self
	var chain: Array[SubViewport] = []
	for i in range(LEVELS - 1, -1, -1):
		var vp := SubViewport.new()
		var n := n0 >> i
		vp.size = Vector2i(n, n)
		vp.transparent_bg = false
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.msaa_2d = Viewport.MSAA_DISABLED
		vp.positional_shadow_atlas_size = 0
		vp.use_hdr_2d = MetalLook.on() and i == 0
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.name = "SS%d" % i
		parent.add_child(vp)
		chain.push_front(vp)
		parent = vp
	vps = chain
	# L0: the sun camera sees only the flying ship's copies (layer 4 = bit 8)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.cull_mask = 8
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	cam.environment = env
	cam.current = true
	vps[0].add_child(cam)
	# L1..L5: each is one quad that averages 2 x 2 texels of the level inside it
	for i in range(1, LEVELS):
		var r := ColorRect.new()
		r.size = Vector2(vps[i].size)
		var m := ShaderMaterial.new()
		m.shader = DOWN
		m.set_shader_parameter("src", vps[i - 1].get_texture())
		r.material = m
		vps[i].add_child(r)
	RenderingServer.global_shader_parameter_set("ss_l0", vps[0].get_texture())
	RenderingServer.global_shader_parameter_set("ss_on", Vector4.ZERO)


## a ship that can fly: its height copies are found now (and again after damage rebuilds it)
func watch(ship: Node3D) -> void:
	if not ships.has(ship):
		ships.append(ship)
	rescan(ship)


func rescan(ship: Node3D) -> void:
	var list: Array = []
	var box := AABB()
	var first := true
	var inv := ship.global_transform.affine_inverse()
	for c in ship.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.material_override != hf.material:
			continue
		list.append(mi)
		var b: AABB = (inv * mi.global_transform) * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	_copies[ship] = list
	_box[ship] = box
	_sig_ship = null          # her shape changed: the sun-view map redraws
	_inbuf.erase(ship)


func ship_alt(ship: Node3D) -> float:
	var p := ship.global_position
	var g: float = main.ground_height(p.x, p.z) if main else 0.0
	return p.y - g


## true while the ship is part of the ground height buffer (callers only redraw the buffer for it then)
func in_buffer(ship: Node3D) -> bool:
	return _inbuf.get(ship, true)


func _process(_delta: float) -> void:
	if hf == null:
		return
	active = null
	var best := LIFT_A
	for s in ships:
		if not is_instance_valid(s):
			continue
		var a := ship_alt(s)
		var inb := a < LEAVE_BUFFER or not s.visible
		var mapped := a > LIFT_A and s.visible
		if mapped and a > best:
			best = a
			active = s
		if _inbuf.get(s, null) != inb:
			_inbuf[s] = inb
			hf.mark_dirty()
		elif inb and not _last.get(s, s.global_transform).is_equal_approx(s.global_transform):
			hf.mark_dirty()
		_last[s] = s.global_transform
		var lay := (2 if inb else 0) | (8 if mapped else 0)
		for mi in _copies.get(s, []):
			if is_instance_valid(mi) and mi.layers != lay:
				mi.layers = lay
	if active == null:
		strength = 0.0
		RenderingServer.global_shader_parameter_set("ss_on", Vector4.ZERO)
		for vp in vps:
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var alt := best
	var box: AABB = _box[active]
	var c: Vector3 = active.global_transform * box.get_center()
	var rad := box.size.length() * 0.5
	var L: Vector3 = main.sun_vector()
	var up := Vector3.UP if absf(L.y) < 0.995 else Vector3(0, 0, -1)
	var size := ceilf((rad + MARGIN) * 2.0 / 8.0) * 8.0
	cam.size = size
	cam.near = 0.5
	cam.far = rad * 2.0 + 20.0
	cam.look_at_from_position(c + L * (rad + 10.0), c, up)
	# blur: wider the further the ship is from the ground along the sun, in texels of the level it lands on
	var ly := maxf(L.y, 0.26)
	var d := (c.y - (active.global_position.y - alt)) / ly
	var texel0 := size / float(n0)
	var w := SOFT * d
	level = clampf(log(maxf(w, 1e-3) / (2.0 * texel0)) / log(2.0), 0.0, float(LEVELS - 1) - 0.001)
	var la := int(floor(level))
	var fade := smoothstep(LIFT_A, LIFT_B, alt)
	# up high the shade lightens a little but never goes (it is still implied)
	strength = fade * lerpf(1.0, 0.55, smoothstep(60.0, 500.0, d))
	# 2026-12-14 (frame-rate round): the sun-view map only changes when her shape or her angle to the sun does,
	# not when she slides or climbs (the camera follows her), so it is redrawn only then (or when the blur level
	# in use moves up)
	var bs := active.global_basis
	var sig := PackedFloat32Array([bs.x.x, bs.x.y, bs.x.z, bs.y.x, bs.y.y, bs.y.z, L.x, L.y, L.z, size, float(la)])
	for k in ["tilt", "gear", "kneel", "ramp_shut"]:
		if k in active:
			sig.append(float(active.get(k)))
	var redraw: bool = active != _sig_ship or sig.size() != _sig.size() or active.get("moving") == true
	if not redraw:
		for i in sig.size():
			if absf(sig[i] - _sig[i]) > 0.002:
				redraw = true
				break
	if redraw:
		_sig = sig
		_sig_ship = active
		redraws += 1
	for i in LEVELS:
		vps[i].render_target_update_mode = SubViewport.UPDATE_ONCE if (redraw and i <= la + 1) else SubViewport.UPDATE_DISABLED
	var bot := c.y - box.size.y * 0.5
	var top := c.y + box.size.y * 0.5
	RenderingServer.global_shader_parameter_set("ss_a", vps[la].get_texture())
	RenderingServer.global_shader_parameter_set("ss_b", vps[mini(la + 1, LEVELS - 1)].get_texture())
	RenderingServer.global_shader_parameter_set("ss_on", Vector4(strength, level - float(la), 0.25 + texel0 * 1.2, float(n0)))
	RenderingServer.global_shader_parameter_set("ss_c", Vector4(c.x, c.y, c.z, size))
	RenderingServer.global_shader_parameter_set("ss_r", Vector4(cam.global_basis.x.x, cam.global_basis.x.y, cam.global_basis.x.z, float(n0 >> la)))
	RenderingServer.global_shader_parameter_set("ss_u", Vector4(cam.global_basis.y.x, cam.global_basis.y.y, cam.global_basis.y.z, float(n0 >> mini(la + 1, LEVELS - 1))))
	RenderingServer.global_shader_parameter_set("ss_z", Vector4(c.y - rad - 2.0, c.y + rad + 2.0, bot, top))
