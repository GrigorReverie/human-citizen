class_name V3Factions
extends RefCounted
## Who runs what, what they think of each other, and what they think of him. The table is the one the first game had
## (project files, factions/factions.json); the towns come from their own recipes ("fac"), so a new town belongs
## to somebody the moment it is made, and a new planet needs one table here and nothing else.
##   did(place, what, how, words)   something he did for or to a town: the town knows at once, its faction too, and a
##                                  day later their friends think better of him and their enemies worse
##   act(faction, v)                the same without a town (the Scour driven off)
##   standing(place), rep(faction)  -100..100
##   gossip(place)                  what has come up the road about him since, once a deed and town ("" = nothing)
##   pay(place), offers(place, n)   what it is worth on the job board
##   rows()                         for the wrist device
## Talk scripts can ask: [rep>20] = the town they stand in, [rep:pilots>20] = a faction (V3Tales).

const TABLES := {
	"tessaly": {
		"security": {"name": "The Union Watch", "text": "Keeps the peace in Halden Flats, and would like to keep it further out."},
		"traders": {"name": "Corrie Traders' Guild", "text": "Buys here, sells there, and hears everything in between."},
		"miners": {"name": "Halden Mining Co.", "text": "Stone, salt and timber. Pays on time and counts twice."},
		"pilots": {"name": "Free Pilots' Lodge", "text": "Keeps the relays talking and leaves a light on for anyone who flies."},
		"outlaws": {"name": "The Scour", "text": "Scavenger crews who strip wrecks and shoot at lights."},
		"smugglers": {"name": "The Quiet Hand", "text": "Nobody has met them. Everybody has bought something from them."},
	},
}
## what they think of each other, both ways (60 allied, 25 friends, -25 cold, -60 at war)
const REL := {"security|traders": 70, "security|pilots": 55, "traders|pilots": 45, "traders|miners": 40, "security|miners": 10, "pilots|miners": 15,
	"security|outlaws": -80, "security|smugglers": -45, "traders|outlaws": -60, "traders|smugglers": -10, "miners|outlaws": -50, "miners|smugglers": 10,
	"pilots|outlaws": -40, "pilots|smugglers": 5, "outlaws|smugglers": 50}
const START := {"outlaws": -60.0}
const HOME := {"halden": "security"}           # places drawn by hand that belong to somebody
const WORTH := {"good": 10.0, "word": 6.0, "half": 3.0, "gave": -8.0, "bad": -12.0}
const RIPPLE := 0.5                            # how much of it reaches their friends
const ANGER := 0.4                             # and of that, their enemies: honest work annoys them, no more
const FRESH := 5                               # days a story is worth telling

## what he did, as others tell it: "you ..." (p = the town, w = where it was, who, thing)
const TOLD := {
	"find": {"good": "brought {who} home to {p}", "word": "found {who} for {p}", "bad": "stopped looking for {who}, over at {p}"},
	"haul": {"good": "got the crates through for {p}", "half": "got half the crates through for {p}", "bad": "left {p} waiting for its crates"},
	"escort": {"good": "took {who} out to {w} and back in one piece", "word": "gave {who} a ride out to {w}", "bad": "left {who} without a ride at {p}"},
	"salvage": {"good": "dug {thing} out of {w}", "bad": "came back to {p} without {thing}"},
	"look": {"good": "worked out what happened at {w}", "half": "had a guess at what happened at {w}", "bad": "never went back to tell {p} about {w}"},
	"clear": {"good": "ran the Scour off {w}", "bad": "left {w} to the Scour"},
	"survey": {"good": "scanned {w} for {p}", "half": "scanned {w} for {p}, a bit late", "bad": "forgot about {p}'s scan"},
	"road": {"word": "got {who} rolling again, out on the road from {p}"},
	"ride": {"bad": "drove off from {p} in {who}'s {thing}", "gave": "had your arm in the door of {who}'s {thing}, at {p}", "half": "brought {who}'s {thing} back to {p}"},
	"kept": {"bad": "kept something at {w} that belonged to somebody"},
	"job": {"good": "did a job for {p}", "half": "did half a job for {p}", "bad": "dropped a job for {p}"},
	"scour": {"good": "ran the Scour off the wreck by Halden"},
}
const GLAD := ["The driver says you {d}. That's the third time I've heard it, and it gets better.",
	"So you're the one who {d}. I thought you'd be taller.",
	"Is it true you {d}? No, don't tell me. I've already said it is.",
	"Word came with the mail: you {d}. We read that bit out twice.",
	"You {d}, they say. My cousin's over there. She doesn't say nice things for fun.",
	"Somebody chalked it on the truck's tailgate: you {d}. With a drawing. The nose is wrong.",
	"I hear you {d}. Good. It's a long road, and that sort of thing makes it shorter.",
	"You {d}! I had it from the driver, and the driver had it from the cook."]
