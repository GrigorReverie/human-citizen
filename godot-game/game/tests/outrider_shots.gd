extends SceneTree
## Stills of the Outrider (pixel/rover/outrider.gd): SHOT=turn|board|night|drive, OUT=folder
## xvfb-run -a godot --rendering-driver opengl3 --resolution 786x1704 --fixed-fps 30 --path . -s res://tests/outrider_shots.gd
var main
var rv
var f := 0
var k := 0
var wait := 0
var kind := OS.get_environment("SHOT") if OS.has_environment("SHOT") else "turn"
var out := OS.get_environment("OUT") if OS.has_environment("OUT") else "/tmp/ref"
var hs := [0, 45, 90, 135, 180, 225, 270, 315]


func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	var o := {"t": "16.5" if kind != "night" else "22.5", "time_run": "0", "at": "-60,60", "rover_at": "-70,58", "rover_h": "2.6"}
	for kv in OS.get_environment("OPTS").split(" ", false):
		o[kv.get_slice("=", 0)] = kv.get_slice("=", 1)
	main.set_meta("opts", o)
	root.add_child(main)


func snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s/or_%s_%s.png" % [out, kind, n])


func _process(_d) -> bool:
	f += 1
	rv = main.rover
	# drawing only for the frames before a still (needs --fixed-fps)
	var due: int = (8 - (f - 90) % 8) % 8 if kind == "turn" else (45 - f % 45) % 45 if kind != "camp" else [120, 180, 210, 240, 270, 330, 450, 700, 1200, 1900].map(func(q): return q - f if q >= f else 99).min()
	RenderingServer.render_loop_enabled = f < 3 or due <= (int(OS.get_environment("DRAWN")) if OS.get_environment("DRAWN") != "" else 5)
	if f < 60:
		return false
	match kind:
		"turn":
			if f == 60:
				main.captain.position = rv.position + (Vector3(-7, 0, -1) if OS.get_environment("APART") != "" else Vector3(-5, 0, 5))
				main.rig.target = rv
				main.rig.size = float(OS.get_environment("ZOOM")) if OS.get_environment("ZOOM") != "" else 26.0
			if f > 90 and (f - 90) % 8 == 0:
				if k > 0:
					snap(str(hs[k - 1]))
				if k >= hs.size():
					quit()
					return true
				rv.heading = deg_to_rad(hs[k])
				if OS.get_environment("RAMP") != "":
					rv.sprite.ramp = 1.0
				rv.aim = rv.heading + 0.6
				rv.aim_want = rv.aim
				k += 1
		"low":                                              # the same ground standing tall, then low
			if f == 60:
				for n in rv.crew:
					rv.crew[n]["state"] = "in"
				rv.get_in(true)
				main.rig.size = float(OS.get_environment("ZOOM")) if OS.get_environment("ZOOM") != "" else 26.0
				main._stick_id = 99
			if f > 62:
				main._stick = [Vector2(0.3, 1), Vector2(-1, 0.2), Vector2(-0.6, -0.8), Vector2(0.9, -0.5), Vector2(0, 0)][mini((f - 62) / 130, 4)]
			if f == 170:
				main.ui_press("r_low")
			if f > 60 and f % 45 == 0 and k < 14:
				print(f, " v %.1f low %.2f at %s head %.2f back %s unstick %.1f held %s" % [rv.speed, rv.low, rv.position, rv.heading, rv.backing, rv._unstick_t, rv._needed()])
				snap("%02d" % k)
				k += 1
			if f == 660:
				quit()
		"paint":                                            # beside the Brask (ship=brask), every paint; then the ring and the list
			if f == 60:
				rv.position = main._ship_at + Vector3(-14, 0, 17)
				rv.position.y = main.ground.height_at(rv.position.x, rv.position.z)
				rv.heading = PI * 1.1
				rv.aim = rv.heading
				rv.aim_want = rv.aim
				main.captain.position = rv.position + Vector3(-3.6, 0, 3.6)
				main.rig.target = rv
				main.rig.size = float(OS.get_environment("ZOOM")) if OS.get_environment("ZOOM") != "" else 30.0
				for id in OutriderSprite.PAINTS:
					rv.unlock_paint(id)
			if f in [90, 135, 180, 225, 270]:
				if f > 90:
					snap(rv.paint)
				rv.set_paint(OutriderSprite.PAINTS.keys()[(f - 90) / 45])
			if f == 315:
				snap(rv.paint)
				rv.paints = ["factory", "sand"]
				rv.set_paint("sand")
				main.hud.open_ring("rover")
			if f == 360:
				snap("ring")
				main.hud.close_ring()
				main.ui_press("r_paint")
			if f == 405:
				snap("list")
				quit()
		"garage":                                           # by Kofi's garage: the ring and the list; then the ring out on the land
			if f == 60:
				main.captain.position = rv.position + Vector3(3.6, 0, 3.6)
			if f in [75, 165]:
				main.hud.open_ring("rover")
			if f == 90:
				snap("ring")
				main.hud.close_ring()
				rv.set_paint("sand")
			if f == 135:
				snap("sand")
				rv.position += Vector3(-40, 0, 14)
				rv.position.y = main.ground.height_at(rv.position.x, rv.position.z)
				main.captain.position = rv.position + Vector3(3.6, 0, 3.6)
			if f == 180:
				snap("away")
				main.hud.close_ring()
				main.ui_press("r_paint")
			if f == 225:
				snap("told")
				quit()
		"mast":                                             # the mast coming up, the ring on foot, then aboard
			if f == 60:
				rv.position.y = main.ground.height_at(rv.position.x, rv.position.z)
				main.captain.position = rv.position + Vector3(-3.6, 0, 3.6)
				if OS.get_environment("HEAD") != "":
					rv.heading = deg_to_rad(float(OS.get_environment("HEAD")))
				rv.set_mast(true)
			if f in [90, 135, 180]:
				snap("up%d" % f)
			if f == 181:
				main.hud.open_ring("rover")
			if f == 225:
				snap("ring")
				main.hud.close_ring()
				rv.get_in(true)
			if f == 270:
				snap("aboard")
				main.hud.open_ring("rover")
			if f == 315:
				snap("ring_in")
				quit()
		"stance":                                           # tall, then low, on the same spot
			if f == 60:
				rv.get_in(true)
				if OS.get_environment("HEAD") != "":
					rv.heading = deg_to_rad(float(OS.get_environment("HEAD")))
				main.rig.size = float(OS.get_environment("ZOOM")) if OS.get_environment("ZOOM") != "" else 22.0
			if f == 135:
				snap("tall")
				main.ui_press("r_low")
			if f == 225:
				snap("low")
				quit()
		"drive", "drivenight":                              # in at once, off over the sand, then the gun and the lamp
			if f == 60:
				for n in rv.crew:
					rv.crew[n]["state"] = "in"
				rv.get_in(true)
				main.rig.size = float(OS.get_environment("ZOOM")) if OS.get_environment("ZOOM") != "" else 26.0
				main._stick_id = 99
			if f > 62:
				main._stick = [Vector2(0, 1), Vector2(-1, 0.2), Vector2(-0.6, -0.8), Vector2(0, 0), Vector2(0, 0)][mini((f - 62) / 130, 4)]
			if f == 300:
				main.hud._start_hstick(77, main.hud.vsize() * Vector2(0.74, 0.8))
				main.hud.hold_hstick(Vector2(0.9, -0.3))
			if f in [345, 390, 398]:
				rv.fire()
			if f == 480:
				rv.next_tool()
				rv.fire()
			if f == 540:
				rv.next_tool()
			if f > 60 and f % 45 == 0 and k < 14:
				print(f, " v %.1f at %s head %.2f aim %.2f tool %s crew %d" % [rv.speed, rv.position, rv.heading, rv.get("aim") if rv.get("aim") != null else 0.0, rv.get("tool"), rv.crew_aboard()])
				snap("%02d" % k)
				k += 1
			if f == (int(OS.get_environment("END")) if OS.get_environment("END") != "" else 660):
				quit()
		"camp":
			if f == 60:
				var i := 1
				for n in rv.crew:
					rv.crew[n]["state"] = "in"
					rv.crew[n]["seat"] = i
					rv.seats[i] = n
					i += 1
				rv.get_in(true)
				main.rig.size = 30.0
			if f == 61 and OS.get_environment("LOW") != "":
				rv.set_low(true)
			if f == 70:
				rv.set_camp(true)
			if f > 60 and f % 15 == 0 and f < 500:
				var st := []
				for n in rv.crew:
					st.append([rv.crew[n]["state"], rv.crew[n].has("exit"), rv.crew[n]["node"].visible])
				print(f, " low %.2f ramp %.2f phase %s " % [rv.low, rv.ramp, main.play.camp.phase], st)
			if f in [120, 180, 210, 240, 270, 330, 450, 700, 1200, 1900]:
				snap("%04d" % f)
			if f == 1900 or f == 500 and OS.get_environment("END") != "":
				print(main.play.camp.phase, main.play.camp.things.keys())
				quit()
		"board", "night":
			if f == 60:
				if OS.get_environment("HEAD") != "":
					rv.heading = deg_to_rad(float(OS.get_environment("HEAD")))
				rv.mount_up()
				main.board_rover(true)
				main.rig.size = float(OS.get_environment("ZOOM")) if OS.get_environment("ZOOM") != "" else 26.0
			if f > 60 and f % 15 == 0 and f <= 900:
				var st := []
				for n in rv.crew:
					st.append(rv.crew[n]["state"])
				print(f, " low %.2f ramp %.2f aboard %s " % [rv.low, rv.ramp, rv.aboard], st, " auto ", main._auto_what if main.auto_busy() else "-")
			if f > 60 and f % 45 == 0 and k < 16:
				snap("%02d" % k)
				k += 1
			if f == 560:
				rv.dismount()
				main.leave_rover()
			if f == 900:
				quit()
	return false
