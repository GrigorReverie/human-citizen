class_name V3Talk
extends RefCounted
## Conversations that go somewhere (Grigor 12-20 16:42Z: "I want to be able to say something back that leads to
## something else"). The interface shows up to four reply chips under the person after they answer (hud convo,
## interface track); people.replies(pr) asks this for them: [[chip text, press id, the captain's line]].
##
## Shape (from the Learning Talk Lab idea in project memory): each turn offers one reply per PURPOSE, the game decides
## what it leads to, the person answers in their own words:
##   Ask     what's new -> a clue in words (never a marker) -> where exactly / who else knows
##   Charm   how are you -> their own story, two steps deep; kind words warm the tie
##   Deal    got work -> the pitch, the pay, haggle (the tie decides), take it; or what they need / sell
##   Provoke a jab -> they bristle; apologise or double down (and they turn their back)
##   Bye     always last
## Ties move a little (once a game day per kind of moment), so talking well matters and talking badly costs.
## Team: Wren (every line), Lili (the four purposes and the haggle as a real outcome), Sam (tie steps, haggle +15 %
## from tie 15, rile -5 / spit -6 / sorry +4), Pip (never more than 4 chips; Bye always there; a cold person offers
## only an apology), Tim (chips are his words, short).

const HAGGLE := 0.15
const HAGGLE_TIE := 15.0

## their own story, two steps (by role; a few named people have their own)
const SELF := {
	"Pad crew": ["Twelve years on this ring. I can tell a ship's mood by how she sets down.", "My brother flew a Brask. Put her down in a sandstorm on the salt pan and walked out. Never flew again."],
	"Mechanic": ["Long days. Everything out here breaks from the inside: sand gets in where you can't see.", "I came out to build. Now I mend. Somebody has to keep the old things running."],
	"Cargo hand": ["Tired. Good tired. Crates don't argue.", "I keep a list of every crate that ever went missing on my watch. It is a short list. I want it to stay short."],
	"Clerk": ["Busy. Everyone wants a stamp and nobody wants to wait for it.", "Before Halden I kept the book on a station. Quieter here. The dust doesn't lie on the forms, at least."],
	"Watch guard": ["Awake. That's the job.", "The Watch pays in water and a cot. I stay because the town sleeps better with somebody standing here."],
	"Trader": ["Profitably, Captain. Mostly.", "The Guild runs one convoy a month when the wash is dry. Miss it and you eat your stock."],
	"Depot hand": ["Counting. Always counting.", "There's a shelf in the back nobody's opened since the first wave. I don't ask."],
	"Bartender": ["Better than most who come through that door.", "I hear everything that's said in here and repeat almost none of it. That's why they talk."],
	"Prospector": ["Sore knees, full sample bag. Good week.", "My grandmother said the first wave left marks in the rock. I've found two. I'll find more."],
	"Settler": ["Quietly. That's the point of out here.", "We had a farm on the wet side once. The creek moved. We didn't."],
	"Drifter": ["Hungry for work, mostly.", "I've crossed three of these valleys on foot. The fourth one nearly kept me."],
	"Surveyor": ["Alive, thanks to you.", "That cave goes deeper than anyone's mapped. I heard water down there. Moving water."],
}
const SELF_BY := {
	"senna": ["Short-handed. Wenna's on the pad, Halvar's on his back again, and the forest camp wants everything yesterday.", "The forest folk pay late but they always pay. I like them. They don't count the crates twice."],
	"juno": ["Covered in grease. Happy, then.", "That wreck past the mesa: I knew her pilot. She'd want the recorder found."],
	"rhea": ["On watch. Ask what you came to ask.", "Kesh and I came out on the same convoy. If she's out there I want her found."],
	"marlo": ["Pour you something? Water's free. The rest isn't.", "I bought this place with a bad hand of cards that turned good. Never played again."],
	"lio": ["The rock talks if you listen. Today it said 'rain'. It's usually wrong.", "There's a seam in Lowhollow that doesn't match anything else in the wash. Old. Older than us."],
}
const KIND := [["Hm. Kind of you.", "Huh. Thanks."], ["Kind of you to ask, Captain.", "Not many ask. Thanks."], ["You're all right, Captain. I mean that.", "Good to have you around."]]
const RILE := ["Say that again, slower.", "You fly in, you fly out. We stay. Mind your mouth.", "Careful, Captain."]
const RILE_FRIEND := ["Ha. Long flight, was it?", "I'll pretend I didn't hear that."]
const SORRY := ["Hm. Fine. Long flights do that.", "Forgotten. Mostly."]
const SPIT := ["Then we're done here.", "Walk on, Captain."]
const NEED := {
	"Mechanic": "Scrap. Good plate off the wreck trail. Kofi in the garage pays by the piece.",
	"Prospector": "Samples. Rock from somewhere I haven't been. Ivo buys them for the survey book.",
	"Settler": "Water that doesn't taste of pipe. The creek's better than the tower.",
	"Cargo hand": "Hands. Always hands. Or a ship. A ship's better.",
	"Pad crew": "Pilots who land in the middle of the ring. You did fine.",
	"Depot hand": "Lamp cells come back empty and nobody owns up. If you find spares, the traders take them.",
	"Bartender": "Stories. Tell me where you've been and I'll tell you where not to go.",
	"Watch guard": "Quiet. If you see lights out east, near the wreck, stay clear and tell me.",
	"Clerk": "Signatures. And for people to read the notices on the board.",
	"Drifter": "A berth. Got room on that ship?",
}
## more words on a clue (still words only)
const MORE := {
	"wreck": "Past the flat-top, keep the morning sun at your right shoulder. Scrap first, then the crows, then the hull.",
	"cave": "Walk the road east to where it gives up. Look for stones stacked on stones. It's a low red ledge, the ground goes down under it.",
	"clearing": "Stay on the water. When the reeds give out and the trees start, you're close. Big enough for your ship, just.",
	"pool": "West, where the creek gives up. Go at dusk if you want to see the herd drink.",
	"scour": "East of the wreck, past the last of its junk. Smoke in the mornings. They see lamps before you see them.",
	"survey3": "The party's plate is on a wall past the scree, they say. Bring cells. Bring air.",
	"mesa": "North rim. You'll see it from anywhere with a bit of height.",
}

