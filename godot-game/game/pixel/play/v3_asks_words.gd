class_name V3AsksWords
extends RefCounted
## Every word of what he can ask the squad for that has nothing to do with fighting (V3Asks holds the rules).
## Most lines come from the tappable mock-up (crew-ideas, 12-29); change them here.
##   an errand / a lead's reply does:  got {item: n} · cr credits it costs (below 0 = brought home) · town how much
##   Halden likes it · rough place id marked roughly on the map · tag what later small talk remembers · ask = they need
##   his answer first: [{t his words, say their answer, and any of the above}] · sell = everything he can't use is sold

const ORDER := ["Kaia", "Rook", "Mira", "Odile", "Sefu"]
const TABS := [["town", "Town"], ["find", "Find"], ["fix", "Fix"], ["camp", "Camp"], ["talk", "Talk"], ["lead", "Lead"]]
## what the squad says to him when he opens the window without picking anyone
const ALL := {"town": "Halden's right there. Who do you want to send, and where?", "find": "What are we short of?", "fix": "Plenty of hands here. What needs doing?",
	"camp": "We could all use a breather.", "talk": "We're listening, Captain.", "lead": "You want one of us in front?"}
const HI := {
	"Kaia": {"town": "I'll go. I like a town better with a list in my hand.", "find": "Tell me what, I'll find where.", "fix": "I can hold a wrench. Don't watch.", "camp": "I'll sit when you sit.", "talk": "Go on.", "lead": "Me in front? Gladly."},
	"Rook": {"town": "Anything with grease on it, I'm your man for.", "find": "If it rattles, I'll find it.", "fix": "Now you're talking.", "camp": "My knees say yes.", "talk": "What's on your mind?", "lead": "You sure? I stop for engines."},
	"Mira": {"town": "I can ask around while I'm there.", "find": "I know what's safe to dig up here.", "fix": "Small parts, I can do. Big ones, ask Rook.", "camp": "Shade first, then sitting.", "talk": "Of course, Captain.", "lead": "I know something you'd like."},
	"Odile": {"town": "Tell me what we need and I'll tell you what it should cost.", "find": "I'll carry it, whatever it is.", "fix": "Heavy end's mine.", "camp": "I won't say no.", "talk": "I've got time.", "lead": "Then keep up."},
	"Sefu": {"town": "Good. I wanted to see who needs what.", "find": "A short walk does everybody good.", "fix": "Slowly and once, then.", "camp": "That's the best order you've given today.", "talk": "I always have time for that.", "lead": "Slowly, then."},
}
const NONE := {"town": {"far": "Halden's too far to walk to from here.", "night": "Halden's shut for the night. After six.", "done": "We've been everywhere in Halden today. Ask again tomorrow."},
	"find": "Nothing worth picking up near here.", "fix": "Nothing's broken that we can reach.", "camp": "Not here, Captain.", "talk": "", "lead": "Nothing near here I'd drag you to. Ask me somewhere else."}
const BUSY := "I'm still on it, Captain. Want me to leave it?"
const GOING := {"Kaia": "I'll be quick.", "Rook": "Don't fix anything without me.", "Mira": "I'll keep my ears open.", "Odile": "Leave it to me.", "Sefu": "I'll see who needs what."}
const FIND_GOING := {"Kaia": "I see a good spot.", "Rook": "Back in a minute.", "Mira": "I know just where.", "Odile": "I'll bring what I can carry.", "Sefu": "A short walk. Good."}
const BACK := {"Kaia": "Dropping it. Coming back.", "Rook": "All right, coming.", "Mira": "It can wait. Coming.", "Odile": "On my way back.", "Sefu": "Of course. Walking."}
const WAIT := "Captain, I'm back at Halden. Pick me up when you pass."
const WAIT_HERE := "Done here, Captain. I'll wait for you where you left me."
const NO_CREDITS := "That takes %d credits, and we have %d."
const HELLO := "What do you need, Captain?"
const WORD := {"Kaia": "Captain, a word?", "Rook": "Captain? Need you to decide something.", "Mira": "Captain, there's a question.", "Odile": "I didn't say yes yet. Captain?", "Sefu": "This one's yours to answer, Captain."}

