class_name JobBook
extends RefCounted
## The library's jobs (Grigor 12-30: "come up with jobs that we can do"). A job here is a RECIPE: a shape with empty slots
## and a list of steps. No recipe names a person, a town or a spot, so any of them works at any place, with any people:
## the slots are filled when the offer is made (offer()), and V3JobRun plays the steps.
##
##   needs   who    a person made for the job, from CAST (home planet -> its people)
##           where  a place: {kind: [...], min, max: metres from the giver's town, calm: true = not beside raiders}
##           thing  something to bring back, from THINGS
##           cause  what really happened, from CAUSES
##   steps   [verb, slot ...], in order. The verbs are the modules, each written once in V3JobRun:
##           ask       people in town say where someone went; then the wrist map gets a rough ring
##           meet      find that person out there and talk
##           bring     they walk, ride or fly with him, to the giver
##           work      they do what they came for while he stays near
##           search    a few things to look through; one hides the thing, or each holds a clue
##           haul      crates (V3Cargo) from the giver's town, signed for at the other end
##           scan      a scan that reaches the place: his, a beacon's, the rover's or the ship's
##           clear     raiders have camped there (V3Combat.pitch): fight them off or make them yield
##           hand      give the thing to the giver, or tell them how it went
##           tell      say what happened; he works it out from the clues
##   twists  what makes one different from the next with the same shape ("" = none)
##   pay     [credits, and credits per metre of the way out]
##   next    what may come of it: outcome -> [recipe, slots that carry over]. That is how jobs become a story
##   for / against   who gains and who loses by it, for the factions ("giver" = the giver's group)
##
## Words: {who} {they} {them} {their} {giver} {where} {way} {home} {thing}. Several versions of each, picked by the seed.