var people: V3People


func _init(p: V3People) -> void:
	people = p


func _day() -> int:
	return int(people.play.day)


## a moment's tie change, at most once a game day per person per kind of moment
func _once(pr: Dictionary, kind: String, delta: float) -> void:
	var fx: Dictionary = pr.get("fx", {})
	if int(fx.get(kind, -1)) == _day():
		return
	fx[kind] = _day()
	pr["fx"] = fx
	people.bump(pr, delta)


func _pick(arr: Array) -> String:
	return arr[people._rng.randi() % arr.size()]


func _tier(pr: Dictionary) -> int:
	return clampi(int(float(pr["tie"]) / 12.0), 0, 2) if pr["met"] else 0


func _offer(pr: Dictionary) -> Dictionary:
	var jobs = people.play.get("jobs")
	if jobs == null or not jobs.active.is_empty():
		return {}
	for o in jobs.offers:
		if o["giver"] == pr["id"]:
			return o
	return {}


# ------------------------------------------------------------------ the chips (his next words)
func replies(pr: Dictionary) -> Array:
	var id: String = pr["id"]
	var at: String = pr.get("conv", "open")
	var bye := ["Bye.", "bye:" + id, "See you around."]
	if at == "spit":
		return [["Leave.", "bye:" + id, ""]]
	if float(pr["tie"]) <= -30.0:
		return [["Sorry about before.", "say:sorry:" + id, "Look. I'm sorry about before."], bye]
	var out := []
	match at:
		"news":
			var c: String = pr.get("clue", "")
			if MORE.has(c):
				out.append(["Where exactly?", "say:where:" + id, "Where exactly?"])
				out.append(["Who else knows?", "say:who:" + id, "Who else would know about that?"])
			out.append(["Thanks.", "say:thanks:" + id, "Thanks. That helps."])
		"where", "who", "thanks", "kind", "sorry", "need", "trade", "took", "self2":
			out.append(["What's new?", "say:news:" + id, "Anything else going on?"])
			if at != "self2" and at != "kind":
				out.append(["How are you?", "say:self:" + id, "How are you keeping?"])
			out.append(_deal_chip(pr))
		"self":
			out.append(["Go on.", "say:self2:" + id, "Go on."])
			out.append(["That sounds hard.", "say:kind:" + id, "That sounds hard. Glad you're here."])
			out.append(["Should've stayed home.", "say:rile:" + id, "Maybe you should've stayed where you came from."])
		"rile":
			out.append(["Sorry. Long flight.", "say:sorry:" + id, "Sorry. Long flight."])
			out.append(["You heard me.", "say:spit:" + id, "You heard me."])
		"work":
			var o := _offer(pr)
			if not o.is_empty():
				out.append(["I'll take it.", "say:take:" + id, "I'll take it."])
				if not o.has("haggled"):
					var ask := int(round(float(o["pay"]) * (1.0 + HAGGLE) / 10.0) * 10)
					out.append(["Make it %d." % ask, "say:haggle:" + id, "Make it %d and you've got a ship." % ask])
			out.append(["Not now.", "say:notnow:" + id, "Not right now."])
		"haggle", "notnow":
			var o2 := _offer(pr)
			if not o2.is_empty():
				out.append(["I'll take it.", "say:take:" + id, "Fine. I'll take it."])
			out.append(["What's new?", "say:news:" + id, "Anything else going on?"])
		_:
			out.append(["What's new?", "say:news:" + id, "Anything new round here?"])
			out.append(["How are you?", "say:self:" + id, "How are you keeping?"])
			out.append(_deal_chip(pr))
	var jobs = people.play.get("jobs")
	if jobs != null:
		out = jobs.talk_chips(pr) + out      # what he has to say about the job he holds comes first
	if id == "kofi" and people.play.asks != null and people.play.asks.wants_bolt():
		out.push_front(["A bolt for a little girl?", "say:bolt:" + id, "Rook's girl collects bolts. Could I have one of yours?"])
	out = out.slice(0, 3)
	out.append(bye)
	return out


