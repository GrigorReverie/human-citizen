class_name SightLines
extends Control
## Very thin view-cone outlines in the live view (Grigor 2026-12-15): in SNEAK and COMBAT every character's field of
## view is drawn as a hairline (two edges and two faint arcs) that fades with distance the way their eyesight does,
## so where it is nearly gone they can hardly see you. Watchers and hostiles use the real rule from world/watcher.gd
## (120 degrees, 75 m shortened by how hidden the captain is); the captain and the squad use 110 degrees, 28 m (the old
## crew demo). Also draws the shot tracers of world/combat.gd. Nothing else is drawn over the world.

const BLUE := Color("8fc3e8")
const RED := Color("e8664f")
const AMBER := Color("e0a43a")
const CREAM := Color("efe6d4")
const N := 14                     # segments along an edge

var main: Node3D


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_d: float) -> void:
	visible = main != null
	if visible:
		queue_redraw()


func _pt(origin: Vector3, dir: Vector2, d: float, cam: Camera3D) -> Vector2:
	var x := origin.x + dir.x * d
	var z := origin.z + dir.y * d
	var y: float = main.ground_height(x, z) + 0.05
	return cam.unproject_position(Vector3(x, y, z))


func _cone(origin: Vector3, fwd: Vector2, half_deg: float, rng: float, col: Color, cam: Camera3D) -> void:
	if rng < 1.0 or fwd.length() < 0.01:
		return
	var f := fwd.normalized()
	for side in [-1.0, 1.0]:
		var dir := f.rotated(deg_to_rad(half_deg) * side)
		var prev := _pt(origin, dir, 0.0, cam)
		for i in range(1, N + 1):
			var d := rng * float(i) / N
			var p := _pt(origin, dir, d, cam)
			var a := 0.6 * pow(1.0 - float(i - 1) / N, 1.3)
			draw_line(prev, p, Color(col.r, col.g, col.b, a), 1.0, true)
			prev = p
	# two faint arcs: halfway (more visible) and the far limit
	for k in [[0.5, 0.28], [1.0, 0.12]]:
		var pts := PackedVector2Array()
		for i in 13:
			var ang := deg_to_rad(-half_deg + half_deg * 2.0 * float(i) / 12.0)
			pts.append(_pt(origin, f.rotated(ang), rng * float(k[0]), cam))
		draw_polyline(pts, Color(col.r, col.g, col.b, float(k[1])), 1.0, true)


func _draw() -> void:
	if main == null or not main.has_method("cones_on"):
		return
	var cam: Camera3D = main.rig.camera
	if main.cones_on():
		var cap = main.captain
		if cap.mode == "world" and cap.visible:
			_cone(cap.global_position, cap.facing, 55.0, 28.0, CREAM, cam)
		for p in main.people.squad:
			if p.mode == "world" and p.visible and p.hp > 0.0:
				_cone(p.world_pos(), Vector2(-sin(p.yaw), -cos(p.yaw)), 55.0, 28.0, BLUE, cam)
		for w in main.watchers:
			if not is_instance_valid(w) or w.hp <= 0:
				continue
			var spd := Vector2(cap.velocity.x, cap.velocity.z).length()
			var cv: Dictionary = w.cover.evaluate(cap.global_position, cap.stance, spd, w.global_position)
			var rng: float = Watcher.SIGHT * float(cv["sight"])
			var col := RED if w.hostile else AMBER
			_cone(w.global_position, Vector2(-sin(w.rotation.y), -cos(w.rotation.y)), 60.0, maxf(rng, 6.0), col, cam)
	# the tactical view: the place each member was assigned (kept round you as you walk), a small ring with their letter
	if main.tactics.is_open and main.captain.mode == "world":
		var font := ThemeDB.fallback_font
		var cp2: Vector2 = main.captain.pos2()
		for p in main.people.squad:
			if p.mode != "world" or p.hp <= 0.0 or not p.has_meta("rel"):
				continue
			var w: Vector2 = cp2 + (p.get_meta("rel") as Vector2)
			var wy: float = main.ground_height(w.x, w.y) + 0.05
			var sp: Vector2 = cam.unproject_position(Vector3(w.x, wy, w.y))
			var here: bool = p.lp.distance_to(w) < 1.2
			var a := 0.35 if here else 0.9
			draw_arc(sp, 11.0, 0.0, TAU, 24, Color(AMBER.r, AMBER.g, AMBER.b, a), 1.4, true)
			draw_string(font, sp + Vector2(-4, 5), p.first.substr(0, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(CREAM.r, CREAM.g, CREAM.b, a))
			if not here:
				var from: Vector2 = cam.unproject_position(p.world_pos() + Vector3(0, 0.1, 0))
				draw_line(from, sp, Color(AMBER.r, AMBER.g, AMBER.b, 0.35), 1.0, true)
	# shot tracers (any mode)
	var cb = main.get("combat")
	if cb != null and cb.gun_ready():
		# the gun's own 20 degree cone, thin red: he fires by himself at anything inside it
		_cone(main.captain.global_position, main.captain.facing, Combat.CONE_HALF, Combat.RANGE, RED, cam)
	if cb != null and cb.is_aiming():
		# the captain's aim: a thin red line to the target and a ring on it
		var ta: Vector2 = cam.unproject_position(main.captain.global_position + Vector3(0, 1.2, 0))
		var tb: Vector2 = cam.unproject_position(cb.aim_target.global_position + Vector3(0, 0.9, 0))
		draw_line(ta, tb, Color(RED.r, RED.g, RED.b, 0.55), 1.0, true)
		draw_arc(tb, 14.0, 0.0, TAU, 28, Color(RED.r, RED.g, RED.b, 0.8), 1.4, true)
	if cb != null:
		for s in cb.shots:
			var a: Vector2 = cam.unproject_position(s["a"])
			var b: Vector2 = cam.unproject_position(s["b"])
			var c := RED if s["hostile"] else CREAM
			draw_line(a, b, Color(c.r, c.g, c.b, clampf(float(s["t"]) / 0.16, 0.0, 1.0) * 0.9), 1.5, true)
			if float(s["t"]) > 0.11:
				draw_circle(a, 5.0, Color(1.0, 0.85, 0.4, 0.9))      # muzzle flash
			if s["hit"]:
				draw_circle(b, 3.0, Color(c.r, c.g, c.b, 0.8))
	# the captain's own gun: a short dark line toward where he faces while a fight is on
	if cb != null and cb.gun_ready():
		var cp: Vector3 = main.captain.global_position + Vector3(0, 1.0, 0)
		var f2: Vector2 = main.captain.facing
		var ga: Vector2 = cam.unproject_position(cp)
		var gb: Vector2 = cam.unproject_position(cp + Vector3(f2.x, 0, f2.y) * 0.5)
		draw_line(ga, gb, Color(0.1, 0.1, 0.1, 0.95), 3.0, true)
