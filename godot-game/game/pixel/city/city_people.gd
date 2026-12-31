class_name CityPeople
extends RefCounted
## Who is about in the Old Market street and in the house of the Low Kettle. A kit is one whole person in the form RoadKits and
## TalkKits use (their talk is V3Tales' script), plus where they are:
##   lv      "" in the street (at = street metres, x east, y north), or the storey (at = x, z round the house's middle)
##   face    which way they look: x east, z south
##   rounds  [[x, y, face x, face z], ...] in the street: they go from one to the next
const KITS := [
	{"id": "oda", "name": "Oda", "role": "Cook", "look": "c4", "old": true, "lv": "0", "at": [3.3, 1.3], "face": [-1, 0.1], "seen": "Everybody. They all eat.",
		"pass": ["Sit or stand, but don't hover.", "Bowl's six. Talk's free, till it's busy.", "Mind the third stool. It remembers people."], "text": """
# {me}
= Your money still boils water. That's all I'll say. | Sit down. You look thin when you're sorry.
> [!met] You're new. New people stand there and read the wall. There's no menu on the wall. There's noodles.
~ My mother ran this kettle, and the street was a metre lower. They keep paving it. One day I'll serve out of the window, upstairs.
~ The clinic upstairs drips when Sefa washes. I put a pot under it. It's not in the soup. Before you ask.
^ Still here. Good. An empty room's bad for the broth.
* Who lives in this house? -> {me}_house
* Why is it called the Low Kettle? -> {me}_low
? [!{me}_door] heart 3 | What's under the stairs? | That back door gets more visitors than the clinic. | You put two bowls aside. Nobody took them to a table. -> {me}_no {me}_visit {me}_bowls
@ Ask what goes on below
< Eyes on your bowl, not on my stairs.
. Good soup.

# {me}_house
> Me. Sefa on one, with her needles. Two rooms and a radio on two. And the roof belongs to whoever's washing is up there first.
. A full house.

# {me}_low
> You step down to come in. That's the joke. When the street was lower you stepped up, and it was called the Kettle.
. I'll watch my step.

# {me}_no
> Potatoes.
. Of course.

# {me}_visit
> People get lost. It's a dark stair. Varr has a good memory for people who get lost, that's all I know about it.
! set {me}_door 1
. I have a good sense of direction.

# {me}_bowls
> ... You notice things. One's for Varr, one's for whoever's come through that week. I don't ask, and they always wash the bowl. Tell him Oda says you can sit.
! set {me}_door 1; mem 8 You noticed the two bowls
. I'll tell him.
"""},
	{"id": "rusk", "name": "Rusk", "role": "Porter", "look": "b1", "lv": "0", "at": [-1.5, -1.6], "face": [1, 0], "seen": "I saw the bottom of this glass. Twice.",
		"pass": ["Eleven crates. Up the ramp. By hand.", "My knees know what floor I'm on."], "text": """
# {me}
= I carry things. I don't have to carry you. | All right. Everybody's allowed a bad day.
> [!met] Know what's heavy? A bag of nothing. They had me carry sealed boxes off the elevator all morning, and not one of them rattled.
~ They say there'll be a train down to the port. They said it to my father. He's still waiting on the platform, in a way.
~ I like it here. She doesn't talk to you till you've eaten.
^ Mm.
* Sealed boxes, and empty? -> {me}_box
. Rest your knees.

# {me}_box
> Not empty. Quiet. There's a difference, you learn it in your back. Tarn paper on them, but Tarn's people wear better boots than the ones who signed.
! set {me}_boxes 1
. I'll keep that in mind.
"""},
	{"id": "sefa", "name": "Sefa", "role": "Medic", "look": "b4", "lv": "1", "at": [1.9, 3.5], "face": [-0.5, -1], "seen": "Two stitches, one tooth, one liar. A quiet morning.",
		"pass": ["Is it bleeding? Then it can wait its turn.", "Don't lean on that. It's sterile. It was."], "text": """
# {me}
= I'll still sew you up. I'll just use the thick thread. | Apology's noted. Roll up your sleeve.
> [!met] Chair on the left if it's yours, chair on the right if you're only holding somebody's hand.
~ That lamp was a landing light. The bed's out of a freighter. The needles are new, and that's the only thing I'll swear to.
~ They've got a hospital at the top of the hill, with a fountain. I trained there. The fountain's lovely.
^ Something else hurting?
* You trained up the hill? -> {me}_hill
* Who are all these people waiting? -> {me}_wait
. Thank you, doctor.

# {me}_hill
> Four years. Then a man came in with no papers and a broken hand, and they gave him a form. He couldn't hold the pen. I walked down here with him, and I'm still here.
! set {me}_hill 1; mem 6 You asked why she came down
. They lost a good one.

# {me}_wait
> Anyone the hill sends a form to. You're no citizen yet either, by the look of your boots. Get your papers before you get sick, that's my advice, and it's free.
. I'll start with the papers.
"""},
	{"id": "tilde", "name": "Tilde", "role": "Settler", "look": "c3", "old": true, "lv": "1", "at": [-6.1, 2.6], "face": [1, 0.2], "seen": "I've been in this chair. Ask the plant.",
		"pass": ["There's a queue. It's me.", "I'm after nobody. I'm just early."], "text": """
# {me}
= I'm not talking to you, I'm waiting. | Well. It passes the time.
> [!met] I'm not ill. I come for the chair. It's the only one in the street that doesn't cost a bowl of noodles.
~ She waters those plants with the tea nobody finishes. That's why they look nervous.
~ Forty years on this street, and it's the first year I've had to look up to see the sky. They keep building on top of each other.
^ I'm still early.
. Keep the chair warm.
"""},
	{"id": "ilka", "name": "Ilka", "role": "Mechanic", "look": "d2", "lv": "2", "at": [4.4, 1.1], "face": [-1, 0], "seen": "I hear more than I see. Two ships down since noon, one of them limping.",
		"pass": ["Shh. That one's nearly singing.", "Step over the wire. No, the other wire."], "text": """
# {me}
= You break it, you've bought it. You've broken it. | Fine. Hold this. No, by the red end.
> [!met] Don't touch the blue one, it bites. You can touch any of the others. They only bite sometimes.
~ This was a harbour set. It still thinks there's a sea. At night it says so.
~ My neighbour rents a room with a hole in the roof. The hole's free.
^ Did you hear that? No. Nor did I. That's the trouble with it.
* What do you listen to? -> {me}_ear
? [!{me}_fix] mech 3 | Have you tried hitting it? | Your earth's loose, back there. | It isn't the coil. You've two sets on one wire, and they hear each other. -> {me}_hit {me}_earth {me}_two
@ Help her with the harbour set
< It hums. I've changed everything in it but the box.
. Good hunting.

# {me}_ear
> The port tower, mostly. They're bored, so they talk. A big one's due, too big to come down. So it'll wait up there on the tether and we'll all pretend we can't see it.
. A big one.

# {me}_hit
> That's how I got it.
. Fair enough.

# {me}_earth
> So it is! It still hums. But it hums a tone lower, and I like that better.
! mem 4 You found a loose wire
. Glad to help.

# {me}_two
> They hear each ... oh, you clever thing. All winter! They've been keeping each other company. I almost don't want to part them.
! set {me}_fix 1; mem 12 You heard two radios talking to each other
. Leave them one evening a week.
"""},
	{"id": "benno", "name": "Benno", "role": "Drifter", "look": "a3", "lv": "2", "at": [-4.3, -1.4], "face": [0.6, 1], "seen": "Three kids, one towel. I count them in and out.",
		"pass": ["Quiet as you can. One's asleep. I think it's the youngest.", "It's laundry day. It's always laundry day."], "text": """
# {me}
= Not in here, please. Not where they sleep. | All right. Whisper it.
> [!met] It's two beds and four of us, so somebody's always standing up. Today it's me.
~ We came down the elevator with one bag. The bag's a lamp now. I made it into a lamp.
~ Their mother's on the night shift at the pumps. We wave from the roof. She says she can see it. She can't, but she says it.
^ Mind the line. That's the good shirt.
* Is there work here? -> {me}_work
. I'll go quietly.

# {me}_work
> There's work. There's no papers, so there's half the pay. I'll be a citizen in two years and one month. I've drawn it on the wall, by the door, with the kids' heights.
. Two years and one month.
"""},
	{"id": "varr", "name": "Varr", "role": "Trader", "look": "c1", "lv": "c", "at": [-0.4, -1.75], "face": [0, 1], "seen": "Nobody's been here. Including you.",
		"pass": ["You came down the potato stairs.", "Put it on the table. We'll both look at it."], "text": """
# {me}
= We had an arrangement. You bent it. | Then we'll make a new one. It'll be a little dearer.
> [!met & oda_door] Oda let you by. Then you may sit. I buy what the port doesn't want to have lost.
> [!met] That's a long stair to come down by mistake. Well. I buy what the port doesn't want to have lost.
~ They built this street on top of the last one. That boarded door goes to it. There are still shop signs down there.
~ People think I'm hiding. I just don't like paying for daylight.
^ Something for the table?
* Where does the boarded door go? -> {me}_door
* [rusk_boxes] Somebody's bringing quiet boxes off the elevator. -> {me}_boxes
. I was never here.

# {me}_door
> The old street. Then the drains, then the tram that never opened, then the foot of the elevator, if you're thin and patient. I boarded it up because things kept coming in. Mostly air. Mostly.
! set {me}_under 1
. Mostly.

# {me}_boxes
> ... Quiet ones. With good paper and bad boots. Now that's worth a chair. When you hear where they were carried to, come down here before you go anywhere else.
! set {me}_boxes 1; mem 10 You told him about the quiet boxes
. I'll listen.
"""},
	{"id": "gant", "name": "Gant", "role": "Drifter", "look": "a4", "old": true, "lv": "c", "at": [-4.9, -2.7], "face": [0.4, 1], "seen": "I don't see. I stand.",
		"pass": ["Hands where they are. That's fine.", "Up's that way."], "text": """
# {me}
= No. | ... No. But thanks.
> [!met] You're all right to go in. I'd have said if you weren't.
~ I used to be a schoolteacher. It's the same job. You stand by the door.
~ The still's not mine. The still's nobody's. If it bubbles, step left.
^ Hm.
. Good evening.
"""},
	{"id": "hanne", "name": "Hanne", "role": "Trader", "look": "c2", "lv": "", "at": [-18.2, -7.0], "face": [0, -1], "seen": "Everyone walks past. Then they come back for the plums.",
		"pass": ["Two for one, if you take the ugly ones.", "They came down this morning. They're still surprised."], "text": """
# {me}
= You squeezed it, and you put it back. I saw. | Take the bruised one. We're even.
> [!met] That's real fruit. Go on, smell it. People do. I don't charge for the smell, I just look hurt.
~ Grown up on the tether, picked yesterday. It's never touched the ground. Imagine that, and then you end up here.
~ The cloth on the left's my wedding dress. It keeps the sun off better than he did.
^ You're blocking the plums.
. They do smell good.
"""},
	{"id": "moss", "name": "Moss", "role": "Cook", "look": "d1", "lv": "", "at": [2.6, -6.3], "face": [0, -1], "seen": "A cat. Then the same cat, with my fish.",
		"pass": ["Hot, hot, mind your sleeve!", "It's meat. It's a kind of meat."], "text": """
# {me}
= I remember you. The coals remember you. | One skewer says it's forgotten.
> [!met] Don't ask what it is. Ask what it's in. Honey, salt and nine hours.
~ Oda does the wet and I do the dry. We haven't spoken since the spring. I send her a skewer every night. She sends the stick back.
~ If you hear a bell, move. That's not mine, it's the water cart, and it doesn't have brakes.
^ Another? You've got the look.
. Smells like trouble.
"""},
	{"id": "perrin", "name": "Perrin", "role": "Carrier", "look": "a1", "lv": "", "at": [-6.5, 3.4], "face": [0, 1], "rounds": [[-6.8, 2.6, 0, 1], [16.5, 2.4, 0.3, 1], [30, -2.4, -1, 0], [10.2, -2.8, 0, -1], [-22.5, 1.8, 1, 0]], "seen": "Seven doors since breakfast. Nobody's home and everybody's shouting.",
		"pass": ["Late, late, late.", "Is this number nine? There's three number nines."], "text": """
# {me}
= I've got your parcel. I've had it for a week. | It's a bit flat now. Sorry.
> [!met] Quick, are you number nine? No. Nobody's number nine.
~ They number the houses in the order they were built. So it goes four, thirty, eleven, two. I dream about it.
~ That scooter's been mended with a spoon. It runs better than the one they give you on the hill.
^ Walk with me, if you can walk fast.
. Try the roof.
"""},
	{"id": "quill", "name": "Quill", "role": "Settler", "look": "a2", "lv": "", "at": [14, 3.0], "face": [0, 1], "rounds": [[14, 2.8, 0, 1], [-16.6, -3.6, 0, 1], [23, 2.6, 1, 0.3], [0.8, -3.8, 0.4, 1]], "seen": "They paved it again. Look. You can see last year sticking out.",
		"pass": ["Careful, that slab rocks.", "I had a garden there. That was four roofs ago."], "text": """
# {me}
= I'd cross the street, but look at it. | Come on then. Mind the puddle.
> [!met] That puddle's older than you. They've paved round it twice. I think they're afraid of it.
~ I'm out for salt. I've been out for salt since noon. You can't walk down this street, you can only be stopped along it.
~ The posters go on top of the posters. My cousin scraped a corner once, and there was a whole election down there.
^ I'm really only out for salt.
. Good luck with the salt.
"""},
]


static func person(k: Dictionary) -> Dictionary:
	var look: String = k["look"]
	var older: int = PlaceFolk.OLDER.get(look, 0)
	return {"id": k["id"], "name": k["name"], "role": k["role"], "group": "Old Market", "place": "", "kit": k, "wear": look, "home": "tessaly",
		"face": PlaceFolk.LOOKS.find(look) * 2 + (older if k.get("old", false) else 1 - older), "script": String(k["text"]).replace("{me}", k["id"])}