# ------------------------------------------------------------------ into town
const PLACES := {
	"cantina": {"name": "cantina", "ask": "Hear what people know at the cantina.", "door": Vector2(138, -30.4), "bld": "town_cantina", "best": ["Mira", "Odile"]},
	"depot": {"name": "depot", "ask": "Get us supplies from the depot.", "door": Vector2(129.5, -47.9), "bld": "town_store", "best": ["Odile", "Sefu"]},
	"garage": {"name": "garage", "ask": "See what parts Kofi has.", "door": Vector2(155.5, -31.4), "bld": "town_garage", "best": ["Rook", "Odile"]},
	"clinic": {"name": "clinic", "ask": "Ask the clinic for medicine.", "door": Vector2(97, -32), "bld": "town_dome", "best": ["Sefu", "Mira"]},
	"market": {"name": "market", "ask": "Trade at the market for us.", "door": Vector2(51, -23), "bld": "", "best": ["Odile", "Kaia"]},
	"office": {"name": "office", "ask": "Look for work at the office.", "door": Vector2(74.5, -28.4), "bld": "town_office", "best": ["Kaia", "Odile"]},
}
## the first time someone goes there
const ERRANDS := {
	"cantina": {
		"Kaia": {"say": "A prospector knows a way into the red ledge, and wants a drink to tell us.", "ask": [
			{"t": "Buy the prospector a drink.", "say": "Money well spent. It's on your map.", "cr": 10, "rough": "cave"},
			{"t": "We'll find it ourselves.", "say": "I hoped you'd say that."}]},
		"Rook": {"say": "A hauler went down past the mesa. They say the drive is still good. I put it on your map.", "rough": "wreck"},
		"Mira": {"say": "Two Scour raiders at the back table. They don't know I heard where they camp.", "rough": "scour", "ask": [
			{"t": "Good. Leave them be.", "say": "They'll never know it was us."},
			{"t": "Tell the town guard.", "say": "Rhea didn't say thank you. Rhea nodded. That's a lot.", "town": 2}]},
		"Odile": {"say": "I lost at cards on purpose. Now the bartender owes us a dinner. Here it is.", "got": {"meal": 2}},
		"Sefu": {"say": "Three of them had the same cough. Dust. I showed them how to wet a scarf.", "town": 2},
	},
	"depot": {
		"Kaia": {"say": "Rope. Thirty metres, and none of it shiny.", "got": {"rope": 1}, "cr": 40},
		"Rook": {"say": "Two lamp cells. They were in the wrong box, so I paid for one.", "got": {"cell": 2}, "cr": 8},
		"Mira": {"say": "Filter past its date. I tested it. It's fine, so I paid half.", "got": {"filter": 1}, "cr": 12},
		"Odile": {"say": "They wanted 40 for food and water. We settled on 20.", "got": {"meal": 3, "water": 2}, "cr": 20},
		"Sefu": {"say": "Water, salt and sugar. Half of medicine, and nobody locks it up.", "got": {"water": 2}, "cr": 5},
	},
	"garage": {
		"Kaia": {"say": "I don't know what this is. Kofi couldn't stop looking at it, so I bought it.", "got": {"clamp": 1}, "cr": 10},
		"Rook": {"say": "Kofi has a power coil, barely used. It's a good price. It's also most of our lunch money.", "ask": [
			{"t": "Buy it.", "say": "You won't regret it. Here she is.", "got": {"coil": 1}, "cr": 40},
			{"t": "Not today.", "say": "Next time, then. It'll keep."}]},
		"Mira": {"say": "I traded a recipe for hand cleaner. Kofi cried a little.", "got": {"seal": 1, "fuse": 1}},
		"Odile": {"say": "Door seals. Kofi knew what they were worth, so I paid it.", "got": {"seal": 2}, "cr": 24},
		"Sefu": {"say": "Kofi's hand was infected. It's clean now, and we have fuses we didn't ask for.", "got": {"fuse": 2}, "town": 1},
	},
	"clinic": {
		"Kaia": {"say": "Everyone with a fever drank from the same pool, out west. It's on our map.", "rough": "pool"},
		"Rook": {"say": "I fixed their cold box. They gave me a med kit and called me a gentleman.", "got": {"medkit": 1}, "town": 1},
		"Mira": {"say": "We compared notes on the forest spores. They had it wrong. So did we. They gave me a filter.", "got": {"filter": 1}},
		"Odile": {"say": "I carried crates for an hour. Cheapest med kit I ever bought.", "got": {"medkit": 1}},
		"Sefu": {"say": "They're out of fever medicine and there's a child in bed four. We have one course left.", "ask": [
			{"t": "Give it to them.", "say": "I was hoping. I already know where to find more.", "town": 4, "tag": "child"},
			{"t": "We may need it ourselves.", "say": "Then I'll sit with them tonight. Medicine isn't the only thing that helps."}]},
	},
	"market": {
		"Kaia": {"say": "Somebody walked the north rim before us, and drew it well.", "rough": "mesa", "cr": 5},
		"Rook": {"say": "I sold our old fan belt. I told them it was old. They wanted it more.", "cr": -30},
		"Mira": {"say": "Roots, still with the soil on. Good soil, too.", "got": {"forage": 4}, "cr": 6},
		"Odile": {"say": "A trader offers 60 for our spare tarp. It's a good price. It's also our spare tarp.", "ask": [
			{"t": "Sell it.", "say": "Done. If it rains, we never had this talk.", "cr": -60},
			{"t": "Keep the tarp.", "say": "Good. I'd have worried all night."}]},
		"Sefu": {"say": "Everybody there sells a cure. I bought a second flask.", "got": {"flask": 1}, "cr": 10},
	},
	"office": {
		"Kaia": {"say": "I read the board twice.", "board": true},
		"Rook": {"say": "I signed four forms. One of them says we're allowed to park.", "town": 1},
		"Mira": {"say": "I asked who's missing and who's worried.", "board": true},
		"Odile": {"say": "They charged us twice for the pad. Not any more.", "cr": -45},
		"Sefu": {"say": "The clerk hadn't slept in days. Ivo's asleep now, and our papers are stamped.", "town": 2},
	},
}
## the times after that (one of the lines, and what that place always has)
const AGAIN := {
	"cantina": {"say": ["Same faces, new stories. None of them true. The food's good, though.", "Quiet in there. I brought dinner."], "got": {"meal": 2}, "cr": 10},
	"depot": {"say": ["Food and water. Nothing fancy.", "They know us in there now. Straight to the good shelf."], "got": {"meal": 2, "water": 1}, "cr": 14},
	"garage": {"say": ["Kofi says hello. Kofi also says mind the clutch.", "Bits and pieces. We'll use them."], "got": {"fuse": 1, "clamp": 1}, "cr": 20},
	"clinic": {"say": ["One med kit. They asked after everybody.", "They had one to spare."], "got": {"medkit": 1}, "cr": 25},
	"market": {"say": ["I sold what we were only carrying around.", "A slow day at the stalls. I made it work."], "sell": true},
	"office": {"say": ["I read the board so you don't have to.", "New ink on the board."], "board": true},
}

