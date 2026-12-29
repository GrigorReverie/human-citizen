extends SceneTree
## Version 3 stability round (2026-12-21, Grigor: "a phone game"; features paused): the gameplay's share.
##  - the sound kit comes baked (pixel/sound/kit/, tools/bake_sounds.gd): every sound has its file, the bake matches the
##    recipes, the kit is all there within a few seconds even while he walks
##  - play_off= link switches: an off system draws nothing and drops out of the hooks; play_off=all still walks
##  - move pictures: only moves packed in the build are offered; near the Scour camp the fight moves load ahead
##  - the rocks grid follows chunk changes without a full rebuild, and ends up the same as a full rebuild
##  - the crash monitor: engine memory peak, draws, an extra record on a memory jump
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/play_perf_test.gd
var main
var f := 0
var fails := 0
var stage := 0
var t0 := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _start(opts: Dictionary) -> void:
	if main != null:
		main.queue_free()
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	opts["save"] = "0"
	opts["time_run"] = "0"
	main.set_meta("opts", opts)
	root.add_child(main)
	t0 = f

func _go(p: Vector2) -> void:
	main.captain.global_position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)

func _initialize():
	# --- the baked kit
	var stamp := FileAccess.get_file_as_string("res://pixel/sound/kit/stamp.txt")
	var src := (FileAccess.get_file_as_string("res://sound/sound_kit.gd") + FileAccess.get_file_as_string("res://sound/synth.gd")).md5_text()
	ok(stamp == src, "baked sounds match the recipes (else run tools/bake_sounds.gd)")
	var missing := 0
	var loops_ok := true
	var bytes := 0
	for n in SoundKit.names():
		for v in SoundKit.variants_of(n):
			var path := "res://pixel/sound/kit/%s_%d.res" % [n, v]
			if not ResourceLoader.exists(path):
				missing += 1
				continue
			var s: AudioStreamWAV = load(path)
			bytes += s.data.size()
			if SoundKit.is_loop(n) and s.loop_mode != AudioStreamWAV.LOOP_FORWARD:
				loops_ok = false
	ok(missing == 0, "every sound has its baked file (%d missing)" % missing)
	ok(loops_ok, "looping sounds loop")
	ok(bytes < 900 * 1024, "kit is small in memory (%d KB)" % (bytes / 1024))
	# --- moves offered only when packed
	var sheets := CaptainSprite._packed_sheets()
	var bad := 0
	for mv in sheets:
		if not ResourceLoader.exists(CaptainSprite.DIR + "%s_8_c.png" % mv):
			bad += 1
	ok(sheets.has("idle") and sheets.has("walk") and bad == 0, "packed moves all have pictures (%d moves)" % sheets.size())
	_start({"at": "-12,38", "bb": "1"})

