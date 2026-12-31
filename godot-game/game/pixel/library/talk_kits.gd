class_name TalkKits
extends RefCounted
## Conversations for people no one wrote by hand: a kit is one whole person (what they want, what they hide, what he can do
## about it), written once without a name or an address, in the same form as Halden's (V3Tales). A generated place deals its
## people a kit each by their trade, and the names of the others fill the gaps, so they talk about each other. A kit is used
## once in a world. A new world is told by writing new kits, not new code.
##
##   {me}      this person's id            {place}  the town's name         {word}  the first word of it
##   {n:trade} the name of whoever has that trade here     {i:trade} their id     (a line that needs someone who isn't
##             here is left out, so a kit still reads whole)
## for: the trade. pur: what the place must live from ([] = anything). sex, old: whose face fits. at: the items they are found
## at, going from one to the next ("door:store" = before that building's door). night "up": the one who doesn't go to bed.
## seen: what they say about somebody he looks for. pass: what they say as he walks by, by how well they know him.

const KITS := [
	{"key": "saw", "sex": "m", "at": ["it_sawmill", "it_planks"], "seen": "A surveyor? Nobody with ten fingers has been by all week. Try %s.", "for": ["Sawyer"], "pur": ["timber"], "pass": ["Fingers in your pockets.", "You're standing in my sawdust.", "Nine fingers up, Captain!"], "text": """
# {me}
= The blade's running. I can't hear you. | It's off. Say it properly, then.
> [!met] Mind the belt. It's had one of my fingers, and it liked it.
> [{me}_nine=cut & !{me}_ack] It's a table now. Six chairs round it already. Nobody's said a word about it, and everybody's touched it. !! set {me}_ack 1
> [{me}_nine=left & !{me}_ack] I moved the sheet off that log. If it's staying, it may as well see something. !! set {me}_ack 1
~ Spruce sings when you cut it. Pine swears.
~ I count them each night. Nine. Still nine. It's restful.
~ That noise is fine. It's the other noise you want to run from.
^ Quick, while the belt cools.
* Why does that log have a sheet on it? -> {me}_log
< I've cut every log that ever came into this yard. Bar one.
* How did you lose the finger? -> {me}_finger
- [{me}_who & !{me}_nine] About that log. -> {me}_choose
. Keep the nine.

# {me}_finger
> A log rolled when it shouldn't. The rope let go. Ropes do. {n:hand} hasn't looked me in the eye since, and I've only got the two.
- You don't think it was the rope. -> {me}_rope
. I'll watch my own.

# {me}_rope
> I tied sixty knots that winter, and so did somebody else. I know whose it was. I'm waiting to be told. It's been two years. I'm a patient man with a loud job.
! set {me}_knows 1
. That's a long wait.

# {me}_log
> There's a ring grown in the wood. A real one, gold. You can see the edge of it where the bark came off. Somebody hung it on a twig, and the tree went on without them.
- Whose was it? -> {me}_whose
? survey 3 | It's old. | The wood's grown a hand's width over it. | Count the rings outside the ring. Then you'll know which year. -> {me}_old {me}_width {me}_year
@ Work out when it was hung there
. I'd leave it too.

# {me}_old
> Old. Thank you. I'll write that on the sheet.
. Any time.

# {me}_width
> A hand's width. So it was here before the mill. Before {place} was anything but trees. Huh.
! set {me}_who 1; mem 5 You looked at the log with him
. Somebody was here first.

# {me}_year
> Forty-one, forty-two ... forty-three. That's before the first tent went up. There was one couple out here then. One. ... I'd better sit on something that isn't this log.
! set {me}_who 1; set {me}_year 1; mem 14 You counted the rings with him; chip Someone was married here before there was a town
. Sit. The belt can wait.

# {me}_whose
> If I knew, I'd have knocked on a door. You can't cut through a thing like that. I've had good money offered for the log, too.
. Then keep the sheet on.

# {me}_choose
> The store wants it for a counter. I say it's a grave, or it's a wedding, and I don't saw either.
- Cut round it. Make a table everyone can sit at, with the ring in it. -> {me}_cut
- Leave it be. It isn't yours to finish. -> {me}_leave
. It's kept forty years. It'll keep a day.

# {me}_cut
> With the ring in the middle. Where you'd put the salt. ... That's not sawing. That's something else. Hand me the fine blade.
! set {me}_nine cut; mem 16 You gave the ring a table; town 2; chip {place} has a table for everybody
. Go slowly.

# {me}_leave
> No. It isn't, is it. I've been waiting for somebody with a ship and a hurry to say so.
! set {me}_nine left; mem 12 You told him to leave the log be
. It's got the best spot in the yard.

# {me}_news
> [{me}_knows & !{me}_n1] {n:hand} walked all round the yard this morning to not pass me. That's a long yard. !! set {me}_n1 1
~ The last three trees came down facing the same way. Trees don't agree on things. I don't like it.
~ Somebody asked for a door two and a half metres wide. I said what for. They said, just make the door.
. Mind the belt.
"""},
	{"key": "hand", "sex": "m", "at": ["it_derrick", "it_logstack"], "seen": "I'd have seen a person from up there. I'd have worried about them. Ask %s?", "for": ["Crane hand"], "pur": ["timber"], "pass": ["Don't stand under that.", "Heads up, Captain!", "It's holding! I checked! Four times!"], "text": """
# {me}
= I've got a load up. Not now. | All right. I'd want somebody to let me off, too.
> [!met] Not there! Sorry. Under the hook. Nobody stands under the hook.
> [{me}_told & !{me}_ack] I told him. About the knot. He said, "I know," and gave me half his lunch. !! set {me}_ack 1
~ I check every knot twice. Then I go home and check them again, in my head.
~ That log weighs as much as nine of me. I think about that a lot.
~ People say, "Relax." It's a crane.
^ Yes? Is it the rope? Is it moving?
* You look at that knot a lot. -> {me}_knot
- [{me}_said & !{me}_told] Have you told {n:saw} yet? -> {me}_push
* Have you always worked the crane? -> {me}_up
. Steady, now.

# {me}_up
> I used to climb. Topping trees, forty metres up. Best view there is. Then I started doing sums about falling. You can't climb and do sums.
? nerve 3 | Just don't look down. | Everybody does the sums. | Do the sum for the rope too. It wins every time. -> {me}_down {me}_every {me}_wins
@ Help with the fear of climbing
. The view's fine from here.

# {me}_down
> That's where I keep the ground, though.
. Fair.

# {me}_every
> Do they? They don't look like they're counting.
! mem 4 You said everyone does the sums
. That's how you can tell.

# {me}_wins
> Two hundred and ten kilos of me, dropped, against a rope that holds four thousand. ... It does win. It wins by miles. Why did nobody ever let me finish the sum?
! mem 14 You finished the sum about falling; chip Somebody's going up a tree again
. Start with a small tree.

# {me}_knot
> It's a good knot. They're all good knots, now. There was one that wasn't. Two winters back. I haven't, um. I haven't mentioned it to anybody.
! set {me}_said 1
- What happened? -> {me}_slip
. You don't have to say.

# {me}_slip
> The log rolled. {n:saw} was the other side of it. Everyone said, "Oh, the rope," and I said, "Yes. The rope." It wasn't the rope. I'd tied it with cold hands, and I was thinking about dinner.
- Say it to him, not to me. -> {me}_push
. Thank you for telling me.

# {me}_push
> He'd never let me near a hook again. Would he?
- [{i:saw}_knows] He knows. He's only waiting for you to say it. -> {me}_told
? heart 3 | He'll be furious. | He's had two years to be angry. | You've carried it longer than he's missed the finger. -> {me}_worse {me}_maybe {me}_told
@ Get the truth said out loud
. Think about it.

# {me}_worse
> I know! I know he will! Oh, I've let the load swing.
! mem -4 You frightened the crane hand
. Watch the hook.

# {me}_maybe
> Has he? He hums. I can't tell if it's angry humming.
. Ask him.

# {me}_told
> ... Right. Right! I'm going to put this log down first. Then I'm going to walk over there. If I come back, it went well.
! set {me}_told 1; mem 15 You got the knot off his chest; tie {i:saw} 8; town 2; chip The truth about the finger is out
. Put it down gently.

# {me}_news
~ I can see right over the trees from the hook. There was a light out there two nights running. It wasn't a star. It was lower, and it was cross.
~ The hauler's late again. If you see one lying on its side out there, that's ours.
. Not under the hook!
"""},
	{"key": "keep", "sex": "w", "at": ["door:store", "mkt_hand_cart", "mkt_sacks"], "seen": "If they'd come in they'd have asked about the hat. Everyone does. %s might know.", "for": ["Storekeeper"], "pur": [], "pass": ["Shut the door!", "Wipe those, please.", "In, in, it's you, come in."], "text": """
# {me}
= We're out. Of whatever it is. | I found some. On a high shelf. We'll say no more.
> [!met] Welcome to the store. We have rope, nails, tinned pears, and one hat.
> [{me}_box=open & !{me}_ack] I wear them on Sundays. The boots. They're a size too big, and I've never walked better. !! set {me}_ack 1
~ Somebody bought a nail today. One. I wrapped it.
~ I had a dream I was out of string. I got up and checked.
~ That hat has been here longer than I have. I think it's in charge.
^ Something else? The hat's still available.
* Who is that crate for? -> {me}_crate
< Don't lean on that crate. It isn't mine. It isn't anybody's, yet.
* What sells best out here? -> {me}_sells
- [t_{me}_crate & !{me}_box] Have you thought about the crate? -> {me}_open
. I'll think about the hat.

# {me}_sells
> Lamp oil in autumn. Seeds in spring. And all year round, people come in for nothing at all and stand by the stove for an hour. I don't charge for that. I've thought about it.
? trade 3 | You should charge. | Sell them tea. | Put a chair by the stove. People who sit, buy. -> {me}_charge {me}_tea {me}_chair
@ Help the store sell more
. Good stove.

# {me}_charge
> For standing? They'd go and stand somewhere else. They'd stand at home.
. True.

# {me}_tea
> I've got tea! I've got eleven kinds of tea! Why am I selling them nails?
! mem 6 You thought of selling tea; money 15
. One with sugar.

# {me}_chair
> One chair ... No. Two! Then they'll talk to each other, and I can get on. Here. That's worth something. Take it, before I put it in the book.
! mem 14 You put two chairs by the stove; money 40; chip The store has somewhere to sit
. Save me the left one.

# {me}_crate
> It came on the second hauler that ever stopped here. "For the doctor at {place}." We'd written off for one. They sent the crate ahead. The doctor never came. That's eleven years. I dust it.
- What's in it? -> {me}_what
. That's good of you.

# {me}_what
> I don't know! It's got somebody's name on it! You can't go opening a person just because they're late.
. Eleven years late.

# {me}_open
> If I open it, there's no doctor coming. As long as it's shut, there might be.
? wits 3 | It's only a crate. | They'd want it used. | Open it and write to them. Tell them what you did with it. -> {me}_only {me}_used {me}_write
@ Get the doctor's crate opened
. Keep dusting.

# {me}_only
> And you've only got a ship. Mind the step.
! mem -3 You said it was only a crate
. Sorry.

# {me}_used
> Used. Hm. There's a fever here every spring, and there I am, dusting. ... Let me sleep on it.
! mem 5 You talked about the crate
. Sleep well.

# {me}_write
> "Dear Doctor. We have opened your things. Here is who they helped." ... I've got the paper. I've got the ink. I've got a crowbar, two sizes! Bandages. Bandages, and salve, and, oh. A pair of walking boots. They meant to stay.
! set {me}_box open; mem 16 You helped open the doctor's crate; item meal 1; town 3; chip {place} has medicine now
. Wear the boots.

# {me}_news
> [!clue:wreck] A hauler came down past the mesa, over Halden way. Mine had forty tins of pears on it. If you find pears, they're mine. !! clue wreck
~ {n:cook} bought all my pepper. All of it. For one pot. I'm not worried. I'm a bit worried.
~ They've started paying me in planks. I've nowhere to put them. I'm building a second store to hold the money.
. Close the door behind you!
"""},
	{"key": "cook", "sex": "m", "at": ["yd_cooker", "camp_fire", "cmp_stove"], "seen": "Nobody new has eaten here. I count bowls, you see. Have you asked %s?", "for": ["Cook"], "pur": [], "pass": ["Hungry?", "You've lost weight. Sit.", "I made too much. For you. On purpose."], "text": """
# {me}
= The pot's empty. | There's a bit at the bottom. It's the best bit.
> [!met] Bowl's there, spoon's there. Whatever they told you about the stew, it isn't true.
> [{me}_nose=told & !{me}_ack] {n:forage} stands next to me and says "more" or "no". It's the best stew we've ever had. I'm told. !! set {me}_ack 1
~ It's not burnt. It's finished.
~ Nobody's complained since the chair broke.
~ Too much pepper? Too little? Just nod or don't.
^ Another bowl?
* What's in the stew? -> {me}_stew
* [t_{me}_stew & !{me}_nose] You can't taste it, can you? -> {me}_taste
< More pepper? I never know, I mean. I never know with people.
* You feed everyone here? -> {me}_all
. Thanks for the bowl.

# {me}_all
> Every one, every night. You find out who's fighting by where they sit. {n:saw} and {n:hand} have been at two ends of my bench for two years. It's a long bench. I had it made long.
. You see everything from there.

# {me}_stew
> Roots, mushrooms, whatever fell in. You tell me. No, really. Tell me. What does it taste of?
- Smoke. And a great deal of pepper. -> {me}_smoke
- It's very good. -> {me}_good
. I'll finish it first.

# {me}_smoke
> Smoke. Ah. Smoke's bad, isn't it? I'll take it off the fire a bit. Thank you. Nobody ever says.
! mem 6 You told the cook the truth about the stew
. It was honest smoke.

# {me}_good
> That's what they all say. In just that voice.
! mem -2 You lied about the stew
. ... It's hot, at least.

# {me}_taste
> Keep your voice down! ... Since the fever, two springs ago. It's all just warm. Warm and wet. I cook from memory. I've been putting pepper in because I can feel pepper.
? med 3 | That can't be cured. | It comes back, sometimes. | Smell something strong each morning. Resin, mint, coffee. It wakes up slowly. -> {me}_never {me}_some {me}_wake
@ Help the cook's sense of taste
+ Sefu | Sefu, does that come back? | Slowly. Strong smells, every morning, the same four. I've seen it take a year. I've seen it work.
- Ask {n:forage} to taste for you. -> {me}_ask
. Your secret's safe.

# {me}_never
> Well. There's the soup and there's the bread, and there's you. All much the same, then.
! mem -5 You told the cook it was hopeless
. I'm sorry.

# {me}_some
> Does it? I dreamed about an onion last week. That could be a sign.
! mem 5 You gave the cook some hope
. A good one.

# {me}_wake
> Resin! We're a wood full of resin! I'll have half a tree by the bed. If I ever taste salt again, Captain, you'll hear me from your ship.
! set {me}_nose wake; mem 15 You told the cook how to get taste back; item meal 1; chip The cook is smelling trees
. Every morning, mind.

# {me}_ask
> And say what? "I've fed you warm pepper for two years"? ... They'd laugh. ... They'd laugh, wouldn't they. That wouldn't be so bad. I'd like to hear that.
! set {me}_nose told; mem 14 You got the cook some help; tie {i:forage} 6; item meal 1; town 2; chip Supper is safe again
. Save me a bowl.

# {me}_news
~ Two bowls went missing off the shelf and came back washed. We don't have anybody here who washes.
~ {n:elder} asked for seconds. That's never happened. Something's up with {n:elder}.
. Bring the bowl back!
"""},
	{"key": "forage", "sex": "w", "at": ["it_hives", "it_baskets", "it_trough", "it_gate", "it_smokerack", "trl_distpost"], "seen": "No strange boots in my wood. I'd know them by the heel. %s, perhaps.", "for": ["Forager"], "pur": [], "pass": ["You're treading on lunch.", "Quiet feet. Better.", "Hold out your hand. Berries."], "text": """
# {me}
= Hm? Oh. I was talking to the moss. | The moss forgives you. So I do.
> [!met] Don't move. ... There. You nearly stood on a mushroom older than your ship.
> [{me}_map=given & !{me}_ack] I went to see it. The old one, lying down. It's got saplings all along its back. I stayed till dark. !! set {me}_ack 1
~ This one's dinner. This one's a week in bed. They're twins, look.
~ It rained at four. You didn't notice. The snails did.
~ I found a boot. It had a mouse in it. I put it back.
^ Walk with me, if you're talking.
* How far out do you go? -> {me}_far
* What are you looking for? -> {me}_look
< I'm not only after mushrooms, you know.
- [{me}_wants & !{me}_map] I've seen that tree from the air. -> {me}_seen
. Watch your feet.

# {me}_far
> A morning out, an afternoon back. Past that the wood goes quiet, and I don't like walking where the birds won't. I leave a ribbon so I know where I stopped.
? survey 3 | Birds just move about. | What's past the ribbon? | Quiet wood's thin wood. There'll be open ground beyond it. -> {me}_birds {me}_past {me}_open
@ Work out why the wood goes quiet
. Good rule.

# {me}_birds
> They do. From there to here.
. Point taken.

# {me}_past
> If I knew that, I'd have moved the ribbon.
. Fair enough.

# {me}_open
> Open ground ... The light does come in low, at that end. So it isn't something. It's only an edge. I've been scared of an edge. I'll take a longer ribbon.
! mem 13 You explained the quiet wood; item meal 1; chip The ribbon moves tomorrow
. Send word what you find.

# {me}_look
> There was a tree here before all the others. My gran saw it standing. It went over in a storm, and they say you could hear it over in the next valley. I'd like to say hello. I've looked nine years.
! set {me}_wants 1
. That's a good thing to look for.

# {me}_seen
> You've what? You flew over it? You just ... flew over it. Nine years. Which way?
- Due south, then a touch east. Keep on past your ribbon. -> {me}_give
- Shall I spoil it, though? -> {me}_spoil
. Hard to say, from the air.

# {me}_give
> Past my ribbon! It was just past my ribbon, the whole time, and I went home for tea. ... Here. No, take it. Take the whole basket.
! set {me}_map given; mem 17 You told the forager where the old tree lies; item meal 2; chip Someone's going to meet a very old tree
. Say hello from me.

# {me}_spoil
> ... Yes. No! ... Ask me tomorrow. I want to have been looking one more day.
! mem 6 You didn't spoil the search
. Tomorrow, then.

# {me}_news
> [!clue:clearing] There's a clearing further down, towards Halden, up a creek. Big enough to put a ship in. The deer hate it. !! clue clearing
~ Something's been eating the bark off at the height of my head. It isn't deer. I'm not short.
~ {n:cook} takes everything I bring and never smells it first. A cook! Everyone smells it first.
. Quiet feet!
"""},
	{"key": "elder", "sex": "w", "old": true, "night": "up", "at": ["st_bench", "for_logbench", "it_well"], "seen": "Lost, is she? I was lost for a year once. It passes. Talk to %s.", "for": ["Elder"], "pur": [], "pass": ["Who's that?", "Ah. The one with the engine.", "Sit by me. You're blocking the sun, but sit."], "text": """
# {me}
= I'm asleep. | I'm old. I forgive quickly, I haven't the time.
> [!met] Come into the light. No, there. You've a face like a man who parks badly. Sit down.
> [{i:saw}_nine=cut & !{me}_ack] I've sat at that table. I put my hand flat on it. It's warm, that wood. It always was. !! set {me}_ack 1
> [{me}_name=told & !{me}_ack2] They're painting it on the gate. The real story. The young ones think it's the best thing they've ever heard. !! set {me}_ack2 1
~ I've sat here so long the bench has started to agree with me.
~ They ask me what it was like. It was wet. It was wet, and there was no bench.
~ You can tell a person by how they shut a gate. You'd be surprised.
^ I'm not going anywhere. Ask.
* You were here before the town? -> {me}_first
* Where does the name {place} come from? -> {me}_name
< They're very proud of the name of this place. I keep quiet.
- [{i:saw}_year & !{me}_ringtold] Did you hang a ring in a tree once? -> {me}_ring
. Keep the sun on you.

# {me}_first
> Two of us, one tent, and a dog that thought it was in charge. We meant to stay a week. The dog wouldn't leave.
- What happened to the other one? -> {me}_two
. Clever dog.

# {me}_two
> Forty years, and then a cough. That's most people's story, if they're lucky. I don't mind telling it. I mind people's faces when I do. Yours is all right.
! mem 6 You asked, and kept your face straight
. Tell me about the dog.

# {me}_ring
> ... Who's been talking? ... We'd no priest, and it was too big for my finger. So we hung it on a twig, and said, "We'll fetch it when we've built a church." We never built a church.
! set {me}_ringtold 1; mem 10 You found the ring in the tree
- It's still there. The tree grew round it. -> {me}_still
. I'm glad I asked.

# {me}_still
> It kept it for us. Well. Well, look at that. Tell {n:saw} he can do as he likes with it. No. Tell him he's to sit down, and I'll come over. I want to put my hand on it.
! mem 14 You told the elder the tree kept the ring; tie {i:saw} 8; town 2; chip The ring has its story back
. I'll walk slowly beside you.

# {me}_name
> {word}! After the great explorer, they say. There's a song. Shall I tell you what it was? You're not to laugh.
? heart 3 | I won't laugh. Much. | Go on. | I'll only laugh if you do. -> {me}_much {me}_goon {me}_box
@ Hear where the name comes from
. Keep it, if you like it better.

# {me}_much
> Then you'll have the explorer, like everybody else. He was very tall.
. I'm sure he was.

# {me}_goon
> No, no. You've got a telling sort of face. Come back when you've got a listening one.
. I'll practise.

# {me}_box
> It was on the stove. The first stove. It said {word} on the door, in iron letters. Somebody flew over and asked where they were, and that was the only word we could see. That's it. That's the great explorer. He was a stove.
! set {me}_name heard; mem 12 You laughed when the elder did
- They should hear it. It's better than the song. -> {me}_tell
. He kept you warm, at least.

# {me}_tell
> Better? A stove? ... He never went out, you know. Eleven winters. Which is more than you can say for an explorer. ... Fetch me my stick. I'm going to ruin a song.
! set {me}_name told; mem 12 You set the stove's story free; town 3; chip {place} knows who it's named after
. I'd like to hear that verse.

# {me}_news
~ {n:keep} has dusted the same crate since before you could fly. I've stopped asking. I count the dusting.
~ The dog's great-great-great-grandson is under this bench. He thinks he's in charge.
. Shut the gate after you.
"""},
	{"key": "carter", "sex": "m", "at": ["veh_loader", "veh_trailer", "veh_truck", "door:bld_barn", "door:store", "it_shelter"], "seen": "I'd have given her a lift. I give everybody a lift, whether they're going there or not. %s, maybe?", "for": ["Carter"], "pur": [], "pass": ["Is that yours, parked like that?", "Road's soft. Mind yourself.", "Race you to the gate! No? No."], "text": """
# {me}
= My engine's running. I'm practically gone. | I wasn't going anywhere. I've no fuel.
> [!met] Tell me you've got a spare belt on that ship. No? Then tell me something nice.
> [{me}_go=yes & !{me}_ack] I drove past the end of the road. It just turns into more road! Nobody told me! !! set {me}_ack 1
~ She pulls to the left. So do I, now. We go round corners like old friends.
~ Forty loads out, forty loads back. I've driven right round the world, and it was all the same ten kilometres.
~ I've named the potholes. That one's Bernard.
^ Go on, I'm only waiting for the grease to warm.
* Where does the road go? -> {me}_road
* What's wrong with the engine? -> {me}_engine
< Listen to that. Hear it? It goes tick. It never used to go tick.
. Say hello to Bernard.

# {me}_road
> To the end. I turn round at the end. Everyone turns round at the end. I've a map that goes further, but it's just a map.
? nerve 3 | Best stay on the road. | What stops you? | I've seen it from above. It goes on. Go once, with a full tank. -> {me}_stay {me}_stop {me}_go
@ Get the carter past the end of the road
. Ends are useful.

# {me}_stay
> That's what my father said. He's buried at the third pothole. Not in it. Near it.
. Sorry to hear it.

# {me}_stop
> Dinner, mostly. You get to the end, and it's half past four.
. Start earlier.

# {me}_go
> From above. You've seen it from ... and it just goes on? Without me? ... Full tank. Sandwiches. Tell nobody till I'm back, or they'll want things fetched.
! set {me}_go yes; mem 15 You sent the carter past the end of the road; chip Someone's going further than Bernard
. Bring something back.

# {me}_engine
> Tick. On the uphill. I've changed the belt, I've changed the oil, I've changed my hat.
? mech 3 | Turn the radio up. | It's under load, then. | Loose fan blade. It bends back when she pulls and clips the guard. -> {me}_radio {me}_load {me}_fan
@ Find the tick in the engine
. If it stops, worry.

# {me}_radio
> I tried that. Now it ticks in time.
. At least it's musical.

# {me}_load
> Under load. Like me. All right, that narrows it down to the bit that does the work.
! mem 4 You listened to the tick
. Keep listening.

# {me}_fan
> The fan ... Got it! There's a shiny line all round the guard! Six months of that! I'd started talking to it! Here, that's what I'd saved for a new engine. Part of it.
! mem 14 You found the tick; money 60; chip The hauler's quiet again
. You'll miss it.

# {me}_news
> [!clue:scour] There's a crew by that crashed hauler over Halden way that shoots at headlamps. I drive past with mine off, singing, so I don't think about it. !! clue scour
~ The road's sunk a hand since last month. Only the left side. Bernard's getting ideas.
. Mind the left side!
"""},
	{"key": "mend", "sex": "w", "at": ["town_washline", "door:town_hab", "door:town_cabin"], "seen": "I'd remember the stitching, and there wasn't any. See if %s knows.", "for": ["Mender"], "pur": [], "pass": ["Something broken?", "That buckle's going.", "Turn round. ... Good stitching. Mine."], "text": """
# {me}
= I've a needle in my mouth. | Mm. There. It's out. Go on.
> [!met] That sleeve's been mended by somebody who hated you. Come here.
> [{me}_coat=sent & !{me}_ack] A letter came. It fits. It fits! And he's got a boy, who's got my ears. !! set {me}_ack 1
~ People bring me a sock and stay for the afternoon. It's never about the sock.
~ I can mend anything but a zip. A zip's a lie with teeth.
~ This was a tent, then a sail, then a dress. It's going to be a tent again. It's tired.
^ Stand in the light while you talk.
* Whose coat is that? -> {me}_coat
< Not that one. That one isn't for sale. It isn't even for wearing.
* Can you mend my jacket? -> {me}_jacket
- [t_{me}_coat & !{me}_coat] I could carry that coat for you. -> {me}_carry
. Mind the pins.

# {me}_jacket
> I could. I won't. You've been shot at in that one. You don't sew that up, you leave it so you remember to duck.
? wits 3 | I'd rather look tidy. | I do duck. | Then sew it on the inside. So I know, and nobody else does. -> {me}_tidy {me}_duck {me}_inside
@ Get the jacket mended her way
. I'll duck.

# {me}_tidy
> Then buy a uniform.
. Ouch.

# {me}_duck
> There's a hole says otherwise. Two. There's two.
. I'll do better.

# {me}_inside
> On the inside. ... I like you. Hold still. I've put a red thread in it. It's not for luck. It's so I'll know it's you.
! mem 13 You had it mended on the inside; chip One red thread, on the inside
. I'll keep it on.

# {me}_coat
> My brother's. I made it for him the winter he left, and I was so angry I made it too small. On purpose. Then I let it out. Then I took it in. I've been doing that every winter since.
! set {me}_brother 1
- What size is it now? -> {me}_size
. It's a beautiful coat.

# {me}_size
> I don't know! I don't know how big he is! He was seventeen!
. Then it can't be wrong, either.

# {me}_carry
> And if it doesn't fit?
? heart 3 | Then he'll throw it away. | He'll be glad of it. | Leave the seams wide. Tell him you'll fix it when he comes. -> {me}_throw {me}_glad {me}_seams
@ Get the coat to her brother
. Another winter, then.

# {me}_throw
> That's what I say to myself at three in the morning. I don't need a second one.
! mem -4 You said he'd throw the coat away
. That came out wrong.

# {me}_glad
> Glad. He'd be polite. That's worse. ... Maybe next winter.
! mem 4 You talked about the coat
. Maybe.

# {me}_seams
> Wide seams. So it isn't finished. So he has to bring it back. ... Oh, that's sly. That's very good. Here, wrap it. Quickly, before I take it in again.
! set {me}_coat sent; mem 16 You took the coat off her hands; town 2; chip A coat is on its way to a brother
. It'll be on the next ship.

# {me}_news
~ Somebody left a glove on my step. A left one. Yesterday it was a right one. They aren't a pair. I'm being talked to, in gloves.
~ {n:saw} brought me a shirt with a pocket torn off. He keeps his hand in that pocket. You know which hand.
. Mind the pins!
"""},
	{"key": "well", "sex": "w", "old": true, "at": ["it_well", "it_trough", "it_shelter"], "seen": "She'd have come to me first. Everyone comes to the water first. Try %s.", "for": ["Well keeper"], "pur": ["trade"], "pass": ["Don't drop anything in.", "One cup, or two?", "Yours is already poured."], "text": """
# {me}
= The bucket's broken. For you. | It mended itself. Here, drink.
> [!met] Two cups for you, one for the well. No, you pour it back in. That's how it's done here.
> [{me}_told=all & !{me}_ack] They're all counting cups now. Out loud. It's very annoying and I'm very proud. !! set {me}_ack 1
> [{me}_told=dig & !{me}_ack] We're down two metres more. It came up brown, then grey, then you could see your face. !! set {me}_ack 1
~ Water's heavier in the morning. It is. I've carried it for forty years.
~ Sand in the cup's good luck. It's not, but there's always sand.
~ I can tell who's leaving. They fill everything they own, and they whistle.
^ Thirsty again?
* Why are there knots in your rope? -> {me}_knots
* Why pour the first cup back? -> {me}_cup
< It's an old thing, the cup. People laugh at it until they've been thirsty.
- [t_{me}_knots & !{me}_told] You have to tell them about the water. -> {me}_tell
. I'll pour mine back.

# {me}_cup
> So the well remembers you. My mother said it, and her mother. I think it was to teach children not to take the lot. But I still wouldn't skip it.
. It's a good rule either way.

# {me}_knots
> One for every arm's length down to the water. There were eleven when I was a girl. ... You can count them. I'd rather you did it quietly.
- Fourteen. -> {me}_count
. I didn't see a thing.

# {me}_count
> Fourteen. One more every ten years, and then one more in two. I've been wetting the rope higher up, so nobody sees.
! set {me}_knows 1
. That's a lot to carry on your own.

# {me}_tell
> And then what? They pack up. It's a trading post, nobody's born here. They'll go where the water is.
? survey 3 | Wells just dry up. | Dig, then. | The clay's sloping. Go down on the north side, there's more under it. -> {me}_dry {me}_dig {me}_north
@ Find the well more water
- Tell them to drink less. They'd rather count cups than leave. -> {me}_all
. Not today, then.

# {me}_dry
> Thank you. I'd wondered what to say at my own funeral.
! mem -4 You said wells just dry up
. I'm sorry. I'll think harder.

# {me}_dig
> Dig where? You can't dig everywhere, it's a dune. You dig a hole and it's somewhere else in the morning.
! mem 3 You want to help the well
. I'll look at the ground.

# {me}_north
> The clay ... It does come up wet on that side. I've stood in it! I thought it was the goats! Get out of my way, I need four people and a very long ladder.
! set {me}_told dig; mem 17 You found the well more water; town 3; chip {place} is digging, not packing
. North side. Mind the clay.

# {me}_all
> Count cups. ... They would, too. {n:carter} would make it a contest. ... Stand next to me when I say it. You don't have to do anything. Just stand there and look like it's normal.
! set {me}_told all; mem 14 You stood by the well with her; town 2; chip Everybody knows about the well
. I'm very good at standing.

# {me}_news
~ {n:guide} filled eleven bottles last night. For a one-day walk. I haven't asked.
~ The trough was licked dry and there are no animals in. I'm choosing not to think about it.
. One for the well.
"""},
	{"key": "guide", "sex": "m", "at": ["trl_distpost", "it_gate", "it_flagpole", "it_shelter"], "seen": "Not on my road. I look behind me a good deal, I'd have noticed. Did you ask %s?", "for": ["Dune guide"], "pur": ["trade"], "pass": ["Which way's north? Just checking.", "Sun's to your left. Good.", "Ah! You found us. So we're here."], "text": """
# {me}
= I don't know the way to where you're going. | Left at the big dune. I remember now.
> [!met] You came from the south. Did it look like the south to you? I'm only asking.
> [{me}_star=goat & !{me}_ack] I let her go in front now. She's got a little hat. We haven't been lost since. !! set {me}_ack 1
> [{me}_star=up & !{me}_ack] I waved at it. Last night, when it came over. You never know who's cleaning a window. !! set {me}_ack 1
~ Dunes walk, you know. About a hand a day. I've been overtaken.
~ People ask how far. I say, "Till you stop asking." It's usually about that.
~ Never follow your own footprints. I did that for nine hours once.
^ Are you going somewhere, or just standing nicely?
* How do you find your way out there? -> {me}_way
* What's the worst you've been lost? -> {me}_lost
- [t_{me}_way & !{me}_star] About that star of yours. -> {me}_star
. South's behind me. I think.

# {me}_lost
> Three days. Eleven people, and a bride. We came over the last dune and there was the wedding. Everybody cheered. They said, "Right on time." I've never told them.
. Your secret's safe with me.

# {me}_way
> One star. My grandfather gave it to me. Low in the west, bright, it doesn't blink. "Keep it on your right cheek," he said. I've walked by it for twenty years.
- And it's always been there? -> {me}_moved
. That's a good thing to be given.

# {me}_moved
> ... It was on my left cheek on Tuesday.
! set {me}_doubt 1
- Stars don't do that. -> {me}_star
. Maybe you turned round.

# {me}_star
> I've been thinking. If it moves, then where have I been taking people? And why did we always get there?
? wits 3 | You were lucky. | Who walks in front? | It isn't a star. It's a station, going round. And your goat knows the road. -> {me}_luck {me}_front {me}_goat
@ Work out what the star is
- It's somebody's window, up there. I've flown past it. -> {me}_up
. Sleep on it. Facing west.

# {me}_luck
> For twenty years? With a bride?
! mem -2 You called the guide lucky
. It's still a good record.

# {me}_front
> The goat. The goat goes in front, she likes to. Why?
! mem 5 You asked who walks in front
. No reason. Think about it.

# {me}_goat
> The goat. The goat! She stops when I'm wrong! I thought she was being difficult! Twenty years, I've been guided by ... I owe her an apology. I owe her a hat.
! set {me}_star goat; mem 16 You told the guide who the guide is; town 2; chip There's a new guide, with horns
. A small one. With holes.

# {me}_up
> Somebody's window. ... So all that time I was walking by somebody's kitchen light. ... That's better. That's a lot better than a star. A star doesn't care.
! set {me}_star up; mem 14 You told him there are people in his star; chip Someone's waving at a station
. They'd like that, I think.

# {me}_news
> [!clue:mesa] There's a flat hill over Halden way, on the north rim. If you're ever lost, get on top of it. You'll still be lost, but you'll see all of it. !! clue mesa
~ The big dune's a hand closer. I've put a stick in. I don't look at the stick.
~ {n:watch} says there's someone out there flashing a mirror. I said it's the sun. Now I'm not so sure about anything.
. Mind the big dune.
"""},
	{"key": "glass", "sex": "w", "at": ["yd_cooker", "town_crates", "town_pallet", "it_baskets", "door:store"], "seen": "I look at the light, mostly, not at who's in it. Ask %s, not me.", "for": ["Glassblower"], "pur": ["trade"], "pass": ["Hot! That one's hot.", "Elbows in, please.", "You've got the light right behind you. Lovely."], "text": """
# {me}
= I'm holding something hot, and I'm looking at you. | It's cooled down. So have I.
> [!met] Don't touch the green one. Don't touch the red one either, but for a different reason.
> [{me}_bottle=kept & !{me}_ack] I put it in the window. In the morning it throws a bit of blue on the bed. On the left side. That was his side. !! set {me}_ack 1
> [{me}_bottle=open & !{me}_ack] It made a sound. When the cork came out. Like somebody about to say something. !! set {me}_ack 1
~ Everything here was a dune last week. That jug was a dune. I'm not sure about you.
~ If it breaks, it was going to. If it doesn't, I made it.
~ Blow like you're trying not to wake someone. That's all there is to it.
^ Mind the shelf. Yes?
* There's a cork in that empty bottle. -> {me}_empty
* How do you make glass out here? -> {me}_make
- [t_{me}_empty & !{me}_bottle] What will you do with his bottle? -> {me}_what
. I'll keep my elbows in.

# {me}_make
> Sand, ash, and being stubborn. The sand's free. It comes in under the door. I sweep up in the evening and sell it in the morning.
? trade 3 | You should buy better sand. | Charge more. | Write on it where the sand came from. People pay for a place. -> {me}_buy {me}_more {me}_label
@ Help her sell more glass
. Best use for a dune I've seen.

# {me}_buy
> Buy sand. Here. ... Would you like to go outside and look around, and come back in?
. I heard it as I said it.

# {me}_more
> I did. For a week. I had a very tidy shelf that week.
! mem 3 You talked about prices
. Tidy's something.

# {me}_label
> "This cup was the big dune, the spring it came through the kitchen." ... Oh, that's good. That's true, too! I could do one for every storm. Here, this is for you. You'd only have to pay for it next week.
! mem 13 You gave her glass a story; money 45; chip The glass has names now
. I'll drink to the kitchen.

# {me}_empty
> It isn't empty. ... My husband blew it, the last winter. He'd no strength for a big one. You close the end while it's still soft, you see. So it's got his breath in. It's still in there.
! set {me}_his 1; mem 5 You asked about the bottle
. Then it's the fullest thing here.

# {me}_what
> A dealer offered me three hundred for it. For the colour. {n:mend} says keep it. {n:well} says let him out, he hated being indoors. I dust round it.
- Keep it. Put it where the light gets in. -> {me}_keep
- Open it outside, on a windy day. -> {me}_open
? heart 4 | Three hundred's a lot. | What would he say? | You already know. You've only been waiting for somebody to stand here. -> {me}_sell {me}_say {me}_know
@ Help her with the last bottle
. Dust round it a while longer.

# {me}_sell
> It is. It's exactly a lot.
! mem -7 You thought about the money
. I shouldn't have said that.

# {me}_say
> He'd say, "Is there any soup?" He wasn't a deep man. He was a warm one.
! mem 6 You made her think of soup
. Those are rarer.

# {me}_know
> ... Yes. I have. I do. Would you hold the door? He'd want to go out with a bit of a bang. The wind's from the west. He liked the west.
! set {me}_bottle open; mem 17 You held the door for them both; town 2; chip Somebody's gone west, with the wind
. I'll hold it as long as you like.

# {me}_keep
> In the window. It's been on the top shelf, in the dark. As if he'd done something wrong. ... Go on, you're taller. Get it down.
! set {me}_bottle kept; mem 14 You put his bottle in the light; chip There's a blue bottle in a window
. There. Morning side.

# {me}_open
> On a windy day. We've plenty. ... I'd have to not cry, or it'd look like I'd dropped it. All right. All right! Now, before I start tidying.
! set {me}_bottle open; mem 15 You went outside with her and the bottle; chip Somebody's gone west, with the wind
. I'll stand upwind.

# {me}_news
~ The sand's gone finer this month. It makes a cleaner green. Something big is moving, further out, to make sand like that.
~ {n:guide} bought a mirror. He never looks in one. He asked if it would work over his shoulder.
. Elbows!
"""},
	{"key": "watch", "sex": "m", "night": "up", "at": ["bld_tower", "sec_watchtower", "it_flagpole", "cmp_beacon", "it_lanternpost"], "seen": "I've had my eye on that sand all day. Nothing on two legs. %s sees people, I only see distance.", "for": ["Lookout"], "pur": ["trade"], "pass": ["I saw you an hour ago.", "All clear. Except you.", "Two flashes for hello!"], "text": """
# {me}
= I didn't see you. I see everybody, and I didn't see you. | There you are. Clear as day.
> [!met] You came in low, from the south, and you turned your lights off late. I write it all down. It's nice to have somebody to write down.
> [{me}_who=asked & !{me}_ack] They sent back one word. "Bread?" Bread! I said yes. I said yes eleven times, I couldn't stop. !! set {me}_ack 1
> [{me}_who=left & !{me}_ack] Four flashes last night, after the usual two. I don't know what four is. I sent four back. !! set {me}_ack 1
~ Nothing to the north. Very good nothing, today. You can see all of it.
~ I counted dunes again. There's one more, or I blinked.
~ They pay me to look for trouble. I've found a hat, twice. The same hat.
^ Keep your voice down. The horizon's listening.
* Who are you signalling? -> {me}_mirror
< See that? No, you wouldn't. There. Two flashes. That's evening, that is.
* Is it lonely, looking all day? -> {me}_lonely
- [t_{me}_mirror & !{me}_who] Have you ever asked their name? -> {me}_ask
. All clear.

# {me}_lonely
> It's not, if you do it right. You have to look at a thing until it's somebody. That dune's called Aunt. She doesn't say much, but she's always there.
? nerve 3 | I couldn't do it. | I look at stars like that. | You could come down some evenings. The dunes will keep. -> {me}_could {me}_stars {me}_down
@ Get him down among people
. Say hello to Aunt.

# {me}_could
> No. You fidget. I noticed that from up here.
. I've got a ship to run.

# {me}_stars
> Do you? Then you know. It's a big quiet, and you're in it, and it's fine.
! mem 6 You look at stars the way he looks at sand
. It's mostly fine.

# {me}_down
> Come down. And do what? Talk? ... {n:well} does shout "supper" up at me. I always thought it was for somebody else.
! mem 13 You told the lookout supper was for him; tie {i:well} 5; chip There's one more at supper
. It was for you.

# {me}_mirror
> I don't know! Six years. Somebody a long way off, on high ground. Two flashes at dusk. The first time, I thought it was a pot lid. I sent two back, for a joke. They've never missed a night.
! set {me}_friend 1
. Not one night, in six years.

# {me}_ask
> You can't ask a name with a mirror. You can say yes, and no, and "sand's coming". And what if it's only ... what if they're bored? What if it's a pot lid?
? heart 3 | It might be a pot lid. | Nobody's bored for six years. | Then ask them something you'd want to be asked. Ask them to supper. -> {me}_lid {me}_bored {me}_supper
@ Get him to write to his friend
- Don't ask. Some things are good because you don't know. -> {me}_leave
. Two flashes is a lot, you know.

# {me}_lid
> ... I'll just finish my shift.
! mem -4 You said it might be a pot lid
. That was a poor joke.

# {me}_bored
> No. No, you'd stop, wouldn't you. In the second year, say. You'd have a cold.
! mem 6 You believe in his friend with the mirror
. You'd have at least one cold.

# {me}_supper
> "Come to supper." That's four words. That's an hour of mirror. ... The sun's right. It's right now! Hold my hat. No, hold the book! No, hold both!
! set {me}_who asked; mem 16 You got the lookout to ask; town 2; chip Two lookouts are going to have supper
. I've got the hat. Go!

# {me}_leave
> That's what I think. I think that every night, and then I think the other thing. ... But you said it out loud, so I'll go with this one. Two flashes. That's plenty.
! set {me}_who left; mem 11 You left his mystery alone; chip Two flashes, every night at dusk
. See you at dusk.

# {me}_news
> [!clue:scour] When the air's clean I can see smoke over by the crashed hauler. Cooking smoke, no lamps. People who don't want to be written down. I wrote them down. !! clue scour
~ {n:glass} left something shining in a window. It caught my eye at breakfast. I've written "blue".
~ A dune fell over in the night. They do that. It sounds like someone sitting down.
. Two flashes!
"""},
	{"key": "rake", "sex": "w", "at": ["sf_rake", "it_saltpans", "sf_pans"], "seen": "There's one set of tracks out there I can't put a name to, but they're older than her. Try %s.", "for": ["Salt raker"], "pur": ["saltworks"], "pass": ["You've stepped in lunch money.", "Walk on the boards, please.", "Morning! Your boots are white. Good."], "text": """
# {me}
= You walked across a wet pan. I'd just done that pan. | It's skinned over again. You'd never know. Come on, then.
> [!met] Stop there. One more step and you're in somebody's soup. Come round by the boards.
> [{me}_trail=walked & !{me}_ack] I went. Four hours out. There's a chair, and a kettle, and the best view in the world. I sat till the kettle boiled. I'm going back on my day off. !! set {me}_ack 1
> [{me}_trail=left & !{me}_ack] Wind got the last of those footprints. I watched them go. I said goodbye, which is silly, to a boot. !! set {me}_ack 1
~ You rake towards yourself. People always push. You can't push salt, it sulks.
~ It takes nine days to make a pan of salt and one cloud to make it soup again.
~ My hands are the cleanest hands on the planet. Look at that. No, don't shake it, it stings.
^ Go on. I can rake and listen.
* What are you looking at, out there? -> {me}_prints
< See past the last pan? There's a line in the white. No, lower. That's footprints.
* Doesn't it hurt your eyes, all this white? -> {me}_white
- [t_{me}_prints & !{me}_trail] Those footprints. Will you follow them? -> {me}_go
. I'll take the boards.

# {me}_white
> First year, yes. Then you start seeing colours in it. There's a pink, about six in the evening, that I've never been able to tell anyone about.
? heart 3 | It all looks white to me. | I saw a bit of blue, once. | Tell me about the pink. I've got time. -> {me}_allwhite {me}_blue {me}_pink
@ Let her describe the colour
. Mind your eyes.

# {me}_allwhite
> Then you looked at it for about a second.
. Two seconds.

# {me}_blue
> That's the morning one! Good. That's the easy one, but good.
! mem 5 You've seen the blue in the salt
. I'll look for the others.

# {me}_pink
> It's like ... you know the inside of a shell? It's that, if the shell was pleased to see you. ... There. I've said it. It wasn't even hard.
! mem 13 You waited while she found the word for pink; chip Somebody at {place} is looking at six o'clock
. Pleased to see you. Got it.

# {me}_prints
> They go out. That's all. Straight out, left, right, left, and they never come back. They were here before me. The wind fills in everybody else's by supper, but not those.
- How old are they? -> {me}_old
- Maybe they came in by another way. -> {me}_way
. That's a long walk.

# {me}_old
> {n:pan} says they were there when he came, and he came with a full head of hair. Every morning I walk beside them a little way. Ten steps. Then I've got work.
! set {me}_ten 1
. Ten steps every day adds up.

# {me}_way
> That's what I tell people. "Went home by the other road." I've got it all worked out. They had soup.
. I hope it was good soup.

# {me}_go
> By myself? What if I get to the end of them?
- Then you'll know. Take water, and go. -> {me}_walk
- You don't have to. Ten steps is a good walk. -> {me}_stay
. Think about it over a pan.

# {me}_walk
> Then I'll know. Huh. It's only ever been "what if". It's never been "then". Right. Water, hat, and {n:sled}'s good compass, if she'll part with it.
! set {me}_trail walked; mem 15 You told her to follow the footprints; tie {i:sled} 3; chip Somebody's gone to see where the footprints end
. Come back by the same road.

# {me}_stay
> It is, isn't it? It's the best ten steps of the day. I don't need a kettle at the end of it.
! set {me}_trail left; mem 10 You let her keep her ten steps; chip There's a mystery left at {place}
. Everybody needs ten steps.

# {me}_news
> [{me}_ten & !{me}_n1] {n:bird} wants me to walk quieter. On salt! It's like being asked to eat toast quietly. !! set {me}_n1 1
~ The far pans dried two days early. The ground's warm out there, from underneath. I don't care for that.
~ A ship went over so low it drew a line in the wet. Dead straight. I've raked round it. It's quite nice.
. Boards!
"""},
	{"key": "pan", "sex": "m", "old": true, "at": ["it_saltpans", "sf_pans", "town_tank", "it_shelter"], "seen": "No visitors in the water. I look in the water a good deal. %s looks at the ground, ask there.", "for": ["Brine keeper"], "pur": ["saltworks"], "pass": ["Don't lean on the sluice.", "Rain by Thursday. You heard it here.", "Come and look at the sky. It's down there."], "text": """
# {me}
= There's a ripple in my pan and it's got your name on it. | It's gone flat again. So have I. What is it?
> [!met] Shh. Look down, not up. There. That's tomorrow's weather, that is, coming in over your left boot.
> [{me}_last=raked & !{me}_ack] We raked it. The whole of the old pan. It made eleven sacks, and it's the whitest we've ever sold. I kept a cup. He'd have wanted to charge me for the cup. !! set {me}_ack 1
> [{me}_last=kept & !{me}_ack] Children come and look in it now. They pull faces. I put a bench by it. !! set {me}_ack 1
~ Brine's like a cat. Shut the gate and it wants to be the other side.
~ I've had wet feet for thirty-one years. You stop minding at about nineteen.
~ You can hear it make, at night. Little ticks. It's the salt getting up.
^ Quietly. It copies you.
* Why's that pan never been raked? -> {me}_pan
< Every pan here's been raked a hundred times. All but the one behind me.
* You can tell weather from a puddle? -> {me}_sky
- [t_{me}_pan & !{me}_fixed] Is that pan losing water? -> {me}_leak
- [{me}_whose & !{me}_last] What will you do with your brother's pan? -> {me}_do
. I'll step back slowly.

# {me}_sky
> A puddle, he says. That's a hundred and ten paces of sky, lying down so you can reach it. High cloud goes the colour of milk. Dust goes the colour of tea.
? survey 3 | And what's that brown bit? | So tea means stay home. | That milk's moving against the wind. There's another wind above it. -> {me}_mud {me}_tea {me}_wind
@ Read the sky in the water with him
. Milk and tea. I'll remember.

# {me}_mud
> That's mud.
. Right.

# {me}_tea
> Tea means shut the gates, tie the sleds and put the actual tea on.
! mem 4 You learned what the tea-coloured sky means
. Sensible.

# {me}_wind
> ... So there is! Thirty-one years, and I took that for a smudge on my own eye. Two winds! Well, that's why Thursday's always wrong.
! mem 14 You showed him the second wind; chip The weather at {place} has got better
. Now it'll be right by Friday.

# {me}_pan
> My brother filled that one. He opened the gate, and he said, "Nine days, and we'll be rich." He went to town for sacks. It was a bad road, that week.
! set {me}_whose 1
- I'm sorry. -> {me}_sorry
. It's a good-looking pan.

# {me}_sorry
> It was a long time ago. But you see, if I rake it, that's his nine days over. So I top it up. I've been topping it up since I had hair.
. That's a lot of buckets.

# {me}_leak
> You noticed. It's been dropping a finger's width a night. I've been telling myself it's birds. There aren't any birds.
? mech 3 | It's got a hole in. | It'll be round the gate. | It's the gate's bottom board, the grain's gone. Turn it over, and pack it with clay. -> {me}_hole {me}_gate {me}_board
@ Find where the brine gets out
. Thirsty birds.

# {me}_hole
> I'd got that far.
. Sorry.

# {me}_gate
> I thought so, too. I'll have it up tomorrow, then, and be cross at it.
! set {me}_fixed 1; mem 5 You helped him look for the leak
. Take a spare board.

# {me}_board
> Turn it over! He cut that board. The good side's been facing the mud this whole time. ... That's him all over, that is.
! set {me}_fixed 1; mem 14 You mended his brother's gate; chip The oldest pan at {place} holds water again
. It's a good side.

# {me}_do
> I'm seventy-one. Somebody's got to say how this ends, and it was meant to be him.
- Rake it. He went for sacks. He wanted it raked. -> {me}_rake
- Leave it as it is. It's the best mirror on the planet. -> {me}_keep
. No hurry. It's only brine.

# {me}_rake
> He did, didn't he? He was furious about sacks. ... {n:rake} will have to help, I can't bend that far. Nine days, brother. Give or take.
! set {me}_last raked; mem 16 You said his brother wanted it raked; tie {i:rake} 4; town 2; chip They're raking the old pan at last
. Get good sacks.

# {me}_keep
> It is a good mirror. I've watched myself go bald in it. All right. It's not a pan, then. It's a window. He'd laugh till he fell in.
! set {me}_last kept; mem 12 You called his brother's pan a mirror; chip There's a piece of sky at {place} that nobody rakes
. Somebody should put a bench there.

# {me}_news
> [{me}_fixed & !{me}_n1] {n:block} came to look at my gate, and stroked the board. He does that to things that last. !! set {me}_n1 1
~ I saw a light in the water last night that wasn't in the sky. I looked twice. Then I went in.
~ The brine's tasting of iron this week. Not that I taste it. {n:taste} does, or says she does.
. Mind the ripple.
"""},
	{"key": "block", "sex": "m", "at": ["it_cutter", "sf_blocks", "it_saltheaps"], "seen": "If she'd stood still long enough, I'd have carved her. No. %s, maybe?", "for": ["Block cutter"], "pur": ["saltworks"], "pass": ["Don't lick that wall.", "That's a kitchen you're leaning on.", "Hold still! ... No, go on. Got it."], "text": """
# {me}
= You're a hard one to carve. Too many corners. | That's knocked a corner off. Sit down, then.
> [!met] Ah, a new face! Turn left. More. Chin. Oh, that's a very good ear. Sorry. What did you want?
> [{me}_wall=roof & !{me}_ack] {n:sled} helped me with the canvas. All of them, under one roof! It rained on Tuesday and I slept. I've never slept in rain before. !! set {me}_ack 1
> [{me}_wall=rain & !{me}_ack] We had a shower. Everybody came out and watched themselves go. {n:taste} waved at hers! I've started again, and they're better. !! set {me}_ack 1
~ Walls first, then canvas, then prayers. In that order.
~ A salt house is warm in the cold and cool in the heat, and gone in the wet.
~ This block's got a crack in it. I can hear it. Tock. Hear that? A good one says "tick".
^ Talk to me, I've got a saw in one hand.
* Whose faces are those? -> {me}_faces
< Mind the back wall, please. They're looking at you. I haven't finished their eyes.
* What happens to a salt house in the rain? -> {me}_rain
- [t_{me}_faces & !{me}_wall] That wall of faces. Do you want it to last? -> {me}_last
. I won't lick anything.

# {me}_rain
> It gets rounder. Then it gets shorter. Then you say thank you, and you build the next one. My first had a balcony. For a month!
- Why not build in stone? -> {me}_stone
. A month's a good balcony.

# {me}_stone
> My father built in stone. I grew up in a house that was finished. Nobody ever sang in it. You only sing when you're building.
? wits 3 | Stone's drier, though. | You could sing anyway. | So you don't build houses. You build the building. -> {me}_dry {me}_sing {me}_building
@ Work out what he likes about it
. Sing up, then.

# {me}_dry
> It is drier. I'll give stone that.
. It's got that going for it.

# {me}_sing
> In a finished house? You'd feel a fool. ... I might try it. Quietly.
! mem 5 You told him to sing in a finished house
. Start in the kitchen.

# {me}_building
> I build the ... yes! That's what I've been trying to tell {n:pan} for ten years! I'm going to carve that. In salt. It'll be gone by spring. Perfect!
! mem 14 You said the thing he'd been trying to say; chip There's a motto on a wall, until it rains
. Spell it right. Or don't.

# {me}_faces
> Everyone. Everybody who's worked here. I do a face when they come, and I fix it up when they change. {n:rake} has got a new line, just there. That's a laughing line. I was so pleased.
- And when it rains? -> {me}_drip
. They're very like.

# {me}_drip
> Noses first. It's always noses. I sit out with a tarp and hold it over the ones I like best, and I'm ashamed about it in the morning.
! set {me}_tarp 1
. Who do you start with?

# {me}_last
> I've got canvas for one good roof. I could put it over them. Or I could sell the canvas and let the rain have its turn, like it does with everything here.
- Cover them. Some people only get one face. -> {me}_roof
- Let it rain. You'll carve them again, as they are now. -> {me}_let
. I'd ask the faces.

# {me}_roof
> Only one face. ... {n:pan} won't be here for ever, will he? No. No, you're right. Up it goes, today, before I think about the money.
! set {me}_wall roof; mem 15 You got him to cover the faces; tie {i:sled} 3; chip There's a dry wall at {place}, with everybody on it
. Do his ears last.

# {me}_let
> As they are now. Not as they were. That's ... yes. A face that can't change isn't a face, it's a coin. I'll invite everyone! We'll have soup, and get wet!
! set {me}_wall rain; mem 13 You told him to let the rain have the faces; town 1; chip Next time it rains, there's a party
. Save me a dry seat.

# {me}_news
> [{me}_tarp & !{me}_n1] {n:bird} asked me to carve him a bird. With legs that long! In salt! I've broken nine legs. !! set {me}_n1 1
~ Someone ordered forty blocks for a house further out. No name, no windows. Who wants no windows?
~ I found an old tool in a deep seam. Bronze, or near it. Somebody was cutting salt here before salt had a price.
. Tick. Good block, that.
"""},
	{"key": "sled", "sex": "w", "at": ["sf_sled", "veh_trailer", "veh_truck", "door:bld_barn", "door:store", "it_shelter"], "seen": "I'd have overtaken her. I overtake everybody. See if %s was looking.", "for": ["Sled driver"], "pur": ["saltworks"], "pass": ["Race you to that post.", "You brake like a kitchen.", "Too slow! I've been here ages!"], "text": """
# {me}
= I'd race you, but I'd have to talk to you after. | Fine. You're forgiven. First one to blink's a sack of salt.
> [!met] Is that your ship? What's it do, flat out? No, don't tell me. Tell me. No! Don't. I'll only be upset.
> [{me}_race=beat & !{me}_ack] I beat it! I went past her post like it was parked! And then I turned round and I put mine next to hers. One hand further on. One. !! set {me}_ack 1
> [{me}_race=post & !{me}_ack] I drove out and painted her post. Red. You can see it for miles now. I waved at it. I don't care who saw. !! set {me}_ack 1
~ There's nothing to hit out there. People don't understand how frightening that is.
~ Wax on the runners. Not oil. If anyone says oil, get off their sled.
~ I once raced a cloud. It cheated. It went over things.
^ Quick, then. Everything's quick.
* What's that post, way out on the flats? -> {me}_post
< See that little black stick, out where the sky starts? That's not a stick.
* How do you stop on salt? -> {me}_stop
- [{me}_mum & !{me}_race] Are you going to beat your mother's mark? -> {me}_beat
. I'm walking. Slowly. On purpose.

# {me}_stop
> You don't. You plan. You start stopping about when you'd like to be starting. I've gone clean through {n:taste}'s washing. Twice. The same shirt.
? trade 3 | That sounds dear in shirts. | You could buy her a longer line. | Sell the store a buffer: old sacks, stacked. You stop, they stay dry. -> {me}_shirt {me}_line {me}_buffer
@ Find her a way to stop
. I'll stand behind something.

# {me}_shirt
> It was one shirt! It's just very unlucky.
. Poor shirt.

# {me}_line
> A longer line's just more to hit.
! mem 4 You tried to save the washing
. Fair point.

# {me}_buffer
> And they'd pay ME to run into it? In front of people? You're wasted on a ship. You should have a shop, with a crash in it.
! mem 13 You found her something soft to run into; tie {i:taste} 4; chip Shirts are safe at {place}
. One crash a day. Two on market days.

# {me}_post
> That's how far my mother got on one push. One. Downwind, no engine, singing. She stuck a post in where she stopped, and she walked home and said, "Beat that." I was eight.
! set {me}_mum 1
- Have you ever tried? -> {me}_try
. That's a very long way.

# {me}_try
> Every year. I get to a hand's width off. Every year! It's like she knew. ... It's like she's got her foot out.
! set {me}_hand 1
. She sounds like fun.

# {me}_beat
> The wind's right this week. The runners are done. It's just, if I go past it ... then she's not the furthest thing out there any more.
- She said "beat that". She'd want you to. -> {me}_yes
- Then don't. Go out and see it instead. -> {me}_see
. Hand's width. Goodness.

# {me}_yes
> She did say it. She said it with her mouth full. Right! Hold my coat. No, I need my coat. Hold my nerve!
! set {me}_race beat; mem 16 You told her to beat the mark; chip There's a new furthest thing on the Pale Flats
. Sing, on the way.

# {me}_see
> Just ... go and see it? Not at speed? I've never seen it slowly. I don't think I know what colour it is.
! set {me}_race post; mem 14 You sent her to look at the post; chip Somebody's bringing paint out to the flats
. Take a brush.

# {me}_news
> [{me}_hand & !{me}_n1] {n:pan} says there's two winds. Two! I've been racing with one! What's the other one been doing? !! set {me}_n1 1
~ There's a soft patch, out past the last marker. It wasn't soft last month. I threw a stone, and it went in and said "gulp".
~ I saw lights on the flats, low, in a row. By the time I'd got the sled out, they'd gone. Nobody outruns me. Nobody!
. Race you!
"""},
	{"key": "taste", "sex": "w", "at": ["door:bld_barn", "door:store", "it_saltheaps", "town_crates", "sf_blocks"], "seen": "I'd have offered her a pinch, and she'd have pulled a face. I remember faces. No. Ask %s.", "for": ["Salt taster"], "pur": ["saltworks"], "pass": ["Tongue out. No? Pity.", "Coarse or fine?", "I saved you a pinch of the good one."], "text": """
# {me}
= You've left a taste in the air, and it isn't a nice one. | That's better. That's nearly sweet.
> [!met] Hold out your hand. That's first rake. That's third. That's the one we sell to people we don't like. Well?
> [{me}_truth=told & !{me}_ack] I told them. I said it standing on a sack. Do you know what {n:block} said? He said, "We know, love. You put sugar in the soup." Two years! !! set {me}_ack 1
> [{me}_truth=hid & !{me}_ack] The tongs worked. I hold it up, I hum, I tap it. They think it's a new method. It IS a new method. !! set {me}_ack 1
~ Good salt squeaks. Bad salt crunches. That's most of the job.
~ They put my name on the sacks. My name! I look at the sacks and I feel ill.
~ Somebody wants it blue. You can't have blue. I said I'd see what I could do.
^ Close the door, the damp gets in.
* What does the best salt taste of? -> {me}_best
* You haven't touched your soup. -> {me}_soup
< That's my lunch. It's been my lunch since eleven. It's very nice, I expect.
- [{me}_know & !{me}_truth] What will you tell the others? -> {me}_tell
. No pinch for me, thanks.

# {me}_best
> Oh. It's ... it's bright. It's like being woken up by somebody you like. And then it goes, and you want it back.
? wits 3 | So, salty. | You make it sound sad. | You said "it's". Then you had to remember it. -> {me}_salty {me}_sad {me}_remember
@ Listen to how she says it
. I'll have a pinch after all.

# {me}_salty
> Yes. Salty. Well done.
. I've got a gift.

# {me}_sad
> Do I? It isn't sad. It's only salt.
! mem 4 You asked her about the best salt
. If you say so.

# {me}_remember
> ... You're quick. Keep your voice down. I haven't tasted one thing in two years. Not salt, not soup. I had a fever, and it went, and it took that with it.
! set {me}_know 1; mem 8 You guessed, and you kept your voice down
- Who else knows? -> {me}_who
. Your secret's safe.

# {me}_soup
> It's soup. I know it's soup, because it's in a bowl.
? med 3 | Eat up, then. | You should rest more. | You had a fever, didn't you? Taste can go like that. It can come back, too. -> {me}_eat {me}_rest {me}_fever
@ Find out what's wrong
. I'll let you eat.

# {me}_eat
> Mm. Lovely. Soup.
. Enjoy it.

# {me}_rest
> I rest. I lie there and think about lemons.
! mem 3 You were kind about the soup
. Lemons. All right.

# {me}_fever
> It can ... come back? Nobody told me that. I didn't ask. I couldn't ask, could I? Smell things, you say. Every day. The same four. All right. All right!
! set {me}_know 1; mem 15 You told her that taste can come back; chip Somebody at {place} is smelling lemons
. Start with something strong.

# {me}_who
> You. And the soup. I go by the squeak, and the shine, and how it sits in the hand. I've not been wrong yet. But it says "tasted" on the sack.
. Not wrong in two years is something.

# {me}_tell
> If I say it, they'll need a new taster. If I don't, I'm a liar with my name on a sack.
- Tell them. You've been right for two years without it. -> {me}_told
- Don't tell them. Show them your way, and call it a method. -> {me}_method
. Sleep on it. On a sack.

# {me}_told
> Without it. I've been right WITHOUT it. ... That's not a liar, is it? That's better than a tongue. Out of the way, I need something to stand on.
! set {me}_truth told; mem 16 You got her to tell them; tie {i:block} 4; town 2; chip Nobody at {place} needs to taste the salt
. Pick a dry sack.

# {me}_method
> A method. With tongs! People love tongs. Nobody argues with tongs. I'll teach it to somebody young, and then it won't matter whose mouth it was.
! set {me}_truth hid; mem 11 You gave her a method, with tongs; chip There's a new way to test salt
. Hum a bit, too.

# {me}_news
> [{me}_know & !{me}_n1] {n:sled} brought my shirt back. Folded. She'd never folded a thing before, you could see where she'd given up. !! set {me}_n1 1
~ A buyer sent a whole load back. He said it was too good. I've read the letter four times. What does that even mean?
~ Somebody's selling our sacks with sand in them, three towns over. Our sacks! My name!
. One pinch!
"""},
	{"key": "bird", "sex": "m", "night": "up", "at": ["it_shelter", "sf_survey", "it_lanternpost", "town_watertower", "it_flagpole"], "seen": "I only count birds. There were none, so I'd have been glad to count a person. Ask %s.", "for": ["Bird counter"], "pur": ["saltworks"], "pass": ["Shh. Oh, it's you. Still, shh.", "Nought so far today.", "Quick, get down! ... No. It was a sack."], "text": """
# {me}
= You frightened off nothing at all. But you could have. | Nothing's forgiven you. It told me so. Come and sit.
> [!met] Don't move. Don't. Move. ... No, it's a glove. You can move.
> [{me}_flock=pool & !{me}_ack] One! One came! It stood in the pool on one leg and looked at my wooden one, and it looked at me, and it was so disappointed! I've written it down in ink! !! set {me}_ack 1
> [{me}_flock=sky & !{me}_ack] I wrote to the counter on the north lakes. They're all up there. Four thousand! They're fine! They just like it better! I cried on a sandwich. !! set {me}_ack 1
~ Nought. That's a number, you know. You still have to count to get it.
~ They're pink. Did I say? Pink, with legs like bad handwriting.
~ I keep the lamp low at night, in case they're shy.
^ Whisper it.
* What are you counting? -> {me}_count
* Is that bird made of wood? -> {me}_wood
< Don't mind her, she's not real. She's there so that the others won't feel they're the first.
- [t_{me}_count & !{me}_flock] Why do you think they stopped coming? -> {me}_why
. I'll go on tiptoe.

# {me}_wood
> I made her. I gave her my own spoon for a beak. {n:taste} did the pink. It took nine tries. The first eight are in the shed, looking at each other.
? heart 3 | It looks like a chair. | She looks patient. | You've been keeping her company, haven't you? Not the other way round. -> {me}_chair {me}_patient {me}_company
@ Say what the wooden bird is for
. She's got your spoon.

# {me}_chair
> It started as a chair.
. It shows. In a good way.

# {me}_patient
> She is! She's the best of us. She's never once said, "Are they coming?"
! mem 6 You said something nice about the wooden bird
. Good bird.

# {me}_company
> ... I have my supper out there. I tell her the numbers. ... It's always the same number. She's very good about it.
! mem 13 You saw who the wooden bird was for; tie {i:rake} 3; chip Someone's having company at supper
. Ask somebody with a real spoon, too.

# {me}_count
> The birds! Every spring, the shallow pools went pink with them. Two thousand and six, my first year. Then nine hundred. Then forty. Then it was me and a pencil.
- When was the last one? -> {me}_one
. That's a sad pencil.

# {me}_one
> Three years ago, on a Monday. It walked up and down, as if it was waiting for a bus. Then it left. I should have said something.
! set {me}_monday 1
. What would you have said?

# {me}_why
> I've a page for that. "Too loud." "Too salty." "Me." It's a short page.
? survey 3 | Perhaps they forgot. | Something's changed in the water. | Every pool here's been banked up for salt. They wade. You need one left shallow. -> {me}_forgot {me}_water {me}_shallow
@ Find out what drove the birds off
- They might be somewhere else, and happy. Has anybody asked? -> {me}_ask
. It isn't you.

# {me}_forgot
> Birds don't forget. I've read that. I've also written it, in the thing I read.
. Then they remember you.

# {me}_water
> In the water! I'll put it on the page. "The water." That's the best one on there.
! mem 5 You added a line to his page
. Cross out "me".

# {me}_shallow
> They wade! Of course they wade, look at the LEGS! One pool. One! {n:pan} could let the bank down on the little one by the ... oh, I'm going to have to talk to somebody!
! set {me}_flock pool; mem 16 You worked out why the birds stopped coming; tie {i:pan} 5; town 1; chip There's a shallow pool at {place}, and nobody's to rake it
. Go. Run. Quietly.

# {me}_ask
> Asked? Who'd I ask? There's a ... there is a counter up at the north lakes. We've never spoken. I thought it'd be showing off. With my nought.
! set {me}_flock sky; mem 12 You told him to write to the other counter; chip A letter's gone north, about birds
. Tell them your nought. They'll understand.

# {me}_news
> [{me}_monday & !{me}_n1] {n:rake} walked past at dawn, and she'd wrapped her boots in cloth. For me! I didn't know where to look, so I counted her. One. !! set {me}_n1 1
~ I heard wings at two this morning. Big ones. Slow. I didn't write it down. I don't know which page it'd go on.
~ There's feathers on the far shore, all in one spot, laid out neatly. Birds don't do neat.
. Shh!
"""},
	{"key": "seam", "sex": "m", "at": ["it_quarryface", "it_blockstack", "it_derrick"], "seen": "Nobody's come down off that cliff but stone. Try %s, they look up more than I do.", "for": ["Quarrymaster"], "pur": ["quarry"], "pass": ["Mind the edge. It moves a bit every day. I move it.", "Red's for walls. Pale's for showing off.", "Morning, Captain. The cliff's in a good mood."], "text": """
# {me}
= I put a hand on you and you rang hollow. | There. That's a sounder note. Come in off the edge.
> [!met] Don't stand under the pale band. It isn't loose. It's just how I start every conversation, and nobody's died of it yet.
> [{me}_stairs=kept & !{me}_ack] We're cutting round it. It costs me nine days, and there's a stair in the middle of my quarry going up to nothing. I ate my lunch on it. Best seat in the canyon. !! set {me}_ack 1
> [{me}_stairs=moved & !{me}_ack] Forty-one treads, numbered in chalk, and up they went again beside the well. The children were on them before the last one was level. !! set {me}_ack 1
~ You don't cut stone. You ask it where it was going to break anyway.
~ Deep red is a flood. Pale is a hundred dry years. I've got the whole weather up there, if you read downwards.
~ If you hear three taps, that's work. If you hear one, that's me dropping something.
^ I can talk and tap. Go on.
* How do you know where to cut? -> {me}_where
* What's wrong up there today? -> {me}_find
< I've stopped work on the top step. First time in eleven years, and it isn't the weather.
- [t_{me}_find & !{me}_stairs] Have you decided about that staircase? -> {me}_decide
. I'll go round the edge.

# {me}_where
> You wet it, and you wait. The line that dries last is the one that'll open. My first master knew that. He also thought the moon was a hole, so you've got to pick what you keep.
- What else did you keep? -> {me}_kept
. Wet it and wait. I'll remember.

# {me}_kept
> "Leave the top one rough." Every wall he built, there's one block on top he never finished. He said a wall that's done has got nothing to stay up for.
! mem 5 You asked what his master taught him
. That's good for people, too.

# {me}_find
> Stairs. Inside the rock. I took out a block, and behind it there's a tread, and behind that there's another. Worn in the middle! The cliff's grown shut over somebody's front steps.
? survey 3 | They're only stairs. | Stairs go somewhere. | Worn in the middle means people went both ways for a long, long time. -> {me}_only {me}_some {me}_both
@ Read the stairs for him
. I'd have stopped, too.

# {me}_only
> That's what I told the lads. Then not one of us would stand on them.
. Fair enough. I wouldn't either.

# {me}_some
> They go up two steps and stop at my thumb. After that it's all rock, and it's rock I've got orders for.
! mem 4 You looked at his staircase
. Then it's up to you.

# {me}_both
> Both ways. ... So they came home. I'd been thinking it was how they left. I don't know why that's better, but I'll sleep.
! mem 14 You told him the stairs were for coming home; chip There's a stair in the cliff at {place}, and it's friendly
. Sleep well, then.

# {me}_decide
> It sits in the best red I've ever opened. That's a barn, a bridge and half a school. I can go round it and lose nine days, or lift it out whole and stand it up in the town.
- Go round. Let it be where it was built. -> {me}_round
- Stand it up in town, where feet can use it. -> {me}_lift
. It's kept this long.

# {me}_round
> Nine days. The bridge people'll have something to say about it. ... And they'll say it to a man sitting on a staircase. Right. Round we go.
! set {me}_stairs kept; mem 14 You told him to cut round the stairs; chip The quarry at {place} has a bend in it now
. Bring a cushion.

# {me}_lift
> Feet. Yes. It's a stair, it isn't a picture of a stair. I'll number every tread, and if one of them goes back crooked, you never saw it.
! set {me}_stairs moved; mem 14 You told him to give the stairs to the town; town 1; chip {place} is getting a very old staircase
. Which end's the top?

# {me}_news
> [t_{me}_find & !{me}_n1] {n:step} came down here to count my stairs. He got eleven. I got nine. We've agreed not to talk about it. !! set {me}_n1 1
~ There's a crane driver swears she heard knocking from inside the cliff. It was dinner time. It was probably dinner.
~ Somebody wants a hundred pale blocks and won't say for what. Pale's for graves or for temples. I asked which. They said, "Which is cheaper?"
. Three taps. I'm listening.
"""},
	{"key": "kiln", "sex": "w", "at": ["it_kiln", "it_baskets", "door:town_store"], "seen": "Everyone I meet's holding a pot, and I look at the pot. Sorry. %s looks at faces.", "for": ["Potter"], "pur": ["quarry"], "pass": ["Hot! Hot. Sorry. Habit.", "That's a third, that one. Thirds are for friends.", "I saved you a mug that leans your way."], "text": """
# {me}
= You've gone cold on one side. It happens to pots, too. | Turn round, get some heat on it. That's it.
> [!met] Don't touch the blue ones, they're still thinking. Everything else you can pick up. If you drop it, it was a third.
> [{me}_glaze=hers & !{me}_ack] I opened the kiln this morning, and it's not her blue. It's greener. It looks like the shade under the big arch. Somebody asked me who made it, and I said, "Me." Out loud! !! set {me}_ack 1
> [{me}_glaze=old & !{me}_ack] Nineteen firings, and there it was. Her blue, right at the back, on one little cup. I cried on it. It didn't crack. She'd have been so rude about the shape. !! set {me}_ack 1
~ You can't hurry a kiln. You can only annoy it.
~ I break one in every batch. On purpose, and first. Then nobody's nervous.
~ The leaning ones sell best. People like a cup that's listening.
^ Yes, but stand back a bit, you're in my draught.
* Why does every pot have a thumbprint? -> {me}_thumb
* Thinking about what? -> {me}_blue
< I say they're thinking. It's me that's thinking. They're just the wrong blue.
- [t_{me}_blue & !{me}_glaze] Any luck with the blue? -> {me}_choose
. I'll keep my hands in my pockets.

# {me}_thumb
> Because it's got to be somebody's. I pressed one in when I was six, by mistake, and my teacher wouldn't let me smooth it out. "Now it knows who to be cross with."
? heart 3 | That's one way to sign it. | So it's a mistake you kept. | So every one of them has been held, before anyone buys it. -> {me}_sign {me}_mist {me}_held
@ See what the thumbprint is for
. I'll check my mug.

# {me}_sign
> It's cheaper than paint.
. It's got that going for it, too.

# {me}_mist
> Six thousand times, by now. I think that makes it a habit.
! mem 4 You asked about her thumbprint
. A good one.

# {me}_held
> Oh. Oh, that's ... I'd never have said it like that. I'd have said "quality control". Here. This is a first. I don't give away firsts.
! mem 14 You saw what the thumbprint was for; money 12; chip You own a first
. I'll never drop it.

# {me}_blue
> My teacher had a blue. Everyone's got one of hers somewhere, look at the shutters! She never wrote it down. She said, "You'll have it in your hands." I haven't got it in my hands. I've got clay in my hands.
. Maybe it's under the clay.

# {me}_choose
> I'm so close. Or I'm miles off. I could go on hunting for hers till I get it. Or I could stop, and see what comes out when I'm not trying to be her.
- Find hers. Somebody should still be able to make it. -> {me}_find
- Make your own. She had hers. -> {me}_own
. It's nearly blue from here.

# {me}_find
> Somebody should. When I go, that's twice it's gone. All right. More copper. Less swearing. I'll write every single one down this time, and I'll leave the book where a six-year-old can reach it.
! set {me}_glaze old; mem 13 You sent her back to the old blue; chip Somebody at {place} is writing down a colour
. Big letters, then.

# {me}_own
> She did have hers. She'd had hers for so long, I forgot that she'd ever not had it. ... What if it's ugly?
- Then it's an ugly pot. You break one every batch. -> {me}_ugly
. Then it'll be yours, and ugly.

# {me}_ugly
> I do! I'm brilliant at breaking them! Right. Out of my light, I've got nothing to copy and I need to see it.
! set {me}_glaze hers; mem 15 You told her to make her own blue; tie {i:weft} 2; chip There'll be a new colour at {place}
. I'm out. I'm gone.

# {me}_news
> [t_{me}_blue & !{me}_n1] {n:weft} says she's got a thread of the old blue, right in the middle of the rug. She won't let me pull it. I wouldn't let me, either. !! set {me}_n1 1
~ I dug clay by the dry fork, and there was a pot in it already. Fired. Same thumb as mine! Well, not mine. Same size.
~ A trader bought forty plain bowls, and asked for no thumbprints. I put them underneath.
. Hot! ... See? Habit.
"""},
	{"key": "weft", "sex": "w", "old": true, "at": ["it_loom", "st_bench", "it_shelter"], "seen": "I'd have put her in, if I'd seen her. She's not in. Have you asked %s?", "for": ["Weaver"], "pur": ["quarry"], "pass": ["You're a thin yellow line, near the bottom. For now.", "Lift your feet, that's wool.", "I've given you a bit of red this week."], "text": """
# {me}
= I unpicked you. It took no time at all. | Hand me that end. We'll put you back in, and tighter.
> [!met] Sit where I can see your colours. Hm. Dust, dust, and something loud on the shoulder. I can work with that.
> [{me}_gap=shut & !{me}_ack] I closed it. One row, grey, very quiet. You'd not know it was ever open, unless I showed you. And I'd have to like you. !! set {me}_ack 1
> [{me}_gap=open & !{me}_ack] It's still open. But I've sewn round the edge, properly, so it's a window and not a hole. You can put your hand through it. I do. !! set {me}_ack 1
~ Every day's a row. Some of them are only grey. You need those, or the rest falls out.
~ The flood year's that thick one. I wove it with wet hands.
~ People ask is it finished. Am I dead?
^ My hands know what they're doing. Ask me.
* Is that the whole town, in there? -> {me}_town
* What happened just there? -> {me}_hole
< Look at it, go on, you've got eyes. And then you'll ask about the hole. They always do.
- [t_{me}_hole & !{me}_gap] Do you want that gap closed? -> {me}_close
. Mind your wool.

# {me}_town
> Forty-three years of it. Births are orange. That's {n:seam}, he was enormous. Weddings are two threads twisted, and that one there is two threads untwisting, and we don't talk about that one.
? trade 3 | That must be worth a lot. | Has anyone tried to buy it? | You've got every debt, birth and quarrel in there. That's not a rug, that's the town's papers. -> {me}_lot {me}_buy {me}_papers
@ Tell her what she has made
. He's still enormous.

# {me}_lot
> It's worth a sore back.
. That's fair.

# {me}_buy
> Twice. One of them wanted to cut it in half, to fit a wall. I showed him where the door was. He hadn't lost it, I just showed him.
! mem 4 You asked who had tried to buy the rug
. I'd have shown him twice.

# {me}_papers
> The town's ... well, now. We had a man here from the Guild asking for papers! And {n:seam} said we hadn't any! I'll carry it over there myself. I'll make him read the flood.
! mem 14 You saw that the rug was the town's papers; town 1; chip {place} has papers now, and they're woolly
. Roll it out slowly.

# {me}_hole
> That's my Aron. He went out on a freighter, the year of the pale band. You can't weave somebody who's not here, and you can't weave as if they never were. So I go round.
! set {me}_aron 1
. It's a careful sort of hole.

# {me}_close
> It pulls. Every row since, it pulls a bit crooked. My hands say close it. The rest of me says, what if he comes back, and there's no room?
- Close it. You can always weave him in again, at the new end. -> {me}_shut
- Leave it. But hem it, so it stops pulling. -> {me}_hem
. Nobody's hurrying you.

# {me}_shut
> At the new end. ... He'd not be nineteen at the new end. He'd be a grown man, with a beard, I expect, a bad one. Yes. That's where he'd be. Pass me the grey.
! set {me}_gap shut; mem 15 You told her where there would be room for him; chip A row was finished at {place}
. Keep some orange by.

# {me}_hem
> Hem it. Forty-three years I've been weaving, and nobody's said "hem it". You sew, do you? No. You've got the coat of someone who doesn't sew.
! set {me}_gap open; mem 15 You told her to hem the gap; tie {i:kiln} 2; chip There's a window in the rug at {place}
. The coat's fine. It's fine!

# {me}_news
> [{me}_aron & !{me}_n1] A freighter crew came through, and I asked them, like I always ask. One of them knew a man called Aron who snores in tune. Mine did that! It's not proof. It's orange, though. I put a bit in. !! set {me}_n1 1
~ {n:roof} hasn't been down a ladder in weeks. I've had to weave him along the top edge.
~ The old ones here wove too. {n:kiln} dug up a bit of it. Same knot. I'd thought I invented that knot.
. That's your row done.
"""},
	{"key": "roof", "sex": "m", "at": ["it_lanternpost", "door:town_hab", "door:bld_step", "door:bld_court"], "seen": "I've got the best view in town, and I've seen nobody. Try %s, down there with the rest of you.", "for": ["Roofer"], "pur": ["quarry"], "pass": ["That's the ground, is it? I'd forgotten.", "Your hat's got a hole in the top. I'm an expert.", "Up or down, Captain? Down. Pity."], "text": """
# {me}
= I can see you being sorry from up here. It isn't very big. | That's better. That one had some height to it.
> [!met] Don't tell anyone I'm standing on this. It's a step. A step isn't the ground. There's a bet.
> [{me}_bet=lost & !{me}_ack] I walked to the well. On my feet, in front of everybody. Paid up, and then {n:weft} gave me the money back, because she'd bet I'd do it for a good reason. !! set {me}_ack 1
> [{me}_bet=won & !{me}_ack] Forty days! I came down, and I fell over. Nobody tells you about knees. I've bought a new ladder with the money. It goes nowhere, I just like it. !! set {me}_ack 1
~ Roofs here are flat. So the rain comes and sits down with you. That's my living.
~ You can cross the whole town and only jump twice. Three times on washing day.
~ People keep their secrets indoors and their peppers on the roof. I know who's got good peppers.
^ Quick, before my foot slips and it costs me sixty.
* What's the bet? -> {me}_what
* What do you see from up there? -> {me}_see
- [t_{me}_what & {me}_girl & !{me}_bet] Four days left. What about your daughter's play? -> {me}_play
. I saw nothing. You were on a step.

# {me}_what
> That I can't go forty days without touching the ground. Sixty, it's worth. {n:cut} pulls my dinner up in a bucket. I'm on thirty-six! I've had soup in a wind. You haven't lived.
- Who else is in on it? -> {me}_who
. How do you drink it?

# {me}_who
> Everyone. My girl's holding the money. She's eight. She's in a play on day thirty-eight, she's a flood. ... The school's got a pitched roof. I've looked at it from every side. You can't see in.
! set {me}_girl 1
. A flood's a big part.

# {me}_see
> Who's got a light on, mostly. {n:kiln} never sleeps on a firing night. {n:step} goes up those old steps at dusk, and he's always slower coming back. Somebody ought to walk with him, but I'm busy being up here.
? nerve 3 | Sounds lonely. | You could shout to him. | You're the one who sees him. That makes it your job, bet or no bet. -> {me}_lone {me}_shout {me}_job
@ Get him to look after the old man
. Good eyes, those.

# {me}_lone
> It's not lonely. It's ... tall.
. Tall, then.

# {me}_shout
> I do shout. He waves at the wrong roof.
! mem 4 You worried about the old man with him
. It's a kind thought.

# {me}_job
> Ow. That went straight in. ... All right. There's a rope and a lantern, and I could hang a light down over the bad stretch, every night. From up here! It still counts!
! mem 14 You gave him something to look after; tie {i:step} 5; chip Somebody's lighting the old steps at {place}
. It counts more.

# {me}_play
> She says she doesn't mind. She said it like a door closing. But it's only a play, and it's four days, and it's sixty. She could have new boots.
- She'll grow out of the boots. -> {me}_down
- Ask them to play it outside, under the roof you're on. -> {me}_out
. That's between you and a flood.

# {me}_down
> She will, won't she? She'll have big stupid feet, like me, and she'll walk about on them, and she'll remember. ... Which way's the ground? That way. Oh, it's horrible.
! set {me}_bet lost; mem 15 You talked him down off the roof; chip A flood had her father in the front row
. Bend your knees.

# {me}_out
> Outside. In the square! And I could do the rain! From above! With a bucket! Oh, she'll be so wet. She'll be so happy!
! set {me}_bet won; mem 15 You moved the play to where he could see it; town 1; chip The flood at {place} will have real water
. Warn the front row.

# {me}_news
> [t_{me}_what & !{me}_n1] {n:seam} offered me a hundred to come down and carry a block. I said, "Whose side are you on?" He's got forty on me falling off. !! set {me}_n1 1
~ There's a light goes along the far rim some nights. It stops where the old houses are. Then it goes out, as if somebody shut the door.
~ I can see right into the crate behind the store. I won't say what's in it. It's all left boots.
. Tell the ground I said hello.
"""},
	{"key": "cut", "sex": "w", "at": ["it_carver", "it_blockstack", "it_well"], "seen": "If they'd sat down near me, I'd have started on their nose. Nobody's sat. Ask %s.", "for": ["Stone carver"], "pur": ["quarry"], "pass": ["There's grit in your eyebrows. Suits you.", "Don't ask what it is. I don't know yet.", "I did your chin on a doorpost. Hope you don't mind."], "text": """
# {me}
= I had you as a good straight edge. I'll have to look at that again. | Hold still. Yes. You'll do. There's a chip, but you'll do.
> [!met] Before you say anything: it's not a dog. It might be a hare. It might be somebody's uncle. Say the first thing you see. No, don't!
> [{me}_stone=blank & !{me}_ack] She came for her stone. I'd left it blank, just polished it, top to bottom. She laughed until she had to sit down on it. She says she'll use it as a bench till it's wanted. !! set {me}_ack 1
> [{me}_stone=bees & !{me}_ack] I put bees on it. Forty bees, and not one word about being brave. She counted them. She said one of them's going the wrong way, and that one's her. !! set {me}_ack 1
~ You take away everything that isn't a hare. It's the "isn't" that takes the time.
~ Pale stone shows every mistake. Red stone forgives you. I'm a red stone person.
~ A chisel's only a question, asked quite hard.
^ Talk. I'll keep tapping, it's not rude, it's rent.
* So what is it? -> {me}_what
* Is that one a gravestone? -> {me}_grave
< That one behind me's not for sale. It's ordered. She's coming on Thursday to see how it looks. Yes. She is.
- [t_{me}_grave & !{me}_stone] What will you carve on her stone? -> {me}_words
. I'll look at it from over there.

# {me}_what
> It's been a hare since spring. Then the ear came off, and it was a seal for a week. I've never even seen a seal! {n:roof} says from above it looks like bread.
? heart 3 | It could be bread. | Leave the ear off. | It looks like something that's just heard its name. -> {me}_bread {me}_ear {me}_name
@ See what's in the stone
. It's got a kind back.

# {me}_bread
> Get out. No, stay. But that hurt.
. Good bread, though.

# {me}_ear
> With one ear, it's a hare that's been through something. Hm. I'd buy that hare a drink.
! mem 5 You liked the hare with one ear
. So would I.

# {me}_name
> Heard its ... don't move. Say that again. No, don't, I've got it. It's the neck! I've had the neck asleep! Oh, you horrible, clever person, I've got to do the whole neck.
! mem 14 You saw what the animal was doing; chip Something at {place} has just heard its name
. It says thank you.

# {me}_grave
> Old Berrin's. She's ninety, she's got the bees out past the arch, and she's in no hurry. She just wants to see it first. "I've paid for worse surprises." She wants me to choose the words, and I've been sharpening that chisel for two weeks.
. Sharp enough, I'd say.

# {me}_words
> Everything I think of sounds like a stranger wrote it. "Beloved." She'd throw it at me. She's got the arm for it, too.
- Don't write anything. Let her tell people herself, while she can. -> {me}_blank
- Forget the words. What did she keep all her life? -> {me}_bee
. You've got until Thursday.

# {me}_blank
> Nothing on it? For ninety years? ... No. For the ones she's still having. Oh, that's good. That's cheeky. She'll think it was my idea, and I'm going to let her.
! set {me}_stone blank; mem 14 You told her to leave the stone blank; chip There's a bench at {place} with a long wait ahead of it
. I was never here.

# {me}_bee
> Bees. Bees! And I've been sat here with a dictionary! She talks to them, you know, she tells them the news. I'll need the small chisel. The very small chisel.
! set {me}_stone bees; mem 14 You told her to carve the bees; tie {i:weft} 2; chip Someone at {place} is carving forty bees
. Don't forget the wings.

# {me}_news
> [{me}_stone & !{me}_n1] {n:step} asked what I'd put on his. I said, "How many steps was it?" He's gone off to count again. That's him happy till winter. !! set {me}_n1 1
~ There's a face on the arch at the Red Gate. It's just weather. But it's good weather. I'm jealous.
~ {n:seam} brought me a stone with a leaf in it. A whole leaf, in the rock! I can't touch it. What would I add?
. Tap, tap. Off you go.
"""},
	{"key": "step", "sex": "m", "old": true, "night": "up", "at": ["it_flagpole", "it_gate", "trl_distpost", "st_bench"], "seen": "I'd have counted her. I count everything that goes by. No. You could try %s.", "for": ["Keeper of the steps"], "pur": ["quarry"], "pass": ["A hundred and six. A hundred and ... oh, now look.", "You walk in threes. Did you know?", "Evening. That's you, and you make nine."], "text": """
# {me}
= I left you out of the count today. First time I've done that to a person. | Very well. You're back in. One.
> [!met] Two hundred and twelve. Hold on to that for me, would you? Two hundred and twelve. Now then. Good day.
> [{me}_count=told & !{me}_ack] I told the children it's never the same twice. They were up there before I'd finished. They got two hundred and thirty! One of them had counted a lizard. !! set {me}_ack 1
> [{me}_count=note & !{me}_ack] I wrote it on the post, the way you said. Two hundred and twelve, and today's date. Tomorrow I'll write tomorrow's. I do feel lighter. !! set {me}_ack 1
~ They cut those steps before there was a town. Nobody knows what was at the top. It's just a flat bit, with a view.
~ I've been up in rain, in wind, and once by mistake.
~ Going up is for the knees. Coming down is for the head.
^ Go on. I've put a finger on the number.
* What are you counting? -> {me}_what
* Why does it change? -> {me}_why
< It was two hundred and nine on Monday. I don't mention it to people. I'm mentioning it to you.
- [t_{me}_why & !{me}_count] Are you still worried about the count? -> {me}_worry
. Two hundred and twelve. Got it.

# {me}_what
> The Steps. Up to the old lookout. I was hired to keep them swept, and I thought, well, I'll count them while I'm here. That's thirty-one years.
- Who hired you? -> {me}_hired
. That's a lot of sweeping.

# {me}_hired
> A gentleman from the Lodge. He paid me a year in advance, and he never came back. I keep thinking he'll come round the corner and ask how many. I should like to have the answer.
! mem 5 You asked who hired him
. He's still in your debt, I'd say.

# {me}_why
> Two hundred and nine. Two hundred and fourteen. Two hundred and twelve. Either the steps are changing, or I am. And I've swept them, Captain. They look the same as ever.
? survey 3 | You've lost count, that's all. | Sand could be hiding a few. | The wind buries the bottom ones and digs them out again. The steps do change. Your count's been right each time. -> {me}_lost {me}_sand {me}_right
@ Find out who's changing, him or the steps
. I'd count them again.

# {me}_lost
> Yes. I expect that's it. I expect that's exactly it.
! mem -4 You told him he had lost count
. I didn't mean it like that.

# {me}_sand
> A few, perhaps. I do sweep. But the wind sweeps as well, and it's got more broom.
! mem 6 You thought of the sand
. There you are, then.

# {me}_right
> Right each time? Every ... thirty-one years. ... I've been lying awake over that. I thought I was going, bit by bit, a step at a time. Would you excuse me? There's something in my eye. It's the wind.
! set {me}_sure 1; mem 18 You showed him that his count was right; chip The keeper of the steps is sleeping better
. It's a dusty spot.

# {me}_worry
> [{me}_sure] Not worried! But what shall I tell people? They ask how many. They want a number to take home.
> It keeps me awake, if you want to know. People ask how many, and I've got three answers, and they're all mine.
- Tell them it's never the same, and to count for themselves. -> {me}_tell
- Write each day's number on the post, with the date. -> {me}_post
. Say "plenty".

# {me}_tell
> Count for themselves! Then there'd be other people up there. Counting. Out loud, I expect, and wrong. ... I should like that very much.
! set {me}_count told; mem 13 You told him to let others count; town 1; chip Everyone's counting steps at {place}
. Watch for lizards.

# {me}_post
> With the date. Like a log. A ship keeps a log, doesn't she? She doesn't say where she is for ever. Only for today. That's a very restful idea.
! set {me}_count note; mem 13 You gave his count a date; tie {i:roof} 3; chip There's a number on the post at {place}
. Fair winds, Keeper.

# {me}_news
> [t_{me}_hired & !{me}_n1] {n:cut} offered to carve the number at the bottom step. I said, "In pencil?" She laughed so much that she had to put down the hammer. !! set {me}_n1 1
~ There were footprints on the top step, this morning. Only on the top step. Large, and very tidy.
~ On a clear night you can see a light, out past the last beacon. It isn't a star. It's too shy.
. That's you off, then. Eight.
"""},
	{"key": "flock", "sex": "w", "at": ["it_fold", "it_trough", "it_ricks"], "seen": "If it hasn't got four legs, I've not counted it. Try %s.", "for": ["Shepherd"], "pur": ["herding"], "pass": ["Shut the gate. Whichever gate. Shut it.", "Morning! Not you. Her. And you, all right.", "You've wool on you. No, leave it, it's a compliment."], "text": """
# {me}
= You left a gate open in me, that's what you did. | Pull it shut behind you, then. There. No harm out.
> [!met] That's Margaret. That's Margaret as well. They're all Margaret. You shout it once, and everybody comes.
> [{me}_marg=led & !{me}_ack] We followed her! All of us, the whole hill, in a line, me at the back. And there's a hollow up there with grass to your knee. My gran used to talk about it. I thought she'd made it up! !! set {me}_ack 1
> [{me}_marg=bell & !{me}_ack] Hear that? Ting. That's her, off up the hill again. I don't run any more. I have my tea and I listen to where she is. !! set {me}_ack 1
~ A sheep isn't stupid. She just hasn't made up her mind, and neither has the one next to her.
~ Wind's from the north, so they'll all be facing south. Best weathervane there is, sixty bottoms.
~ I've delivered more babies than the doctor at Halden. Mine walk in ten minutes. I don't bring it up.
^ Walk with me. I can't stop, they notice.
* Why are they all called Margaret? -> {me}_name
* Where's that one going? -> {me}_off
< That's one gone again. The same one! Every evening, straight up, by herself, and she's got no business up there.
- [t_{me}_off & !{me}_marg] What will you do about Margaret? The one that wanders. -> {me}_choose
. I'll get the gate.

# {me}_name
> I had proper names for them once. Then we had a bad winter, and I'd to read out a list in the spring. I wasn't doing that twice. Now it's one name, and there's always a Margaret.
? heart 3 | That's one way to save paper. | So none of them's ever gone. | You remember every one of the old names, don't you? -> {me}_paper {me}_gone {me}_old
@ Hear what the one name is for
. Good name. Carries well.

# {me}_paper
> It does save paper. Aye. That's what it does.
. I didn't think before I said that.

# {me}_gone
> That's the idea of it. It works most days. It's a bit thin in March.
! mem 6 You understood about Margaret
. March doesn't last.

# {me}_old
> Bramble. Tuppence. Dot. Dot's mother. The Duchess ... all thirty-one. I say them going up the hill, when it's only me and the wind. You're the first who's asked. Don't you dare be nice about it.
! mem 16 You asked for the old names; chip Thirty-one names get said on the hill above {place}
. Tell me about the Duchess some time.

# {me}_off
> Up. She climbs to the split rock, and she stands and looks at nothing. I fetch her down, and I'm up there again next evening. My knees are older than I am.
? survey 3 | Perhaps she likes the view. | There's something up there she wants. | She's old enough to remember. I'd look past the rock, for where there used to be grass. -> {me}_view {me}_want {me}_grass
@ Work out what she's looking for
. She sounds like someone I know.

# {me}_view
> There's no view. It's a rock. She's got her nose against it.
. A close view, then.

# {me}_want
> She wants her head looking at. ... What, though? There's nothing up there but up.
! mem 3 You wondered about the wandering one
. That's what she said, too.

# {me}_grass
> She is the oldest. She was here before the slip came down ... You think there's a way through, behind? And she's been telling me every night, and I've been carrying her home!
! set {me}_way 1; mem 12 You worked out what the old ewe remembers
. She's been very patient with you.

# {me}_choose
> I could put a bell on her, and let her go where she goes, and stop running. Or I could follow her for once, with the whole lot behind me, and look a proper fool if it's only a rock.
- Follow her. She's asked you often enough. -> {me}_follow
- Give her a bell, and give your knees a rest. -> {me}_bell
. Ask Margaret.

# {me}_follow
> All of us? Up there, in a line, behind a sheep? ... {n:wall} will see. {n:wall} will never let me forget it. Right. First light. I'll bring the good stick.
! set {me}_marg led; mem 14 You told her to follow the old ewe; chip A whole flock went for a walk behind one sheep at {place}
. Let her go first.

# {me}_bell
> A bell! So I'd know. It isn't the going that bothers me, it's the not knowing. I've got my gran's, it's got a crack in it. It sounds like dropping a spoon.
! set {me}_marg bell; mem 13 You gave the wanderer a bell; chip There's one bell on the hill at {place}, and it's cracked
. You'll always know it's her.

# {me}_news
> [{me}_marg & !{me}_n1] {n:knit} wants to know which one's the famous one. I told him, "Margaret." He stood there for a quarter of an hour. !! set {me}_n1 1
~ Something was standing on the ridge at dawn. Tall. The girls all looked at it, and then went back to eating. So it's fine, whatever it was.
~ One of them's eaten a page of {n:relay}'s log. A whole Tuesday. He says it wasn't an important one.
. Margaret! Not you. Off you go.
"""},
	{"key": "relay", "sex": "m", "night": "up", "at": ["town_mast", "inf_relay", "town_genset", "door:town_hab"], "seen": "I've heard nine people today. I've not seen one. Try %s, over.", "for": ["Relay keeper"], "pur": ["herding"], "pass": ["Receiving you, Captain. Over.", "You're very clear today. It's because you're standing there.", "Quiet on all channels. Lovely, isn't it? Over."], "text": """
# {me}
= I turned you down a bit. For my own sake. | Turning you up again. There. Good strong signal. Over.
> [!met] Hello, {place}, {place}, who's calling, over? ... Oh. You're in the room. You just say it, then, and it goes in. Marvellous.
> [{me}_voice=told & !{me}_ack] I answered it. I said, "This is the relay. I heard you. I've always heard you." And there was this long hiss, and then she said, "Oh, good." That was all. I've been smiling since Tuesday. !! set {me}_ack 1
> [{me}_voice=sent & !{me}_ack] I read it out, on every channel, at midnight. "Somebody's asking for you." Four people wrote in. One of them's getting on a ship. !! set {me}_ack 1
~ I pass it all on and I don't listen. That's the job. I don't listen quite carefully, so I'd know if something was wrong.
~ Everybody says "can you hear me" first. Nobody ever says what they'd do if I couldn't.
~ On a still night I can get Halden's kettle. Don't ask me how. It's in B flat.
^ You have the channel. Go ahead, over.
* Do you ever talk to anyone in person? -> {me}_talk
* What's the strangest thing you've heard? -> {me}_odd
< There's one that comes in at ten past two. It isn't for anybody. It isn't in the book.
- [t_{me}_odd & !{me}_voice] The voice at ten past two. Will you answer? -> {me}_choose
. Over and out.

# {me}_talk
> This is me doing it. How is it? I'm never sure what to do with my arms. On the air you haven't got arms.
- You're doing well. Fold them. -> {me}_arms
. It's going fine. Over.

# {me}_arms
> Folded. Oh, that's good. That's them out of the way. You could have a whole conversation like this!
! mem 6 You showed him what to do with his arms
. You're having one.

# {me}_odd
> Ten past two in the morning, every tenth night. A woman. She says, "Are you there?" She waits a bit. Then she says, "Never mind." Twelve years. I'm not supposed to answer. I'm a relay. I only pass on.
? wits 3 | A ghost, I expect. | Somebody's lost, maybe. | Every tenth night. That's a ship on a long loop, and you're the only mast she passes. -> {me}_ghost {me}_lost {me}_loop
@ Work out who it could be
. That's a long time to say "never mind".

# {me}_ghost
> That's what {n:peat} says. I do wish people would stop saying it. I'm on my own up here at ten past two.
! mem -2 You said it was a ghost
. She sounds polite, for a ghost.

# {me}_lost
> Lost people say where they are. She never says where. She just asks where I am. Well, not me. "You."
! mem 4 You worried about the voice with him
. It might be you.

# {me}_loop
> A freighter! On the long loop, out and back, ten days, ten days ... and one light on the hill each time. She's not calling the relay. She's calling the light. That's my reading lamp!
! set {me}_ship 1; mem 14 You worked out who calls at ten past two; chip Somebody up at {place} leaves a lamp on
. Leave it on tonight.

# {me}_choose
> I've broken no rule in nineteen years. Not one! If I answer, that's me talking, on an open channel, about nothing. Or there's the proper way. I could log it and send it on, to everyone, and see whose it is.
- Answer her. Say you're there. You always have been. -> {me}_answer
- Send it on, everywhere. Somebody's missing that voice. -> {me}_send
. It's six more days till she calls.

# {me}_answer
> What would I say? "Yes"? ... Yes. I'd say yes. It's not much of a speech, but she only asked the one question.
! set {me}_voice told; mem 15 You told him to answer the voice; chip The relay at {place} has started talking
. Fold your arms first.

# {me}_send
> On all channels. "Message for anyone." There's a form for that. I've never used it! It's got a little box for "reason", and I'm going to write "twelve years".
! set {me}_voice sent; mem 13 You had him pass the voice on; town 1; chip A question went out from {place} on every channel
. It's a good reason.

# {me}_news
> [t_{me}_odd & !{me}_n1] {n:flock} came up and sat with me till ten past two. She brought a lamb. It said something on an open channel, and I've had a complaint. !! set {me}_n1 1
~ There's a beacon out east that's answering a question nobody's asked. It just says "yes", every hour.
~ Somebody's been humming on the weather band. Beautiful voice, wrong tune.
. Standing by. That's what I do. Over.
"""},
	{"key": "thatch", "sex": "w", "at": ["door:town_hab", "door:bld_long", "door:bld_round", "it_ricks"], "seen": "I was watching the sky. You don't take your eye off it. Try %s.", "for": ["Thatcher"], "pur": ["herding"], "pass": ["Feel that? It's trying the corners.", "It's four-three to me since the spring.", "Hold your hat. No, hold it. It listens."], "text": """
# {me}
= Blew in, blew out, did you? I know the type. I fight it for a living. | All right. You came back round to the front. It never does that.
> [!met] Quick, in the lee. It's in a foul temper. The wind, not me. I'm winning.
> [{me}_truce=on & !{me}_ack] I left the north end loose, like you said. One rope. It came in the night, and it played with that rope till morning, and it never touched another straw. I think it only wanted to be let in. !! set {me}_ack 1
> [{me}_truce=off & !{me}_ack] Double stones on every rope, and you know what it did? Nothing. It went round! It went round us, like a dog that's been told. Five-three. !! set {me}_ack 1
~ Every stone on those ropes has got a name on it. It's whoever's asleep underneath.
~ Straw's only grass that's been given a job.
~ It had a chicken house last year. It gave it back, too, two miles off, with the chicken in it. That's just showing off.
^ Talk fast, it's coming round to the west.
* What's the score? -> {me}_score
* Why do the roofs have ropes? -> {me}_rope
< There's one roof I'd not sleep under. It's mine. I've never had the time.
- [t_{me}_rope & !{me}_truce] How will you do your own roof? -> {me}_choose
. I'm holding my hat.

# {me}_score
> Four-three. It got a chimney, a washing line, and {n:knit}'s good trousers. I got four winters without a leak. I had it at four-two, but the trousers were up on a line I'd tied myself.
- Whose fault was the knot? -> {me}_knot
. It's close, then.

# {me}_knot
> Mine. I was thinking about something else. I was thinking about somebody else, all right? And the wind saw. It knows when you're not looking.
! mem 6 You asked about the knot
. Did somebody else see?

# {me}_rope
> Because you can't stop it, so you give it something to pull on. A nailed roof goes all at once. A roped one shrugs. My mother lost a nailed one. She was in it.
? nerve 3 | Terrible luck. | And you've been getting even since. | You're not keeping score with the wind. You're keeping watch for her. -> {me}_luck {me}_even {me}_watch
@ Ask what the fight is about
. Rope, then. I'll remember.

# {me}_luck
> It wasn't luck. It was nails.
. No. I see that.

# {me}_even
> Four-three. You're quick. Most people laugh at the bit with the trousers, and then they go home.
! mem 6 You saw why she keeps score
. I did laugh, a bit.

# {me}_watch
> ... It drops, you know, about four in the morning. It goes dead still. I always wake. I go and stand outside, and it's as if we're both listening for her. I've never told that to somebody with a face.
! mem 16 You saw what the score is for; tie {i:flock} 2; chip The wind at {place} goes quiet at four
. I won't tell the wind.

# {me}_choose
> It's got to be done before the big one, and I've straw for one go. I could tie it down like a drum, double stones, not a hair loose. Or there's an old way, my mother's. You leave the north end open, one rope free, and let it play.
- Do it your mother's way. Let it have its rope. -> {me}_free
- Double stones. It isn't getting this one. -> {me}_tight
. Do it before four in the morning.

# {me}_free
> Her way. On her roof, it would've ... yes. If they'd let her do it her way, instead of with nails, she'd still be telling me I'm doing it wrong. One rope. For the wind.
! set {me}_truce on; mem 14 You told her to leave the wind a rope; chip One roof at {place} has a rope that isn't tied to anything
. And a stone with your own name on.

# {me}_tight
> Ha! Yes! Tight as a drum! Let it bring its friends! {n:wall}! {n:wall}, I need every stone you've got that you don't love!
! set {me}_truce off; mem 13 You told her to win; tie {i:wall} 3; chip The heaviest roof on the hill is at {place}
. Five-three. I can feel it.

# {me}_news
> [t_{me}_score & !{me}_n1] I found the trousers. They're on the split rock, filled with wind, sitting up. I've left them. They look happy. !! set {me}_n1 1
~ There's straw gone from the back rick. It's neat. Wind doesn't do neat, so that's a person or a very clever goat.
~ I heard it say something last night, through the gap in the door. "Hoo." I said, "Me."
. Mind the corner. It waits there.
"""},
	{"key": "peat", "sex": "m", "at": ["it_peatstack", "it_smokerack", "it_shelter"], "seen": "I look down, mostly. I'd have seen her if she was under something. Ask %s.", "for": ["Peat cutter"], "pur": ["herding"], "pass": ["Is it dinner? It feels like dinner.", "Black hands. Clean heart. Don't shake either.", "You smell of space. It's a bit like eggs."], "text": """
# {me}
= I had half a pie for you, and I ate it. Because of what you did. Also because of the pie. | We're all right. There's cheese.
> [!met] Don't mind the hands, that's three thousand years, that is. It doesn't come off. Have you eaten?
> [{me}_box=left & !{me}_ack] I put mine in, right beside his. Two pies, an onion, and a note. I wrote, "It was a good day, I had enough." Then I covered them both over, and I went home and hugged everybody. !! set {me}_ack 1
> [{me}_box=home & !{me}_ack] It's on the shelf in the cantina. We put a candle by it. People have started leaving a bit of dinner next to it, for whoever's late. It's always gone by morning! !! set {me}_ack 1
~ Cut it in spring, stack it in summer, burn it in winter. In autumn you just look at it, and you feel rich.
~ Warms you three times. When you cut it, when you carry it, and when you tell people about it.
~ I've thought about soup since four o'clock.
^ Aye, sit. I was stopping anyway.
* Do you find things in the peat? -> {me}_find
* How deep does it go? -> {me}_deep
< I keep finding dinners down there. I'll say it again. Dinners.
- [t_{me}_find & !{me}_box] What about the lunch box? -> {me}_choose
. I'll let you eat.

# {me}_deep
> Nobody's found the bottom. My dad's dad got down to where the shovel hummed. He came straight up, and he had two helpings of everything for a week.
- It hummed? -> {me}_hum
. I'd have come up, too.

# {me}_hum
> Like a big cat. Low. I put my ear on it once. {n:relay} says it's the mast. The mast's been there twenty years. My grandad's shovel hadn't.
! mem 5 You asked about the humming under the peat; chip There's something under {place}, and it purrs
. Leave it asleep.

# {me}_find
> Butter! A great lump, in a wooden bowl, five hundred years old. I had some. On toast. It tasted like a church. And then last week, right down in the black, a man's packed lunch. Tied up in a cloth, two knots. He never opened it.
? heart 3 | Did you eat that, too? | He must've left in a hurry. | Somebody tied it for him. Those knots aren't his. -> {me}_eat {me}_hurry {me}_knots
@ Think about whose lunch it was
. Five hundred years. On toast.

# {me}_eat
> I did not! ... I smelled it. Anyone would've smelled it.
. Of course they would.

# {me}_hurry
> Nobody's in that much of a hurry. You put your dinner in your pocket, you don't leave it.
! mem 3 You wondered about the lunch with him
. No. You'd take it with you.

# {me}_knots
> Aw, no. Somebody up at five, cutting bread. And they'd have waited for the cloth to come back. You always get asked for the cloth ... I've got a cloth. I've had it in my pocket for a week. I've not told my wife I lost it. I'm going to go and give it to her.
! mem 15 You saw who tied the knots; chip Somebody at {place} went home early with a cloth
. Go on. I'll watch your peat.

# {me}_choose
> It's in my hut, and I can't settle with it there. It ought to go somewhere. Back in the hole, maybe, where he put it down. Or in among people, where it's warm and there's a smell of cooking.
- Put it back. And leave him something of yours. -> {me}_back
- Bring it in. He's been out in the cold long enough. -> {me}_in
. Not on toast, though.

# {me}_back
> Something of mine. So he's not eating on his own! And then, in five hundred years, there's some big daft lad with a shovel, and he finds two. He'll think we were friends.
! set {me}_box left; mem 14 You told him to leave a lunch beside the old one; chip There are two lunches in the ground at {place}
. Tie it with two knots.

# {me}_in
> In by the fire. Aye. "You're late, sit down, it's still hot." That's what you say, isn't it? Doesn't matter how late.
! set {me}_box home; mem 14 You told him to bring the lunch in from the cold; town 1; chip There's a place kept at the table in {place}
. Keep him a chair.

# {me}_news
> [{me}_box & !{me}_n1] {n:thatch} asked me what I'd want buried with me. I said, "A spoon." She said that was the most sensible thing she'd heard all year. !! set {me}_n1 1
~ I cut out a brick with a flower in it. Yellow, still! It went brown while I looked. I should've looked less.
~ {n:flock}'s sheep have been licking the stack. I tried it. There's something in it.
. Go and eat. Promise me.
"""},
	{"key": "knit", "sex": "m", "old": true, "at": ["it_loom", "it_woolsacks", "st_bench"], "seen": "What was she wearing? No, not the colour. The pattern. ... Then I can't help you. %s might.", "for": ["Knitter"], "pur": ["herding"], "pass": ["Cold neck, that. I could cry.", "Don't talk, I'm on a heel.", "Thirty-eight across the chest. I don't measure, I just worry."], "text": """
# {me}
= I'd a sleeve done for you. I pulled it out again. | Give me your arm. ... Still the same length. That's something.
> [!met] Who dressed you? No, it's a serious question. If you fell down a hole in that, nobody'd know whose you were.
> [{me}_hands=taught & !{me}_ack] The lass did the whole wave by herself. It's got a mistake in it, there, near the hem. I told her, "Leave it, that's how we'll know it's yours." !! set {me}_ack 1
> [{me}_hands=chart & !{me}_ack] It's all written down. Forty-four families in little squares. {n:relay} read it out over the air, and there's a man at the lakes who sat down and cried. He'd thought his was lost. !! set {me}_ack 1
~ Every house has its own. That's not for show. That's so the hill can give you back.
~ Wool remembers. Wash it and it goes home to the shape of whoever wore it last.
~ I had a grandson in the sky fleet. He's got four jumpers. It's cold up there, is it? It must be.
^ You can talk while I count. I count in my elbows.
* Why does every family have a pattern? -> {me}_why
* Are your hands all right? -> {me}_hand
< Pass me that. No, that. I dropped it again. It's the needle, it's a slippery one.
- [t_{me}_hand & !{me}_hands] Have you thought about who comes after you? -> {me}_choose
. I'll get a scarf.

# {me}_why
> Snow comes over the top in an hour. It takes you, and it keeps you till May. By then your own mother wouldn't ... well. She'd know the jumper. She made it.
- What's yours? -> {me}_yours
. I'll do my jacket up.

# {me}_yours
> Plain. I wasn't from here. I walked in with a pack, forty years ago, and I'd no pattern. My wife said, "Then you're the plain one," and it's the rarest there is. There's only me.
! mem 8 You asked him about his own pattern
. It suits you.

# {me}_hand
> They're cold. It's a cold place. They've been cold since the spring before last. They're only bad when I'm holding something.
? med 3 | Wear gloves. | You should see somebody. | Let me see. ... Warm them in oats first, work an hour, rest an hour. And it's the small stitches that hurt you, so stop doing those yourself. -> {me}_glove {me}_see {me}_oats
@ Take a proper look at his hands
. It's cold, all right.

# {me}_glove
> Gloves. To knit in. I'll get my hat and I'll write that down.
. I take it back.

# {me}_see
> There's a doctor at Halden. She'd say, "Stop." So I've not gone.
! mem 3 You noticed his hands
. She might say "less".

# {me}_oats
> Oats? ... Hot oats. Oh. Oh, now that's ... I can feel my thumb. It's been away. An hour on and an hour off, is it? You're a bossy one. You'd have got on with her.
! set {me}_warm 1; mem 16 You looked after his hands; chip There's a bowl of warm oats by the loom at {place}
. An hour off. I'll ask.

# {me}_choose
> It's all in here. In the hands, not in the head. Forty-four patterns. There's a lass who hangs about, all thumbs, asks questions all day. Or I sit down with squared paper and I put a cross in every box till it's done.
- Teach the girl. Hands learn from hands. -> {me}_girl
- Write it down. Then it's everybody's. -> {me}_paper
. You've a few winters in you yet.

# {me}_girl
> She'll talk. She'll talk the whole time! ... It's been very quiet, mind. Since. All right. She can start on a square. I'll tell her it's a scarf, or she'll be frightened.
! set {me}_hands taught; mem 14 You told him to teach the girl; chip Somebody small is learning forty-four patterns at {place}
. Let her get it wrong.

# {me}_paper
> A cross in every box. Forty-four families. It'd take me the winter. ... Well, it's that or look out of the window. Who's got squared paper? {n:relay}! He's got forms!
! set {me}_hands chart; mem 13 You told him to write the patterns down; tie {i:relay} 3; chip {place} is putting its jumpers on paper
. Forty-five. Put the plain one in.

# {me}_news
> [t_{me}_why & !{me}_n1] {n:thatch} has asked for a pattern for the wind. So she'll know it if she finds it lying down. I've started. It's mostly holes. !! set {me}_n1 1
~ A stranger went by in a jumper from over by the lakes. I said good day, and used the family name, and you should have seen the face.
~ {n:peat} has worn through the front again. It's always the front. It's the table he leans on.
. Mind that neck.
"""},
	{"key": "wall", "sex": "w", "at": ["it_fence", "it_gate", "it_well"], "seen": "Nobody's come over the wall. I'd have heard. It clicks. %s might know.", "for": ["Waller"], "pur": ["herding"], "pass": ["Don't lean on that. Oh, go on, it's a good one.", "One on two. Two on one. That's all of it.", "I've got a stone your shape somewhere."], "text": """
# {me}
= There's a gap where you were. I didn't fill it. I want that noted. | Come on. You still fit.
> [!met] See that stone by your foot? Pick it up. ... Now you've got to put it somewhere. That's the rule. You never put one back down.
> [{me}_line=stile & !{me}_ack] They both use it. Neither of them says so! Each of them's told me the other one's wearing out the step. I check it on Sundays. There's two cups on top. !! set {me}_ack 1
> [{me}_line=done & !{me}_ack] Finished. Straight as a string, and not an inch to either of them. They came out to argue, and there was nothing to argue with. So they talked about the weather. It took an hour! !! set {me}_ack 1
~ There's no mud in it, and no nails. It's just stones, leaning on each other. It's a bit embarrassing, how well that works.
~ I walk past walls I made when I was twelve. I pat them.
~ The little ones in the middle do the work. Nobody sees them. I always say thank you.
^ Yes. Hand me things while you talk.
* How does it stay up? -> {me}_up
* Who's this wall between? -> {me}_two
< Yesterday it was one foot that way. The day before it was one foot this way. I'm being paid twice, and I've built nothing.
- [t_{me}_two & !{me}_line] How will you settle that wall? -> {me}_choose
. Where do I put this stone?

# {me}_up
> It wants to fall down. Both sides do. So you build the two sides wanting to fall towards each other. My aunt said that was marriage. She'd had three.
? mech 3 | It's just heavy, then. | So the middle has to be packed. | So the long ones go right through and tie both faces. And that corner hasn't got one. -> {me}_heavy {me}_pack {me}_tie
@ Look closely at how it's built
. She'd know, I suppose.

# {me}_heavy
> So's a heap. ... You can hold that stone a bit longer.
. It's getting heavier.

# {me}_pack
> Packed tight, by hand, no throwing it in. You've got it. Most people think the middle's where you hide the rubbish.
! mem 6 You understood about the middle
. I'll think of it when I'm in the middle.

# {me}_tie
> It has! It's ... hang on. One, two, three ... it hasn't. That's been up six years! {n:flock} sits on it! Oh, you've got eyes in your hands. I'm going to go hot and cold about that all night.
! mem 15 You found the corner with no tie stone; money 10; chip A corner at {place} is safer than it was
. Tell her to sit somewhere else till then.

# {me}_two
> Two sisters. One farm. The old man left it to "my girl", and he'd got two. That was nineteen years ago. They've not said a word since. They say it to me! "Tell her." I'm forty paces of post.
- What do they say? -> {me}_say
. I'd charge them by the word.

# {me}_say
> "Tell her that her ewe's lame." "Tell her I know." "Tell her there's pie." There's always pie. They both bake on a Friday, and they both make too much, and then they give it to me. I'm getting stout.
! mem 5 You asked what the sisters say to each other
. Poor you. Pie.

# {me}_choose
> I've forty paces of stone, and it's got to go somewhere. I could finish it, dead straight, dead centre, so there's nothing left to fight over. Or I put a stile in it. Three steps up, three steps down. They haven't asked for that.
- Put in the stile. Somebody'll be first over. -> {me}_stile
- Finish it, fair and straight. That's what they need. -> {me}_line
. Eat the pie first.

# {me}_stile
> In the middle, where you can see it from both kitchens. And I'll say it's for me. "I'm too stout to climb over, it's all that pie." Oh, that's lovely. That's true, as well!
! set {me}_line stile; mem 14 You put a way over in the wall; town 1; chip There's a stile at {place} that nobody asked for
. One step for each of them, and one spare.

# {me}_line
> To the inch. With a string. And they can both stand there and hold an end! They'd have to, wouldn't they? It takes two to hold a string.
! set {me}_line done; mem 14 You had both sisters hold the string; chip Two sisters at {place} held the same string
. Don't tell them that part.

# {me}_news
> [{me}_line & !{me}_n1] {n:peat} says there's a pie on the wall most Fridays, and it's "just sitting there". He's got crumbs on him. I said it's not for him. It isn't for anyone. That's the point of it. !! set {me}_n1 1
~ I found a wall up past the split rock that isn't ours. No gaps. Not a knife's width. I stood there with my hat off.
~ {n:knit} gave me gloves without fingers. I gave him a stone without corners. We're even.
. Put that stone down. No! On something!
"""},
]

