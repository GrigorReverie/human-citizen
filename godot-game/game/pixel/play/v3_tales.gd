class_name V3Tales
extends RefCounted
## Everyone's own conversations, read from short scripts: V3FolkTown, V3FolkMore (Halden), V3FolkCrew (the squad, Kesh).
## V3Story plays them in the conversation window and keeps what happened (story.f); this reads and picks.
##
## A block starts with "# name". "# nadia" is the person themself (what they open with), "# nadia_news" is what they
## have heard, every other "# nadia_..." is a step of a talk. In a block, one thing per line:
##   > [if] words !! effects     what they say; the first line whose [if] holds. !! happens when it is said
##   ~ words                     more things to say, one after the other, when no > line holds
##   = cold words | words        only on the person: after he has wronged them | when he says sorry
##   ^ words                     only on the person: when he comes back to ask something else
##   ! [if] effects              what this step does, the first time he gets here
##   - [if] his words -> step    a reply                 * the same, gone once he has said it
##   ? [if] skill n | short | nearly | enough -> a b c   a reply swayed by a trait or skill (V3Story has the rule)
##   < words                     what THEY say that brings the reply above up. A reply that nothing on their page leads to
##                               needs one: the line and its reply come together or not at all (Grigor 12-30: "what is
##                               said should provide context for responses"). A reply without one must make sense alone
##   @ what he is after          the aim of that skill row ("Fix his back"): shown under it with how it will go (V3Hints)
##   + Rook | what he asks | what Rook says              and the crew member who says it better
##   . his words                 how he takes his leave
## [if] is a list joined with &: key, !key, key=value, day:key (a day has passed since), t_step (he has been there),
##   tie>12, cr>90, rep>20 (his name in this town), rep:pilots>20 (with a faction: V3Factions), has:item, near:Rook, met, night, storm, rain, kst=fire (Kesh), door=broke / pump (V3Ideas).
## Effects, joined with ";": set k v, mem n words, tie who n, chip words, chip- words (bad), item id n, take id n,
##   money n, town n, clue id, scour pact|wary|angry.
## The rule for writing: nobody shares a line, everyone wants something, and what he does shows up in someone else's talk.

const LONG := 185                     ## so much said at once is enough, a further reply can wait for the next page
const ROWS := 5                       ## a person's own page may show five replies; a step has at most four
const AGAIN := ["Something else.", "One more thing.", "While I'm here."]
const NEWS := ["Heard anything new?", "What's going on in town?", "Any news?"]
const CHIP_FROM := 8.0                ## a smaller change of heart isn't announced

## what Marlo has heard about him, on top of V3Story's own four people (the first that hold)
const SAID := [["dax_done", "And the convoy's day is nobody's business again. I wonder who did that. I don't, really."],
	["petr_gus=peace", "And Petr and Gus are sharing a pipe. I had money on another four years."],
	["miri_vet=told", "And Miri stood on that chair, there. You were behind it, weren't you? The idea, not the chair."],
	["doran_peace", "And there's one song and one 'hm' coming out of the same garage."],
	["vella_horn", "And something of Vella's stayed up. People are taking their children to look."],
	["niko_song", "And there's music under the clinic. I'll lose custom. I don't mind."],
	["charter=sent", "And Ivo's sent a letter that makes us a town. I had to sit down on my own stool."],
	["yara_guest", "And Yara's bought a second chair. She lives alone, you know."],
	["petr_seed", "And Jory gave something away. I've told everybody. Nobody believes me."],
	["senna_crate=told", "And Senna's crates add up. She smiled. It frightened a man."],
	["tamsin_sea", "And seven children asked me for the sea. With ice."]]

static var _nodes := {}

var story


func _init(s) -> void:
	story = s
	if _nodes.is_empty():
		for t in [V3FolkTown.TEXT, V3FolkMore.TEXT, V3FolkCrew.TEXT]:
			_read(t)


