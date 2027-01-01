extends SceneTree
## On a slope the rover and the trucks lean with the land, not against it, and stay in one piece, whichever way they face
## (01-01, Grigor: "when it rotates, the wheels are moving around, the ramp is not attached").
## godot --headless --path game --fixed-fps 60 -s tests/v3_slope_test.gd -- save=0 drive=1 rover_at=186,-373 at=186,-373
var n := 0
var k := 0
var bad := 0


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	bad += 0 if ok else 1


## the land's own upright, from the heights under the wheels
func _upright(pts: Array) -> Vector3:
	var up := Vector3.ZERO
	for i in pts.size():
		for j in range(i + 1, pts.size()):
			for l in range(j + 1, pts.size()):
				var c: Vector3 = (pts[j] - pts[i]).cross(pts[l] - pts[i])
				up += c if c.y > 0.0 else -c
	return up.normalized()


var worst_up := 0.0
var worst_arm := 0.0
var worst_pic := 0.0
var slope := 0.0


## how far (m) the drawn body strays from where a tilted body belongs: its corners through the picture's own transform
func _stray(o: OutriderSprite, i32: int) -> float:
	var r: Array = o._js["parts"]["body"]["f"][0][32 - i32 if i32 > 16 and o._js["parts"]["body"]["f"][0].size() < 32 else i32]
	var flip: bool = i32 > 16 and o._js["parts"]["body"]["f"][0].size() < 32
	var t: Transform3D = o.get_child(0).multimesh.get_instance_transform(0)
	var b0 := Basis(Vector3.UP, deg_to_rad(45.0 + i32 * 11.25))
	var w := 0.0
	# the roof's four corners, and the lower ones of the sides he sees
	for c in [Vector3(3, 0.7, 1.3), Vector3(3, 0.7, -1.3), Vector3(-3, 0.7, 1.3), Vector3(-3, 0.7, -1.3), Vector3(3, 2.3, 1.3), Vector3(3, 2.3, -1.3), Vector3(-3, 2.3, 1.3), Vector3(-3, 2.3, -1.3)]:
		var g: Vector3 = b0 * c
		if c.y < 1.0 and (b0.z * signf(c.z)).dot(o._hb) < 0.3:
			continue
		var sx: float = g.dot(o._rv) / (r[2] * o._mpp)
		var su: float = g.dot(o._up) / (r[3] * o._mpp)
		sx += (r[4] / r[2] - 0.5) * (-1.0 if flip else 1.0)
		var at := Vector2(t.origin.dot(o._rv), t.origin.dot(o._up)) + Vector2(t.basis.x.x, t.basis.x.y) * sx + Vector2(t.basis.y.x, t.basis.y.y) * su
		var p: Vector3 = o.body_xf * c
		w = maxf(w, at.distance_to(Vector2(p.dot(o._rv), p.dot(o._up))))
	return w


func _process(_d: float) -> bool:
	n += 1
	if n == 1:
		change_scene_to_file("res://pixel/pixel_valley.tscn")
	if n < 90:
		return false
	var m = current_scene
	var rv = m.rover
	var s := (n - 90) % 90
	if s == 0:
		rv.heading = deg_to_rad(45.0 + k * 22.5)
	if s < 89:
		return false
	var o: OutriderSprite = rv.sprite
	var b := Basis(Vector3.UP, rv.heading)
	var pts := []
	var i := 0
	for w in rv.WHEELS:
		pts.append(b * Vector3(rv.WHEELS[w].x, 0, rv.WHEELS[w].y) + Vector3(0, o.wheel_y[i], 0))
		i += 1
	var up := _upright(pts)
	slope = maxf(slope, rad_to_deg(up.angle_to(Vector3.UP)))
	worst_up = maxf(worst_up, rad_to_deg(up.angle_to(o.body_xf.basis.y)))
	for a in 6:
		var piv: Vector3 = o.body_xf * Vector3(o.ARMS[a][0], o.ARM_Y, o.ARM_Z * o.ARMS[a][1])
		worst_arm = maxf(worst_arm, absf(o.global_position.y + o.wheel_y[a] + o.HUB - piv.y) / o.ARMS[a][3])
	worst_pic = maxf(worst_pic, _stray(o, posmod(k * 2, 32)))
	k += 1
	if k < 16:
		return false
	check(slope > 10.0, "she stands on a real slope (%.0f degrees)" % slope)
	check(worst_up < 6.0, "her body leans with the land from all 16 sides (off by %.1f degrees at most)" % worst_up)
	check(worst_arm < 0.97, "every wheel hangs within its arm's reach (%.0f %% at most)" % (worst_arm * 100.0))
	if DisplayServer.get_name() == "headless":
		print("SKIP the drawn body (only known when drawn: xvfb-run, --rendering-driver opengl3)")
	else:
		check(worst_pic < 0.45, "the drawn body stays where the tilted body is (%.2f m off at most)" % worst_pic)
	var left := PackedFloat32Array([0.3, -0.3, 0.3, -0.3, 0.3, -0.3])
	var t := Truck.new()
	check(float(t._lean(left)[2]) < 0.0, "a truck with high ground on her left leans to the right")
	check(float(t._lean(PackedFloat32Array([0.3, 0.3, 0, 0, -0.3, -0.3]))[1]) > 0.0, "a truck going uphill has her nose up")
	t.free()
	print("all right" if bad == 0 else "%d FAILED" % bad)
	quit(bad)
	return true