## how each of them brings up a job, and the haggling over it (V3Story.WORK's form)
const WORK := {
	"saw": {"lead": "And I've a job here that I can't do with a blade.", "take": "Good. I'll keep the noise down till you're back.", "yes": "%d. I'll plane a bit off somewhere else.", "no": "No. That's the price. I measured it twice.", "later": "It's cut and stacked. It'll wait."},
	"hand": {"lead": "And there's a job going. It's not dangerous. I checked. I'm still checking.", "take": "You will? Good. Tie everything down. Then tie it down again.", "yes": "%d! Yes! Fine! I don't like arguing under a load.", "no": "I can't go higher. I don't like higher.", "later": "Of course. No rush. I'll just hold it."},
	"keep": {"lead": "And I've a card in the window. 'Ship wanted.' It's been there since spring.", "take": "Done! I'll take the card down. I'll miss the card.", "yes": "%d. And you didn't get that from me. You did, but you didn't.", "no": "It's in the book at that. I can't rub the book out.", "later": "I'll leave the card up, then."},
	"cook": {"lead": "And I'd cook you something decent for a hand with a job.", "take": "Then I'll put a lid on yours. It'll be hot when you're back.", "yes": "%d. There goes the good flour.", "no": "That's all there is in the jar. You can look in the jar.", "later": "It'll simmer."},
	"forage": {"lead": "And there's something out there my legs won't reach. A ship might.", "take": "Go in low and slow. Everything's asleep out there till nine.", "yes": "%d. And a mushroom. The good twin.", "no": "No. I pay in that or in berries.", "later": "The wood's not going anywhere. Neither am I."},
	"elder": {"lead": "And there's a job wants doing. I'd do it myself, but I'm busy sitting.", "take": "Off you go, then. I'll still be here. That's the idea.", "yes": "%d. Your mother should've been a trader.", "no": "I was poor before you were born. I'm very good at it.", "later": "Later. Everybody your age says later."},
	"carter": {"lead": "And there's a job past where my road ends, if you fancy it.", "take": "You're a star. Take the left side slowly. You don't have a left side. Never mind!", "yes": "%d, then, and I'll push home instead of driving.", "no": "That's my fuel money you're looking at. And there's not much to look at.", "later": "I'll drive round it for a bit."},
	"mend": {"lead": "And I've a job here that's not sewing, for once.", "take": "Good. Button up, it's cold up there.", "yes": "%d. I'll take it out of somebody's hem.", "no": "That's the price. I don't stretch, I'm not elastic.", "later": "I'll pin it here, so I don't sit on it."},
	"well": {"lead": "And there's a thing to be done, for somebody who's had their two cups.", "take": "Fill your bottles first. I'm not asking.", "yes": "%d. That's a lot of buckets, you know.", "no": "No. I'd rather give you water than promise you money.", "later": "It'll keep. Cool and dark, it keeps."},
	"guide": {"lead": "And there's a job out there. I'd go, but I'd only find something else.", "take": "Wonderful. Which way is it? No, don't tell me. You tell you.", "yes": "%d. I'd only have lost it.", "no": "I turned my pockets out. That's all sand.", "later": "Later, then. Or earlier. I'm never sure out there."},
	"glass": {"lead": "And I need somebody with steady hands and a ship.", "take": "Then go, before I start wrapping it in straw and never stop.", "yes": "%d. That's four jugs and a mistake.", "no": "No. I can see right through that one.", "later": "I'll put it on the shelf. Not that shelf."},
	"watch": {"lead": "And I've seen something that wants doing. I can see it. I can't reach it.", "take": "I'll watch you the whole way. That's not a figure of speech.", "yes": "%d. I've written it down now, so it's true.", "no": "I looked for more. I'm good at looking. There isn't any.", "later": "I'll keep an eye on it."},
	"rake": {"lead": "And there's a job that's past my ten steps, if you want one.", "take": "Good. Stay off the wet pans, going out.", "yes": "%d. You drive a hard rake.", "no": "No. That's what's in the bucket.", "later": "It'll dry. Everything does, here."},
	"pan": {"lead": "And I saw a bit of work in the water this morning. It looked like you.", "take": "Then go before the tea comes over. The sky sort.", "yes": "%d. The water said you'd ask.", "no": "It's no good stirring. That's all there is at the bottom.", "later": "It'll settle. I'll wait for it to settle."},
	"block": {"lead": "And I've something that wants doing by somebody who isn't covered in dust.", "take": "Ha! Good. I'll do your other ear while you're gone.", "yes": "%d. I'll build the next balcony smaller.", "no": "No, no. That one says 'tock' if I push it.", "later": "I'll carve a note about it. You've got till it rains."},
	"sled": {"lead": "And there's a run I can't make. There's hills in it. Ugh, hills.", "take": "Yes! What are you still doing here? Go!", "yes": "%d! Fine! Haggle faster, though!", "no": "Nope. That's the finish line, that number.", "later": "Later? I don't know that word. Is it like 'brakes'?"},
	"taste": {"lead": "And there's a job. It isn't about salt, thank goodness.", "take": "Lovely. I'd kiss you, but you'd only taste of ... well, I wouldn't know.", "yes": "%d. That was the soap money.", "no": "I've weighed it. I'm very good at weighing.", "later": "I'll put it in a jar, with a label."},
	"bird": {"lead": "And there's a thing to do that needs somebody loud. I mean that kindly.", "take": "Oh, thank you. Take off gently, would you? Just in case.", "yes": "%d. That's more than I've ever counted to on a weekday.", "no": "It's nought more, I'm afraid. I know my noughts.", "later": "I'm good at waiting. Ask anyone. Well, ask her, she's wood."},
	"seam": {"lead": "And there's a job that needs someone who can go over a cliff without cutting it.", "take": "Good. I'll keep the pale band where it is till you're back.", "yes": "%d. That's a corner block, that is. A good one.", "no": "I've tapped that number all over. It doesn't give.", "later": "It's waited since the last flood."},
	"kiln": {"lead": "And I'd need a hand with something, a clean one, so not mine.", "take": "Oh, good! I'll put a mug on the shelf with your name on. Under it, anyway.", "yes": "%d. That's the thirds money.", "no": "If I go any higher, something'll crack.", "later": "Let it cool. That's fine. Things do."},
	"weft": {"lead": "And there's an end hanging loose out there, and my arms are only so long.", "take": "Then I'll leave a bit of thread for you, here, by today.", "yes": "%d. I'll weave that in red, so you're ashamed of it.", "no": "I've counted the stitches in that purse. There's none to drop.", "later": "It'll be in there tomorrow, too, just one row down."},
	"roof": {"lead": "And there's a job on the ground. I can't. You know why I can't.", "take": "You're a hero. I'd shake your hand, but you're so far down.", "yes": "%d. There go the peppers.", "no": "That's the ceiling. I know a ceiling when I see one.", "later": "I'm not going anywhere. That's rather the point."},
	"cut": {"lead": "And there's a thing I can't chip away at from here.", "take": "Wonderful. Come back in one piece, I've only got sketches.", "yes": "%d. I'll sell the seal.", "no": "Take any more off that, and there's nothing left of it.", "later": "I'll rough it out in my head for a while."},
	"step": {"lead": "And there's an errand, a good many steps from here. I haven't counted.", "take": "Thank you. I'll put you down as gone, and rub it out when you're back.", "yes": "%d. I counted it twice, and it hurt both times.", "no": "I'm afraid it comes to the same whichever end I start.", "later": "I'll keep a finger on it for you."},
	"flock": {"lead": "And there's one strayed that isn't a sheep. It's a job.", "take": "Grand. Go in low, and don't bark.", "yes": "%d. That's a good fleece off somebody's back.", "no": "You can shear me, but there's nothing under it.", "later": "It'll be stood there chewing when you're ready."},
	"relay": {"lead": "And I've a message here marked 'anyone with a ship'. That's you. Over.", "take": "Message received and understood. I've always wanted to say that and mean it.", "yes": "%d. I'm logging that under 'losses'. Over.", "no": "Negative. That's the proper word. It means I'm sorry.", "later": "I'll hold it on channel two."},
	"thatch": {"lead": "And there's a job out in the open that I'd not send a hat to do.", "take": "Good! Keep the wind behind you. Don't trust it, though.", "yes": "%d. The wind's laughing at me, listen.", "no": "Tied down, that price. Four stones on it.", "later": "When it drops, then. It'll drop."},
	"peat": {"lead": "And there's a job. Eat first, though. It's a two-sandwich job.", "take": "Good lad. Take a pie. Take two, it's a long way.", "yes": "%d. That's a month of cheese!", "no": "I'm down to the black with that. There's no more under it.", "later": "After dinner. That's not a no, that's the best kind of yes."},
	"knit": {"lead": "And there's an errand that wants younger legs, in better trousers.", "take": "Wrap up. I mean it. I'll be able to tell.", "yes": "%d. That's me knitting with string till summer.", "no": "I've cast off at that. You can't go on after you've cast off.", "later": "I'll put a pin in it, so it doesn't run."},
	"wall": {"lead": "And I've picked up a job, so now I've got to put it somewhere. Here.", "take": "There. It fits you. I thought it might.", "yes": "%d. That's a corner stone, and you know it.", "no": "Take that one out, and the whole lot comes down.", "later": "I'll leave a gap for it."},
}


