extends SceneTree
## How hard a bush shakes for each way of moving through it (Pip).
var main
func _initialize():
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)
	run()
func run():
	for i in 5: await process_frame
	var fol = main.foliage
	var cap = main.captain
	var best := -1
	for bi in fol.bushes_near(Vector3(-30, 0, 63), 3.0):
		if best < 0 or fol.bushes[bi]["h"] > fol.bushes[best]["h"]: best = bi
	var c: Vector3 = fol.bushes[best]["pos"]
	for t in [["run", 0, 4.2], ["walk", 0, 1.6], ["slow walk", 0, 0.8], ["kneel", 1, 0.72], ["crawl", 2, 0.4]]:
		fol.bushes[best]["shake"] = 0.0
		cap.stance = t[1]
		cap.global_position = c + Vector3(-1.2, 0.05, 0)
		await process_frame
		await process_frame
		var peak := 0.0
		for i in int(2.4 / t[2] * 60.0):
			cap.global_position.x += t[2] / 60.0
			await process_frame
			peak = maxf(peak, fol.bushes[best]["shake"])
		print("%-10s %.1f m/s  shake %.2f  radius %.2f m  seen rustle %.2f" % [t[0], t[2], peak, fol.bushes[best].get("rad", 0.0), fol.rustle_level(c)])
	quit()