func _deal_chip(pr: Dictionary) -> Array:
	var id: String = pr["id"]
	if not _offer(pr).is_empty():
		return ["Got work?", "say:work:" + id, "I hear you might have work."]
	if pr["role"] == "Trader":
		return ["What's selling?", "say:trade:" + id, "What are you selling?"]
	return ["Need a hand?", "say:need:" + id, "Need a hand with anything?"]


# ------------------------------------------------------------------ their answers
func press(step: String, pr: Dictionary) -> String:
	pr["conv"] = step
	var role: String = pr["role"]
	var line := ""
	match step:
		"news":
			pr["clue"] = ""
			var before: Array = people.clues_known.duplicate()
			line = people.ask_around(pr)
			for c in people.clues_known:
				if not before.has(c):
					pr["clue"] = c
			return line
		"where":
			line = MORE.get(pr.get("clue", ""), "That's all I know.")
		"who":
			line = _who(pr)
		"thanks":
			_once(pr, "thanks", 1.0)
			line = _pick(["Any time.", "Mind how you go.", "Don't get lost out there."])
		"self":
			line = (SELF_BY.get(pr["id"], SELF.get(role, SELF["Settler"])) as Array)[0]
		"self2":
			_once(pr, "story", 1.0)
			line = (SELF_BY.get(pr["id"], SELF.get(role, SELF["Settler"])) as Array)[1]
		"kind":
			_once(pr, "kind", 2.0)
			line = _pick(KIND[_tier(pr)])
		"rile":
			var friend := float(pr["tie"]) >= 25.0
			people.bump(pr, -5.0)
			line = _pick(RILE_FRIEND if friend else RILE)
		"sorry":
			people.bump(pr, 4.0)
			line = _pick(SORRY)
		"spit":
			people.bump(pr, -6.0)
			line = _pick(SPIT)
			var f: Dictionary = pr.get("folk", {})
			if not f.is_empty():
				var d: Vector3 = people.pos_of(pr) - people.main.captain.global_position
				f["face"] = Vector2(d.x, d.z).normalized()       # back turned
				f["look_t"] = 6.0
		"need":
			line = NEED.get(role, "Nothing you can carry, Captain.")
		"trade":
			line = "Water, meals, cells, filters, seals. And I buy what the flats give you. Hold me and we'll deal."
		"work":
			var o := _offer(pr)
			if o.is_empty():
				line = "Nothing right now."
			else:
				line = "%s %d credits." % [V3Jobs.PITCH.get(pr["id"], o.get("text", "I've work for a ship.")), int(o["pay"])]
		"haggle":
			var o2 := _offer(pr)
			if o2.is_empty():
				line = "Nothing to haggle over."
			else:
				o2["haggled"] = true
				if float(pr["tie"]) >= HAGGLE_TIE:
					o2["pay"] = int(round(float(o2["pay"]) * (1.0 + HAGGLE) / 10.0) * 10)
					line = "Fine. %d. Don't make me regret it." % int(o2["pay"])
				else:
					people.bump(pr, -2.0)
					line = "The price is the price, Captain. You don't know me well enough for that."
		"bolt":
			line = people.play.asks.kofi_bolt()
		"notnow":
			line = _pick(["Your loss. It'll keep a day.", "Suit yourself."])
		"take":
			var jobs = people.play.get("jobs")
			var t: String = jobs.accept_from(pr["id"]) if jobs != null else ""
			pr["conv"] = "took"
			line = "Good. It's on the board under your name." if t != "" else "Finish what you're holding first."
	if line != "":
		people.say(pr, line)
	return line


## someone else who knows about the clue he just heard
func _who(pr: Dictionary) -> String:
	var cid: String = pr.get("clue", "")
	for c in V3People.CLUES:
		if c["id"] != cid:
			continue
		for other in people.people:
			if other["id"] != pr["id"] and other.get("place", "") == pr.get("place", "") and (c["who"] as Array).has(other["role"]) and not (other["id"] as String).is_empty():
				return "Ask %s. The %s. They know it better than me." % [other["name"], String(other["role"]).to_lower()]
	return "Nobody who'd tell you straight."
