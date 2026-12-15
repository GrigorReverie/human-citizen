class_name Thoughts
extends RefCounted
## What the captain thinks and says (Wren, UI round 2, 2026-12-14).
##  - think(): tap the captain = one inner thought for the moment. Urgent body needs first, then the situation
##    (weather, water, the ship, the squad, where he is), then idle "what next" thoughts. The last few are not
##    repeated while there is anything else to think.
##  - look(p): LOOK on a person = what the captain knows of them, as a thought.
##  - line(id, p): the captain's own line before a person answers (talk, report, greet, rumour, help, orders ...).
## Plain, short, dry; the captain is capable and a little wry, never a narrator. No pronouns for other people
## (names only).

var main: Node3D
var _recent: Array[String] = []
var _turn := {}                  # action id -> how many times it was said (rotates the variants)


func _init(m: Node3D) -> void:
	main = m


func think() -> String:
	var tiers := [_urgent(), _situation(), _idle()]
	for t in tiers:
		if t.is_empty():
			continue
		for l in t:
			if not _recent.has(l):
				return _keep(l)
		if tiers.find(t) == 0:
			return _keep(t[0])        # an urgent need repeats rather than hide behind small talk
	var all: Array = tiers[2]
	return _keep(all[0] if not all.is_empty() else "Nothing to do but get on with it.")


func _keep(l: String) -> String:
	_recent.erase(l)
	_recent.append(l)
	while _recent.size() > 5:
		_recent.pop_front()
	return l


func _urgent() -> Array:
	var out := []
	var v = main.get("vitals")
	if v == null:
		return out
	if v.health < 0.5:
		out.append("That hurt more than I'm letting on. Sefu can patch me up aboard.")
	for w in v.wounds:
		if String(w[1]) == "bleeding":
			out.append("I'm bleeding. Wrap it before it gets worse.")
			break
	if v.water < 0.3:
		out.append("Mouth's full of dust. One swig from the canteen." if v.canteen > 0 else "Canteen's dry. The galley tap aboard the Brask.")
	if v.rest < 0.25:
		out.append("I could sleep standing up. Need to sit a minute.")
	if v.o2 < 0.5:
		out.append("No air out here. Back inside, now.")
	return out


func _situation() -> Array:
	var out := []
	var cap = main.captain
	var v = main.get("vitals")
	var wx = main.get("weather")
	if cap.get("swimming"):
		out.append("Keep the head up. Slow kicks.")
	elif cap.get("water_depth") != null and cap.water_depth > 0.3:
		out.append("Water's over the boots. They'll squelch for an hour.")
	if v and v.lanes.has("legs"):
		var lg: Vector3 = v.lanes["legs"]
		if lg.y > 0.45:
			out.append("Mud to the knees. That'll crack when it dries.")
		elif lg.x > 0.5 and v.air_temp < 18.0:
			out.append("Soaked and getting cold. Should dry off.")
	if wx and cap.mode == "world":
		match String(wx.kind):
			"sandstorm":
				out.append("Can't see ten metres in this. Stay close to the ship.")
			"storm":
				out.append("Lightning on open ground. Not the place to stand around.")
			"rain":
				out.append("Rain on Halden. The pump crews will be happy for once.")
			"fog":
				out.append("Fog's thick. Anyone could walk right up on me.")
			"gale":
				out.append("Wind's strong enough to lean on.")
			"devils":
				out.append("Dust devils out on the flats. Pretty, until one comes your way.")
	if v and cap.mode == "world" and v.air_temp > 32.0:
		out.append("Sun's brutal. Shade, or water.")
	if int(main.get("sun_preset") if main.get("sun_preset") != null else 2) >= 4:
		out.append("Pad lights on. Quiet out here at night.")
	var ship = main.get("ship")
	var mg = main.get("mobiglas")
	if ship and mg and mg.ship_hull() < 0.7:
		out.append("She took a beating. Tomas will want parts we don't have.")
	var intel = main.get("intel")
	if intel:
		for p in main.people.squad:
			var wp: Vector3 = p.world_pos()
			if p.mode == "world" and not intel.in_sight(Vector2(wp.x, wp.z), p.id):
				out.append("Haven't seen %s in a while. Should call in." % p.first)
				break
	if cap.mode == "ship":
		var room: String = main.interior.room_at(cap.lp)
		match room:
			"galley":
				out.append("Smells like Sefu's been at the stove again.")
			"deck":
				out.append("Ines keeps the flight deck tidier than I ever did.")
			"hold":
				out.append("Empty hold. Empty hold doesn't pay.")
			"med":
				out.append("Everything in its place. Sefu's doing.")
	var place = main.get("place")
	if cap.mode == "world" and place and place.get("pond"):
		var c: Vector2 = place.pond.c
		if Vector2(cap.global_position.x, cap.global_position.z).distance_to(c) < 22.0:
			out.append("That pond's deeper than it looks.")
	if cap.mode == "world" and Vector2(cap.global_position.x, cap.global_position.z).length() > 120.0:
		out.append("Long way back to the ship if the weather turns.")
	return out


