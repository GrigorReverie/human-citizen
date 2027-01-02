class_name RoadKits
extends RefCounted
## Whom he runs into between the towns (Grigor 12-31: "random encounters on the road or in the open world. Sometimes they are
## broken down and need help too"). A kit is one whole person, like a town's TalkKits: who they are, what they sit in or what
## stands around them, and their talk in V3Tales' form. V3Encounters decides when and where he meets them. A new encounter is a
## new kit; nothing else knows any of these names.
##
##   ride    a round of Traffic: that pickup or truck is theirs, wherever it goes. It breaks down before he gets there.
##           none = on foot in the open, with `props` round them ([piece, x, z] from where they stand)
##   trouble one entry for each time it can break down, the last one again and again: {fx: "steam" or "", at: "front", "side" or
##           "back" (where they stand and work), s: seconds to put right, part: what it is (VehicleCare.PARTS), if he can mend it with his own hands}
##   home    the town they belong to: what he does for them is heard there first
##   land    regions of the wide land they turn up in ([] = anywhere)
##   pay     credits when it runs again. gift: [item, n]
##   done    what they call out when it runs    by: when they drive past him later    held: when he stands in their way
##
## In the talk: {me}_st is "broke" while they need him, {me}_n is how many times he has found them like this. The effect
## "ev fix" sets to work once the window closes, "ev mark <place>" puts a place on his map, "ev off" = they go their way.
## "rover" holds when his rover stands close enough for a rope or a cable.

