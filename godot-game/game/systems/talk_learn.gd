class_name TalkLearn
extends RefCounted
## Talk that learns (ported from the Learning Talk Lab, offline half): tap-choice talk plus free typing. A typed line
## is matched to a topic by keywords and by what has been taught before. A line it does not understand is kept; the
## next tap-choice he makes teaches it ("when I say that, I mean this"). So the more he talks, the fewer lines are
## unknown: unknown_rate() falls over time, which is the lab's "needs the AI less". Nothing leaves the device.

const TOPICS := {
	"work": ["work", "job", "jobs", "gig", "hire", "hiring", "pay", "contract", "haul"],
	"rumour": ["news", "rumour", "rumor", "heard", "gossip", "story", "stories", "word"],
	"clue": ["cave", "valley", "river", "pond", "camp", "wreck", "where", "place", "found", "hidden"],
	"ship": ["ship", "repair", "fix", "parts", "engine", "fuel", "gear"],
	"buy": ["buy", "sell", "trade", "supplies", "price", "credits"],
	"small": ["hello", "hi", "weather", "how", "day", "dust", "wind"],
}

var taught := {}                  # normalised line -> topic
var pending := ""                 # the last line it did not understand
var asked := 0
var unknown := 0
var topic_use := {}               # topic -> times used


static func norm(t: String) -> String:
	return t.strip_edges().to_lower().replace("?", "").replace(".", "").replace("!", "").replace(",", "")


func classify(text: String) -> String:
	var n := norm(text)
	if taught.has(n):
		return taught[n]
	var best := ""
	var bs := 0
	for topic in TOPICS:
		var s := 0
		for w in n.split(" ", false):
			if (TOPICS[topic] as Array).has(w):
				s += 1
		if s > bs:
			bs = s
			best = topic
	return best


## typed line: returns {topic, learned_from_before}
func ask(text: String) -> Dictionary:
	asked += 1
	var t := classify(text)
	if t == "":
		unknown += 1
		pending = norm(text)
		return {"topic": "", "known": false}
	topic_use[t] = int(topic_use.get(t, 0)) + 1
	return {"topic": t, "known": true}


## he taps a choice after a line it did not understand: remember what it meant
func choose(topic: String) -> bool:
	topic_use[topic] = int(topic_use.get(topic, 0)) + 1
	if pending != "":
		taught[pending] = topic
		pending = ""
		return true
	return false


func unknown_rate() -> float:
	return float(unknown) / float(maxi(1, asked))


## the three choices to offer, most used first, always with a way out
func choices(p: Person, jobs: Jobs) -> Array:
	var out := []
	if jobs and (Jobs.PITCH.has(p.role) or jobs.pending_from(p)):
		out.append(["work", "Any work?"])
	out.append(["rumour", "Heard anything?"])
	out.append(["clue", "Seen anything out there?"])
	out.append(["small", "Small talk"])
	out.sort_custom(func(a, b): return int(topic_use.get(a[0], 0)) > int(topic_use.get(b[0], 0)))
	return out.slice(0, 3)