# ------------------------------------------------------------------ out here
## [his words, item, how many, plural name for the note, who is good at it, seconds of work]
const FIND := {
	"water": ["Fill the water for us.", "", 0, ["Mira", "Sefu"], 6.0],
	"forage": ["Dig up some roots to eat.", "forage", 2, ["Mira", "Sefu"], 9.0],
	"scrap": ["Pick up scrap we can sell.", "scrap", 1, ["Rook", "Odile"], 8.0],
	"sample": ["Chip off a rock sample.", "sample", 1, ["Kaia"], 9.0],
}
const FOUND := {
	"water": {"Kaia": "Cold and clear. I looked upstream first.", "Rook": "Water. I only spilled some of it.", "Mira": "Tested, filtered, tested again. Drink.", "Odile": "Filled everything that holds water.", "Sefu": "Here. Drink before you're thirsty."},
	"forage": {"Kaia": "Roots. There's more where the ground dips.", "Rook": "I dug up dinner. It dug back.", "Mira": "The good kind. Don't eat the red skin.", "Odile": "An armful. That'll do for tonight.", "Sefu": "Bitter, and very good for you."},
	"scrap": {"Kaia": "Hull plate. Somebody's bad day.", "Rook": "Look at that alloy. Kofi'll weep.", "Mira": "Clean, no leaks on it. I checked.", "Odile": "Heavy means it sells.", "Sefu": "Nobody got cut. I'm proud of that part."},
	"sample": {"Kaia": "Look at the banding. Ivo pays for that.", "Rook": "One rock. It's a very nice rock.", "Mira": "Labelled, sealed, dated.", "Odile": "Rock. As ordered.", "Sefu": "It came off in one piece, like a good tooth."},
}
const FOUND_ALL := "Everybody, bring back what you can."
const NO_ROOM := "There's no room left for it, Captain. I left it where it was."
const FIXED := {"ship": {"Rook": "She'll fly sweeter now. I gave the %s most of my love.", "*": "Did the %s. Rook can check it, and Rook will."},
	"wipe": {"*": "She shines. Don't land anywhere for an hour."}}

