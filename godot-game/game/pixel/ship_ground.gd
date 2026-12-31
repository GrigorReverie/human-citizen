class_name ShipGround
extends RefCounted
## The land under a ship that stands on a slope (Grigor 12-31 NOTE, 41 km out: "The ramp seems to disappear again"). She
## stands level at the height under her middle, so the land under her stern can be a metre higher: it covered the ramp, the
## lower half of her gear and the rooms' floors. Under every ship that stands here the drawn land steps back in depth (the
## view is flat-on: nothing moves on the screen), by as much as it rises over her. Where the land falls away from her stern
## the ramp reaches down to it (ShipKind.floor_at, low), so there is no step at its foot.

const MARGIN := 5.0                  # m round her
const MOST := 3                      # ships at a time (ground.gdshader)

var main
var _was := ""
var lows := {}                       # ship kind -> how far below her the land lies at the ramp's foot (0 or less)


func _init(m) -> void:
	main = m


func low(kd: ShipKind) -> float:
	return lows.get(kd.id, 0.0)


func tick() -> void:
	var list: Array = []
	if main._parked:
		list.append([main._ship_at, main.sk])
	for e in main.fleet.others:
		if e["up"]:
			list.append([e["at"], e["kind"]])
	var sig := ""
	for s in list:
		sig += "%s %.1f %.1f %.2f|" % [s[1].id, s[0].x, s[0].z, s[0].y]
	if sig == _was:
		return
	_was = sig
	lows = {}
	var on: Array[Rect2] = []
	for s in list:
		var r: Rect2 = s[1].half.grow(0.8)
		on.append(Rect2(r.position + Vector2(s[0].x, s[0].z), r.size))
	if main.play != null and main.play.get("props") != null:
		main.play.props.pressed(on)
	else:
		_was = ""
	var c := Vector2(main.captain.position.x, main.captain.position.z)
	list.sort_custom(func(a, b): return c.distance_squared_to(Vector2(a[0].x, a[0].z)) < c.distance_squared_to(Vector2(b[0].x, b[0].z)))
	var at := PackedVector4Array()
	var by := PackedFloat32Array()
	var eye: float = main.rig.camera.global_basis.z.y       # how steeply the view looks down
	for s in list:
		var kd: ShipKind = s[1]
		lows[kd.id] = minf(land(s[0].x + kd.ramp_x.x - 0.4, s[0].z + (kd.ramp_z.x + kd.ramp_z.y) * 0.5) - s[0].y, 0.0)
		if at.size() < MOST:
			var b: Rect2 = kd.half.grow(MARGIN)
			var up := rise(s[0], b)
			at.append(Vector4(s[0].x + b.get_center().x, s[0].z + b.get_center().y, b.size.x * 0.5, b.size.y * 0.5))
			by.append((up + 0.15) / maxf(eye, 0.3) if up > 0.05 else 0.0)
	while at.size() < MOST:
		at.append(Vector4(0, 0, 0, 0))
		by.append(0.0)
	for m in [main.ground.mat, main.ground.far_mat]:
		if m != null:
			m.set_shader_parameter("ship_box", at)
			m.set_shader_parameter("ship_back", by)


## how far the land inside her box stands over the height she stands at
func rise(p: Vector3, b: Rect2) -> float:
	var most := 0.0
	var x := b.position.x
	while x <= b.end.x:
		var z := b.position.y
		while z <= b.end.y:
			most = maxf(most, land(p.x + x, p.z + z) - p.y)
			z += 3.0
		x += 3.0
	return most


func land(x: float, z: float) -> float:
	return main.ground.land_at(x, z)
