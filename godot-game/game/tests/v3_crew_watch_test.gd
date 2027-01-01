extends SceneTree
## Grigor 12-31: "I want to be able to give more orders to basically all the crews through the watch when I tap on them
## there as well. Orders related to what they are doing, or how we start conversations, for example, like the Fallout
## style conversations." godot --headless --fixed-fps 30 --path . -s res://tests/v3_crew_watch_test.gd
var main
var hud
var f := 0
var fails := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "11", "time_run": "0", "at": "-12,38", "ship": "brask", "squad": "pick", "welcome": "0"})
	root.add_child(main)

var who := ""
func chips_of(n: String) -> Array:
	who = n
	return []

func ids() -> Array:
	return hud.device.crew_chips(who, main.play).map(func(r): return String(r[1]))

func _process(_d):
	f += 1
	if main.get("hud") == null or main.get("play") == null:
		return false
	hud = main.hud
	var cr = main.play.crew
	match f:
		40:
			cr.join("Kaia")
			hud.device.open("crew")
			chips_of("Ines")
		46:
			var r := ids()
			ok(r.has("u:crew_radio:Ines"), "Ines at the ship: TALK on her row (%s)" % str(r.filter(func(x): return x.begins_with("u:") or x.begins_with("p:"))))
			ok(r.has("p:role_nav"), "... and PLOT THE WAY")
			ok(r.has("p:crew_join:Ines"), "... and COME WITH ME")
			chips_of("Rook")
		52:
			var r := ids()
			ok(r.has("u:crew_radio:Rook") and r.has("u:rook_park_in"), "Rook: TALK and ROVER ABOARD")
			chips_of("Kaia")
		58:
			var r := ids()
			ok(r.has("u:crew_radio:Kaia") and r.has("p:crew:hold:Kaia"), "Kaia with him: TALK beside her orders")
			hud.device._crew_tap("x")
			main.ui_press("crew_radio:Tomas")
		70:
			ok(not hud.device.is_open(), "TALK closes the watch")
			ok(hud.talking(), "Tomas answers in the conversation window, from the ship")
			ok(hud.talking() and hud.talk.who.get("node") == null, "on the radio: the view stays on him")
			ok(hud.talking() and String(hud.talk.who.get("role", "")).contains("radio"), "... and it says so (%s)" % str(hud.talk.who.get("role", "")))
			ok(hud.talking() and hud.talk.row_rects().size() >= 2, "with replies to pick (%d)" % (hud.talk.row_rects().size() if hud.talking() else 0))
			main.captain.global_position += Vector3(30, 0, 0)
		110:
			ok(hud.talking(), "walking on doesn't end a radio talk")
			hud.close_convo()
			main.ui_press("crew_radio:Ines")
		120:
			ok(hud.talking() and String(hud.talk.who.get("name", "")) == "Ines", "Ines talks too")
			hud.close_convo()
			main.ui_press("crew_radio:Kaia")
		130:
			ok(hud.talking() and String(hud.talk.who.get("name", "")) == "Kaia", "and anyone with him (Kaia)")
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
