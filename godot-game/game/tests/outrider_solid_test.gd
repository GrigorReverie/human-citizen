extends SceneTree
## The Outrider as one real model (pixel/rover/outrider_solid.gd) stays in one piece: turned through 32 headings on
## Grigor's slope (186,-373) every wheel sits on its arm, every wheel stands on the land, the ramp and turret stay on her.
## godot --headless --path . --fixed-fps 60 -s tests/outrider_solid_test.gd -- save=0 drive=1 rover_at=186,-373 at=186,-373 rover_look=solid
var n := 0
var k := 0
var bad := 0
var arm := 0.0
var land := 0.0
var hinge := 0.0
var tur := 0.0
var low := 9.0


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	bad += 0 if ok else 1


func at(o: OutriderSolid, i: int, p: Vector3) -> Vector3:
	var q := Vector4(p.x, p.y, p.z, 1)
	return Vector3(o._rows[i * 3].dot(q), o._rows[i * 3 + 1].dot(q), o._rows[i * 3 + 2].dot(q))


func _process(_d: float) -> bool:
	n += 1
	if n == 1:
		change_scene_to_file("res://pixel/pixel_valley.tscn")
	if n < 90:
		return false
	var m = current_scene
	var rv = m.rover
	if (n - 90) % 45 == 0:
		rv.heading = deg_to_rad(k * 11.25)
	if (n - 90) % 45 < 44:
		return false
	if k == 0:
		check(rv.look == "solid" and rv.sprite is OutriderSolid, "the link option draws her as the model")
	var o: OutriderSolid = rv.sprite
	o.ramp = float(k % 3) * 0.5
	o.pose()
	for a in 6:
		var s: float = o.ARMS[a][1]
		var tip := at(o, 6 + a, Vector3(float(o.ARMS[a][3]) * 1.0, 0, 0))
		var hub := at(o, 18 + a, Vector3.ZERO)
		var side := Basis(Vector3.UP, rv.heading).z * (o.WHEEL_Z - o.ARM_Z) * s
		arm = maxf(arm, (tip + side).distance_to(hub))
		land = maxf(land, absf(hub.y - o.HUB - m.ground.height_at(hub.x, hub.z)))
		var top := o.body_xf * Vector3(o.ARMS[a][0], o.ARM_Y, o.ARM_Z * s)
		arm = maxf(arm, at(o, 6 + a, Vector3.ZERO).distance_to(top))
	hinge = maxf(hinge, at(o, 1, Vector3.ZERO).distance_to(o.body_xf * o.HINGE))
	tur = maxf(tur, at(o, 24, Vector3.ZERO).distance_to(o.body_xf * o.TURRET))
	for c in [Vector3(3.4, 0.55, 1.2), Vector3(3.4, 0.55, -1.2), Vector3(-3.3, 0.55, 1.2), Vector3(-3.3, 0.55, -1.2)]:
		var p: Vector3 = o.body_xf * c
		low = minf(low, p.y - m.ground.height_at(p.x, p.z))
	k += 1
	if k < 32:
		return false
	check(arm < 0.01, "every wheel sits at the end of its arm, every arm on its pin (%.3f m off at most)" % arm)
	check(hinge < 0.01 and tur < 0.05, "ramp and turret stay on her (%.3f, %.3f m)" % [hinge, tur])
	check(land < 0.25, "every wheel stands on the land (%.2f m off at most)" % land)
	check(low > 0.0, "her belly stays clear of the land (%.2f m at least)" % low)
	m.play.testing.press("rlook:both")
	check(rv.sprite is OutriderSprite and not rv.sprite is OutriderSolid and rv._solid.visible, "side by side: today's rover is hers, the model stands beside her")
	m.play.testing.press("rlook:pictures")
	check(not rv._solid.visible and rv._pics.visible and not rv._shadow.blob_only, "and back to today's pictures")
	print("all right" if bad == 0 else "%d FAILED" % bad)
	quit(bad)
	return true