func _idle() -> Array:
	var out := []
	var sq: Array = main.people.squad
	if sq.size() >= 2:
		out.append("%s and %s with me. Good." % [sq[0].first, sq[1].first])
	elif sq.size() == 1:
		out.append("%s's with me. That's something." % sq[0].first)
	out.append_array([
		"Halden Flats. Dust, pumps and not much else.",
		"Credits won't last forever. Need work.",
		"Somebody here will have a job going. Just have to ask.",
		"The Brask won't fly herself. Well, Ines will.",
		"Quiet day. I'll take it.",
	])
	return out


## LOOK on a person: what the captain knows of them
func look(p: Person) -> String:
	var role := String(p.role).to_lower()
	if p.kind == "crew":
		var trust := "Solid." if p.tie >= 10.0 else ("Still sizing me up." if p.tie > -10.0 else "Not happy with me.")
		return "%s, my %s. %s Right now %s." % [p.first, role, trust, p.act]
	if not p.met:
		return "Don't know this one. A %s, by the look of it." % role
	var feel := String(People.mood(p.tie, p.met))
	var lines := {"Hostile": "Would rather I wasn't here.", "Cold": "Cool with me.", "Knows your face": "Knows my face, not much more.",
			"Friendly": "Friendly enough.", "Likes you": "Glad to see me, I think."}
	var mem := ""
	if not p.memory.is_empty():
		mem = " Remembers: " + String(p.memory[-1]).trim_suffix(".") + "."
	return "%s, the %s. %s%s" % [p.first, role, lines.get(feel, feel + "."), mem]


## the captain's own line before a person answers
func line(id: String, p: Person) -> String:
	var n := p.first
	var opts: Array = []
	match id:
		"talk":
			opts = ["How's it going, %s?" % n, "Anything on your mind?", "What's the word, %s?" % n]
		"report":
			opts = ["Report, %s." % n, "Status?", "What have you got for me?"]
		"follow":
			opts = ["%s, with me." % n, "You're with me, %s." % n]
		"hold":
			opts = ["Hold here.", "Stay put, %s." % n]
		"come":
			opts = ["%s, come to me." % n, "I need you over here, %s." % n]
		"post":
			opts = ["Back to your post.", "That's all, %s. Back to it." % n]
		"greet":
			if not p.met:
				opts = ["Hello there. I've got the Brask on pad one."]
			elif int(main.get("sun_preset") if main.get("sun_preset") != null else 2) == 0:
				opts = ["Morning, %s." % n]
			else:
				opts = ["Hey, %s." % n, "%s." % n]
		"small":
			opts = ["Busy day?", "How's the work going?", "Keeping well, %s?" % n]
		"rumour":
			opts = ["Heard anything lately?", "What's the talk around the pad?", "Any news?"]
		"help":
			opts = ["Need a hand with that?", "Let me give you a hand."]
		"rude":
			opts = ["Out of my way.", "Don't waste my time."]
		_:
			return ""
	var k: int = _turn.get(id, 0)
	_turn[id] = k + 1
	return opts[k % opts.size()]
