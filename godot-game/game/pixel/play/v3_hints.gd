class_name V3Hints
extends RefCounted
## What a reply is and where it leads, said under it before he taps (Grigor 12-30: "I want to be able to tell easily, is it
## as a positive thing or is it a negative thing? What are the chances ... It's not always clear what I tap as a question or
## as a comment"). V3Story asks for each row, V3TalkWindow draws it.
##
## Nothing here is a guess or written twice: it looks at what the next step really does (its effects), without doing it.
## Still no dice: every answer is written for the words he says, so the same reply always ends the same way and the hint can
## say it outright. A skill row says what he is trying for (its aim, "@" in the scripts) and how that will go.
##
## A hint is [lead, verdict, tone]: ["Fix his back", "will work", "good"], ["Question", "", ""].
## Tones: good, some (partly, or at a price), flat (nothing comes of it), bad, "" (nothing at stake).

const LOT := 14.0                  ## how strongly somebody feels before it is "a lot"
const HATE := -10.0                ## the same line as "won't forget this"

var story


func _init(s) -> void:
	story = s


# ------------------------------------------------------------------ a skill or trait row
## r: the row, how: 0 short, 1 nearly, 2 enough, near: the crew beside him
func check(r: Dictionary, how: int, pr: Dictionary, near: Array) -> Array:
	var aim := String(r.get("aim", ""))
	var out := _went(r, how, pr)
	if how < 2:
		for n in r.get("crew", {}):
			if not near.has(n) and int(V3Story.CREW[n].get(r["k"], 0)) >= int(r["n"]):
				out[0] += ". %s would know how" % n
				break
	return [aim, out[0], out[1]]


func _went(r: Dictionary, how: int, pr: Dictionary) -> Array:
	if r.has("out"):                  # a scene that needs its own word for it
		return [r["out"][how][0], r["out"][how][1]]
	var go: String = r["go"][how]
	if go.begins_with("yes:"):
		return ["will work", "good"]
	if go.begins_with("no:"):
		return ["won't work", "flat"]
	var e := after(go, [], pr)
	var s := float(e["self"])
	var costs := ", costs %d credits" % -int(e["money"]) if int(e["money"]) < 0 else ""
	if how == 2 or go == String(r["go"][2]):
		return ["will work" + costs, "good"] if s >= 0.0 else ["will work, but %s won't like it" % pr["name"], "some"]
	if s <= HATE or e["scour"] == "angry":
		return ["will backfire", "bad"]
	if s < 0.0:
		return ["will go badly", "bad"]
	return ["will help a little" + costs, "some"] if s > 0.0 else ["will get you nowhere", "flat"]


# ------------------------------------------------------------------ everything else he can say
func plain(r: Dictionary, pr: Dictionary) -> Array:
	if r.get("bye", false):
		return []
	if r.has("press"):
		return _press(String(r["press"]), pr)
	var go := String(r.get("go", ""))
	var ask := is_question(String(r["t"]))
	match go.split(":")[0] if ":" in go else "":
		"back", "hub":
			return []
		"sorry":
			return ["Apology", "makes peace", "good"]
		"take":
			return ["Decision", "you take the job", ""]
		"news", "work":
			return ["Question", "", ""]
		"later":
			return ["Comment", "the work stays open", ""]
	var e := after(go, r.get("fx", []), pr)
	if story.seen.has(go) and ask and e["parts"].is_empty():
		return ["Question", "asked before", "flat"]
	var kind := "Question" if ask else ("Decision" if e["does"] else "Comment")
	return [kind, ", ".join(e["parts"]), e["tone"]]


static func is_question(t: String) -> bool:
	return t.strip_edges().ends_with("?") or ["Tell me", "Show me", "Go on"].any(func(h): return t.begins_with(h))


func _press(id: String, _pr: Dictionary) -> Array:
	match id.split(":")[0]:
		"job_run":
			for b in story.play.jobs.book.rows(_pr):       # V3JobRun says it with the row
				if b[1] == id:
					return b[5]
			return ["Answer", "about your job", ""]
		"job_ask":
			return ["Question", "about your job", ""]
		"job_hand":
			return ["Decision", "finishes the job", "good"]
		"job_case_sell":
			return ["Decision", "sells the case", "good"]
		"job_follow":
			return ["Decision", "Kesh comes with you", "good"]
		"job_lift":
			return ["Decision", "Kesh flies with you", "good"]
		"job_case":
			return ["Decision", "a promise to Kesh", ""]
		"asks":
			return ["Request", "opens your list", ""]
	return ["Question", "", ""]


# ------------------------------------------------------------------ looking ahead
## what a step will do: {self: how they take it, scour, does: it changes something, parts: [words], tone}
func after(go: String, fx: Array, pr: Dictionary) -> Dictionary:
	var ops := fx + _ops(go, pr)
	var me := 0.0
	var scour := ""
	var does := false
	var money := 0
	var gives := []
	var out_there := ""
	var others := []
	for o in ops:
		match String(o[0]):
			"mem":
				me += float(o[2])
			"tie":
				if o[1] == pr["id"]:
					me += float(o[2])
				else:
					does = true
					others.append([o[1], float(o[2])])
			"money":
				money += int(o[1])
			"pay":
				money += story._share(float(o[1]))
			"take":
				gives.append(Items.name_of(o[1]).to_lower())
			"scour":
				scour = o[1]
				does = true
			"set", "accept", "home", "town":
				does = true
			"ev":
				does = true
				out_there = {"fix": "gets them going again", "mark": "a place on your map"}.get(String(o[1]), out_there)
	var parts := []
	var bad := 0
	var fine := 0
	if money != 0:
		does = true
		parts.append(("costs %d credits" if money < 0 else "pays %d credits") % absi(money))
	if out_there != "":
		parts.append(out_there)
		fine += 1
	if not gives.is_empty():
		does = true
		parts.append("gives away your " + " and ".join(gives))
	if me != 0.0:
		parts.append("%s %s" % [pr["name"], "will like it a lot" if me >= LOT else "will like it" if me > 0.0 else "will hate it" if me <= HATE else "won't like it"])
		fine += int(me > 0.0)
		bad += int(me < 0.0)
	for t in others:
		var p: Dictionary = story.play.people.by_id.get(t[0], {})
		if p.is_empty() or (float(t[1]) > 0.0 and me != 0.0):         # somebody else's thanks can come as a surprise
			continue
		parts.append("%s %s" % [p["name"], "will like it" if float(t[1]) > 0.0 else "won't like it"])
		fine += int(float(t[1]) > 0.0)
		bad += int(float(t[1]) < 0.0)
	if scour != "":
		parts.append({"pact": "the Scour let you pass", "wary": "the Scour back off", "angry": "the Scour turn on you"}[scour])
		fine += int(scour != "angry")
		bad += int(scour == "angry")
	var tone := "bad" if bad > 0 and fine == 0 else "some" if bad > 0 or (money < 0 and fine > 0) else "good" if fine > 0 or money > 0 else ""
	return {"self": me, "scour": scour, "does": does, "parts": parts.slice(0, 3), "tone": tone, "money": money}


## the effects waiting at a step, and at the steps it runs straight on to. Nothing is said, counted or done here
func _ops(go: String, pr: Dictionary) -> Array:
	var out := []
	for n in 3:
		if go == "" or ":" in go or go.begins_with("@"):
			break
		if story.tales.has(go):
			out.append_array(story.tales.peek(go, pr))
			break
		var nd: Dictionary = story._node(go)
		out.append_array(nd.get("fx", []))
		go = String(nd.get("go", ""))
	return out