# ------------------------------------------------------------------ a breather
const SIT_GO := {"Kaia": "Five minutes. I'll take the side with the view.", "Rook": "Oh, that's good. Don't make me get up.", "Mira": "Boots off, everyone. That's an order from me.", "Odile": "Finally.", "Sefu": "Good. Drink something while you sit."}
const SIT_UP := {"Kaia": "Right. Where to?", "Rook": "Up, knees. Up.", "Mira": "That helped.", "Odile": "Ready when you are.", "Sefu": "Everybody looks better. I notice these things."}
const LEAVE_GO := {"Kaia": "An hour off? I'll find the roof with the best view.", "Rook": "I'm going to look at other people's engines.", "Mira": "There's a greenhouse. You won't see me for a while.", "Odile": "Cards. I'll only win a little.", "Sefu": "I'll sit somewhere and do nothing. Thank you."}
const LEAVE_BACK := {"Kaia": "They've a cat that sits on the comms dish. That's the whole report.", "Rook": "Kofi let me hold the big wrench. Good hour.", "Mira": "Somebody here grows tomatoes. In this!", "Odile": "I won. A little.", "Sefu": "I sat. A child showed me a beetle. It was a very good beetle."}
const LEAVE_AT := {"Kaia": Vector2(107.5, 36.5), "Rook": Vector2(155.5, -31.4), "Mira": Vector2(79.4, -46.6), "Odile": Vector2(138, -30.4), "Sefu": Vector2(121.5, -24.5)}

