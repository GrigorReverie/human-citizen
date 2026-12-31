extends SceneTree
## Stills of the planet's plain ground (12-31). One start each, so run several at once.
## xvfb-run -a -s "-screen 0 393x852x24" godot --path . --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 -s res://tests/globe_shots.gd -- go=snow falt=300 out=/tmp/a.png [fast=1] [open=map] [wait=90]
var main
var f := 0
var o := {"save": "0", "time_run": "0", "t": "10", "fly": "1", "wx": "0", "welcome": "0"}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			o[kv[0]] = kv[1]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)
func _process(_d) -> bool:
	f += 1
	# (drawing is off while she settles: a still then takes a third of the time; it needs --fixed-fps)
	RenderingServer.render_loop_enabled = o.has("draw") or f < 4 or f > int(o.get("wait", "90")) - 14
	if f == 30 and main.core != null and o.has("cruise"):
		main.core.mode = "flight"
		main.core.thr = 1.0
		main.core.vel = main.core.nose() * 200.0
	if f == 31 and o.has("cruise") and o.has("falt"):
		main.core.y += float(o["falt"]) - main.flight.alt
	if o.has("halt") and f >= int(o["halt"]):
		if f == int(o["halt"]):
			set_meta("p", main.core.pos)
		main.core.pos = get_meta("p")
		main.core.vel = Vector2(0.01, 0)
	if o.has("hf"):
		main.hf.set_mode(o["hf"])
	if f == 12 and o.has("jump"):          # the way the testing menu goes there: a dry glade, ship and all beside him
		var j := String(o["jump"])
		var pl: Planet = main.ground.planet
		var ll: Vector2 = pl.heart(j) if not j.contains(",") else Vector2(float(j.get_slice(",", 0)), float(j.get_slice(",", 1)))
		if PlanetRecipe.WORLDS[pl.id].get("looks", {}).has(j):
			ll = PlanetRecipe.WORLDS[pl.id]["looks"][j]
		print("JUMP ", main.jump_to(ll))
	if f == 40 and o.has("open"):
		main.hud.device.open(o["open"])
		if o.has("fog"):                                   # fog=0: the map as if he had seen it all
			main.hud.device._mat.set_shader_parameter("fog", float(o["fog"]))
	if f == 50 and o.has("globe"):
		main.hud.device._to_globe()
		main.hud.device.globe.zoom = float(o["globe"])
		if o.has("look"):
			main.hud.device.globe.follow = false
			main.hud.device.globe.at = Vector2(float(o["look"].get_slice(",", 0)), float(o["look"].get_slice(",", 1)))
	if f == 50 and o.has("span"):
		main.hud.device.span = float(o["span"])
	if f == 70 and o.has("tap"):
		main.hud.device._map_tap(main.hud.device._map_rect().get_center() + Vector2(float(o["tap"].get_slice(",", 0)), float(o["tap"].get_slice(",", 1))))
	if f == int(o.get("wait", "90")):
		root.get_texture().get_image().save_png(o.get("out", "/tmp/planet.png"))
		if o.has("say") and main.grass != null:
			var gg: LongGrass = main.grass
			print("SAY grass visible ", gg.visible, " show ", gg._show, " n ", gg.multimesh.visible_instance_count, " grid ", gg.mat.get_shader_parameter("grid"), " here ", gg.tall_at(Vector2(main.rig.target.global_position.x, main.rig.target.global_position.z)), " chunks ", main.pieces.chunks.size())
		print("SHOT ", o.get("out"), " ", main.place_name(), " at ", main.rig.target.global_position, " alt ", main.flight.alt, " origin ", main.ground.planet.origin if main.ground.planet else "-", " MB ", Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
		quit()
	return false
