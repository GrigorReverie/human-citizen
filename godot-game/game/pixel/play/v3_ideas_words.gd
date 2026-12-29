class_name V3IdeasWords
extends RefCounted
## Every word of the crew's plans (V3Ideas holds the rules). Written for the tappable mock-up Grigor tried on 12-29
## ("Crew plans, alone and in pairs" picked for the game); change lines here.
##   talk    what the town person says first, with his replies: {t words, go next step, need who must be there,
##           done problem already solved, tag why the reply is there}
##   plans   one person's plan: say, min game minutes, cr credits, not [who, their worry], good / bad what comes of it
##           (told afterwards, never before), tag what the town remembers, town standing, after [who, their line];
##           no = honestly no plan of their own
##   pairs   two people's plan together, by who puts it (key: both names, in ORDER)

const ORDER := ["Kaia", "Rook", "Mira", "Odile", "Sefu"]
## the one he did not pick: they never sulk (Grigor 12-24 "We are a tight-knit crew")
const FAIR := {"Kaia": "Fair enough. I'll watch the road.", "Rook": "Fair. I'll hold the light.", "Mira": "All right. Shout if it smells odd.", "Odile": "Your call. I'll clear some space.", "Sefu": "Understood. I'll be close."}

const PROBLEMS := {
	"door": {"title": "The depot door is stuck and Toby is hurt inside", "call": "Captain! Over here!", "from": "ama",
		"talk": {
			"start": {"who": "ama", "say": "A shelf came down on Toby. The roller won't move, and the side door is bolted from the inside.", "replies": [
				{"t": "We'll get Toby out.", "go": "huddle"},
				{"t": "Can Toby talk?", "go": "talk"},
				{"t": "Is the leg pinned?", "go": "leg", "need": "Sefu", "tag": "Sefu is here"},
				{"t": "Not now.", "go": "end"}]},
			"talk": {"who": "ama", "say": "Yes. Mostly swearing. That's good, isn't it?", "replies": [
				{"t": "It's very good. Stand back.", "go": "huddle"},
				{"t": "Not now.", "go": "end"}]},
			"leg": {"who": "ama", "say": "Under the knee, and it's gone cold.", "replies": [
				{"t": "Sefu?", "go": "leg2"}]},
			"leg2": {"who": "Sefu", "say": "Cold means the blood isn't getting past. Half an hour is fine. Two hours is not.", "flag": "leg", "replies": [
				{"t": "Then let's move. Ideas?", "go": "huddle"}]},
		},
		"plans": {
			"Rook": {"say": "Pry bar under the lip and my whole back behind it. Five minutes. You won't have a door after.", "min": 5, "not": ["Sefu", "If the shelf shifts, it shifts onto Toby."], "good": ["Toby is out"], "bad": ["The door is wrecked"], "tag": "broke", "town": 1, "after": ["ama", "You saved Toby. You also owe me a door."]},
			"Kaia": {"say": "There's a vent on the roof. I go in, I slide the bolt, we use the side door like civilised people.", "min": 15, "not": ["Odile", "That roof is old sheet. I'd want a rope on you."], "good": ["Toby is out", "The door still works"], "bad": ["Kaia came down hard"], "tag": "saved", "town": 2, "after": ["Kaia", "The roof held. Most of it. I'm fine."]},
			"Odile": {"say": "You don't pull a door like that, you lift it. Two crates, two bars, and it comes up straight.", "min": 25, "not": ["Sefu", "Twenty-five minutes is a long time under a shelf."], "good": ["Toby is out", "The door still works"], "bad": ["Toby has to rest"], "tag": "saved", "town": 2, "after": ["Odile", "Straight up. She'll close tonight, too."]},
			"Mira": {"say": "Smell that? The motor is burning. I can cut the power, but somebody else has to move the door.", "no": true},
			"Sefu": {"say": "I can keep Toby awake through the gap. I can't lift a door.", "no": true},
		},
		"pairs": {
			"Kaia Rook": {"by": "Kaia", "say": "I take a strap in through the vent. Rook pulls the shelf off from out here. Then I slide the bolt.", "min": 12, "good": ["Toby is out", "The door still works"], "tag": "saved", "town": 3, "after": ["Rook", "One pull. Kaia didn't even drop the strap."]},
			"Rook Mira": {"by": "Rook", "say": "Mira kills the motor and I free the chain by hand. The door rolls up like new.", "min": 10, "good": ["Toby is out", "The motor is fixed too"], "tag": "saved", "town": 3, "after": ["ama", "It hasn't rolled that smooth in ten years."]},
			"Rook Odile": {"by": "Odile", "say": "I set the bars, Rook gives me the muscle. Slow and dead straight.", "min": 14, "good": ["Toby is out", "The door still works"], "tag": "saved", "town": 2, "after": ["Odile", "He can be gentle. Don't tell anyone."]},
			"Rook Sefu": {"by": "Sefu", "say": "Rook pulls, but only when I say. I'll have a hand on Toby the whole time.", "min": 8, "good": ["Toby is out and unhurt"], "bad": ["The door is wrecked"], "tag": "broke", "town": 2, "after": ["Sefu", "He stopped every time I said stop. That's rarer than you think."]},
			"Kaia Mira": {"by": "Mira", "say": "Kaia goes in with my mask on. She pulls the fuse, then the bolt. No smoke, no hurry.", "min": 13, "good": ["Toby is out", "The fire never started"], "tag": "saved", "town": 3, "after": ["Kaia", "The fuse box was already warm. Mira was right."]},
			"Kaia Odile": {"by": "Odile", "say": "Kaia trusts my rope and I don't trust that roof. In through the vent, bolt open, done.", "min": 12, "good": ["Toby is out", "The door still works"], "tag": "saved", "town": 2, "after": ["Kaia", "The roof did give. The rope didn't."]},
			"Kaia Sefu": {"by": "Sefu", "say": "Kaia drops in and I talk her through the leg. Toby is splinted before the door even opens.", "min": 16, "good": ["Toby will walk tomorrow", "The door still works"], "tag": "saved", "town": 3, "after": ["Sefu", "Kaia's splint is better than some doctors'."]},
			"Mira Odile": {"by": "Odile", "say": "I lift it a hand. Mira cuts the power through the gap. Then we take it all the way up.", "min": 20, "good": ["Toby is out", "The fire never started"], "tag": "saved", "town": 3, "after": ["Mira", "One more minute and that motor would have caught."]},
			"Mira Sefu": {"by": "Sefu", "say": "Toby would be the best cared-for person behind a shut door. We need somebody who moves doors.", "no": true},
			"Odile Sefu": {"by": "Sefu", "say": "Odile lifts it a hand and I crawl under. I treat Toby on the floor while she does the rest.", "min": 18, "good": ["Toby will walk tomorrow", "The door still works"], "tag": "saved", "town": 3, "after": ["ama", "Your medic crawled under a hanging door. For Toby."]},
		}},
	"pump": {"title": "The water pump has stopped", "call": "Captain, a minute?", "from": "wenna",
		"talk": {
			"start": {"who": "wenna", "say": "The tower isn't filling. We have water until tonight, then we don't.", "replies": [
				{"t": "We'll look at it.", "go": "huddle"},
				{"t": "When did it stop?", "go": "when"},
				{"t": "We got Toby out. We'll get this.", "go": "toby", "done": "door", "tag": "You helped Toby"},
				{"t": "Not now.", "go": "end"}]},
			"when": {"who": "wenna", "say": "It didn't stop. It got slower every day for a month. Then it stopped.", "flag": "slow", "replies": [
				{"t": "Slower every day. Mira?", "go": "slow", "need": "Mira", "tag": "Mira is here"},
				{"t": "Let me ask my crew.", "go": "huddle"}]},
			"slow": {"who": "Mira", "say": "Slow like that is limescale. It's chalk out of the water, the same as in a kettle. It can be dissolved.", "flag": "lime", "replies": [
				{"t": "Good. Who has a plan?", "go": "huddle"}]},
			"toby": {"who": "wenna", "say": "I heard. Take what you need from the depot, then. I'll square the price with Ama.", "flag": "cheap", "replies": [
				{"t": "Who has a plan?", "go": "huddle"}]},
		},
		"plans": {
			"Rook": {"say": "The pump is seized. I strip it, clean it and put it back. I've done it in the dark.", "min": 40, "not": ["Mira", "And the water that seized it is still coming."], "good": ["The town has water"], "bad": ["The scale will be back one day"], "tag": "patch", "town": 1, "after": ["Rook", "Runs sweet. For now. Mira will tell you about the \"for now\"."]},
			"Mira": {"say": "It's full of scale. I can soak it clean, but it has to sit overnight.", "min": 960, "not": ["Odile", "Then the town is dry tonight."], "good": ["The pump is like new"], "bad": ["The town had a dry night"], "tag": "fixed", "town": 1, "after": ["wenna", "It was a long night. But look at it run."]},
			"Odile": {"say": "The depot has a spare. Let me do the talking and don't look impressed.", "min": 20, "cr": 220, "not": ["Rook", "Two hundred and twenty, for a thing I can fix?"], "good": ["The town has water"], "tag": "fixed", "town": 2, "after": ["Odile", "They started at three hundred."]},
			"Kaia": {"say": "I can listen along the pipe and find where it's choking. Somebody else has to unchoke it.", "no": true},
			"Sefu": {"say": "I'll go door to door and see who's short of water. It helps, but it isn't a pump.", "no": true},
		},
		"pairs": {
			"Kaia Rook": {"by": "Kaia", "say": "I walk the pipe until it sounds wrong. Rook opens it there, not here. One hole, one fix.", "min": 35, "good": ["The town has water", "A cracked pipe found and mended"], "tag": "fixed", "town": 3, "after": ["Rook", "I'd have stripped the wrong end. Twice."]},
			"Rook Mira": {"by": "Mira", "say": "Vinegar from the cantina eats the scale. Rook turns it by hand while it works. No waiting for morning.", "min": 30, "cr": 10, "good": ["The town has water", "The pump is like new"], "tag": "fixed", "town": 3, "after": ["Rook", "I smell like a salad. It works."]},
			"Rook Odile": {"by": "Odile", "say": "I borrow the spare. Rook fits it, mends the old one, and we hand the spare back.", "min": 45, "good": ["The town has water", "It cost nothing"], "tag": "fixed", "town": 3, "after": ["Odile", "Borrowed. The most beautiful word in trade."]},
			"Rook Sefu": {"by": "Rook", "say": "The seal is thinner than skin. Sefu has the hands for it and I have the pump.", "min": 35, "good": ["The town has water", "The leak is gone"], "tag": "fixed", "town": 2, "after": ["Sefu", "It's a heart valve with worse manners."]},
			"Kaia Mira": {"by": "Kaia", "say": "Mira tastes, I map. We find where the chalk gets in and move the intake to clean water.", "min": 90, "good": ["The town has water", "It will never clog again"], "tag": "fixed", "town": 4, "after": ["wenna", "You didn't fix the pump. You fixed the water."]},
			"Kaia Odile": {"by": "Kaia", "say": "There's an old survey well under that sand. I can find it, and Odile can rig it.", "min": 60, "good": ["Halden has a second well"], "bad": ["The pump is still broken"], "tag": "well", "town": 3, "after": ["Odile", "Rope, bucket, cold water. No motor to break."]},
			"Kaia Sefu": {"by": "Kaia", "say": "We'd find the leak and feel terrible for it. Put one of us with somebody who fixes things.", "no": true},
			"Mira Odile": {"by": "Odile", "say": "Mira soaks the pump overnight. I carry water over from our own tanks, so nobody goes dry.", "min": 960, "cr": 30, "good": ["The pump is like new", "Nobody went thirsty"], "tag": "fixed", "town": 4, "after": ["wenna", "You gave us your own water. People noticed."]},
			"Mira Sefu": {"by": "Sefu", "say": "We make the creek water safe to drink. Sand, charcoal, a rolling boil. Then Mira has the night for the pump.", "min": 960, "good": ["The pump is like new", "The town can clean its own water now"], "tag": "fixed", "town": 4, "after": ["Sefu", "I taught six people. They'll teach the rest."]},
			"Odile Sefu": {"by": "Odile", "say": "I ask the price. Sefu mentions who will be thirsty. Then I ask the price again.", "min": 25, "cr": 70, "good": ["The town has water", "The spare for a third of the price"], "tag": "fixed", "town": 2, "after": ["Sefu", "I only told the truth. She did the pausing."]},
		}},
}
