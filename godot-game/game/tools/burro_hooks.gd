extends SceneTree
## 12-29 (room in the phone's game pack): the rover draws as pre-rendered turns, the 3D model only serves as invisible
## hooks (where the wheels, seats, lamps and turret are). This saves those hooks alone, no meshes: ~1 MB -> a few KB.
## Run again after changing burro.glb. godot --headless --path . -s res://tools/burro_hooks.gd
func _init() -> void:
	var m: Node = (load("res://pixel/burro/burro.glb") as PackedScene).instantiate()
	for n in m.find_children("*", "MeshInstance3D", true, false):
		n.mesh = null
	m.scene_file_path = ""
	for n in m.find_children("*", "", true, false):
		n.owner = m
	var p := PackedScene.new()
	p.pack(m)
	print("HOOKS saved ", ResourceSaver.save(p, "res://pixel/burro/burro_hooks.scn"), " nodes ", m.find_children("*", "", true, false).size())
	quit()