## the kits a place of this kind deals out, best fitting first: its own trade's, then anybody's
static func deal(pur: String, n: int, used: Array) -> Array:
	var out: Array = KITS.filter(func(k): return not k["key"] in used and pur in k["pur"])
	out.append_array(KITS.filter(func(k): return not k["key"] in used and (k["pur"] as Array).is_empty()))
	return out.slice(0, n)


## one kit as this person's script. here: kit key -> {id, name} of everyone in the place
static func script_of(kit: Dictionary, me: String, place: String, here: Dictionary) -> String:
	var re := RegEx.create_from_string("\\{([ni]):(\\w+)\\}")
	var out: PackedStringArray = []
	for raw in String(kit["text"]).split("\n"):
		var l: String = raw
		var gone := false
		for m in re.search_all(raw):
			if not here.has(m.get_string(2)):
				gone = true
				break
			l = l.replace(m.get_string(0), String(here[m.get_string(2)]["name" if m.get_string(1) == "n" else "id"]))
		if gone:
			if raw.begins_with("!"):                       # the rest of what a step does still happens
				var keep := Array(raw.substr(1).split(";")).filter(func(p): return re.search(p) == null)
				if not keep.is_empty():
					out.append(("! " + ";".join(keep)).replace("{me}", me).replace("{place}", place))
			elif raw.begins_with(">") and not raw.contains("["):      # a step's own words: without the sentence about the missing one
				var left := Array(raw.substr(1).split(". ")).filter(func(p): return re.search(p) == null)
				out.append("> " + (". ".join(left)).strip_edges().replace("{place}", place) if not left.is_empty() else "> Hm.")
			continue
		out.append(l.replace("{me}", me).replace("{place}", place).replace("{word}", place.get_slice(" ", 0)))
	return "\n".join(out)