const SOUR := ["The driver says you {d}. It wasn't said kindly.",
	"I heard you {d}. Things like that get here before you do.",
	"So you {d}. Well. You'll have had your reasons. Have you got any with you?",
	"It came with the mail that you {d}. Nobody read that bit out. We just passed it round.",
	"They say you {d}. I said there'd be more to it. Is there more to it?"]

var play: Node
var liked := {}                       # faction -> -100..100
var town := {}                        # place -> -100..100, what the people there have seen for themselves
var due: Array = []                   # [day, faction, v]: what is still on its way to their friends and enemies
var deeds: Array = []                 # {place, day, v, d: the words, told: [places]}
var said := 0


func _init(p: Node) -> void:
	play = p


static func table() -> Dictionary:
	return TABLES["tessaly"]


static func rel(a: String, b: String) -> float:
	return 100.0 if a == b else float(REL.get(a + "|" + b, REL.get(b + "|" + a, 0)))


## who a place belongs to, "" = nobody
static func owner(place: String) -> String:
	if HOME.has(place):
		return HOME[place]
	return String((WideLand.BUILD.get(place, {}) as Dictionary).get("gen", {}).get("fac", ""))


static func places_of(faction: String) -> Array:
	return (HOME.keys() + WideLand.BUILD.keys()).filter(func(p): return owner(p) == faction)


# ------------------------------------------------------------------ what they think of him
func rep(faction: String) -> float:
	_news()
	return float(liked.get(faction, START.get(faction, 0.0)))


func standing(place: String) -> float:
	var own: float = play.jobs.standing if place == "halden" and play.jobs != null else float(town.get(place, 0.0))
	var f := owner(place)
	return clampf(own + (rep(f) * 0.6 if f != "" else 0.0), -100.0, 100.0)


func pay(place: String) -> float:
	return 1.0 + 0.2 * clampf(standing(place) / 60.0, -1.0, 1.0)


## a town that has had enough of him still has a job or two nobody else wants
func offers(place: String, n: int) -> int:
	return mini(n, 1) if standing(place) <= -25.0 else n


## how somebody who has never met him takes him, from what they have heard
func first_tie(place: String) -> float:
	return clampf(standing(place) * 0.2, -12.0, 15.0)


# ------------------------------------------------------------------ what he did
func act(faction: String, v: float) -> void:
	_news()
	_add(faction, v)
	for o in table():
		var r := rel(faction, o) / 100.0
		if o == faction or absf(r) < 0.05:
			continue
		var w := r * v * RIPPLE * (ANGER if r < 0.0 and v > 0.0 else 1.0)
		due.append([int(play.day) + 1, o, w])


func did(place: String, what: String, how := "good", words := {}) -> void:
	var v: float = WORTH.get(how, 0.0)
	if place != "halden":                          # (Halden counts for itself: V3Jobs.standing)
		town[place] = clampf(float(town.get(place, 0.0)) + v, -100.0, 100.0)
	var f := owner(place)
	if f != "":
		act(f, v * 0.6)
	var t: Dictionary = TOLD.get(what, TOLD["job"])
	var key: String = how if t.has(how) else "bad" if v < 0.0 else "good"
	if not t.has(key):
		return
	var w := words.duplicate()
	w["p"] = JobBook.in_words(name_of(place))
	w["w"] = w.get("where", w["p"])
	tell(place, v, String(t[key]).format(w))


