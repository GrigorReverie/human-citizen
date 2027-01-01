extends SceneTree
## Feet and the ground that is seen (Grigor 01-01, in the Dune sea: "The character seems to be floating"). The ground is
## drawn by pixel/land.gdshaderinc from numbers kept in pictures, people stand where Planet.ground puts them: in every land
## the two have to be the same height. Reads the shadow's height picture round him, which the ground shader draws itself.
## Drawn: xvfb-run -a -s "-screen 0 393x852x24" godot --path . --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 -s res://tests/feet_ground_test.gd [-- part=0..3]
const LOW := 0.05                      # ground_height.gdshader draws the ground this much lower, on purpose
const MID := 0.03
const MOST := 0.10                     # on a steep place one cell of the picture is this much higher or lower

var main
var bad := 0


func _initialize() -> void:
	var part := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			part = int(a.substr(5))
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "10.5", "wx": "0", "welcome": "0", "zoom": "14", "traffic": "0"})
	root.add_child(main)
	_run(part)


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _ok(yes: bool, what: String) -> void:
	print("  ok   " if yes else "  FAIL ", what)
	bad += 0 if yes else 1


func _look(id: String) -> void:
	main.pieces.visible = false
	main.hf.mark_dirty()
	await _wait(12)
	var hf = main.hf
	var img: Image = hf.top_vp.get_texture().get_image()
	var n := img.get_width()
	var ds := []
	var c: Vector3 = main.captain.position
	for j in 21:
		for i in 21:
			var px := Vector2i(floori((c.x + (i - 10) * 1.3 - hf.origin.x) / hf.extent * n), floori((c.z + (j - 10) * 1.3 - hf.origin.y) / hf.extent * n))
			if not Rect2i(0, 0, n, n).has_point(px):
				continue
			var q := img.get_pixelv(px)
			var y: float = hf.z0 + (q.r8 * 256.0 + q.g8) / 65535.0 * (hf.z1 - hf.z0)
			ds.append(y + LOW - main.ground.height_at(hf.origin.x + (px.x + 0.5) / n * hf.extent, hf.origin.y + (px.y + 0.5) / n * hf.extent))
	ds.sort()
	var feet: float = c.y - main.ground.height_at(c.x, c.z)
	_ok(ds.size() > 300 and absf(ds[ds.size() / 2]) < MID and ds[ds.size() / 10] > -MOST and ds[ds.size() * 9 / 10] < MOST,
			"%-8s the drawn ground lies where people stand (%.1f cm, most %.1f to %.1f)" % [id, ds[ds.size() / 2] * 100.0, ds[ds.size() / 10] * 100.0, ds[ds.size() * 9 / 10] * 100.0])
	_ok(absf(feet) < 0.02, "%-8s his feet are on it (%.1f cm)" % [id, feet * 100.0])
	main.pieces.visible = true


func _run(part: int) -> void:
	await _wait(100)
	var spots := []
	for s in main.jump_spots():
		if s["group"] == "Lands":
			spots.append(s)
	for i in spots.size():
		if part >= 0 and i % 4 != part:
			continue
		main.jump_to(spots[i]["ll"])
		for k in 500:
			await process_frame
			if not main.jumper.busy:
				break
		await _wait(30)
		await _look(spots[i]["id"])
	print("DONE %d wrong" % bad)
	quit(1 if bad > 0 else 0)