# ------------------------------------------------------------------ a word
const CHAT := {
	"Kaia": {"base": ["Quiet town. I counted four ways out of it. Habit.", "I sleep better when I've walked a place first.", "My feet are fine. Ask Rook about Rook's."], "broke": "I'd still have liked to try that roof.", "saved": "Toby waved at me. I waved back. Look at us, being sociable.", "pump": "You can hear the tower filling. Listen."},
	"Rook": {"base": ["I like it here. Everything is broken in a way I understand.", "The Outrider's pulling left again. I like her for it.", "Good, Captain. Fed, dry, and nobody's shooting."], "broke": "I dream about that door. Good dreams.", "saved": "That door still closes. I checked. Twice.", "pump": "Every time somebody turns on a tap, that's us.", "given": "She named it. Your bolt. It's called \"Backwards\"."},
	"Mira": {"base": ["The air is clean, the soil isn't. Don't lick anything.", "I found three things today I can't name. Best day this month.", "I'm well. Drink some water, and then ask me again."], "broke": "We did it fast. I'll bring Ama a new motor one day.", "saved": "That smell is gone. You did hear me about the smell.", "pump": "It's good water now. I'd drink it, and I'm fussy."},
	"Odile": {"base": ["Everything here has two prices. I like finding the second one.", "I repacked the box. You'll never find anything, but it fits.", "Strong. Bored. Give me something heavy."], "broke": "I owe that door an apology.", "saved": "Straight up and straight down. That's all a door wants.", "pump": "They're giving us the good table at the cantina tonight."},
	"Sefu": {"base": ["You've been standing for two hours. I'm just saying what I see.", "Everyone's healthy. I hardly know what to do with my hands.", "I'm all right. Thank you for asking. People forget to ask the medic."], "broke": "Toby is all right. The door isn't my department.", "saved": "Toby asked who opened the door. I said all of us.", "pump": "Clean water does more than I ever will.", "child": "The child in bed four sat up this morning. I thought you should know."},
}
const HERE := {
	"halden": {"Kaia": "One road in, and everybody watches it.", "Rook": "They mend things here. I respect a town that mends things.", "Mira": "They grow food behind the office. Out here! Go and look.", "Odile": "They count change twice. Honest people do.", "Sefu": "Too much dust, not enough shade. Good people."},
	"water": {"Kaia": "Easy ground to follow. Everything alive walks along water.", "Rook": "Keep the Outrider out of the soft bit and we'll be friends.", "Mira": "Where the reeds grow, you can drink.", "Odile": "I'd put a house here. A small one.", "Sefu": "Cold water. Mind your ankles."},
	"forest": {"Kaia": "I can't see far in here. I don't love that.", "Rook": "Roots. Everywhere, roots. Poor wheels.", "Mira": "Smell that. That's a hundred years of leaves.", "Odile": "Quiet. The good kind.", "Sefu": "The air's kinder here. Breathe slowly."},
	"rock": {"Kaia": "This rock was sea floor once. Look at the lines.", "Rook": "Hard on tyres. Easy on brooms.", "Mira": "There's something living on this stone. Very small, very stubborn.", "Odile": "Don't fall. I'd have to carry you.", "Sefu": "Watch your footing. I packed light."},
	"open": {"Kaia": "Good sight lines. I'd still keep moving.", "Rook": "Flat. The Outrider was made for flat.", "Mira": "It looks empty. It isn't. Crouch down and look.", "Odile": "A lot of nothing. I sleep well in nothing.", "Sefu": "Hot. Hats on, please."},
}