const KITS := [
	{"id": "huck", "name": "Huck", "sex": "m", "role": "Carrier", "look": "a1", "home": "halden", "ride": "p_crates", "pay": 60, "seen": "Only saw my own steam all day. Try the gate.",
		"trouble": [{"fx": "steam", "at": "front", "s": 9, "part": "radiator"}, {"fx": "", "at": "back", "s": 8}],
		"pass": ["Mind, she's hot.", "Look who it is.", "My favourite pair of hands!"],
		"done": ["Hear that? That's a cough. A cough's alive.", "Strapped. If I lose one now, it wanted to go."], "by": "Still running, Captain! Still ugly!", "held": "I've got eggs on board! I think they're eggs!", "text": """
# {me}
= I can fix it myself. I can't, but I'd sooner. | Fine. Two hands are two hands.
> [{me}_n=1 & !{me}_a] That's not smoke, it's steam. I've been telling myself the difference for an hour.
> [{me}_n=1] Still steaming. I sang to it. That made it worse.
> [{me}_n=2 & !{me}_b] You again! It isn't the engine, I'll have you know. The strap let go and I've got crates in the back lying on crates. !! set {me}_b 1
~ One of these days we'll meet somewhere with chairs.
~ I had a cousin with a bicycle. I laughed at him. I think about that.
^ Go on, I'm not driving anywhere.
- [has:coolant & {me}_st=broke & !{me}_n=2] I carry coolant. Have a can. -> {me}_can
< She's boiled dry, and I've drunk what I had.
- [has:water & !has:coolant & {me}_st=broke & !{me}_n=2] Pour this in. It's only water. -> {me}_water
< She's boiled dry. There was a bottle, and I drank it.
? [{me}_st=broke & !{me}_n=2] mech 2 | Did you kick it? | Let it cool, then look at the hose. | It's the cap. It never sealed. Give me your belt. -> {me}_kick {me}_hose {me}_cap
@ Find out why it boils
+ Rook | Rook, why does she boil? | Cap's gone soft. She's been spitting since breakfast. Two minutes, and don't stand there.
- [{me}_n=2 & {me}_st=broke] Take that end. We'll lift them back. -> {me}_lift
* What are you carrying? -> {me}_load
. Good luck with her.

# {me}_can
> A whole can? For me? You could sell that in the salt for a week's food. ... You'd better do it before I say so again.
! take coolant 1; mem 12 You gave him your coolant; ev fix
. Stand back from the cap.

# {me}_water
> Drinking water, in her. She's never had it so good. It'll get me to a town, and that's all I ask of anything.
! take water 1; mem 10 You gave his truck your water; ev fix
. Slowly, or she'll crack.

# {me}_kick
> Twice. It's how I know it's not the tyre.
. Fair enough.

# {me}_hose
> Cool, he says. It's a desert. ... No, you're right, it's wet along here. If we turn it round, the hole's on top. Give me a hand?
! mem 6 You found the split hose; ev fix
. Hold it tight.

# {me}_cap
> My belt? ... It fits. It FITS. Eleven years I've been buying hoses.
! mem 10 You cured his truck with his own belt; ev fix
. Hold your trousers up and turn the key.

# {me}_lift
> On three. My three, not yours. The one that rattles goes on top.
! mem 8 You put his load back; ev fix
. Mind your back.

# {me}_load
> Crates. I don't look. The day I looked it was forty left boots, and I worried about it all the way home.
! set {me}_boots 1
. I'd worry too.
"""},
	{"id": "calla", "name": "Calla", "sex": "w", "role": "Water seller", "look": "c2", "home": "w_saltworks", "ride": "p_drums", "pay": 40, "gift": ["water", 2], "seen": "Everyone comes to me sooner or later. Not that one, not yet.",
		"trouble": [{"fx": "", "at": "side", "s": 10, "part": "tyre"}, {"fx": "steam", "at": "front", "s": 9, "part": "radiator"}],
		"pass": ["Water? It's fair priced.", "You look dry.", "For you, the cold barrel."],
		"done": ["Up she comes. Look at that. Round again.", "Quiet. I'd forgotten she could do quiet."], "by": "Drink something, Captain! You look like a raisin!", "held": "Six full drums and no brakes to speak of, love. I'd move.", "text": """
# {me}
= Not from you. I'll sit here and evaporate first. | Well. The tyre hasn't got any pride, so why should I.
> [{me}_n=1 & !met] Six hundred litres of water on the back, and I've been beaten by a hole the size of a pea.
> [{me}_n=1] The tyre's no rounder. I've checked.
> [{me}_n=2 & !{me}_b] Now she's boiling. A water truck. Boiling. Go on, laugh, I've finished. !! set {me}_b 1
~ Sell water long enough and you learn who shares.
~ The jack's gone down that hole. I heard it land. It took a while.
^ Yes, love?
- [{me}_n=1 & {me}_st=broke & rover] My rover can hold her up while you change it. -> {me}_rover
< The jack sinks. All I need is something that doesn't.
- [{me}_n=1 & {me}_st=broke & !rover] We could roll off two drums first. Then lift. -> {me}_drums
< The jack sinks. She's too heavy and the ground's too soft.
? [{me}_n=2 & {me}_st=broke] wits 3 | You could pour some in. | You've got water. | Which drum haven't you paid for? Use that one. -> {me}_pour {me}_got {me}_unpaid
@ Get her to use her own water
* Who buys water out here? -> {me}_who
. Keep your head covered.

# {me}_rover
> That thing with the legs? Oh, I like that. Nose under the sill, there. If you scratch her I won't notice, that's how she looks.
! mem 9 Your rover held her truck up; ev fix
. Tell me when.

# {me}_drums
> Two drums, then lift. You've done this for a living, haven't you. ... You take the blue one. It's the heavy one.
! mem 9 You rolled her drums off and on again; ev fix
. Of course it is.

# {me}_pour
> That's eight credits a litre you're pouring, in the salt. ... No. No, I'd rather push.
. It was a thought.

# {me}_got
> I've got SOMEBODY'S water. There's a difference, and it's called a receipt. ... One jug, then. If you say you saw it spill.
! mem 4 You agreed it spilled; ev fix
. It spilled. I saw it.

# {me}_unpaid
> The Guild's drum. Oh, you're a wicked one. It evaporates something terrible, doesn't it, on a day like this.
! mem 12 You thought of the Guild's drum; tie marlo 1; ev fix
. Terrible. Write it down.

# {me}_who
> The salt men, mostly. They dig in it and dream of it. One of them buys a cup and just looks at it. He pays for the looking.
! set {me}_salt 1
. That's a good cup.
"""},
	{"id": "bodil", "name": "Bodil", "sex": "w", "role": "Wool driver", "look": "c3", "old": true, "home": "w_shoulder", "ride": "p_wool", "pay": 50, "seen": "Up the hill, down the hill, and I've seen sheep. Only sheep.",
		"trouble": [{"fx": "", "at": "front", "s": 8, "part": "battery"}, {"fx": "", "at": "side", "s": 10, "part": "tyre"}],
		"pass": ["Hush. It's thinking.", "Oh, good. Company.", "Come and get warm, Captain."],
		"done": ["There. She only wanted waking up.", "All four on the ground. That's how I like them."], "by": "The radio's off, Captain! I promise!", "held": "Take your time, dear. The wool isn't getting any heavier.", "text": """
# {me}
= I'd rather wait for the next one, dear. | That was well said. Come here, then.
> [{me}_n=1 & !met] I lay down for five minutes with the radio on. That was last night. She's flat as a plate.
> [{me}_n=1] Click, she says. That's all. Click.
> [{me}_n=2 & !{me}_b] Not the radio this time. She's dropped a wheel nut, and the other four have been talking about leaving. !! set {me}_b 1
~ I drive slowly. Things have time to get out of the way, and so do I.
~ You sleep very well on wool. That's half my trouble.
^ Hm? I'm awake.
- [{me}_n=1 & {me}_st=broke & has:battery] Take this battery. I can spare it. -> {me}_batt
< I'd need a spark from somewhere.
- [{me}_n=1 & {me}_st=broke & !has:battery & rover] I'll run a cable over from my rover. -> {me}_cable
< The battery's flat as a plate. It only wants one good kick.
- [{me}_n=1 & {me}_st=broke & !has:battery & !rover] Sit in. I'll push, and you let the clutch go. -> {me}_push
< She's facing downhill, at least. A bit. If you squint.
- [{me}_n=2 & {me}_st=broke] One nut off each of the other wheels, and she'll hold. -> {me}_nuts
* What were you listening to? -> {me}_radio
. Sleep in a bed next time.

# {me}_batt
> That's off a ship, that is. She'll think she can fly. Are you sure? Then you must have something back for it.
! take battery 1; item meal 2; mem 14 You gave her a ship's battery; ev fix
. Don't let her take off.

# {me}_cable
> Red to red. My husband did red to black once. He had very surprised hair, and he kept it.
! mem 8 You gave her truck a spark; ev fix
. Red to red. Got it.

# {me}_push
> With your own two arms? They don't make them like that any more. I'll say when. I'll probably say sorry, too.
! mem 11 You pushed her truck by hand; ev fix
. Second gear.

# {me}_nuts
> Three and three and three and ... well, I never. It comes out even. I've been counting stitches for fifty years and I never thought of that.
! mem 9 You made four wheels out of three; ev fix
. Tighten them again at home.

# {me}_radio
> The weather for a coast. I don't know which. There isn't a sea on this whole world. But somebody reads it out every night, very kindly, so I listen.
! set {me}_sea 1
? heart 3 | That's odd. | Maybe it's a recording. | Then somebody hopes a boat can hear it. -> {me}_odd {me}_rec {me}_boat
@ Say something about the voice
. What's the forecast?

# {me}_odd
> I expect I am.
. I didn't mean you.

# {me}_rec
> I've thought of that. I don't think about it on purpose.
. Leave it on, then.

# {me}_boat
> Yes. Yes, that's it. That's what the voice is like. ... Now I shall have to go on listening. You've gone and made me the boat.
! mem 10 You told her who the boat is
. Fair winds, then.
"""},
	{"id": "dov", "name": "Dov", "sex": "m", "role": "Mender", "look": "b1", "home": "w_mill", "ride": "p_tools", "pay": 30, "gift": ["patch", 1], "seen": "I look at engines. People stand next to them. I couldn't describe one.",
		"trouble": [{"fx": "", "at": "front", "s": 8}, {"fx": "steam", "at": "front", "s": 10, "part": "fuel"}],
		"pass": ["I'm resting. She's resting.", "Nothing to see.", "All right, yes, it's broken again."],
		"done": ["I had that. I'd have had that by tonight.", "It was the one part I didn't check. I said that, didn't I?"], "by": "Never saw you before in my life! Thank you!", "held": "I fix things! Don't become one!", "text": """
# {me}
= We're closed. | Open again. Don't tell anyone why.
> [{me}_n=1 & !met] Broken down? Me? I'm a mender. I'm having lunch. I've been having it since yesterday.
> [{me}_n=1] Lunch is going very well, thank you.
> [{me}_n=2 & !{me}_b] All right. This time I'll say it out loud. I am a mender, and she's broken, and I don't know why. !! set {me}_b 1
~ You wouldn't believe what people do to a gearbox. I would. I've seen it.
~ I mend anything. That's what it says on the door. I painted the door.
^ If it's about the truck, it's fine.
- [{me}_n=1 & {me}_st=broke & has:fuse] Funny, I've a fuse set here I don't need. -> {me}_fuse
< If a man had, say, a fuse, he could finish his lunch.
? [{me}_st=broke & !{me}_n=2] heart 3 | You're stuck, aren't you. | I could hold the lamp. | Doctors get ill too. Show me. -> {me}_stuck {me}_lamp {me}_doctor
@ Let him keep his pride
- [{me}_n=2 & {me}_st=broke] Then let's go through it out loud. Start at the fuel. -> {me}_loud
* What's the worst thing you've mended? -> {me}_worst
. Enjoy your lunch.

# {me}_fuse
> Do you. Well. I could take it off your hands. As a favour to you. ... Is anybody looking? Quick, then.
! take fuse 1; mem 12 You didn't say a word about the fuse; ev fix
. What fuse?

# {me}_stuck
> I'm EATING.
! mem -3 You said it out loud
. So I see.

# {me}_lamp
> You could hold a lamp. It's the middle of the day, but you could. ... Bit to the left. There. Oh, it's the wire. It's only the wire.
! mem 6 You held the lamp; ev fix
. Say when.

# {me}_doctor
> ... Three days I've been telling people I fix things. Nobody's asked who fixes mine. Give me that spanner. No, the other one. You do it. I'll watch. I never get to watch.
! mem 13 You mended the mender; ev fix
. Hand me the small one.

# {me}_loud
> Fuel, yes. Spark, yes. Air ... air. I took the filter out to clean it. It's drying. On the roof. It's been on the roof since the mill.
! mem 9 You let him talk until he found it; ev fix
. It's a very clean roof.

# {me}_worst
> A music box. Tiny. For a girl who'd kept it from before. Eleven hours. It played one bar and stopped, and she said, that's right, that's where it always stops.
! set {me}_box 1
. You left it that way.
"""},
	{"id": "saska", "name": "Saska", "sex": "w", "role": "Canyon driver", "look": "b4", "home": "w_steps", "ride": "p_crates2", "pay": 70, "seen": "I go too fast to see faces. Ask somebody slow.",
		"trouble": [{"fx": "", "at": "back", "s": 9}, {"fx": "", "at": "side", "s": 9}],
		"pass": ["Watch your feet, there's glass.", "You're quick. I like quick.", "Race you to the salt!"],
		"done": ["Count them. Nine. I left with ten. Nobody tell anybody.", "Straight as a rail. Well. Straight as me."], "by": "Can't stop, Captain! Really can't, it's the brakes!", "held": "I was making GOOD TIME!", "text": """
# {me}
= Can't hear you, I'm late. | I'm still late. But go on.
> [{me}_n=1 & !met] There was a bump. You'll have felt it. You'll have felt it wherever you were.
> [{me}_n=1] I've picked up the small ones. The big ones are looking at me.
> [{me}_n=2 & !{me}_b] Don't say it. There was ANOTHER bump. I hit it on purpose, to see if it was the same one. The rod's bent. !! set {me}_b 1
~ Steps to the salt in under an hour. That's the record. It's mine. So was the one before it.
~ I don't drive fast. Everything else is slow.
^ Talk quickly.
- [{me}_n=1 & {me}_st=broke] You take the corners, I'll take the weight. -> {me}_crates
< My load's all over the back and the strap's in two.
? [{me}_n=1 & {me}_st=broke] trade 3 | Is this worth much? | I could buy one as it lies. | Sell me the dented ones where they lie. You'll be lighter. -> {me}_much {me}_one {me}_dents
@ Make a deal for the damaged crates
? [{me}_n=2 & {me}_st=broke] mech 2 | Hit it back. | Jump on the other end. | Turn the rod round. The bend will push the other way. -> {me}_hit {me}_jump {me}_turn
@ Straighten the steering
+ Rook | Rook, she's bent the track rod. | Heat, a rock, and somebody who's angry at it. I'm somebody. Give me five minutes.
* Why the hurry? -> {me}_why
. Slow down. A bit.

# {me}_crates
> Finally, somebody who lifts before they chat. Not that one! That one ticks. It's a clock. It's PROBABLY a clock.
! mem 9 You loaded her truck again; ev fix
. I'll take the one that doesn't.

# {me}_much
> It was, before the bump.
. Pity.

# {me}_one
> As it lies? Thirty, and I never saw you. It's a filter, I think. It was a filter.
! money -30; item filter 1; mem 3 You bought a dented crate
. Good enough.

# {me}_dents
> Lighter AND paid. Where have you been all my life? Twenty for the lot, and give me a hand with the rest.
! money -20; item filter 1; item patch 1; mem 9 You made her load lighter; ev fix
. Pleasure.

# {me}_hit
> I did. That's how it got the second bend.
. Ah.

# {me}_jump
> You want me to ... no, wait, that's stupid enough to work. On three. ONE.
! mem 7 You jumped on her steering with her; ev fix
. That isn't how three works.

# {me}_turn
> Turn it ROUND. So she'd pull left instead of right. The canyon's all left turns! You're a genius! I'll be there before I set off!
! mem 11 You made her steer the way the canyon goes; ev fix
. That's not what I meant to do.

# {me}_why
> My mother drove this road. Two days there, two back. I worked it out once, how much of her I never saw because of that road. So I'm fast.
! set {me}_mother 1
. Get home early, then.
"""},
	{"id": "orrin", "name": "Orrin", "sex": "m", "role": "Fuel seller", "look": "d1", "home": "w_dunecamp", "ride": "p_drums2", "pay": 80, "seen": "Sand, sand, a bird, and sand. I'd remember a person.",
		"trouble": [{"fx": "", "at": "side", "s": 10}, {"fx": "", "at": "front", "s": 8, "part": "fuel"}],
		"pass": ["No open flames, thanks.", "Evening. Or whatever this is.", "There's my tow truck!"],
		"done": ["Hard ground. I could kiss it. I have, twice this week.", "Right. I'll put the cap on the way it goes, this time."], "by": "I'm staying on the ROAD today, Captain!", "held": "This is mostly fuel! In case that helps you decide!", "text": """
# {me}
= I've had better offers from the sand. | All right. I'm up to my axles, I can't be choosy.
> [{me}_n=1 & !met] I moved over to let somebody by. Very polite. The side of the road turned out to be soup.
> [{me}_n=1] I've stopped digging. Every spoonful I take out, the desert puts two back.
> [{me}_n=2 & !{me}_b] Guess what a fuel seller runs out of. Go on. You get one guess. !! set {me}_b 1
~ I sell the stuff that makes everybody else leave. It's a lonely trade when you put it like that.
~ The dunes walk, you know. A metre a month. I measured. This one's gaining on me.
^ I'm not going anywhere, ask away.
- [{me}_n=1 & {me}_st=broke & rover] Tie on. I'll pull you out. -> {me}_tow
< What I need is a rope and somebody stronger than me on the end of it.
- [{me}_n=1 & {me}_st=broke & !rover] Let half the air out of the tyres and try again. -> {me}_air
< She just digs. The harder I try, the deeper she goes.
? [{me}_n=2 & {me}_st=broke] wits 2 | Fuel? | You're standing on six drums of it. | It's in the drums. The drums are sold. You counted them twice. -> {me}_fuel {me}_six {me}_sold
@ Find a way round his bookkeeping
* You measured the dunes? -> {me}_dunes
. Mind where you're polite.

# {me}_tow
> She'll come out like a tooth. Gently, though. I've got enough on the back there to light up the whole camp.
! mem 9 You pulled him out of the sand; ev fix
. Gently. Yes.

# {me}_air
> Let it OUT? I paid for that air. ... Wider, so she floats. Like a camel's foot. My grandfather would've known that. He'd never have told me, but he'd have known.
! mem 10 You taught him to float; ev fix
. Pump them up again in camp.

# {me}_fuel
> One guess, and you didn't waste it. That doesn't fill the tank, though.
. No. It doesn't.

# {me}_six
> Standing on six SOLD drums. I've signed for them. ... Though one's a bit over full. It'd be safer with a cup less in it. For the road.
! mem 6 You found him a cup too much; ev fix
. Safety first.

# {me}_sold
> Twice, yes. ... Oh. The hose. There's half a metre of hose with fuel in it, and nobody ever counted the hose! That's been MINE all along!
! mem 12 You found him fuel nobody had counted; ev fix
. Ask what else is in the hose.

# {me}_dunes
> With sticks. A row of them, behind the camp. Every spring there's one fewer. They're coming for us. It's fine. At a metre a month I've time to finish my tea for the next sixty years.
! set {me}_sticks 1
. Then what?
"""},
	{"id": "imre", "name": "Imre", "sex": "m", "role": "Old driver", "look": "a3", "old": true, "home": "w_shoulder", "ride": "p_wool2", "pay": 40, "gift": ["meal", 1], "seen": "My eyes are for the road, and it takes both of them.",
		"trouble": [{"fx": "steam", "at": "front", "s": 9, "part": "belt"}, {"fx": "", "at": "front", "s": 8}],
		"pass": ["I was here first.", "You drive on the wrong side of my patience.", "Ah. The one with manners."],
		"done": ["Listen. That's a 'thank you'. She doesn't say it to everyone.", "Sixty thousand kilometres, and she still wants attention."], "by": "Straighten your back when you drive, Captain!", "held": "In my day people stood BESIDE the road.", "text": """
# {me}
= You've a mouth on you. Practise somewhere else. | Hm. That's how it's done.
> [{me}_n=1 & !met] The belt went. Bang, like a door. She's older than your parents, so I'll thank you not to say anything clever.
> [{me}_n=1] She's cooling. I'm not.
> [{me}_n=2 & !{me}_b] She won't start and there's nothing wrong with her. We've had words. I said something about a newer model. !! set {me}_b 1
~ This road was a line on the ground when I first drove it. I was one of the ones drawing it.
~ People ask when I'll stop. I tell them, at the next town.
^ Speak up.
- [{me}_n=1 & {me}_st=broke & has:seal] A door seal's rubber. Cut it into a ring. -> {me}_seal
< Give me anything long that stretches and I'll make a belt of it.
? [{me}_n=1 & {me}_st=broke & !has:seal] wits 2 | Have you got a rope? | Something that stretches ... | How attached are you to your braces? -> {me}_rope {me}_stretch {me}_braces
@ Make a belt out of something
? [{me}_n=2 & {me}_st=broke] heart 2 | It's a truck. | Maybe say sorry. | I'll wait over there. You two talk. -> {me}_truck {me}_sorry {me}_talk
@ Make peace between him and the truck
* You helped make this road? -> {me}_road
. Drive safely, sir.

# {me}_seal
> Off a ship's door. Somebody on that ship will be cold, and I'll be home. I can live with that. Can you? Good. Knife.
! take seal 1; mem 12 You cut up a door seal for him; ev fix
. Measure twice.

# {me}_rope
> A rope burns. You'd know that if you'd ever smelled one.
. Now I do.

# {me}_stretch
> Something that ... the inner tube. There's an old inner tube under the seat. It's been a cushion for nine years.
! mem 7 You found the belt he was sitting on; ev fix
. You'll feel the bumps now.

# {me}_braces
> These were a wedding present. ... From HER family. Pass me the scissors.
! mem 12 His braces are in the engine now; ev fix
. One end each.

# {me}_truck
> And you're a captain. Would you like to be told so in that voice?
. Point taken.

# {me}_sorry
> Sorry. To a truck. ... I didn't mean it, girl. You know I didn't. What would I do with a new one? I wouldn't know where to hit it.
! mem 7 You got him to say sorry; ev fix
. Try the key now.

# {me}_talk
> ... You'd do that? Turn round, even? Nobody turns round. Well. Off you go, then. This is private.
! mem 12 You left him alone with his truck; ev fix
. Take all the time you need.

# {me}_road
> Eleven of us, with a mule and a string. Where the string went, the road went. That's why there's a bend at the big rocks. The mule wanted to look at something.
! set {me}_mule 1
. It's a good bend.
"""},
	{"id": "juna", "name": "Juna", "sex": "w", "role": "New driver", "look": "a4", "home": "w_dunecamp", "ride": "p_tools2", "pay": 20, "seen": "I look at the road and the dial and the mirror. Was I meant to look at people?",
		"trouble": [{"fx": "steam", "at": "front", "s": 8}, {"fx": "", "at": "side", "s": 9, "part": "tyre"}],
		"pass": ["Please know about trucks.", "Oh, it's you! Good!", "Watch this! No, wait. Don't."],
		"done": ["The light went out! The red one! That's the one that should go out, right?", "I did that. You were here, but I did that."], "by": "No red lights, Captain! None!", "held": "I don't know how to reverse yet!", "text": """
# {me}
= They told me not to talk to people like you. | They also told me people can change. Hello.
> [{me}_n=1 & !met] Hello! It's my second day. There's a red light. Nobody said anything about a red light.
> [{me}_n=1] I turned it off and on. The light's still red. I'm a bit red as well.
> [{me}_n=2 & !{me}_b] It's a flat! I know this one! I know what it IS, I mean. I don't know what you do. !! set {me}_b 1
~ The one who had this truck before me said "you'll be fine" and then he RAN.
~ I've written it all down. Page one: don't stop in the sand. Page two is about today.
^ Yes! What? Yes!
? [{me}_n=1 & {me}_st=broke] mech 2 | Red's bad. | Have you looked at the oil? | Red means stop. Black stick, there. What does it say? -> {me}_bad {me}_oil {me}_teach
@ Teach her what the light means
+ Rook | Rook, show her the dipstick. | Come here. That's the only thing in there you ever have to trust. Wipe it, dip it, read it. Again. Good.
- [{me}_n=2 & {me}_st=broke] I'll tell you what to do. You do it. -> {me}_tell
- [{me}_n=2 & {me}_st=broke] Sit down. I'll change it. -> {me}_self
* Who sent you out here on day two? -> {me}_sent
. You'll be fine. Really.

# {me}_bad
> I KNOW it's bad! It's red!
. Yes. Sorry.

# {me}_oil
> The oil? There's ... none? Is none bad? There's a bottle behind the seat that says OIL. I thought it was the name of the seat.
! mem 7 You found the bottle behind the seat; ev fix
. Pour it in there. All of it.

# {me}_teach
> It says ... nothing. It's dry. So she's thirsty, so she gets hot, so the light. It's not a light, it's a SENTENCE. Can I do it? Can I pour it?
! mem 13 You taught her to read an engine; ev fix
. You can always do it.

# {me}_tell
> Nuts first, a bit. THEN lift. THEN all the way. Because otherwise it just goes round! I'm going to write that on my arm.
! mem 12 You let her do it herself; ev fix
. Now the new one. Same thing backwards.

# {me}_self
> Oh. All right. I'll watch. ... You're quick. I'd have liked to know how.
! mem 4 You changed her tyre for her; ev fix
. Next time you do it.

# {me}_sent
> My aunt. She says you learn to swim by falling in. I said, there's no water here. She said, exactly.
! set {me}_aunt 1
. I'd like to meet her. From a distance.
"""},
	{"id": "ferro", "name": "Ferro", "sex": "m", "role": "Long hauler", "look": "c1", "home": "halden", "ride": "trader2", "pay": 120, "seen": "Up here you see the tops of heads. Was it a hat?",
		"trouble": [{"fx": "", "at": "side", "s": 12, "part": "brakes"}, {"fx": "steam", "at": "front", "s": 11, "part": "radiator"}],
		"pass": ["Stand clear, she settles.", "Good to see a face at last.", "There's my partner!"],
		"done": ["Cold hub, warm engine. That's the right way round.", "Twelve tonnes, and it all hung on that. It always does."], "by": "Need a lift, Captain? Ha! Ha. No.", "held": "Twelve tonnes, friend. She stops when she wants.", "text": """
# {me}
= I've nine wheels that turn, and I'd still not ride with you. | Accepted. It's too long a road for grudges.
> [{me}_n=1 & !met] Smell that? That's a wheel hub cooking. If I'd gone on another kilometre, it would've passed me.
> [{me}_n=1] It's cooler. You could nearly hold it. I nearly did.
> [{me}_n=2 & !{me}_b] It's the big hose. I heard it go and I thought, that's a snake. I wish it had been a snake. !! set {me}_b 1
~ You get names for the hills. Then the hills get names for you, I suppose.
~ I talk to the cargo. It's a good listener. It's lamps.
^ I've got all the time there is.
- [{me}_n=1 & {me}_st=broke] Two of us on the bar. We'll have the hub off. -> {me}_bar
< The hub has to come off, and it's a two-man bar. I've counted. There's one of me.
- [{me}_n=2 & {me}_st=broke & has:clamp] A pipe clamp on each end of the split. -> {me}_clamp
< I could close it up if I'd something to bite with.
? [{me}_n=2 & {me}_st=broke & !has:clamp] mech 2 | Tape it? | A shorter hose still reaches. | Cut the split out and push the ends over a bit of pipe. -> {me}_tape {me}_short {me}_pipe
@ Mend the hose without parts
* Isn't it lonely, all that road? -> {me}_lonely
. Keep it cool.

# {me}_bar
> On my word. She'll scream. She always screams. Then she lets go, and you sit down, and that's how you know. NOW.
! mem 12 You put your back into his wheel; ev fix
. I'm already sitting.

# {me}_clamp
> Well, look at the jaws on that. Ship's stuff. My hoses have never had it so good.
! take clamp 1; mem 12 You closed his hose with a ship's clamp; ev fix
. Tight, then a quarter turn.

# {me}_tape
> I've taped it. That's tape you're looking at. That's ALL tape.
. I thought it was a hose.

# {me}_short
> It'd have to go under instead of over ... and it reaches. By a thumb. I've driven on less than a thumb.
! mem 7 You found him a thumb of hose; ev fix
. Don't turn left too hard.

# {me}_pipe
> A bit of pipe. I've got a whistle. A brass one. I've carried it since I was nine. ... It's the right size. Isn't that just like it. Go on. It'll do more good in there.
! mem 14 His whistle is holding the truck together; ev fix
. You'll hear it on the hills.

# {me}_lonely
> You'd think so. But there's a woman at the salt who flashes a lamp when I go by, and a boy in the dunes who counts my wheels. That's two people more than some have in a street.
! set {me}_two 1
. Three. I'll wave too.
"""},
	{"id": "tarek", "name": "Tarek", "sex": "m", "role": "Log driver", "look": "d1", "home": "w_mill", "ride": "logger2", "pay": 100, "seen": "In the trees, maybe. The trees don't tell me and I don't ask.",
		"trouble": [{"fx": "", "at": "back", "s": 11}, {"fx": "", "at": "front", "s": 9, "part": "brakes"}],
		"pass": ["Not under the logs. Not there either.", "Good. A sensible person.", "Hands of a woodsman, that one."],
		"done": ["Tight. Now they're one log again.", "Spring's back in its seat. So am I."], "by": "They haven't moved a finger, Captain!", "held": "I can't stop them, I can only ASK them!", "text": """
# {me}
= Step away from the load. That's all I'll say. | You said that like you meant it. Come round this side.
> [{me}_n=1 & !met] Stay THERE. A link's gone in the chain. Nothing's rolled yet. Nothing's rolled because I'm looking at it.
> [{me}_n=1] Still looking at it. I'd like to blink.
> [{me}_n=2 & !{me}_b] It isn't the logs. The brake's jumped off its spring, and I'm not going down that hill on good wishes. !! set {me}_b 1
~ Each of these stood up for ninety years. The least I can do is lay them down gently.
~ Forest's quiet when you load. I always say thank you. I feel silly, and I say it.
^ Quietly.
- [{me}_n=1 & {me}_st=broke & has:clamp] Put this clamp where the link was. -> {me}_clamp
< I need one link's worth of iron, and somebody to look at the logs while I blink.
- [{me}_n=1 & {me}_st=broke & !has:clamp] I'll watch the logs. You shorten the chain. -> {me}_watch
< I need somebody to look at the logs while I shorten the chain. And blink.
? [{me}_n=2 & {me}_st=broke] nerve 3 | Is it safe under there? | I'll hold your feet. | Move over. I'll go under. -> {me}_safe {me}_feet {me}_under
@ Get the spring back on
* What are the logs for? -> {me}_for
. I'll walk round.

# {me}_clamp
> That'll bite. Slide it in from the side, don't lean, don't sneeze. ... I've had friends who did less for me, and they were at my wedding.
! take clamp 1; mem 13 You gave him the link that was missing; ev fix
. Not sneezing.

# {me}_watch
> If the top one so much as thinks about it, shout. Don't shout a word. Just shout.
! mem 9 You stared at his logs; ev fix
. Go. I've got them.

# {me}_safe
> No. That's why I'm out here.
. Sound thinking.

# {me}_feet
> If I say pull, you pull. If I say nothing for a while, you pull as well.
! mem 7 You held his feet; ev fix
. Understood.

# {me}_under
> You'd ... with your head there? ... There. That's it. It clicked. You didn't even stop to think about it, did you? That's the worst thing I've ever seen anybody do for me.
! mem 14 You went under his truck so he didn't have to; ev fix
. I thought about it afterwards.

# {me}_for
> A roof. In a place with no trees. They've never slept under wood, there. They wrote and asked if it creaks. I wrote back: yes. That's how you know it's holding you.
! set {me}_roof 1
. That's worth a chain.
"""},
	{"id": "lark", "name": "Lark", "sex": "w", "role": "Prospector", "look": "a2", "home": "w_steps", "land": [], "props": [["cmp_chair", 2.2, 0.6], ["mkt_toolbox", 1.4, -1.6], ["trl_cart", 4.0, -1.4], ["gravel_patch", -3.2, 1.2]], "seen": "Nobody comes out here. That's what I like about it. Liked.",
		"pass": ["That's my hole.", "You're standing on my wages.", "Psst. Captain. Look at this one."], "text": """
# {me}
= This claim's shut. | It's open again. For apologies only, and that was one.
> [!met] Before you say anything: this is my hole, I dug it, and there's nothing in it.
~ I've dug two hundred of these. I'm getting very good at the edges.
~ If I find it, you'll hear me. They'll hear me on the pad.
^ I dig better when nobody talks. Go on, though.
* What are you looking for? -> {me}_for
? [!{me}_done] survey 2 | Dig deeper? | The water ran the other way once. | You're on the wrong side of the old stream. Look at the stones. -> {me}_deeper {me}_way {me}_side
@ Tell her where to dig
+ Mira | Mira, would you dig here? | No. The pebbles all lean east. Whatever came down, came down over there. Eleven steps. Take the small spade.
- [has:meal & !{me}_fed] When did you last eat? Here. -> {me}_eat
< I had a biscuit. There was a day in between, I think.
. I never saw a hole.

# {me}_for
> A blue stone. My gran had one on a string. She said it was from "just past the ring". She waved an arm when she said it. So I know it's in the direction of an arm.
! set {me}_blue 1; ev mark w_ring
. That's a start.

# {me}_deeper
> Down's the only way I know. My knees would like another one.
. I'll leave you to it.

# {me}_way
> The other way. So it'd be ... over there, where I had my LUNCH. I sat on it. I've been sitting on it.
! set {me}_done 1; mem 7 You turned her stream round
. Try under the chair.

# {me}_side
> The stones ... they're all lying down the same way. I've been so busy looking under them, I never looked AT them. Take this. Go on, it's a good lamp cell, and I'm rich now. Any minute.
! set {me}_done 1; item cell 1; mem 12 You showed her how to read the stones
. Shout when you find it.

# {me}_eat
> Is that a whole one? With the sauce? ... I'm not crying, it's dusty. Listen, there's a line of dead pylons west of the valley. Nobody's touched it. That's worth more than a dinner. We're even.
! take meal 1; set {me}_fed 1; mem 11 You gave her your dinner; ev mark w_pylons
. Eat slowly.
"""},
	{"id": "mirel", "name": "Mirel", "sex": "w", "role": "Pedlar", "look": "d2", "home": "w_mill", "land": [], "props": [["trl_cart", 2.6, -0.8], ["mkt_sacks_stack", 4.2, 0.6], ["mkt_jars", 1.2, -2.0]], "sit": true, "seen": "Everybody passes a pedlar. Nobody I'd call lost.",
		"pass": ["Don't mind me, I live here now.", "Ow. Hello. Ow.", "Look! Two feet!"], "text": """
# {me}
= I'll hop, thank you. | I can't hop. Go on.
> [!met & !{me}_leg] One foot in a burrow, one foot out. The rabbit was very surprised. I've been sitting here being an example.
> [!{me}_leg] It's gone the colour of a plum. I've been admiring it.
> [{me}_leg & !{me}_thx] Look at that. It bends. I've stood up twice, just to have done it. !! set {me}_thx 1
~ Buttons, thread, one good knife, and gossip. The gossip's free with a button.
~ A cart's only as fast as its ankles.
^ I'm sitting comfortably. Well, I'm sitting.
? [!{me}_leg] med 2 | Does it hurt? | Tie it tight and keep it up. | Can you move the toes? Then it isn't broken. Hold still. -> {me}_hurt {me}_tie {me}_toes
@ See to her ankle
+ Sefu | Sefu, she's been in a rabbit hole. | Let me see. ... Not broken. Offended. Two turns here, one under the heel, and be polite to it for a week.
- [!{me}_leg & has:medkit] I've got a med kit. Give me the foot. -> {me}_kit
< I'd wrap it if I'd anything clean. I sell cloth, and there isn't a clean inch in the cart.
- [cr>25 & !{me}_buy] What have you got for twenty credits? -> {me}_buy1
< The shop's open, if you don't mind the shopkeeper being on the floor.
* What's the gossip? -> {me}_talk
. Watch out for rabbits.

# {me}_hurt
> Only when it's attached to me.
. Silly question.

# {me}_tie
> Tight, he says, and up. On the sack, like a queen. ... Oh, that's better. That's a good deal better.
! set {me}_leg 1; mem 8 You bound her ankle
. An hour. Then walk.

# {me}_toes
> All five. They're waving at you. ... You've got careful hands for somebody who falls out of the sky for a living.
! set {me}_leg 1; mem 12 You mended her foot; item sealant 1
. Slowly, now.

# {me}_kit
> From the box and everything. White as snow. I'm going to be the smartest person on this road. Here, take something. No, take it. I can't be owing people, I've a business.
! set {me}_leg 1; mem 11 You used your med kit on her; item coolant 1
. Stay off the rabbits.

# {me}_buy1
> For twenty? A set of fuses, still in the paper. A man paid me with it for a hat. I don't know who won.
! set {me}_buy 1; money -20; item fuse 1; mem 3 You bought something from the floor of her shop
. The man with the hat.

# {me}_talk
> The drivers say there's a new face about who stops when somebody's stuck. They've started looking for the ship. So sit up straight.
! set {me}_told 1
. I've no idea who that is.
"""},
	{"id": "anouk", "name": "Anouk", "sex": "w", "role": "Map maker", "look": "b4", "home": "halden", "land": [], "props": [["sf_survey", 1.8, -0.8], ["cmp_case", -1.4, -1.0], ["inf_stakes", 4.5, 1.5]], "seen": "I've drawn everything here except people. People move.",
		"pass": ["Don't walk there, I've just drawn it.", "You're in my picture.", "I put you on the map, you know."], "text": """
# {me}
= I shall leave a blank where you were. | I'll pencil you in.
> [!met] Stop! One step back. Thank you. According to my map, you're standing in a lake.
> [{me}_ok & !{me}_ack] The lake's gone. I rubbed it out myself. It was a lovely lake. !! set {me}_ack 1
~ The map's never wrong. The ground's just early.
~ I draw it as it is. Then the wind gets up, and I've drawn a memory.
^ Ask. But stand where you are.
? [!{me}_ok] survey 2 | I don't see a lake. | Which way's north on it? | You've turned two sheets. The lake's on the back. -> {me}_see {me}_north {me}_sheet
@ Find what's wrong with the map
+ Kaia | Kaia, come and look at this map. | It's beautiful. It's upside down. Turn it, and that lake's the Long Water, and you're forty minutes from breakfast.
* Who's the map for? -> {me}_who
- [{me}_ok & !{me}_gift] Anything on it I shouldn't miss? -> {me}_miss
. I'll go round the lake.

# {me}_see
> Neither do I! That's what I've been trying to tell the map!
. I'll let you two argue.

# {me}_north
> That way. No. ... That's a coffee stain. I've been walking towards a coffee stain. For two days.
! set {me}_ok 1; mem 8 You found north for her
. It was a good stain.

# {me}_sheet
> On the ... oh. It's the BACK. This is the front of the forest and the back of the lake. I've been folding it wrong since I was twenty. You're not to tell a soul.
! set {me}_ok 1; mem 12 You turned her map over; item chalk 2
. What map?

# {me}_who
> For whoever comes after. The first ones here made one too. I found a corner of it, once, baked into a wall. They'd drawn the same hill. They'd drawn it better.
! set {me}_corner 1
. Yours has a lake on it.

# {me}_miss
> Here. A ship like yours, only it never left. It's been lying out in the dunes since before the road. I drew it very small, so nobody would go and be sad at it. You'd go anyway.
! set {me}_gift 1; ev mark w_dunewreck; mem 5 You asked what was on her map
. I'd go anyway.
"""},
	{"id": "wes", "name": "Wes", "sex": "m", "role": "Man with a case", "look": "a3", "home": "w_saltworks", "land": [], "props": [["cmp_case", 1.0, -0.8], ["cmp_chair", 2.0, 0.8], ["cmp_tarp", 3.6, -2.0]], "seen": "Might've. What's it worth? ... No, honestly, I haven't.",
		"pass": ["You look like someone who appreciates value.", "Back so soon!", "I've gone straight. Mostly."], "text": """
# {me}
= I don't sell to just anyone. | But you're not just anyone, are you?
> [!met] Friend! You've the look of a person who'd like to own a mine.
> [{me}_caught & !{me}_ack] No case today. See? Just a chair. A man can sit in a chair. !! set {me}_ack 1
> [{me}_sold & !{me}_ack] Ah. You went and looked, didn't you? I moved it. It's a ... travelling mine. !! set {me}_ack 1
~ I've never told a lie. I've told a lot of beginnings.
~ Business is like the weather. Mostly it's happening to somebody else.
^ I'm all ears. And all teeth.
- [!{me}_sold & !{me}_caught & cr>60] Sixty? For a whole mine? Done. -> {me}_buy
< Papers, a map, a key. Sixty credits, because you've an honest face.
? [!{me}_sold & !{me}_caught] wits 3 | Is it a real mine? | What's the key for? | The ink's still wet, and that key opens a lunch box. -> {me}_real {me}_key {me}_ink
@ See through him
+ Odile | Odile, would you read this deed? | It's signed by a man called "Mine Owner". And there are two l's in "legal" and none in the right place.
- [{me}_caught & !{me}_true] Tell me something true, for once. -> {me}_true1
. My face isn't that honest.

# {me}_buy
> A pleasure! It's just past the third rock. You can't miss it. People have, but you can't.
! money -60; set {me}_sold 1; mem 2 You bought his mine
. The third rock. Right.

# {me}_real
> Real? It's got a KEY.
. So has my locker.

# {me}_key
> The ... door. Of the mine. Mines have doors. ... You're thinking about it. I hate it when they think about it. Thirty, and you can have the chair.
! set {me}_doubt 1
. I'd be sorry for the chair.

# {me}_ink
> ... It IS a lunch box. It's my lunch. Look, sit down. Nobody's caught me since the salt. It's a relief, you know that? It's exhausting, all that smiling.
! set {me}_caught 1; mem 9 You saw through him and stayed
. What's for lunch?

# {me}_true1
> True? ... There's a place in the red country, a stone gate as high as ten men. Nobody built it. I sat under it a whole day once and I didn't try to sell it to anybody. That's true. That's the truest thing I've got.
! set {me}_true 1; ev mark w_gate; mem 7 You asked him for the truth
. That was worth sixty.
"""},
	{"id": "bettan", "name": "Bettan", "sex": "w", "role": "Walker", "look": "c4", "old": true, "home": "w_shoulder", "land": [], "props": [["camp_fire", 1.8, -0.6], ["cmp_tent", 5.2, -2.8], ["mkt_stool", 0.6, 1.8], ["mkt_pot_burner", 3.0, 0.8]], "sit": true, "seen": "The ones who walk, I know. That one doesn't walk.",
		"pass": ["The pot's on.", "I kept you a cup.", "Sit, sit. The world can wait."], "text": """
# {me}
= There's only the one cup today. | Two cups, then. Sit.
> [!met] I heard you coming for a good while. Everybody's so loud, with a road. There's tea.
~ I walk from town to town, and when I get there I turn round. People find that hard. The going is the good part.
~ At night you can hear the trucks change gear, right over on the ridge. Like whales, I always think. I never heard a whale.
^ Mm? Mind, it's hot.
- [!{me}_cup] I'd like some tea, thank you. -> {me}_tea
* Where are you walking to? -> {me}_to
? [{me}_cup & !{me}_shoe] heart 3 | Aren't you tired? | Who are you walking for? | You put out two cups before you heard me. -> {me}_tired {me}_whom {me}_two
@ Ask about the second cup
< I always make too much. It's an old habit, too much.
. Walk well.

# {me}_tea
> It's needles and a bit of honey. It tastes of a forest somebody stood in for a long time. Take a biscuit for the road. Take two, I don't like carrying them.
! set {me}_cup 1; item meal 1; mem 6 You drank her tea
. That's good tea.

# {me}_to
> The relay, this time. Then back. I've been round this world twice, I think, if you laid it end to end. I still haven't seen where the light goes in the evening. I'm always facing the wrong way.
! set {me}_twice 1
. Look over your shoulder, once.

# {me}_tired
> Oh, always. You can be tired and go.
. I know that one.

# {me}_whom
> That's a good question with a long answer, and the water's boiling over. ... For somebody who couldn't. Leave it at that.
! set {me}_shoe 1; mem 7 You asked who she walks for
. I'll leave it at that.

# {me}_two
> ... So I did. He had bad legs, my Anders. He used to say, you go, and tell me about it. So I go. And I tell him about it. That's all it is. Today I'll tell him about you.
! set {me}_shoe 1; mem 15 She'll tell Anders about you
. Tell him the tea was good.
"""},
]


static func kit(id: String) -> Dictionary:
	for k in KITS:
		if k["id"] == id:
			return k
	return {}


static func of_round(round_id: String) -> Dictionary:
	for k in KITS:
		if k.get("ride", "") == round_id:
			return k
	return {}


## one of them as somebody Townsfolk can put on the ground and V3People can know
static func person(k: Dictionary) -> Dictionary:
	var look: String = k["look"]
	var older: int = PlaceFolk.OLDER.get(look, 0)
	return {"id": k["id"], "name": k["name"], "role": k["role"], "group": "Travellers", "place": k["home"], "kit": k, "wear": look, "home": "tessaly",
		"face": PlaceFolk.LOOKS.find(look) * 2 + (older if k.get("old", false) else 1 - older), "script": String(k["text"]).replace("{me}", k["id"])}