const RECIPES := {
	"find": {
		"needs": {"who": true, "where": {"kind": ["camp", "view", "water", "cave"], "min": 250, "max": 5500, "calm": true}},
		"steps": [["ask"], ["meet"], ["bring"]],
		"twists": ["", "hurt", "stays"], "pay": [320, 0.07], "for": "giver",
		"next": {"word": ["haul", ["where", "who"]]},
		"title": ["Find {who}", "{who} is missing", "Bring {who} back"],
		"pitch": ["{who} went out and hasn't come back. Somebody in town will know which way. Find {them} for me.",
			"I'm looking for {who}. {They} should have been home yesterday. Ask around, then go and get {them}.",
			"{who} owes me a supper and {they}'s two days late for it. That's not like {them}. Would you look?"],
	},
	"haul": {
		"needs": {"who": true, "where": {"kind": ["camp"], "min": 300, "max": 6500, "calm": true}},
		"steps": [["haul"]],
		"twists": ["", "rush", "frag"], "pay": [260, 0.08], "for": "giver",
		"title": ["Crates for {where}", "Supplies to {where}"], "title_rush": ["Rush: crates for {where}"], "title_frag": ["Fragile crates for {where}"],
		"pitch": ["{n} crates by the cargo netting, going to {where}. {who} signs for them at the other end.",
			"{where} is running low. {n} crates, {way}. Put them in {who}'s hands, nobody else's."],
	},
	"escort": {
		"needs": {"who": true, "where": {"kind": ["view", "water", "camp"], "min": 250, "max": 5000, "calm": true}},
		"steps": [["work"], ["bring"]],
		"twists": ["", "", "stays"], "pay": [280, 0.08], "for": "giver",
		"next": {"word": ["haul", ["where", "who"]]},
		"title": ["Take {who} to {where}", "{who} needs a ride"],
		"pitch": ["{who} has to get to {where} and back, and it's no walk to do alone. {They}'s by the job board.",
			"Take {who} out to {where}, wait while {they} does what {they} has to, and bring {them} home."],
	},
	"salvage": {
		"needs": {"where": {"kind": ["wreck", "view", "camp"], "min": 250, "max": 6000}, "thing": true, "who": true},
		"steps": [["search", "thing"], ["hand"]],
		"twists": ["", "claimed"], "pay": [220, 0.06], "for": "giver",
		"title": ["Bring back {thing}", "Lost: {thing}"],
		"pitch": ["There's {thing} lying somewhere at {where}. I'd like it back. Have a good look round.",
			"Somebody left {thing} at {where}, {way}. It's worth more to me than to the sand."],
	},
	"look": {
		"needs": {"where": {"kind": ["camp", "view", "water"], "min": 250, "max": 5500, "calm": true}, "cause": true},
		"steps": [["search", "clue"], ["tell"]],
		"twists": [""], "pay": [300, 0.06], "for": "giver",
		"next": {"raiders": ["clear", ["where"]], "water": ["haul", ["where"]]},
		"title": ["What happened at {where}?", "Trouble at {where}"],
		"pitch": ["Some people of ours stopped at {where}. They're home and safe, and not one of them will say why they ran. Go and see.",
			"A party left {where} in the middle of the night. I'd like to know why before I send another. Look round and tell me what you think."],
	},
	"clear": {
		"needs": {"where": {"kind": ["camp", "view", "wreck"], "min": 500, "max": 5500, "calm": true}},
		"steps": [["clear"], ["hand"]],
		"twists": [""], "pay": [620, 0.06], "for": "giver", "against": "scour",
		"next": {"good": ["haul", ["where"]]},
		"title": ["Scour at {where}", "Clear {where}"],
		"pitch": ["The Scour have moved in on {where}. Four of them, and a fire. I want them gone. How is your affair.",
			"There's a red scarf on every rock at {where}. Move them on. Take your crew, and don't walk in with your lamp lit."],
	},
	"survey": {
		"needs": {"where": {"kind": ["view", "water", "cave", "camp"], "min": 250, "max": 6500}},
		"steps": [["scan"]],
		"twists": ["", "rush"], "pay": [150, 0.05], "for": "giver",
		"title": ["Scan {where}", "Survey of {where}"], "title_rush": ["Rush: scan {where}"],
		"pitch": ["The book has nothing newer than ten years on {where}. Any scan will do, as long as it reaches.",
			"I need a fresh scan of {where}, {way}. File it by radio. You don't even have to come back and see me."],
	},
}

## what lies about to be searched, and what is hidden there. at = the props that make the spots
const THINGS := {
	"seeds": {"name": "a box of seeds", "props": ["cmp_case", "mkt_pallets_tarp", "gnd_rubbish"], "got": "Under the lid, dry as the day it was packed: a box of seeds, every paper named by hand."},
	"pump": {"name": "a pump head", "props": ["town_junk", "crate", "mkt_toolbox"], "got": "Wrapped in an oily shirt: a pump head. Heavy, and hardly worn."},
	"letters": {"name": "a tin of letters", "props": ["inf_cache", "trl_seat", "gnd_rubbish"], "got": "A flat tin, tied with wire. Letters. None of them are to you."},
	"lens": {"name": "a survey lens", "props": ["cmp_case", "town_pallet", "gnd_rubbish"], "got": "In a sock, in a cup, in a box: a survey lens without a scratch."},
	"medicine": {"name": "a medicine case", "props": ["crate", "cmp_case", "mkt_sacks_stack"], "got": "The seal on the medicine case is whole. Somebody will be glad."},
	"bell": {"name": "an old ship's bell", "props": ["town_junk", "scrap_sheet", "crate"], "got": "It rings when you lift it. An old ship's bell, with the name filed off."},
}
const NOTHING := ["Rope ends and a cold flask. Not here.", "Sand, sand, a spoon. Not here.", "Somebody has been through this already. Not here.", "Empty. Try the next one."]

