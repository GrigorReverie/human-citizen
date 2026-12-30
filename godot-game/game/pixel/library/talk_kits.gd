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
	{"key": "carter", "sex": "m", "at": ["veh_loader", "veh_trailer", "veh_truck", "door:store", "it_shelter"], "seen": "I'd have given her a lift. I give everybody a lift, whether they're going there or not. %s, maybe?", "for": ["Carter"], "pur": [], "pass": ["Is that yours, parked like that?", "Road's soft. Mind yourself.", "Race you to the gate! No? No."], "text": """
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
]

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