## a person he meets in a generated place (TalkKits)
static func learn(id: String, text: String) -> void:
	if not _nodes.has(id):
		_read(text)


static func all() -> Dictionary:
	return _nodes


# ------------------------------------------------------------------ reading
static func _read(text: String) -> void:
	var n := {}
	for raw in text.split("\n"):
		var l: String = raw.strip_edges()
		if l == "":
			continue
		var c := l[0]
		var rest := l.substr(1).strip_edges()
		if c == "#":
			n = {"say": [], "more": [], "fx": [], "r": []}
			if _nodes.has(rest):
				push_error("tales: %s is there twice" % rest)
			_nodes[rest] = n
			continue
		match c:
			"=":
				n["cold"] = Array(rest.split("|")).map(func(x): return x.strip_edges())
			"^":
				n["back"] = rest
			"~":
				n["more"].append(rest)
			".":
				n["bye"] = l.substr(1).strip_edges()
			">":
				var q := _if(rest)
				var p: PackedStringArray = String(q[1]).split(" !! ")
				n["say"].append({"if": q[0], "t": p[0].strip_edges(), "fx": _ops(p[1]) if p.size() > 1 else []})
			"!":
				var q2 := _if(rest)
				n["fx"].append({"if": q2[0], "fx": _ops(q2[1])})
			"-", "*":
				var q3 := _if(rest)
				var p3: PackedStringArray = String(q3[1]).split(" -> ")
				n["r"].append({"if": q3[0], "t": p3[0].strip_edges(), "go": p3[1].strip_edges(), "once": c == "*"})
			"?":
				var q4 := _if(rest)
				var p4: PackedStringArray = String(q4[1]).split(" -> ")
				var w: Array = Array(p4[0].split("|")).map(func(x): return x.strip_edges())
				var k: PackedStringArray = String(w[0]).split(" ")
				n["r"].append({"if": q4[0], "k": k[0], "n": int(k[1]), "w": w.slice(1), "go": Array(p4[1].strip_edges().split(" ", false)), "crew": {}})
			"<":
				n["r"][-1]["lead"] = rest
			"@":
				n["r"][-1]["aim"] = rest
			"+":
				var p5: Array = Array(rest.split("|")).map(func(x): return x.strip_edges())
				n["r"][-1]["crew"][p5[0]] = [p5[1], p5[2]]
			_:
				push_error("tales: can't read '%s'" % l)


static func _if(s: String) -> Array:
	if not s.begins_with("["):
		return ["", s]
	var e := s.find("]")
	return [s.substr(1, e - 1), s.substr(e + 1).strip_edges()]


static func _ops(s: String) -> Array:
	var out := []
	for part in s.split(";"):
		var p: PackedStringArray = part.strip_edges().split(" ", false)
		if not p.is_empty():
			out.append([p[0], " ".join(p.slice(1))])
	return out


# ------------------------------------------------------------------ what holds right now
func holds(cond: String, pr: Dictionary) -> bool:
	if cond == "":
		return true
	for part in cond.split("&"):
		var c: String = part.strip_edges()
		var no := c.begins_with("!")
		if no:
			c = c.substr(1)
		if _one(c, pr) == no:
			return false
	return true


func _one(c: String, pr: Dictionary) -> bool:
	var f: Dictionary = story.f
	var play = story.play
	if ">" in c:
		var p := c.split(">")
		var v: float = float(pr.get("tie", 0.0)) if p[0] == "tie" else play.factions.standing(pr.get("place", "halden")) if p[0] == "rep" \
			else play.factions.rep(p[0].substr(4)) if p[0].begins_with("rep:") else float(play.jobs.credits)
		return v >= float(p[1]) if p[0] == "cr" else v > float(p[1])
	if c.begins_with("day:"):
		var k := c.substr(4)
		if k.begins_with("t_"):
			return story.seen.has(k.substr(2)) and story.day() > int(story.seen[k.substr(2)])
		return _val(k) != "" and story.day() > int(f.get(k + "_day", 0))
	if c.begins_with("t_"):
		return story.seen.has(c.substr(2))
	if c.begins_with("has:"):
		return play.kit.pack.count(c.substr(4)) > 0
	if c.begins_with("near:"):
		return c.substr(5) in story.crew_near()
	match c:
		"met":
			return bool(pr.get("met", false))
		"rover":
			return play.get("encounters") != null and play.encounters.rover_near()
		"night":
			return story.main.hour >= 21.5 or story.main.hour < 5.5
		"storm":
			return story.main.get("storm") != null and story.main.storm.here() > 0.3
		"rain":
			return story.main.get("storm") != null and story.main.storm.rain() > 0.25
	if "=" in c:
		var q := c.split("=")
		return _val(q[0]) == q[1]
	return _val(c) != ""