## why people ran: the clues he finds, what he can say, how the giver takes it. Every case has one clue that could mean
## something else, so he has to look at all three
const CAUSES := {
	"raiders": {"say": "Raiders. They were scared off.", "clues": [["gnd_rubbish", "Bags cut open, not untied. The food is gone and the tools are still here."],
		["gnd_firering", "The fire was kicked apart. Boot prints all round it, four or five people."], ["cmp_case", "A strip of red cloth, caught in a lid."]],
		"right": "Red cloth. I knew it, and they were too ashamed to say. Thank you. That's a Watch matter now."},
	"storm": {"say": "A sandstorm. They had to run for it.", "clues": [["cmp_case", "Sand has packed the lid shut on one side only: the side the wind comes from."],
		["gnd_rubbish", "Pots, a boot, a hat, all in a line downwind."], ["gnd_firering", "The fire went out in one go. Half the wood never burned."]],
		"right": "Wind. And they told me it was nothing. I'll have them stake a proper shelter next time."},
	"water": {"say": "Bad water. They fell ill.", "clues": [["mkt_water_drum", "The drum is full, and there's a green skin on it. You wouldn't wash a boot in that."],
		["gnd_rubbish", "Four bedrolls, laid close to the bushes. Nobody slept much."], ["gnd_firering", "They boiled a pot, late. Too late, by the look of it."]],
		"right": "The water! No wonder nobody would look at me. Clean drums, then, before anyone goes back."},
	"quarrel": {"say": "They fell out with each other.", "clues": [["gnd_firering", "Two fires, twenty steps apart, both cooked on the same night."],
		["cmp_case", "Everything in the case has been counted into halves. One spoon is snapped in two."], ["gnd_rubbish", "Two trails lead away. They don't go the same way."]],
		"right": "Over a spoon? Never mind. I'll send them out one at a time from now on."},
}
## the giver, when he says he has been there
const WELL := ["You've been? Sit down and tell me. What was it?", "And? What ran them off?", "Good, you're back in one piece. So what do you make of it?"]
const WRONG := ["Hm. That isn't what I heard this morning. One of them has started talking. Here's half, for the walk.",
	"Are you sure? Because it doesn't fit what they came home with. I'll pay you for the fuel."]

## what people in town answer when he asks after somebody ({way} = "north-east, about 2 km")
const KNOWS := ["{who}? Went to {where}. That's {way}, if you've not been.", "I packed {them} a lunch. {They} said {where}. {way}.",
	"{They} talked about {where} for a week. I'd look there first. {way}.", "I saw {them} go. {way}. There's only {where} out that way."]
const DUNNO := ["{who}? No. {other} might.", "Not since the wind turned. Ask {other}.", "I'd be guessing. {other} wouldn't.", "Couldn't tell you. {other} talks to everyone."]

## how a giver without words of their own (V3FolkMore.WORK) agrees, haggles and refuses
const DEAL := {"lead": "And there's a thing you could do for me, if you've a ship to spare.", "take": "Good. I'll stop worrying. A bit.",
	"yes": "%d. All right. Don't tell the others.", "no": "I haven't got it. That's the honest answer.", "later": "It'll keep. Not for ever, but it'll keep."}
const THANKS := {"good": ["That's what I hoped to hear. Here, you've earned it.", "You did it. I had a speech ready for if you hadn't. Here.", "Good. Good! Take this, before I count it again."],
	"word": ["{They}'s staying? Well. As long as {they}'s well. Here's something for the walk.", "I'd rather have {them} than a message. But thank you for the message."],
	"gave": ["So it had an owner. I didn't know that. I won't pay for it, but I won't argue either.", "You gave it back? Hm. My mother would have liked you."]}

