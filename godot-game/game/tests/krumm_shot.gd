extends SceneTree
## Close still of the nearest scattered piece of a kit key (default krummholz) on a planet landing.
## xvfb-run godot --rendering-driver opengl3 --path . -s res://tests/krumm_shot.gd -- biome=cold_desert out=/tmp/k.png zoom=14 name=krumm
var main
var f := 0
var out := "/tmp/kshot.png"
var zoom := 14.0
var want := "krumm"
var idle_at := -1
var moved := false
func _initialize():
	var biome := "cold_desert"
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() != 2: continue
		if kv[0] == "out": out = kv[1]
		if kv[0] == "zoom": zoom = float(kv[1])
		if kv[0] == "biome": biome = kv[1]
		if kv[0] == "name": want = kv[1]
	var map := PlanetMap.new(7)
	var anchor := Vector2.ZERO
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for t in 4000:
		var a := map.landing_near(Vector2(rng.randf_range(-480000, 480000), rng.randf_range(-480000, 480000)))
		if String(map.biome(a.x, a.y)) == biome and map._landable(a):
			anchor = a
			break
	print("anchor ", anchor)
	PlanetMain.next_anchor = anchor
	main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
func _find(n: Node, best: Array) -> void:
	if n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh and n.visible:
		var nm := String(n.multimesh.mesh.resource_name)
		var hit := false
		for k in n.get_parent().info if n.get_parent() is Foliage else {}:
			if k.begins_with(want) and n.get_parent().info[k]["mesh"] == n.multimesh.mesh:
				hit = true
		if hit:
			for i in n.multimesh.instance_count:
				var p: Vector3 = (n.global_transform * n.multimesh.get_instance_transform(i)).origin
				var d := Vector2(p.x, p.z).length()
				if d < best[0]:
					best[0] = d
					best[1] = p
	for c in n.get_children():
		_find(c, best)
func _process(d):
	f += 1
	if f == 8:
		main.rig._goal = zoom
		main.rig.snap()
	if f > 90 and idle_at < 0 and main.place.idle():
		idle_at = f
	if idle_at > 0 and f == idle_at + 5 and not moved:
		var best := [INF, Vector3.ZERO]
		_find(root, best)
		print("nearest ", want, " ", best)
		if best[0] < INF:
			var p: Vector3 = best[1] + Vector3(-2.5, 0, 2.5)
			main.captain.global_position = Vector3(p.x, main.place.height_at(p.x, p.z) + 0.05, p.z)
			main.rig.snap()
		moved = true
		idle_at = f
	if moved and f == idle_at + 60:
		root.get_viewport().get_texture().get_image().save_png(out)
		print("saved ", out)
		return true
	return f > 6000