# ------------------------------------------------------------------ you take this one (idea 10 of the list he answered)
## in and round Halden: where to, what they say setting off, half way and there, and his two answers
const LEAD := {
	"Kaia": {"to": Vector2(107.5, 36.5), "say": "With pleasure. South, there's a rock I don't believe.", "way": "Watch the sand. It's darker on this side.", "at": "Split clean down the middle. Water did that, freezing and thawing. There's still damp down there.", "ask": [
		{"t": "Show the town.", "say": "They'll name it after you. Ask them not to.", "town": 2}, {"t": "Fill our bottles.", "say": "Our secret spring, then.", "got": {"water": 2}}]},
	"Rook": {"to": Vector2(160.5, -52), "say": "Me? Right. North, past the garage. Try to keep up.", "way": "Hear that? No? Exactly. Good engine, never used.", "at": "That loader hasn't moved in a year. Half its clamps would fit the Outrider.", "ask": [
		{"t": "Ask Kofi for two clamps.", "say": "Best walk I've had all week.", "got": {"clamp": 2}, "cr": 8}, {"t": "Leave it for them.", "say": "Yeah. They may need it more than us.", "town": 1}]},
	"Mira": {"to": Vector2(79.4, -46.6), "say": "Oh, good. The greenhouse. I've wanted to see it since we landed.", "way": "Smell that? Wet soil. Out here!", "at": "Tomatoes, in this. Somebody in Halden knows soil better than I do.", "ask": [
		{"t": "Swap notes with them.", "say": "They're wrong about the lime and right about everything else.", "town": 2}, {"t": "Buy some for the ship.", "say": "Rook isn't allowed near them.", "got": {"meal": 2}, "cr": 5}]},
	"Odile": {"to": Vector2(52, -22), "say": "The market. Walk behind me and look poor.", "way": "Never look at the thing you want.", "at": "See how they stack? The heavy ones are on top. That falls on somebody today.", "ask": [
		{"t": "Fix it for them.", "say": "There. Heavy low, light high. Like a ship.", "town": 3}, {"t": "Tell them how.", "say": "They're arguing. That means they're listening.", "town": 1}]},
	"Sefu": {"to": Vector2(146.4, 8.4), "say": "Slowly, then. East, where the children play.", "way": "You're holding your left shoulder, Captain. I'm only saying.", "at": "That tap drips, and the puddle never dries. In a week it's full of biting flies, and then I have patients.", "ask": [
		{"t": "Fix the tap.", "say": "The best medicine is a washer that costs nothing.", "town": 3}, {"t": "Warn the parents.", "say": "They will watch it. People listen when it's their own.", "town": 1}]},
}
## anywhere else: a place worth the walk. %s = its name
const LEAD_KNOWN := {"Kaia": "This way. %s looks different when you're not in a hurry.", "Rook": "Come on. %s, and I pick the pace.", "Mira": "%s. I never got a proper look last time.", "Odile": "Follow me. %s, and no shortcuts.", "Sefu": "%s, then. We walk, we don't run."}
const LEAD_NEW := {"Kaia": "I've been watching a spot out %s. Let me show you.", "Rook": "Something's out %s. Can't say what. Come on.", "Mira": "The birds keep going %s. I want to know why.", "Odile": "%s. Trust me on this one.", "Sefu": "A walk, %s. I think it'll do us good."}
const LEAD_WAY := {"Kaia": "Not far now. Keep left of the soft ground.", "Rook": "Still with me? Good.", "Mira": "Mind the small plants. They were here first.", "Odile": "Breathe. We've got all day.", "Sefu": "You're keeping up well."}
const LEAD_AT := {"Kaia": "There. Worth it, wasn't it?", "Rook": "Told you. I mean, I didn't. But I thought it.", "Mira": "Oh. Look at that.", "Odile": "Here we are. Sit if you want to.", "Sefu": "There. That's better than any pill I carry."}
const LEAD_END := {"Kaia": "All yours again, Captain.", "Rook": "Back to you. That was fun.", "Mira": "I'll fall in behind you.", "Odile": "Your turn.", "Sefu": "After you, Captain."}

# ------------------------------------------------------------------ a favour
const FAVOUR := {
	"call": "Captain, got a second? It's nothing. Well, it's a small thing.",
	"start": {"say": "My girl keeps a bolt from every place I land. Would you pick one here? I always choose boring ones.", "ask": [
		{"t": "I'll find a good one.", "go": "yes"}, {"t": "How many does she have?", "go": "many"}, {"t": "Not today.", "go": "no"}]},
	"many": {"say": "Thirty-one. They all have names. Number nine is \"Captain\". I didn't choose that.", "ask": [
		{"t": "Then thirty-two had better be good.", "go": "yes"}, {"t": "Not today.", "go": "no"}]},
	"yes": "Kofi's garage has a jar of them. Thank you. Really.",
	"no": "No problem. She'll get a boring one.",
	"kofi": "A bolt for a little girl? Take the left-handed one. It screws in backwards.",
	"fetched": "And Kofi sent a left-handed bolt along. For a little girl, Kofi said.",
	"given": "Left-hand thread! She's going to ask me about it for a month.",
}