## home planet -> people a job can call on. look = their clothes (FolkLooks), a portrait of the same name is in
## v3_faces_town.png (tools/v3_faces/folk.py). Each has a voice of their own:
##   met found out there · hurt the same, with a bad leg · stay why they won't come back · lag he is too fast · ride on the way
##   home handed over · why what an escort is for · there they arrive · did they are finished · sign crates handed over ·
##   claim the thing is theirs
const CAST := {
	"tessaly": {
		"isko": {"name": "Isko", "g": "m", "role": "Water carrier", "look": "a1", "met": "Two cans, one leak. I sat down to think about it, and that was yesterday.",
			"hurt": "Stepped where the ground wasn't. The cans are fine. I'm not.", "stay": "There's water here, and nobody asks me to carry it. I might stop a while.",
			"lag": "I carry water, Captain, I don't chase it!", "ride": ["So this is what sitting down feels like.", "Listen to that. No sloshing."], "home": "I'm back. Who's thirsty?",
			"why": "to taste the water there", "there": "Right. Let me taste it before you do.", "did": "Good water, if you like iron. I'm done here.",
			"sign": "Four corners, no dents. I'll carry it from here, that's what I do.", "claim": "Hold on. I put that there. I hide things where I can find them."},
		"edda": {"name": "Edda", "g": "w", "role": "Herder", "look": "a2", "met": "Shh. You'll scare her. The grey one, there, behind the... oh. You've scared her.",
			"hurt": "She kicked me. My own favourite. Don't tell the others.", "stay": "The herd's here. I'm where the herd is. That's the whole job.",
			"lag": "Slower! You walk like something's after you.", "ride": ["They'll wonder where I've gone. They notice, you know.", "Does this thing always growl? You should talk to it."], "home": "Tell the goats I'm sorry I'm late. Somebody has to.",
			"why": "to look for a stray", "there": "She'll be close. Stand still and look like a rock.", "did": "Fresh tracks, and she's fat and well. That's all I wanted.",
			"sign": "Is any of it feed? No? Then I'll sign anyway.", "claim": "That's mine, that is. I left it so I'd have both hands for a kid."},
		"bram": {"name": "Bram", "g": "m", "role": "Old miner", "look": "a3", "met": "You took your time. I've had three days to be right about this rock.",
			"hurt": "Knee's gone. It's been going since before you were born. Today it went.", "stay": "Sixty years I've been told to come home. I like it here. It's quiet and it's all rock.",
			"lag": "Go on, run! See if the rocks care!", "ride": ["In my day you walked back. With the ore. Uphill.", "Don't tell them I enjoyed this."], "home": "Before you say anything: I was right about the rock.",
			"why": "to settle a bet about a rock", "there": "There. Look at that. What did I say? You weren't there. I'll tell you what I said.", "did": "I was wrong. We'll keep that between us.",
			"sign": "Sign? I'll make a mark. It's the same mark it's always been.", "claim": "Put it back. I buried that before this place had a name."},
		"liv": {"name": "Liv", "g": "w", "role": "Courier", "look": "a4", "met": "I'm not lost! I'm late. It's worse.",
			"hurt": "I jumped a gully. I've jumped it a hundred times. So, a hundred and one.", "stay": "I've run every road here for six years. I'd like to find out what standing still is like.",
			"lag": "Oh, now you're in a hurry? I respect that. Wait, though!", "ride": ["I'd have done this stretch in nine minutes. I'm only saying.", "Is it always this bumpy when somebody else does the work?"], "home": "Signed for and delivered. That's me, I'm the parcel.",
			"why": "to leave a letter with nobody's name on it", "there": "Give me a moment. This one goes under a stone.", "did": "Delivered. Don't ask. I don't ask either.",
			"sign": "You're faster than I am! Don't repeat that.", "claim": "That's on my list! I dropped it, I was coming back for it, I'm late!"},
		"tove": {"name": "Tove", "g": "m", "role": "Rigger", "look": "b1", "met": "Rope's good. Knot's good. Anchor, not so good. Hello.",
			"hurt": "I fell off. The rope held. I wasn't on it.", "stay": "If I go back, they'll ask me to climb the mast. I'm not climbing the mast.",
			"lag": "Any faster and I'm tying myself to you!", "ride": ["Who did your cargo straps? No, don't tell me.", "That rattle's a loose bracket. You're welcome."], "home": "All in one piece. Mostly. Same as I left.",
			"why": "to check an old anchor bolt", "there": "That's the bolt. Hold nothing, touch nothing, admire it if you like.", "did": "It'll hold for ten more years. I gave it a kick to be sure.",
			"sign": "Nicely lashed. Who tied these? Marry them.", "claim": "Easy. That's my kit. See the knot? Nobody else ties that knot."},
		"maren": {"name": "Maren", "g": "w", "role": "Botanist", "look": "b4", "met": "Mind your feet! That's the only one for forty kilometres, and you're nearly on it.",
			"hurt": "I followed a flower over an edge. It was worth it. It still hurts.", "stay": "It opens for one night, and I don't know which. I can't leave. You see that, don't you?",
			"lag": "You just ran past four things I've never seen before!", "ride": ["Could we stop? No. Sorry. There was a purple one.", "I've got seeds in every pocket. If I sprout, tell someone."], "home": "I'm home, I'm fine, does anyone have a jar?",
			"why": "to count some flowers", "there": "Oh, they're open. They're all open! Twenty, twenty-one...", "did": "Sixty-three. Last year it was nine. Write that down for me!",
			"sign": "Did anything in there get cold? Or warm? Did you talk to it?", "claim": "Oh, you found it! I've been looking everywhere except there."},
		"cato": {"name": "Cato", "g": "m", "role": "Pilgrim", "look": "c1", "met": "I asked for a sign. I had hoped for a bird, but you'll do.",
			"hurt": "I walked nine hundred kilometres without a blister. Then I tripped on a cup.", "stay": "I said I'd walk until it was quiet. Listen. This is it. I'm there.",
			"lag": "The road will still be there, Captain. Let it.", "ride": ["I vowed to walk. Do wheels count? I'll say they don't.", "What do you think about, up there? I count fence posts."], "home": "Here again. It looks smaller. Or I'm better fed.",
			"why": "to say goodbye to somebody", "there": "It's here. You can stay. You don't have to say anything.", "did": "Thank you for not saying anything. We can go.",
			"sign": "So much! I'd have been happy with the box.", "claim": "Forgive me, but that was left here for the next traveller. By me."},
		"reva": {"name": "Reva", "g": "w", "role": "Radio hand", "look": "c2", "met": "Finally! I've been calling on six channels. You were on seven, weren't you?",
			"hurt": "The mast came down. I was under some of it. The unimportant bit, luckily.", "stay": "The signal out here is so clean. I heard a ship sing last night. I'm not leaving that.",
			"lag": "You're breaking up! Because you're too far AWAY!", "ride": ["Your radio hums in B flat. It's rather nice.", "Say something on the speaker. Anything. No? Shy."], "home": "Reva to everyone: I'm back. Over. That's how you end it. Over.",
			"why": "to listen for a signal", "there": "Shh, shh. There. Did you hear that? No, that was you.", "did": "Got it. Four seconds of it. I'll be playing that for a year.",
			"sign": "Received, received, received, received. One for each.", "claim": "Copy that, hands off! That's my spare, it's got my call sign on it."},
		"dita": {"name": "Dita", "g": "w", "role": "Salvager", "look": "c3", "met": "Don't stand there. It's holding up something that's holding up me.",
			"hurt": "Dropped a hatch on my foot. Good hatch, too. I'm keeping it.", "stay": "There's five years of good scrap out here, and nobody to share it with. Go home without me.",
			"lag": "I've got pockets full of bolts! You try running!", "ride": ["What would you want for this seat? Out of interest.", "Your left side's worth more than your right. Don't take it badly."], "home": "I'm back, and I've brought everyone a hinge.",
			"why": "to price an old machine", "there": "Ooh, look at the state of that. Give me a minute with it.", "did": "Not worth a crate of nails. I love it.",
			"sign": "Good crates. You want them back after? No? Good crates.", "claim": "Finders keepers, and I found it Tuesday. I was only resting it."},
		"hild": {"name": "Hild", "g": "w", "role": "Map maker", "look": "c4", "met": "According to this map, you're standing in a lake. I need a new map.",
			"hurt": "I walked off the edge of my own drawing. There was a drop there. It's on it now.", "stay": "I've drawn everything between there and here. If I go back I'll only see the mistakes.",
			"lag": "Wait! I'm counting steps! Now I've lost it!", "ride": ["Turn left. No, there's no road. I just want to see what's there.", "I'm going to call that ridge after you. The small one."], "home": "Nobody move. I want to draw you all exactly where you are.",
			"why": "to fix a mistake on a map", "there": "There! It bends the other way. I've been wrong for four years.", "did": "Fixed. Nobody else would ever have noticed. I'd have noticed.",
			"sign": "You came by the long way. I can tell from the dust. I like the long way.", "claim": "That's marked on my map as mine. Look. 'Mine.' With an arrow."},
		"pim": {"name": "Pim", "g": "m", "role": "Peddler", "look": "d1", "met": "A customer! Out here! No? You're looking for me? That's even better.",
			"hurt": "My cart ran over my foot. We've been together nine years, that cart and I.", "stay": "One traveller a week comes by, and buys everything. Best pitch I ever had. I'm staying.",
			"lag": "Half price if you slow down!", "ride": ["You could fit a lovely little shelf just there.", "I once sold a man his own hat. I'm not proud. I'm a bit proud."], "home": "Good to be home! Everything's ten percent off. Till I've sat down.",
			"why": "to collect an old debt", "there": "He said he'd leave it under the flat stone. Everyone's got a flat stone.", "did": "It's all here. And a note that says sorry! People surprise you.",
			"sign": "Four? I make it five. No, you're right. Worth a try.", "claim": "Ah. That's stock, that is. That's not lost, that's on display."},
		"zora": {"name": "Zora", "g": "w", "role": "Teacher", "look": "d2", "met": "I told them to stay together in the wilds. Then I went to look at a beetle.",
			"hurt": "A twisted ankle. I teach the lesson on watching your step. Please don't mention it.", "stay": "Thirty children, Captain. Thirty. Let me have one more day. Or a week.",
			"lag": "No running! ... Oh. Force of habit. But really, no running.", "ride": ["Are we nearly there? I've always wanted to be the one to ask.", "What did you want to be, when you were nine? This? Truly?"], "home": "Good afternoon, everyone. Yes, I'm late. Yes, I'll write it out a hundred times.",
			"why": "to fetch something for her class", "there": "One of each, small enough for small hands. Help me look? No, you just stand guard.", "did": "Eleven stones and a feather. That's a month of questions.",
			"sign": "Beautifully carried. If I had a gold star, you'd have it.", "claim": "Excuse me. I believe that has my name inside the lid. It does. Shall we look together?"},
	},
}
## the ones V3JobRun says for everybody
const COME := ["Lead on, then.", "All right. I'm with you.", "Good. Not too fast."]
const WONT := "You ask nicely. It's still no."
const WILL := "Hm. When you say it like that. All right, I'm coming."
const SORRY_TO_GIVE := "Really? Just like that? Here. It's not much, but it's more than nothing."
const TAKEN := "I'll remember that, Captain. I've not got much else to do out here."
const SOLD := "Sixty? For that? It's yours. Take it before I think about it."