## a key's value as a word, "" = not so
func _val(k: String) -> String:
	var play = story.play
	match k:
		"home", "kesh_home":
			return "1" if play.flags.get("kesh_home", false) else ""
		"kst":
			return String(play.jobs.kesh.get("state", ""))
		"case":                         # the old survey's case (V3Jobs): he has it, or it is still down there
			return "have" if play.jobs._has_case() else ("there" if play.jobs._case_there() else "")
		"door", "pump":
			return String(play.ideas.tag.get(k, "")) if play.get("ideas") != null and play.on("ideas") else ""
	var v = story.f.get(k, "")
	if v is bool:
		return "1" if v else ""
	return str(v) if v != null else ""


# ------------------------------------------------------------------ picking words
func has(n: String) -> bool:
	return _nodes.has(n)


## whose script a step belongs to: "nadia_why" -> "nadia"
func owner_of(n: String) -> String:
	return n.split("_")[0]


## the line for a block now: [words, effects that come with it]
func say(n: String, pr: Dictionary) -> Array:
	var b: Dictionary = _nodes[n]
	for s in b["say"]:
		if holds(s["if"], pr):
			return [s["t"], s["fx"]]
	var m: Array = b["more"]
	if m.is_empty():
		return ["", []]
	var k := int(story.turn.get(n, 0))
	story.turn[n] = k + 1
	return [m[k % m.size()], []]


## what a step would do if he went there now: its effects, nothing said or counted (V3Hints)
func peek(n: String, pr: Dictionary) -> Array:
	var b: Dictionary = _nodes[n]
	var out := []
	for s in b["say"]:
		if holds(s["if"], pr):
			out = ops_of(s["fx"])
			break
	if not story.seen.has(n):
		for e in b["fx"]:
			if holds(e["if"], pr):
				out.append_array(ops_of(e["fx"]))
	return out


## something they haven't told him yet (or, once all is told, one a day)
func news_left(id: String, pr: Dictionary) -> bool:
	var n := id + "_news"
	if not has(n):
		return false
	var b: Dictionary = _nodes[n]
	if (b["say"] as Array).any(func(s): return holds(s["if"], pr)):
		return true
	return int(story.turn.get(n, 0)) < (b["more"] as Array).size() or story.day() > int(story.seen.get(n, -1))


## the effects of a step, as V3Story's ops
func ops_of(list: Array) -> Array:
	var out := []
	for o in list:
		var a: String = o[1]
		var p := a.split(" ", false)
		match String(o[0]):
			"set":
				if _val(p[0]) != p[1]:
					out.append(["set", p[0], p[1]])
			"mem":
				out.append(["mem", " ".join(p.slice(1)), float(p[0]), absf(float(p[0])) < CHIP_FROM])
			"tie":
				out.append(["tie", p[0], float(p[1])])
			"chip":
				out.append(["chip", a, false])
			"chip-":
				out.append(["chip", a, true])
			"item", "take":
				out.append([o[0], p[0], int(p[1])])
			"money", "town":
				out.append([o[0], int(p[0])])
			"clue", "scour":
				out.append([o[0], p[0]])
			"ev":                                     # what happens out on the road (V3Encounters.event)
				out.append(["ev"] + Array(p))
			_:
				push_error("tales: no effect called " + String(o[0]))
	return out


