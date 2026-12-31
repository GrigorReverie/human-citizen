extends SceneTree
## Grigor 12-31: "the squad isn't automatically assigned to me. The squad is whoever I say comes with me, or when I
## call in the away team." + "I need the characters of Ines and Thomas created and integrated as well. I should be
## able to bring them with me if I want to". Nobody out at the start; SQUAD asks who comes; one by name, the away
## team all at once; Ines and Tomas walk out with their second jobs; back to the ship = off the squad; saves keep it.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_squad_pick_test.gd
var main
var hud
var cr
var f := 0
var fails := 0
var mark := {}


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "11", "time_run": "0", "at": "-6,12", "squad": "pick", "welcome": "0"})
	root.add_child(main)


func _process(_d):
	f += 1
	if hud == null and main.get("hud"):
		hud = main.hud
	if cr == null and main.get("play") != null and main.play.get("crew") != null:
		cr = main.play.crew
	match f:
		40:
			ok(cr.members().is_empty(), "a new game: nobody is out with him (%d)" % cr.members().size())
			ok(cr.home.size() == 7 and cr.home.has("Ines") and cr.home.has("Tomas"), "all seven aboard the ship, Ines and Tomas too (%s)" % str(cr.home.keys()))
			ok(cr.home.keys().all(func(n): return (cr.home[n]["node"] as Node3D).visible == (cr.yard.at(n) == "")), "in sight are just those round the ship, not the ones aboard")
			ok(hud.squad.shown() and hud.squad.empty(), "SQUAD still shows, to ask who comes")
			hud.squad.set_cmd(true)
		42:
			ok(not hud.squad.cmd and hud.stack_open and hud.stack_title == "Who comes with you?", "a tap on SQUAD with nobody out asks who comes")
			ok(hud.stack_rows.size() == 8 and String(hud.stack_rows[0]["id"]) == "p:crew_join:team", "the away team first, then all seven by name (%d rows)" % hud.stack_rows.size())
			var ir: Array = hud.stack_rows.filter(func(e): return String(e["label"]) == "Ines")
			ok(not ir.is_empty() and "Navigator" in String(ir[0]["value"]), "Ines's row says pilot and navigator (%s)" % (str(ir[0]["value"]) if not ir.is_empty() else "-"))
			hud.close_stack()
			main.ui_press("p:crew_join:Ines")
		44:
			ok(cr.members().has("Ines") and not cr.home.has("Ines"), "picked by name: Ines joins")
			ok(cr.orders.get("Ines", "") == "follow" and cr.node_of("Ines").visible, "she steps out and follows him")
			ok(not hud.squad.empty(), "the squad has someone now")
			var acts: Array = main.play.roles.items_for("Ines").map(func(it): return String(it[0]))
			ok(acts.has("PLOT THE WAY"), "Ines's own job out here: she plots the way (navigator) %s" % str(acts))
			main.play.press("role_nav")
			main.ui_press("p:crew_all:come")
		46:
			ok(cr.members().size() == 6 and cr.home.keys() == ["Tomas"], "CALL AWAY TEAM brings the five; Tomas stays aboard (%s)" % str(cr.home.keys()))
			main.ui_press("p:crew:follow:Tomas")
		48:
			ok(cr.members().has("Tomas"), "FOLLOW on Tomas's crew row brings him too")
			ok(main.play.roles.rover_mechanic() in ["Rook", ""], "with Rook out, Rook is the rover's mechanic")
			cr.leave("Rook")
		50:
			ok(cr.home.has("Rook") and not main.rover.crew.has("Rook"), "Rook off the squad: back aboard")
			ok(main._rover_extras(false) is Array, "the rover's buttons without Rook don't break")
			mark["mech"] = main.play.roles.rover_mechanic()
			ok(main.play.roles.rover_mechanic() == "Tomas" or main.rover.position.distance_to(main.captain.position) > 80.0, "Rook aboard: Tomas checks the rover (mechanic) [%s]" % mark["mech"])
			# BACK TO THE SHIP: off the squad at once, she walks back by herself (v3_ship_yard_test)
			main.ui_press("p:crew:ship:Kaia")
			ok(cr.home.has("Kaia") and cr.home["Kaia"]["node"].visible, "let go: she's off the squad and on her way back")
		52:
			ok(cr.home.has("Kaia") and not cr.members().has("Kaia"), "aboard, Kaia stays with the ship")
			mark["save"] = cr.save_state()
			ok((mark["save"] as Dictionary).has("_home") and (mark["save"]["_home"] as Array).has("Kaia"), "the save keeps who stayed aboard")
			for n in cr.members().keys():
				cr.leave(n)
			cr._restore(mark["save"])
		54:
			ok(cr.members().size() == 5 and cr.home.has("Kaia") and cr.home.has("Rook"), "loading it: the same people with him (%s)" % str(cr.members().keys()))
			var old: Dictionary = (mark["save"] as Dictionary).duplicate()
			old.erase("_home")
			cr._restore(old)
		56:
			ok(cr.members().is_empty() and cr.home.size() == 7, "an older save: nobody's out until he calls them")
			print("RESULT fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
