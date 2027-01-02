extends SceneTree
## Stills of the wind in the trees, their shade, the grass and what blows past (01-01, Grigor: "I don't see leaves flying around.
## I don't see the trees bending a little bit"). Nobody moves: whatever differs between two stills is the wind.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_wind_shots.gd -- out=/tmp/w only=jungle from=60 n=4 every=10
var SHOTS := {
	"jungle": {"go": "jungle", "zoom": "45", "t": "11"},
	"jungle_near": {"go": "jungle", "zoom": "18", "t": "11"},
	"woods": {"go": "forest", "zoom": "40", "t": "11"},
	"grassland": {"go": "grass", "zoom": "45", "t": "11"},
	"field": {"at": "66,-190", "zoom": "30", "t": "11"},
	"desert": {"at": "150,60", "zoom": "30", "t": "11"},

	"meadow": {"at": "1912,130", "zoom": "45", "t": "11"},
	"forest": {"at": "1990,420", "zoom": "40", "t": "11"},
	"pad": {"at": "10,30", "zoom": "40", "t": "11"},
	"town": {"at": "80,-20", "zoom": "30", "t": "11"},
	"snow": {"go": "snow", "zoom": "35", "t": "11"},
	"ship": {"at": "1944,66", "zoom": "40", "t": "11", "fly": "1", "falt": "123"},
	"storm": {"at": "66,-190", "zoom": "30", "t": "11", "storm": "1", "stormt": "60"},
}
var out := "/tmp/w"
var only := "jungle"
var from := 60
var n := 4
var every := 10
var f := 0
var main
var extra := {}

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		match kv[0]:
			"out": out = kv[1]
			"only": only = kv[1]
			"from": from = int(kv[1])
			"n": n = int(kv[1])
			"every": every = int(kv[1])
			_: extra[kv[0]] = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out)
	seed(5)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	var o: Dictionary = {"save": "0", "new": "1", "welcome": "0", "time_run": "0", "hud": "0", "wx": "0"}
	o.merge(SHOTS[only], true)
	o.merge(extra, true)
	if o.has("storm"):
		o.erase("wx")
	main.set_meta("opts", o)
	root.add_child(main)

func _process(_d) -> bool:
	f += 1
	for ui in main.find_children("*", "CanvasLayer", true, false):
		ui.offset = Vector2(5000, 0)
	var k := f - from
	if k >= 0 and k % every == 0:
		root.get_texture().get_image().save_png("%s/%s_%02d.png" % [out, only, k / every])
		if k / every == n - 1:
			var fc: Vector3 = main.rig.target.global_position
			print("%s him %s view %.0f (rig %.0f) air %s wind %s bits %s" % [only, fc.round(), main.rig.camera.size, main.rig.size, main.in_air(), main.wind_now, main.get("bits").alive() if main.get("bits") != null else "-"])
			return true
	return false