## a step as V3Story shows it
func node(n: String, pr: Dictionary) -> Dictionary:
	var b: Dictionary = _nodes[n]
	var l := say(n, pr)
	var fx := ops_of(l[1])
	if not story.seen.has(n):
		for e in b["fx"]:
			if holds(e["if"], pr):
				fx.append_array(ops_of(e["fx"]))
	story.seen[n] = story.day()
	var r := []
	for q in b["r"]:
		if _open(q, pr):
			r.append(_reply(q))
	r = r.slice(0, 3)
	var bye := String(b.get("bye", ""))
	if r.is_empty() and not bye.begins_with("(") and float(pr.get("tie", 0.0)) > -30.0:
		r.append({"t": AGAIN[story.seen.size() % AGAIN.size()], "go": "back:" + String(pr["id"])})
	if bye != "":
		r.append({"t": bye, "bye": true})
	return {"say": l[0], "fx": fx, "r": r}


func _open(q: Dictionary, pr: Dictionary) -> bool:
	return holds(q["if"], pr) and not (q.get("once", false) and story.seen.has(String(q["go"])))


func _reply(q: Dictionary) -> Dictionary:
	if q.has("k"):
		return {"k": q["k"], "n": q["n"], "w": q["w"], "go": q["go"], "crew": q["crew"], "aim": q.get("aim", "")}
	return {"t": q["t"], "go": q["go"]}


## the person themself. back = he asked for something else. mute = a line of theirs is already on screen (a job's), so
## nothing can be led up to: only replies that make sense by themselves
func hub(id: String, pr: Dictionary, back := false, mute := false) -> Dictionary:
	var b: Dictionary = _nodes[id]
	var line := String(b.get("back", ""))
	var fx := []
	if not back:
		var l := say(id, pr)
		line = l[0]
		fx = ops_of(l[1])
		for e in b["fx"]:
			if holds(e["if"], pr):
				fx.append_array(ops_of(e["fx"]))
	var cap: int = story.rows_max()
	var top: Array = story.job_rows(pr, mute)
	var job := ""                       # what they say about it (the first row's)
	if not mute:
		for r in top:
			if job == "":
				job = String(r.get("lead", ""))
	var tail := []
	if news_left(id, pr):
		tail.append({"t": NEWS[(id.length() + story.day()) % NEWS.size()], "go": id + "_news"})
	var topics := []
	var led := []                       # the ones somebody has to bring up first
	for lot in 3:                       # what has moved on first, then what he hasn't asked yet, then the rest
		for q in b["r"]:
			var mine := 1 if q.get("once", false) else (0 if q["if"] != "" or q.has("k") else 2)
			if mine != lot or not _open(q, pr):
				continue
			if not q.has("k") and String(q["go"]) == "@asks":
				if story.can_ask(pr):
					tail.append({"t": q["t"], "press": "asks:" + String(pr["name"])})
			elif q.has("lead"):
				led.append([topics.size(), q])
			else:
				topics.append(_reply(q))
	var room := maxi(0, cap - 1 - top.size() - tail.size())
	var said := " ".join([line, job].filter(func(t): return t != ""))
	if not led.is_empty() and not mute and room > 0:
		var q2: Dictionary = led[0][1]
		if topics.is_empty() or said.length() + String(q2["lead"]).length() < LONG:
			topics.insert(mini(int(led[0][0]), room - 1), _reply(q2))
			said += " " + String(q2["lead"])
	return {"say": said, "fx": fx, "r": top + topics.slice(0, room) + tail + [{"t": String(b.get("bye", "See you.")), "bye": true}]}


func cold(id: String, pr: Dictionary) -> Dictionary:
	return {"say": (_nodes[id]["cold"] as Array)[0], "r": [{"t": "I was out of line. I'm sorry.", "go": "sorry:" + id}, {"t": "(Leave.)", "bye": true}]}
