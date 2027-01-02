class_name BodyWorld
extends RefCounted
## Tells a live body what the Version 3 world does to it: one place, the same for the captain, the squad and anyone in
## the streets. Call feed() each frame before CaptainSprite.drive(); extras (a test yard, a ship's deck) add to it.

## what blows, falls and bites where he stands
static func feed(b: LiveBody, cs: CaptainSprite, main: Node3D) -> void:
	var p := cs.global_position
	if not b.ground.is_valid():
		b.ground = func(x: float, z: float) -> float: return main.ground.height_at(x, z)
	var st = main.get("storm")
	var inside: bool = cs.indoor or main.get("in_cave_dark") == true
	if st != null:
		var k: float = 0.0 if inside else st.blown(p) if st.busy() else 0.0
		b.wind = (Vector3(0.25, 0, 1.0) if st.on else Vector3(1.0, 0, 0.15)).normalized() * 24.0 * k
		b.sand = clampf(st.dust_at(p.x, p.z) * 1.4, 0.0, 1.0) if st.on and not inside else 0.0
		b.rain = 0.0 if inside else clampf(st.rain_node.rain(), 0.0, 1.0)
	else:
		b.wind = Vector3.ZERO
	var s: Dictionary = main.play.surface.of(cs) if main.get("play") != null and main.play.get("surface") != null else {}
	b.cold = clampf(float(s.get("cold", 0.0)), 0.0, 1.0)
	b.soft = float(s.get("snow", 0.0)) if float(s.get("snow", 0.0)) > 0.03 else 0.10 * float(s.get("mud", 0.0))
	b.slick = 0.8 if cs.ground == &"ice" else 0.0
	b.tired = move_toward(b.tired, 1.0 if cs.health == &"tired" else 0.0, 0.01)
	b.load_k = 1.0 if cs.load_up else b.load_k
	b.hurt = wounds(cs)


static func wounds(cs: CaptainSprite) -> Dictionary:
	match cs.health:
		&"leg": return {"leg.L": 1.0}
		&"arm": return {"arm.L": 1.0}
		&"bleed", &"sick": return {"belly": 1.0}
	return {}


## two people meet: nobody walks through anybody. Returns how hard (m/s) they met, 0 = not at all
static func meet(a: Vector3, va: Vector2, ba: LiveBody, b: Vector3, vb: Vector2, bb: LiveBody, room := 0.52) -> float:
	var d := Vector2(b.x - a.x, b.z - a.z)
	var r := d.length()
	if r > room or r < 0.001:
		return 0.0
	d /= r
	var hard := maxf((va - vb).dot(d), 0.0)
	if hard < 0.5:
		return 0.01
	# shoulder to shoulder: each is turned by the side that was hit, and passes
	var side := Vector2(-d.y, d.x)
	for e in [[ba, -d, va], [bb, d, vb]]:
		var l: LiveBody = e[0]
		if l == null or l.down:
			continue
		var push: Vector2 = (e[1] as Vector2) * hard * 0.42 + side * (0.35 * hard if e[0] == ba else -0.35 * hard)
		l.struck(push, 1.0 if l._to_body(Vector3((e[1] as Vector2).x, 0, (e[1] as Vector2).y)).x < 0.0 else -1.0, 1.35)
	return hard