## a story about him sets out from a place
func tell(place: String, v: float, d: String) -> void:
	if "{" in d:                                   # (a word is missing: rather no story than a broken one)
		return
	deeds.append({"place": place, "day": int(play.day), "v": v, "d": d, "told": []})
	if deeds.size() > 10:
		deeds.pop_front()


func name_of(place: String) -> String:
	return String((play.world.PLACES.get(place, {}) as Dictionary).get("name", place.capitalize())) if play.get("world") != null else place


func _add(f: String, v: float) -> void:
	liked[f] = clampf(float(liked.get(f, START.get(f, 0.0))) + v, -100.0, 100.0)


## what has arrived by today
func _news() -> void:
	if due.is_empty():
		return
	var today := int(play.day)
	for e in due:
		if int(e[0]) <= today:
			_add(e[1], float(e[2]))
	due = due.filter(func(e): return int(e[0]) > today)


## the nearest town with an owner, but not this one
func near_town(at: Vector2, but := "") -> String:
	var best := ""
	var bd := INF
	for f in table():
		for p in places_of(f):
			if p == but or not play.world.PLACES.has(p):
				continue
			var d: float = at.distance_to(play.world.PLACES[p]["at"])
			if d < bd:
				bd = d
				best = p
	return best


# ------------------------------------------------------------------ what people say
## the best story about him that has come here and that nobody here has told him yet
func gossip(place: String) -> String:
	if owner(place) == "":
		return ""
	var today := int(play.day)
	var best := {}
	for e in deeds:
		var age := today - int(e["day"])
		if e["place"] == place or age < 1 or age > FRESH or (e["told"] as Array).has(place):
			continue
		if best.is_empty() or absf(float(e["v"])) >= absf(float(best["v"])):
			best = e
	if best.is_empty():
		return ""
	(best["told"] as Array).append(place)
	var set: Array = GLAD if float(best["v"]) > 0.0 else SOUR
	said += 1
	return String(set[(said * 3 + place.length()) % set.size()]).format({"d": best["d"]})


static func view(v: float) -> String:
	return "friendly" if v >= 20.0 else "hostile" if v <= -50.0 else "wary" if v <= -15.0 else "neutral"


## for the device: those he has had to do with
func rows() -> Array:
	var out := []
	for f in table():
		var here := places_of(f).filter(func(p): return p == "halden" or play.world.known.has(p) and town.has(p))
		if here.is_empty() and f != "outlaws" and absf(rep(f)) < 8.0:
			continue
		var v := maxf(rep(f), standing("halden")) if f == "security" else rep(f)
		if f != "security" and not here.is_empty():
			v = clampf(v + here.map(func(p): return float(town.get(p, 0.0))).max() * 0.5, -100.0, 100.0)
		var t: String = table()[f]["text"]
		if not here.is_empty() and f != "security":
			t += " Runs %s." % " and ".join(here.map(func(p): return JobBook.in_words(name_of(p))))
		if v >= 20.0 and f != "outlaws":
			t += " Pays you a little more than most."
		elif v <= -15.0 and f != "outlaws":
			t += " Has less work for you than for others."
		out.append({"id": {"security": "halden", "outlaws": "scour"}.get(f, f), "name": table()[f]["name"], "standing": v, "view": view(v), "text": t})
	return out


# ------------------------------------------------------------------ the save
func save_state() -> Dictionary:
	return {"liked": liked, "town": town, "due": due, "deeds": deeds, "said": said}


func load_state(d) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	liked = Dictionary(d.get("liked", {}))
	town = Dictionary(d.get("town", {}))
	due = Array(d.get("due", []))
	deeds = Array(d.get("deeds", []))
	said = int(d.get("said", 0))
