extends SceneTree
## Pip's soak probe: fly, descend, land, walk; log memory + detail every second.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --path . -s res://tests/soak_probe.gd -- start=air alt=150 speed=50 mode=flight
var main
var t := 0.0
var next := 0.0
var stage := "fly"
var t_stage := 0.0
var ms_acc := 0.0
var n_acc := 0
var dur := {"fly": 60.0, "slow": 20.0}
func _initialize():
	main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
func _process(d):
	t += d
	t_stage += d
	ms_acc += d * 1000.0
	n_acc += 1
	if t < 3.0:
		return false
	var fl = main.flight
	if stage == "fly":
		fl.stick = Vector2(0.15, -1.0)
		if absf(t_stage - 25.0) < d * 0.6:
			main.captain.stand(); print("STAND UP")
		if absf(t_stage - 40.0) < d * 0.6:
			main.captain.sit(); print("SIT")
		if t_stage > float(OS.get_environment("FLY") if OS.get_environment("FLY") != "" else "60"):
			stage = "slow"; t_stage = 0.0
	elif stage == "slow":
		fl.stick = Vector2.ZERO
		fl.down = true
		if fl.alt < 25.0 or t_stage > 40.0:
			fl.down = false
			fl.land(); stage = "land"; t_stage = 0.0
	elif stage == "land":
		fl.stick = Vector2.ZERO
		if fl.phase == "parked" and t_stage > 3.0:
			stage = "landed"; t_stage = 0.0
		elif t_stage > 90.0:
			stage = "landed"; t_stage = 0.0
	elif stage == "landed":
		if t_stage > 2.0 and t_stage < 3.0 and main.captain.mode == "seat":
			main.captain.stand(); main.captain.mode = "world"; main.captain.global_position = main.ship.global_position + Vector3(200, 0, 0); print("WALK AWAY")
		if t_stage > 20.0:
			print("END")
			quit()
	if t >= next:
		next = t + 1.0
		var pl = main.place
		var px = main.get("pixel")
		var q = main.get("quality")
		print("T %5.1f %-6s ph=%s alt=%5.1f spd=%5.1f cam=%6.1f tier=%5.1f pix=%s sc=%.3f pics=%s/%d q=%s ms=%5.1f | fine_r=%5.1f mid_r=%5.1f coarse_r=%6.1f nf=%d nm=%d nc=%d | stat=%.0fMB vid=%.0fMB tex=%.0fMB buf=%.0fMB obj=%d nodes=%d res=%d orph=%d" % [
			t, stage, fl.phase, fl.alt, fl.vel.length(), main.rig.camera.size, main.rig.tier_size(),
			str(px.pix) if px else "-", root.scaling_3d_scale, str(main.interior._lazy_done), main.interior.pictures_unloads, str(q.level) if q else "-", ms_acc / max(n_acc, 1),
			pl.fine_r, pl.mid_r, pl.coarse_r, pl.loaded_fine, pl.loaded_mid, pl.loaded_coarse,
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
		ms_acc = 0.0; n_acc = 0
	return false
