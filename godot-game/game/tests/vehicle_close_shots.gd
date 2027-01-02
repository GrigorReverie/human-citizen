extends SceneTree
## Close stills of what wears and gives on a vehicle: dents, rust, dirt, brake and night lamps, wheels sunk in, a car at speed.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 1100x800 --fixed-fps 30 --path . -s res://tests/vehicle_close_shots.gd -- save=0 t=15 at=300,-40 zoom=20 out=/tmp/close
var n := 0
var opt := {}
var made: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	change_scene_to_file("res://pixel/pixel_valley.tscn")


func _process(_dt: float) -> bool:
	n += 1
	RenderingServer.render_loop_enabled = n < 4 or n > 84
	if n < 40:
		return false
	var m = current_scene
	if n == 40:
		for l in m.find_children("*", "CanvasLayer", true, false):
			if l.layer > 0:
				l.visible = false
		m.captain.visible = false
		var c := Vector2(m.captain.position.x, m.captain.position.z)
		for i in 6:
			var k := Truck.new()
			k.setup(m, ["rally", "saloon", "p_wool", "rally", "estate", "logger"][i], c + Vector2(0.7071, 0.7071) * ((i % 3) - 1) * 7.0 + Vector2(-0.7071, 0.7071) * (i / 3 - 0.5) * 9.0, deg_to_rad(float(opt.get("h", "-60")) + i * 35.0))
			m.add_child(k)
			made.append(k)
	if n > 70:
		for i in 6:
			var s: VehicleSprite = made[i].sprite
			if s == null:
				continue
			if n == 72:
				if i == 0:
					s.dent(Vector3(2.0, 0.6, 0.5), 1.0)
					s.dent(Vector3(0.3, 0.6, 0.85), 0.8)
				elif i == 1:
					s.recipe["rust"] = 0.9
				elif i == 2:
					s.dust = 0.95
					s.dirt = Color(0.34, 0.25, 0.18)
				s.wear()
			if i == 3 or i == 5:
				for w in s.sinks.size():
					s.sinks[w] = 0.24 if i == 3 else 0.4
					s.wheel_y[w] = -s.sinks[w]
				s.bob = -s.sinks[0]
			if i == 4:
				s.brake = 1.0
			s.pose()
	if n == 90:
		get_root().get_texture().get_image().save_png(opt.get("out", "/tmp/close") + ".png")
		print("SAVED")
		quit()
	return false
