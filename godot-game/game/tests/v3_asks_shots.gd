extends SceneTree
## Stills of asking the squad. xvfb-run -a godot --rendering-driver opengl3 --resolution 786x1704 --fixed-fps 60 --path .
##   -s res://tests/v3_asks_shots.gd -- out=/tmp/as only=town,rook
const AT := {"lead": "112,-14", "find": "520,-120"}
const WAIT := {"sit": 700, "lead": 420}
var out := "/tmp/as"
var names: Array = ["town", "rook", "hear", "sit", "lead", "find", "shout", "said", "busy"]
var i := 0
var f := 0
var main
var A

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		if a.begins_with("only="):
			names = Array(a.substr(5).split(","))
	DirAccess.make_dir_recursive_absolute(out)
	_next()

func _next() -> void:
	if main != null:
		main.queue_free()
	if i >= names.size():
		quit()
		return
	seed(7)
	RenderingServer.render_loop_enabled = false
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "10", "ideas": "0", "hud": "1", "welcome": "0", "at": AT.get(names[i], "92,-22")})
	root.add_child(main)
	f = 0

func _process(_d) -> bool:
	f += 1
	var k: String = names[i]
	if f == 30:
		A = main.play.asks
		A.fav = "no"
		main.rover.position = main.captain.position + Vector3(16, 0, 12)
		main.rover.dismount()
		main.play.press("crew_all:follow")
		var j := 0
		for c in V3AsksWords.ORDER:
			if main.play.crew.orders.get(c, "") != "follow":
				main.play.crew.order(c, "follow")
			for q in 60:
				var p: Vector3 = main.captain.position + Vector3(2.4 + 0.1 * q, 0, 0).rotated(Vector3.UP, 1.25 * j + q * 0.7)
				if main.walker().open(p):
					main.play.crew.node_of(c).global_position = p
					break
			j += 1
	if f == 240:
		match k:
			"town": main.play.press("asks::town")
			"rook": main.play.press("asks:Rook:fix")
			"find": main.play.press("asks::find")
			"said":
				main.play.press("asks:Mira:talk")
				A.choose("chat")
			"hear":
				A.ask["Odile"] = {"say": V3AsksWords.ERRANDS["garage"]["Rook"].get("say", ""), "ask": V3AsksWords.LEAD["Rook"]["ask"], "at": 0.0}
				A.ask["Odile"]["say"] = V3AsksWords.LEAD["Rook"]["at"]
			"sit": A.sit(A.all_free())
			"lead": A.lead("Kaia")
			"shout": main.hud.squad.open_shouts() if main.hud.squad.has_method("open_shouts") else print("no open_shouts")
			"busy":
				A.send_town("Kaia", "depot")
				main.play.press("asks:Kaia")
	var w: int = 240 + WAIT.get(k, 60)
	if f == w - 6:
		RenderingServer.render_loop_enabled = true
	if f == w:
		root.get_texture().get_image().save_png(out + "/" + k + ".png")
		print("shot ", k)
		i += 1
		_next()
	return false