func _process(_d) -> bool:
	f += 1
	var k := f - t0
	match stage:
		0:
			if k == 3:
				main._stick_id = 99
				main._stick = Vector2(0.6, 0.0)          # walking: the kit still loads, 1 ms a frame
			if k == 150:
				main._stick = Vector2.ZERO
				var snd = main.play.sound
				ok(snd._queue.is_empty(), "whole sound kit ready within 5 s while walking (%d left)" % snd._queue.size())
				ok(snd.baked >= 80, "sounds loaded from files, none made from maths (%d)" % snd.baked)
				# the crash monitor
				var bb = main.play.black_box
				ok(bb.is_processing(), "crash monitor on (bb=1)")
				var rec: Dictionary = bb._mem()
				ok(rec.has("peak_stat") and float(rec["peak_stat"]) > 0.0, "record has the engine memory peak (%s MB)" % str(rec.get("peak_stat")))
				ok(rec.has("draws"), "record has the draw count (%s)" % str(rec.get("draws")))
				bb._last_stat = 1.0
				ok(bb._jump(), "a memory jump writes a record at once")
				var ev: Array = bb._events
				ok(not ev.is_empty() and str(ev[-1]["e"]).begins_with("memory jump"), "jump noted: '%s'" % (str(ev[-1]["e"]) if not ev.is_empty() else ""))
				var rep: String = bb.report_text({"t": 0, "up": 30, "doing": "x", "peak_stat": 140, "draws": 60}, {"title": "test"})
				ok(rep.contains("Engine memory peak 140 MB, 60 draws"), "report tells the peak")
				# the rocks grid: following chunk changes = a full rebuild
				_go(V3Combat.CAMP + Vector2(-125, -80))      # the wreck, 150 m from the Scour camp
			if k == 240:
				var pr = main.play.props
				var a := _grid_total(pr)
				var sa: int = pr.solids_n
				pr.grid.clear()
				pr._seen.clear()
				pr._by_chunk.clear()
				pr._bent.clear()
				pr.solids_n = 0
				pr._sync()
				while pr._more:
					pr._sync()
				var b := _grid_total(pr)
				ok(main.play.warmed() == 0, "no fight moves held at the wreck (%d)" % main.play.warmed())
				ok(a == b and sa == pr.solids_n and a > 0, "rocks grid kept in step = full rebuild (%d/%d, solids %d/%d)" % [a, b, sa, pr.solids_n])
				# near the Scour camp, standing still: the fight moves load ahead
				_go(V3Combat.CAMP + Vector2(-100, 0))
			if k == 330:
				var w: int = main.play.warmed()
				ok(w >= 9, "fight moves loaded ahead near the camp (%d pictures)" % w)
				_go(Vector2(-12, 38))
				ok(main.play._warm_done.has(CaptainSprite.DIR + "crouch_8_c.png"), "crouch colour sheet ready before the fight")
			if k == 360:
				ok(main.play.warmed() == 0, "let go again back at the pad (%d)" % main.play.warmed())
				DirAccess.remove_absolute(ProjectSettings.globalize_path(BlackBox.FILE))
				_start({"at": "1170,-150", "play_off": "combat,props,sound"})
				stage = 1
		1:
			if k == 40:
				var pl = main.play
				ok(pl.off.has("combat") and pl.off.has("props") and not pl.off.has("cave"), "play_off read")
				ok(pl.combat.raiders.is_empty() and not main.pieces.chunks.has("scour"), "combat off: no camp, no raiders")
				ok(pl.props.grid.is_empty(), "props off: no rock grid")
				ok(not pl.sound.is_processing() and pl.sound.muted, "sound off")
				var any := false
				for m in pl.markers():
					if String(m["key"]).begins_with("raid") or String(m["key"]).begins_with("scour"):
						any = true
				ok(not any, "no fight markers")
				ok(pl.on("cave") and pl.cave.is_processing(), "other systems still run")
				_start({"at": "-12,38", "play_off": "all"})
				stage = 2
		2:
			if k == 5:
				var pl = main.play
				ok(pl.off.size() == PixelPlay.SYSTEMS.size(), "play_off=all switches every system off")
				var running := 0
				for n in PixelPlay.SYSTEMS:
					if (pl.get(n) as Node).is_processing():
						running += 1
				ok(running == 0, "nothing runs (%d)" % running)
				ok(pl.markers().is_empty() and pl.self_items().is_empty(), "no markers, no ring items")
				ok(is_equal_approx(pl.speed_factor(), 1.0) and pl.can_run() and pl.stance() == 0, "pace hooks neutral")
				main._stick_id = 99
				main._stick = Vector2(0.0, -0.7)
				t0 = f
				stage = 3
		3:
			if k == 1:
				set_meta("p0", main.captain.global_position)
			if k == 45:
				var d: float = (main.captain.global_position as Vector3).distance_to(get_meta("p0"))
				ok(d > 2.0, "he still walks with everything off (%.1f m)" % d)
				print("DONE fails=%d" % fails)
				quit(1 if fails > 0 else 0)
	return false

func _grid_total(pr) -> int:
	var n := 0
	for c in pr.grid:
		n += (pr.grid[c] as Array).size()
	return n