static func ids() -> Array:
	return RECIPES.keys()


static func cast(planet: String) -> Dictionary:
	return CAST.get(planet, CAST["tessaly"])


static func pick(list: Array, rng: RandomNumberGenerator):
	return list[rng.randi() % list.size()]


## the slots as words. o = an offer; home and giver by name
static func words(t: String, o: Dictionary) -> String:
	return t.format(o.get("say", {}))


static func _pron(d: Dictionary) -> Dictionary:
	var w: bool = d["g"] == "w"
	return {"they": "she" if w else "he", "They": "She" if w else "He", "them": "her" if w else "him", "their": "her" if w else "his"}


## a place's name inside a sentence: "the Shoulder relay", "the dead line", "Tarrow Mill"
static func in_words(n: String) -> String:
	if n.begins_with("The "):
		return "the " + n.substr(4)
	var last := n.get_slice(" ", n.get_slice_count(" ") - 1)
	return "the " + n if last != n and last == last.to_lower() else n


## Fill a recipe's slots: an offer ready for the board, or {} when this town has nothing that fits.
## places = JobPlaces; home = the town's place id; givers = [[id, name, group]]; opts: where / who / thing / cause / twist /
## giver fix a slot (follow-ups, tests), taken: {who: {id: true}, where: {id: true}} already used on this board
static func offer(rid: String, home: String, givers: Array, places, rng: RandomNumberGenerator, opts := {}) -> Dictionary:
	var r: Dictionary = RECIPES[rid]
	var need: Dictionary = r["needs"]
	var taken: Dictionary = opts.get("taken", {})
	if givers.is_empty():
		return {}
	var from: Vector2 = places.at(home)
	var where: String = opts.get("where", "")
	if where == "":
		var q: Dictionary = (need["where"] as Dictionary).duplicate()
		q["not"] = [home] + taken.get("where", {}).keys()
		var found: Array = places.find(q, from)
		if found.is_empty():
			return {}
		# near ones come up more often: a long trip should be a now-and-then thing
		var sum := 0.0
		var ws := []
		for id in found:
			var w: float = 1.0 / (600.0 + from.distance_to(places.at(id)))
			ws.append(w)
			sum += w
		var x := rng.randf() * sum
		for i in found.size():
			x -= ws[i]
			if x <= 0.0 or i == found.size() - 1:
				where = found[i]
				break
	var g: Array = pick(givers, rng)
	for e in givers:
		if e[0] == opts.get("giver", ""):
			g = e
	var o := {"kind": "book", "recipe": rid, "home": home, "where": where, "giver": g[0], "sub": "", "for": g[2], "against": r.get("against", "")}
	var d: float = from.distance_to(places.at(where))
	o["twist"] = opts.get("twist", pick(r["twists"], rng))
	if o["twist"] in ["rush", "frag"]:
		o["sub"] = o["twist"]
	var n: String = in_words(places.name_of(where))
	var say := {"giver": g[1], "home": in_words(places.name_of(home)), "where": n, "way": places.way(from, places.at(where))}
	if need.has("who"):
		var all := cast(places.planet())
		var free := all.keys().filter(func(k): return not taken.get("who", {}).has(k))
		o["who"] = opts.get("who", pick(free if not free.is_empty() else all.keys(), rng))
		say["who"] = all[o["who"]]["name"]
		say.merge(_pron(all[o["who"]]))
	if need.has("thing"):
		o["thing"] = opts.get("thing", pick(THINGS.keys(), rng))
		say["thing"] = THINGS[o["thing"]]["name"]
	if need.has("cause"):
		o["cause"] = opts.get("cause", pick(CAUSES.keys(), rng))
	if rid == "haul":
		o["n"] = 2 if d < 2200.0 else 4          # near enough for the rover: what she can take in one go
		say["n"] = "Two" if o["n"] == 2 else "Four"
	o["say"] = say
	if o["sub"] == "rush":
		o["limit"] = ceilf(2.0 + d / 7.0 / 67.0 * 2.0) / 2.0 + 1.0      # game hours (67 s each): there at a rover's pace, and the loading
	var pay: float = float(r["pay"][0]) + float(r["pay"][1]) * d
	pay *= {"rush": 1.35, "frag": 1.5, "hurt": 1.15}.get(o["twist"], 1.0) * rng.randf_range(0.93, 1.1)
	o["pay"] = int(pay / 10.0) * 10
	o["title"] = _cap(words(pick(r.get("title_" + String(o["sub"]), r["title"]), rng), o))
	o["text"] = _cap(words(pick(r["pitch"], rng), o))
	return o


static func _cap(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1)
