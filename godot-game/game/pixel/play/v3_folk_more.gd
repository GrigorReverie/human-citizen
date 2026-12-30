class_name V3FolkMore
extends RefCounted
## The people indoors: the cantina, the office, the clinic, the shed, the garage, the hab, the greenhouse, the homes.
## Written the same way as V3FolkTown (the form is told in V3Tales).

const TEXT := """
# marlo
= Bar's closed. For one. | You're buying your own round of forgiveness, then. Sit.
> [!met] Water's free. The rest isn't. You look like someone who wants to know what's being said.
> [oren_bar=half & !marlo_ack] There are two names over the door now. Mine's spelled wrong. Oren painted it. !! set marlo_ack 1
~ Somebody left a boot in here last night. Just the one. I've put it behind the bar with the others.
~ Your usual? You haven't got one yet. Give me a week, I'll tell you what it is.
~ I've wiped this glass four times. It isn't dirty. It's just that kind of an hour.
^ What else can I not tell you?
- [!kesh_home & !kst=wait & !kst=follow & !kst=aboard] What do you know about Kesh? -> marlo_kesh
< Kesh's stool has been empty two nights. That isn't like Kesh.
- What do people here say about me? -> marlo_talk
? [!marlo] heart 3 | You look terrible. | Long day? | Everyone talks to you. Who do you talk to? -> marlo_bad marlo_ok marlo_open
@ Get Marlo to open up for once
* How did you come by this place? -> marlo_cards
- [oren_told & !oren_bar] Oren told me whose bar this was. -> marlo_oren
. Just passing.

# marlo_cards
> A hand of cards, nine years ago. I had two pairs and a bad cough. The other fellow had a cantina. I've not touched a deck since. People think that's a principle.
- What is it, if it isn't? -> marlo_why
. Lucky night.

# marlo_why
> Manners. Never mind whose.
! set marlo_said 1
. I didn't ask.

# marlo_oren
> Did he. He never told anyone. Nine years he's sat at that table, and paid for his soup, in his own bar.
? wits 3 | So give it back? | He washes your dishes. | Put his name on the door. Half a bar and a friend beats a whole bar and a bad cough. -> marlo_back marlo_dish marlo_half
@ Settle who the bar belongs to
- [oren_wants] He doesn't want it back. He wants to be asked. -> marlo_half

# marlo_back
> He'd not take it. I tried, year two. He laughed, and then he went for a very long walk.
. Try something smaller.

# marlo_dish
> He thinks I don't know. I leave the pots out on purpose. That's how we talk.
! mem 4 You noticed the dishes
. Try words, some time.

# marlo_half
> Half. ... I'd have to talk to him. Out loud. Over a table. ... Get out from under my feet, Captain, I've a sign to repaint. Take a meal with you.
! set oren_bar half; mem 18 You put two names over one door; tie oren 25; item meal 2; town 2; chip Marlo and Oren share the cantina
. Spell it right.

# marlo_news
> [!clue:scour] Two men paid me in ship's copper. Fresh cut. There's a crew stripping that hauler, east of it, and they aren't neighbours. !! clue scour
> [!clue:survey3] Older than the town, this one. A survey party took a case of instruments into Lowhollow, past the loose stone. They'd paid for dinner in advance. The plates are still on my shelf. !! clue survey3
~ Dax lost again. He tipped me. Who loses nine weeks running, and tips?
~ The clinic and the garage are both out of coffee. By Thursday nobody in this town will be polite.
. I didn't hear it here.

# oren
= I've been called worse by nicer people. | That's all right. It wears off. Everything wears off.
> [!met] There's a chair, if you want it. It's not mine. None of it is. Oren.
> [oren_blame & !senna_crate] Senna asked me about the crates. She'd ironed her shirt for it. I said no. I don't think no was the word she wanted.
> [oren_bar=half & !oren_ack] I own half a cantina. The half with the leak. It's a wonderful leak. !! set oren_ack 1
~ That's soup, before you ask. It's always soup. I'm not sure what it's always soup of.
~ I was going to leave today. Then the light came in on that side.
~ They've moved the third table. Two fingers to the left. It's wrong now. Don't you think it's wrong?
^ I'm not going anywhere. That's the joke.
* You know it that well? -> oren_room
< I could walk this room in the dark.
* [senna_look & !senna_crate] People think you take Senna's missing crates. -> oren_crate
- [t_oren_room & !oren_told] Marlo says he won this place at cards. -> oren_cards
* [oren_told & !oren_bar] Do you want your cantina back? -> oren_back
. Enjoy the soup.

# oren_room
> The second lamp's wired backwards. The floor dips by the barrel, so round things end up there. If you sit here at four, you get the sun and the door. I just notice things.
? wits 3 | You sit here a lot, then. | Did you work here? | Nobody wires a lamp backwards and remembers it, unless they wired it. -> oren_lot oren_work oren_wired
@ Find out whose room it was
. You've a good eye.

# oren_lot
> I drift. Mostly between this chair and that one.
- Whose chair was it first? -> oren_wired
. Mind the dip.

# oren_work
> I've carried a barrel or two through that door. Before it was that door.
! mem 3 You asked about the room
- Whose door was it? -> oren_wired
. A different door.

# oren_wired
> ... It was dark. I was in a hurry. I was opening the next day.
! set oren_told 1; mem 10 You worked out whose room it was
- This was your cantina. -> oren_cards
. I won't say anything.

# oren_cards
> Two pairs. I had three queens, and I folded. Everybody thinks I lost it. He was coughing his lungs out, he had nowhere to sleep, and I had three queens. So.
! set oren_told 1; mem 8 He told you about the three queens
- You let him win. Does he know? -> oren_know
. So.

# oren_know
> God, no. He'd be so embarrassed. You won't say, will you? About the queens?
- Never. But he should know you miss it. -> oren_back
. Your queens are safe.

# oren_back
> Back? No. I couldn't do the sums. I'd just like somebody to ask me where the lamp should go.
! set oren_wants 1; mem 5 You asked what he wanted
. Somebody should.

# oren_crate
> I know they do. I took a biscuit from Ama once. I left a note. She framed it.
? heart 4 | So it wasn't you? | Why don't you say so? | You know who it is. And you'd rather be blamed than say. -> oren_not oren_say oren_know2
@ Find out what he's hiding
. I believe you.

# oren_not
> It wasn't. I wouldn't know what to do with a crate. I've one pocket.
. One pocket.

# oren_say
> If it isn't me, they'll go and look for somebody else. And somebody else might need the job.
! mem 6 You believed him
. That's kind of you.

# oren_know2
> I drift at night. I see who walks to the children's hab with a trolley, and comes back without it. Look at who does the sums, Captain. And be gentle.
! set ama_told 1; mem 12 You saw why he stays quiet
. Very gentle.

# oren_news
> [!clue:clearing] I slept in the forest once. Up the creek, where it opens out. A ship could land there. The trees lean in and look at you. !! clue clearing
~ The fellow at the card table looks at the door before he bets. Not after. Before.
~ Yara's container has a light on under the door at three. She's a great sleeper, Yara. She tells everybody.
. You drift well.

# cass
= That's my side of the table. | Fine. Half of it's yours. The wobbly half.
> [!met] If you're selling a claim, it's dry. If you're buying one, sit down! Cass.
> [cass_seam=shut & !cass_ack] I filled it in. Good dirt on bad news. I even put a bush on top. !! set cass_ack 1
> [cass_seam=told & !cass_ack] Ivo went white and wrote it down, and locked it in the drawer that locks. It's the town's secret now. That's better. That's lighter. !! set cass_ack 1
~ Nine holes this month. Eight were dry, and one had a very cross lizard.
~ I'll bet you a drink there's nothing under us. ... No. No, I won't bet that.
~ Hands look like roots, don't they? It's fine. They work like roots, too.
^ Go on, dig.
* [juno] You go out there a lot? -> cass_wreck
< I was out at that wreck again, past the mesa. So were you.
* What's the best thing you ever dug up? -> cass_best
- [day:t_cass_best & !cass_seam] Then what is? -> cass_seam1
< That spoon isn't the best thing I ever found. I think I can tell you.
. Mind the lizard.

# cass_wreck
> Every week. I don't take. Well, I take a bit. I saw you out there, you know. You wiped your feet before you went in. Nobody's ever wiped their feet for a wreck.
! mem 4 You wiped your feet at the wreck
. It seemed right.

# cass_best
> A spoon. First wave. Somebody had bitten it. ... That's the best thing. That's the thing I tell people, anyway.
? wits 3 | A spoon? Really? | And what don't you tell? | You looked at the floor just then. Not at me. At the floor. -> cass_spoon cass_dont cass_floor
@ Catch what she isn't telling you
. I'd have kept the spoon.

# cass_spoon
> It's a very good spoon!
. I'm sure.

# cass_dont
> I don't tell. That's how it works.
. Another day.

# cass_floor
> Did I? It's a nice floor. ... Come back tomorrow. Let me think about whether I like you.
! mem 5 You saw her look at the floor
. I'm likeable.

# cass_seam1
> Silver-rare. A seam as thick as my leg. It starts under the clinic and it runs right under this table. We're sitting on more money than Corrie's got, and if anybody hears, there won't be a Halden. There'll be a hole.
- Shut it. Tell nobody. -> cass_shut
- The town should know. Tell Ivo, quietly. -> cass_ivo
? trade 3 | We could dig a tiny bit? | Who else could find it? | Then own it first. If the town files the claim, nobody else ever can. -> cass_tiny cass_who cass_claim
@ Save the town from a dig
+ Odile | Odile, how do you hide a seam? | You don't hide it. You own it. File it in the town's name and dig nothing. Let them read that and weep.

# cass_tiny
> That's what I said, the first night. There's no such thing as a tiny bit. I've met me.
. Good point.

# cass_who
> Anybody with a good rock and a bad heart. Ten years, maybe. Maybe Thursday.
. That's not long.

# cass_shut
> Then I'll go and be the worst prospector in Sennet Wash. I've had practice. Thanks, Captain. It's heavy, being the only one.
! set cass_seam shut; mem 14 You helped her carry a secret
. Eight dry holes.

# cass_ivo
> A form! I'm sat on a fortune, and you want a form. ... He does have that drawer, though.
! set cass_seam told; mem 10 You trusted the town with it; tie ivo 6; town 2; chip Halden knows what it's sitting on
. It locks.

# cass_claim
> File it, and never touch it. ... The richest town in the wash, and nobody gets a new hat. That's beautiful. That's the best joke I ever heard.
! set cass_seam told; mem 20 You found the way to keep the town; tie ivo 10; town 3; item sample 1; chip Halden owns the ground it stands on
. Don't tell it at the bar.

# cass_news
> [!clue:wreck] The hauler? Past the mesa, north-east. I could walk it asleep. Follow the bits. If a crow's on it, it's still good. !! clue wreck
> [!clue:cave] There's a slot in the red ledge with cold breath. I put my hand in once. Something about it made me say sorry. !! clue cave
~ Teodor's cups have thumbprints in them. All the same thumb. I'm just saying, that's an old thumb.
~ The ground's warm by the greenhouse. It's not the pipes. I checked the pipes.
. I'll watch my feet.

# ivo
= The office is open. To others. | Apology received. I've stamped it. It's filed under A.
> [!met] Welcome to Halden, population forty-three, and you're number one in the queue. There's a man ahead of you, but he likes it there.
> [charter=sent & !ivo_ack] It's gone. The charter's gone! With a stamp I made myself, out of a boot heel. I slept nine hours. I missed my own lunch. !! set ivo_ack 1
> [charter=held & !ivo_ack] Still in the drawer. I open it at night and read it to myself. "The town of Halden." It scans quite well. !! set ivo_ack 1
> [night] You're up late. So am I. One of us should be worried.
~ Sign here. No, that's a joke. I've got nobody else to practise on.
~ I've alphabetised the lost property. It's mostly H, for hats.
~ If this is about blue ink, there is no blue ink. There's been no blue ink since spring.
^ Next! ... Oh, it's still you.
* When did you last sleep? -> ivo_sleep
< Excuse the yawn.
- [t_ivo_sleep & !charter] What's in that drawer you lie awake over? -> ivo_drawer
* [cass_seam=told] That thing Cass told you about. Is it safe? -> ivo_seam
* [lio_mark=ivo] Did Lio show you his drawing? -> ivo_lio
. Carry on, Ivo.

# ivo_sleep
> Tuesday. It was a good one. I can't. I lie down, and I think of the drawer.
? med 3 | Count sheep? | Less coffee, maybe. | No lamp after nine, feet up, and write the worry down before you lie down. -> ivo_sheep ivo_coffee ivo_worry
@ Help him sleep
+ Sefu | Sefu, he can't sleep. | Write down the thing, and put the paper in another room. The head only holds on to what it's afraid to drop.
- What drawer? -> ivo_drawer

# ivo_sheep
> I did. I got to four thousand and began to give them numbers. Then permits.
. Of course you did.

# ivo_coffee
> It's not coffee. It's hot water, with an idea in it. We ran out.
! mem 2 You worried about his sleep
. Grim.

# ivo_worry
> Write it down and leave it in another room. ... I have never in my life left a paper in another room. All right. I'll try the corridor.
! mem 12 You gave him a way to sleep
. Baby steps.

# ivo_drawer
> A charter. Halden's not a town, Captain. It's "Pad Nine, with persons". If I send this, we're real. We get a doctor's allowance, and a vote. We also get a tax man, and Corrie remembers we exist.
- Send it. People should be on the map. -> ivo_send
- Keep it. Being forgotten has been good to you. -> ivo_hold
? wits 3 | Ask someone else? | What does the town say? | Send it, and put the tax man's desk behind that queue. -> ivo_ask ivo_town ivo_queue
@ Get the charter sent

# ivo_ask
> I'm asking you. You're the only one who can fly away if it's wrong.
. No pressure.

# ivo_town
> I haven't told them. I'm the clerk. If I tell them, it's a rumour. If I stamp it, it's Tuesday.
! mem 3 You asked what the town thinks
. Think about telling them.

# ivo_send
> Send it. Just... send it. There's a convoy bag. I'd only have to let go of the envelope.
! set charter sent; mem 12 You told him to put Halden on the map; tie miri 8; town 2; chip Halden has asked to be a town
. Let go, Ivo.

# ivo_hold
> Pad Nine. With persons. ... We've done all right, haven't we? The persons.
! set charter held; mem 8 You kept Halden off the map; tie gus 6; tie yara 6
. More than all right.

# ivo_queue
> Behind Ansel! He'd wait for years. He'd have to bring a hat. ... I'm sending it. I'm sending it this minute, before I'm sensible.
! set charter sent; mem 20 You found a place for the tax man; tie miri 8; tie ansel 6; town 3; chip Halden has asked to be a town
. Get him a chair.

# ivo_seam
> I don't know what you mean. Nobody told me anything. It's in the drawer, under a hat.
! mem 3 You kept your voice down
. Good hat.

# ivo_lio
> He did. It's a hand. I've stamped a great many things, and I've never before wanted to frame one. I wrote "Found by Lio" in the good ink.
! mem 5 You sent him Lio
. You had good ink?

# ivo_news
> [!clue:survey3] There's a file older than my desk. "Survey three, 2209. Into Lowhollow with instruments. Return: pending." Pending! They say the case is past the scree. !! clue survey3
> [!clue:mesa] The survey mark's on the flat mountain, on the north rim. Everything in the wash is measured from it. We're four hundred metres wrong. I've told nobody. !! clue mesa
~ Someone has applied for a licence to keep a grazer indoors. I've asked what size of indoors.
~ Three people signed the pad book yesterday as "Captain". One of them was a child.
. I'll fill in a form about it.

# ansel
= I'm in the queue. Please don't talk to me. | No, go ahead. I've only been here since spring.
> [!met] After me, I'm afraid. I'm next. I've been next for a while. Ansel.
> [ansel_job & !ansel_ack] I've got a desk, Captain. It's the end of Ivo's desk. I read people the forms, and I say what they mean. There's a queue! !! set ansel_ack 1
~ It's a very good queue. Dry. Out of the wind. You meet people.
~ He called a number this morning. It was mine. I let somebody else go. Nobody was there, but it's the thought.
~ I've brought a sandwich for lunch, and one for if it goes well.
^ Yes, there's time. There's always time.
* What are you waiting for? -> ansel_wait
- [day:t_ansel_wait & !ansel_job] You don't want to reach that desk, do you? -> ansel_desk
. Hold my place.

# ansel_wait
> A stamp. For a plot by the creek. It was going to be a house. There were two of us who wanted a house, and now I've just got the form.
? heart 4 | You could still build it. | I'm sorry. What was their name? | So as long as you're waiting, it's still going to be a house. -> ansel_build ansel_name ansel_still
@ Understand why he's waiting
. I hope he calls you.

# ansel_build
> People say that. With one chair, or two?
. I don't know.

# ansel_name
> Ruth. She'd have been at that desk in a minute. She'd have been behind it.
! mem 8 You asked her name
. She sounds quick.

# ansel_still
> ... Yes. That's what I'm doing. I hadn't seen it from the outside. It looks a bit silly, doesn't it?
! mem 14 You understood why he waits
. Not to me.

# ansel_desk
> No. If he stamps it, I've got to go and look at an empty bit of ground.
- Then stay here. On the other side of the desk. -> ansel_side
- I'll come and look at it with you. -> ansel_come
. There's no hurry.

# ansel_side
> Behind it? With Ivo? I do know the forms. I've read every one of them on that wall. Forty-one times. There's a spelling mistake in the third.
! set ansel_job 1; mem 16 You found him a chair; tie ivo 12; town 1; chip Ansel helps Ivo in the office now
. He'll be so relieved.

# ansel_come
> Would you? It's got a tree. It isn't a good tree. She liked it. ... Not today. But I'd like to know that I could.
! mem 14 You offered to stand there with him
. Any day, Ansel.

# ansel_news
> [!clue:mesa] There's a photograph on that wall, over the hat box. It's from the flat mountain, up north. You can see everyone's roof. I look at mine. Where mine would be. !! clue mesa
~ A man came in to report a noise. Ivo asked him to spell it. They were here an hour.
~ The Guild wants to know how many windows Halden has. Why would you count windows?
. Thanks, Ansel. After you.

# miri
= Unless you're bleeding, there's a door. | Sit. Say ah. That's not medical, I just want you quiet for a minute.
> [!met] Are you ill, hurt, or lost? You get one bed for all three. Miri. I run this place.
> [miri_vet=told & !miri_ack] I told them. All of them, in the cantina, standing on a chair. Do you know what they said? "We know, Miri." All of them! For years! !! set miri_ack 1
> [storm] Dust in the lungs by tomorrow. I'll need eleven clean cloths. Have you got a shirt you don't like?
~ Tongue out. Good. That's a horrible colour, but it's been that since you landed.
~ One in, one out, one who's pretending. It's an average day.
~ Don't lean on that. It isn't broken, it's just the last one we have.
^ Quickly, then. I've a boil at three.
* How did you become a doctor? -> miri_how
- [day:t_miri_how & !miri_vet] You said "hooves" the last time. -> miri_hooves
* What do you need most? -> miri_need
. I feel better already.

# miri_how
> The usual way. I studied, I passed, I came out here with a bag. Halvar's back, Senna's hands, children, hooves. Heads! Heads, I said.
? wits 3 | Hooves? | That's a lot for one bag. | You look at my teeth when I talk. Like somebody guessing a horse's age. -> miri_h2 miri_bag miri_jaw
@ Work out what kind of doctor she is
. Heads. Right.

# miri_h2
> Heads. Your ears want looking at.
. They're fine.

# miri_bag
> It's a big bag. It has a very long thermometer in it. Don't ask.
! mem 3 You asked about her bag
. I won't.

# miri_jaw
> Seven years old, I thought. Good teeth. ... Come back tomorrow, Captain. When there's nobody in the beds.
! mem 6 You worked out her secret
. I'll keep it to myself.

# miri_hooves
> I'm a vet. There. I'm a very good vet. They were dying of dust, and nobody else had a bag. So I put up a sign. A goat's lungs and a man's lungs are the same lungs, Captain. The man just complains more.
- They'd forgive you. Tell them. -> miri_tell
- They need a doctor more than they need to know. -> miri_keep
? med 3 | Is that, um, legal? | Have you lost anyone? | I've seen your stitches. That's a surgeon's hand. I don't care who it learned on. -> miri_legal miri_lost miri_hand
@ Get her to trust her own hands
+ Sefu | Sefu, you've seen her work. | I've trained with people who had four diplomas and worse hands. I'd let her operate on me. I'd ask her not to check my teeth.

# miri_legal
> It's not even legal for goats, out here.
. Forget I asked.

# miri_lost
> Two. In six years. A doctor would have lost five. I know, I wrote to one and asked.
! mem 8 You asked her the hard question
. Then you're a doctor.

# miri_tell
> Stand up in front of them and say it? ... I've pulled a calf out in a dust storm. How bad can it be?
! set miri_vet told; mem 14 You gave her the nerve to say it; tie lena 6; town 1; chip Halden knows what Miri is
. Bring a chair to stand on.

# miri_keep
> That's what I tell myself in the mirror. It sounds better in your voice. Take a med kit. The label says "large animals". You'll be fine.
! set miri_vet kept; mem 12 You kept her secret; item medkit 1
. I'm quite large.

# miri_hand
> ... It learned on sheep. They hold very still. Nobody's ever... Right. Go away. Take this kit. I've got something in my eye, and I don't have a doctor.
! set miri_vet kept; mem 22 You saw the hand, and not the paper; item medkit 1
. Look up and blink.

# miri_need
> Clean water, clean cloth, and one full night when nobody falls off anything.
- [cr>40] Forty credits. For the cloth. -> miri_cloth
. I'll try not to fall.

# miri_cloth
> You don't get a receipt. You get stitched for free, for life. However long that is.
! money -40; mem 10 You paid for clean cloth; town 1
. That's the best deal in Halden.

# miri_news
> [!clue:pool] Everybody with a bad stomach has been drinking at the seep pool out west, where the creek stops. Go and look, don't drink. The grazers have stronger stomachs than you. !! clue pool
~ Somebody's bought bandages twice this week, and isn't hurt. I've looked. Yara hasn't a scratch.
~ There's a sound under this floor at night. If it's a pump, it's in a minor key.
. Doctor's orders.

# niko
= We're closed. I'm... we're closed. | Oh. No, it's fine. It's fine. I hadn't gone anywhere.
> [!met] Hello. Um. Name? You don't have to. I just have to ask. I'm Niko, I'm the desk.
> [niko_song=yes & !niko_ack] She knows. Bex knows. She brought a chair. She sat down and she just said "again". So I did it again. !! set niko_ack 1
~ Bed two's awake. Bed four's asleep. I'm... somewhere in between.
~ Was I humming? I wasn't humming. Was I?
~ I've counted the pills twice. I got the same number. So that's my good news.
^ Oh. Um. Yes?
* What's that sound at night? -> niko_sound
< It's quiet here at night. Nearly. Nearly quiet.
- [niko_told & !niko_song & t_niko_play] Bex should hear you play. -> niko_bex
* [niko_song] How is it, playing with Bex? -> niko_with
. Take care, Niko.

# niko_sound
> What sound? There isn't a... the pipes. It's the pipes. They're old pipes.
? heart 3 | It's awful, whatever it is. | It's a sad sort of pipe. | I stood outside and listened last night. I hope nobody ever fixes it. -> niko_awful niko_sad niko_fix
@ Get him to talk about his playing
. Old pipes.

# niko_awful
> Oh. ... Yes. I'll see that it stops.
! mem -10 You said his playing was awful; chip- It's quiet under the clinic tonight
. Good.

# niko_sad
> Is it? I thought that bit was the happy bit.
! set niko_told 1; mem 6 You heard him play
- You play it? -> niko_play
. It's a good sad.

# niko_fix
> You stood... For the whole thing? It's got a wrong note in the middle. I always... you really stood there?
! set niko_told 1; mem 14 You stood and listened to him
- What do you play? -> niko_play
. I'd have clapped.

# niko_play
> It's a drip stand. And fence wire. I made it. Don't tell Miri, she's still looking for the drip stand. I only play when they can't sleep. The beds. They never say anything. In the morning they've slept.
- That's better medicine than most. -> niko_med
. Not a word to Miri.

# niko_med
> It isn't on the shelf list. I looked where it would go. It'd be between "salt" and "splints".
! mem 5 You called it medicine
. Under S.

# niko_bex
> Bex! No. No, no. She's... she SINGS. In front of FACES.
? nerve 3 | Come on, how bad can it be? | You could play from behind a curtain. | She stood on a stage in Corrie, and nothing came out. She's as scared as you are. She's just louder. -> niko_bad niko_curt niko_loud
@ Get him up on a stage
. All right. No Bex.

# niko_bad
> I've thought of nineteen ways. I've got them written down.
. That's thorough.

# niko_curt
> We've got a curtain. Round bed two. ... Tell her there's a curtain.
! set niko_song yes; mem 12 You thought of the curtain; tie bex 14; town 1; chip There's music in Halden at night
. I'll tell her.

# niko_loud
> She was? BEX was? ... Oh. ... Then she knows what it's like. Could you ask her? No. I will. No. You. No... I will.
! set niko_song yes; mem 20 You told him she's scared too; tie bex 16; town 1; chip There's music in Halden at night
. Go on, then.

# niko_with
> Loud. She holds the note until I catch up. Nobody's ever waited for me before. People usually just... finish.
! mem 5 You asked about the music
. Take your time.

# niko_news
> [!clue:pool] The ones with the fever, um, they'd all been to the pool. West, where the creek stops. I put a pin in the map. It's a very small pin. !! clue pool
~ Lena has a letter from Corrie. She reads it in the linen room. I'm not telling you that. I just... needed to tell someone.
~ Bed three says he can hear the mesa. We've written "tired".
. Um. Thanks.

# lena
= Mind the cart. It bites. | Oh, I can't stay cross. I haven't got the time. Mind the cart, though.
> [!met] Coming through! Sorry! Was that your foot? I'm Lena, I'm the wheels of this place.
> [lena_go=yes & !lena_ack] I told Miri! She'd already packed me a bag. She'd packed it weeks ago! She's horrible! I'm going to miss her so much! !! set lena_ack 1
> [lena_go=stay & !lena_ack] I wrote back "next year". I've written it three times now. It gets easier to spell. !! set lena_ack 1
~ Hot soup, cold cloths, and don't ever mix them up. I did. Once.
~ This wheel's squeaking in a new place. I'm quite proud of it. I've oiled all the old ones.
~ I walked nine miles today, and I never left the building. I counted!
^ Walk with me? Then ask away!
* You seem happy here. -> lena_happy
- [t_lena_happy & !lena_go] That letter in your sock. What does it say? -> lena_letter
. Off you roll.

# lena_happy
> I am! I love it! I know everyone's soup. It's just... Can you be happy, and also have a letter in your sock?
- What sort of letter? -> lena_letter
. Half this town has a letter in its boot.

# lena_letter
> The nursing school. In Corrie. I got in, Captain! I got IN. It starts when the convoy goes back. And if I go, who pushes the cart?
- Go. Somebody will push the cart. -> lena_go1
- Stay. They need you here. -> lena_stay
? heart 4 | It's only a cart. | What would Miri say? | You're not scared of leaving. You're scared they'll manage. -> lena_cart lena_miri lena_manage
@ Get her to take her place at the school

# lena_cart
> It is NOT only a cart.
! mem -4 You said it was only a cart
. No. Sorry, cart.

# lena_miri
> She'd say "good riddance", and then she'd clean the same table for an hour. I know her.
! mem 4 You asked about Miri
. Tell her anyway.

# lena_go1
> Somebody will. ... Niko's got strong arms, from all that... pipe cleaning. I'll tell her tonight. After the soup. Before the soup. During the soup!
! set lena_go yes; mem 12 You told her to go; tie miri 4; chip Lena is going to nursing school
. Come back with a diploma.

# lena_stay
> They do, don't they? They do need me. ... You're right. It's a good cart. It's a really good cart.
! set lena_go stay; mem 2 You told her to stay; tie miri -4; chip Lena stays, for now
. It is.

# lena_manage
> ... That's so mean. That's so TRUE. If they manage, what was I for? ... I was for getting them this far. Oh, I'm going to cry in the linen. Thank you. I'm going to go!
! set lena_go yes; mem 20 You saw what she was scared of; tie miri 6; item water 2; chip Lena is going to nursing school
. Not in the clean linen.

# lena_news
> [!clue:clearing] A patient told me! There's a clearing in the cold forest, right up the creek. He saw snow there, on one tree. Just one! Can you imagine? !! clue clearing
~ Bed two proposed to bed five. They've never seen each other. There's a curtain.
~ Brann from the shed cut his thumb, and said "ow". Everyone's talking about it.
. Mind my foot.

# brann
= No. | Hm. Yes.
> [!met] Brann.
> [brann_words & !brann_ack] Captain. Good morning. ... That's four. Don't tell Vella. !! set brann_ack 1
~ Busy.
~ Hot.
~ Mm.
^ Mm?
* Quiet in here. -> brann_quiet
- [t_brann_quiet & !brann_words] (Sit down and say nothing.) -> brann_sit
* [brann_words] Why don't you talk? -> brann_why
. Brann.

# brann_quiet
> Was.
. Ha. Fair.

# brann_sit
> ...
- (Keep saying nothing.) -> brann_sit2
- So, how's the weather been? -> brann_weather

# brann_weather
> ... Weather.
! mem -2 You broke a good silence
. Sorry.

# brann_sit2
> ... Tea?
? nerve 3 | Oh! Yes! Lovely! Tea! | Yes, please. | (Nod.) -> brann_loud brann_yes brann_nod
@ Win him over without a word

# brann_loud
> ... Small tea.
! mem 2 You were nearly quiet
. (Drink it.)

# brann_yes
> Good. Most talk over it.
! set brann_words 1; mem 10 You had tea with him
. (Drink it slowly.)

# brann_nod
> My father talked all day, Captain. Never said a thing. I thought, I'll save mine up. ... That was about three weeks' worth.
! set brann_words 1; mem 20 You knew how to say nothing; item driver 1; tie vella 6; chip Brann said nineteen words
. (Nod again.)

# brann_why
> Vella does it. She's good at it. ... And if you're quiet, people tell you things. You did.
! mem 6 He told you why he's quiet
. So I did.

# brann_news
> [!clue:scour] East of the hauler. Smoke. Mornings. ... Not friends. !! clue scour
~ Tower's sick.
~ Emil's whistling again.
. Mm.

# vella
= He's busy, I'm busy, the hammer's busy. | He says you're forgiven. He blinked. That's what that one means.
> [!met] That's Brann, he says hello. I'm Vella, I say everything else! We mend, we make, and we're on our ninth roof.
> [vella_horn=rung & !vella_ack] It WORKED! Did you hear it? The whole town ran indoors, and THEN the wind came! Four minutes, Captain! !! set vella_ack 1
> [storm & vella_horn] There, hear her sing? That's my horn. That's four minutes of warning, with a bit of brass on it.
~ Don't touch that, it's hot. Don't touch that, it's sharp. That one you can touch. No! Sorry. Hot.
~ I had an idea in my sleep, and I've drawn it on my arm. Is that a wheel, or a sheep?
~ Brann says it's too quiet in here. Well, he didn't say it. He looked at the kettle.
^ Ask me, ask me! He won't mind!
* What are you building? -> vella_build
- [t_vella_build & !vella_horn] Is the storm horn ready? -> vella_ready
* [brann_words] Brann talked to me. -> vella_brann
. Mind the hot thing.

# vella_build
> A storm horn! The wind drops on the mesa four minutes before it hits us. So a pipe, up there, would sing. Trouble is, I've built eight things, and six fell off, and one's still in the tower. Nobody lets me up a ladder.
? mech 3 | Eight! | Which one worked? | Mount it on a spring, not a bolt. It won't fall off if it's allowed to move. -> vella_eight vella_worked vella_spring
@ Fix what keeps falling off
+ Rook | Rook, how would you hang a horn? | On a spring. Everything I ever bolted fell off. Everything I hung on a spring is still swinging.
. Four minutes is a lot.

# vella_eight
> Nine, if you count the bath.
. I'm not counting the bath.

# vella_worked
> The kettle. It tells you when it's boiling. ... They all do that? Since when?
! mem 3 You asked which one worked
. It's a good kettle.

# vella_spring
> Let it MOVE. Oh! Oh, I've been holding everything down! Brann! Brann, we've been holding it all DOWN! ... He's very excited. Look at him.
! set vella_spring 1; mem 14 You told her to let it move
. He's radiant.

# vella_ready
> It's ready. It only wants someone to say yes. If it falls off again, I'm the woman whose things fall off. Forever. So I've left it under a sheet.
- [vella_spring] It's on a spring. Hang it up. -> vella_hang
- Hang it. If it falls, I'll say I leaned on it. -> vella_blame
- Leave it under the sheet, then. -> vella_sheet

# vella_hang
> On a spring. On a SPRING! Brann, get the ladder! He's already got the ladder!
! set vella_horn rung; mem 16 You got her horn off the ground; tie brann 8; tie rhea 4; town 3; chip Halden has a storm horn
. Hold the ladder, Brann.

# vella_blame
> You'd do that? You'd lean on it? ... Nobody's ever offered to lean on something for me. Right! Up it goes, before I think!
! set vella_horn rung; mem 20 You offered to take the blame; tie brann 10; town 3; chip Halden has a storm horn
. I'm a famous leaner.

# vella_sheet
> Yes. It's safe there. It's very... safe.
! mem -4 You told her to leave it
. Another time.

# vella_brann
> To YOU? How many? In a ROW? I've shared a roof with him for eleven years, and I got "duck". It did save my life, mind.
! mem 4 You made her jealous of Brann's words
. It's a good word.

# vella_news
> [!clue:mesa] Want to feel wind? Go up on the mesa, the flat one, north rim. I lost a hat, a drawing and a sandwich there in one minute. Best day ever! !! clue mesa
~ Doran wrote a complaint about the tower pump! It says "hm"! Ivo filed it!
~ Something fell off the clinic roof. For once it wasn't mine! I went to look, in case.
. It was a sheep, by the way.

# dax
= You've got the wrong table. | Water under the bridge. I'd bet on it, and I lose bets.
> [!met] Pull up a chair! You've a lucky face. That's good, I could use somebody else's luck. Dax.
> [dax_done=watch] Rhea sat right there. She asked how I was, first. Nobody told me the Watch did that. I'm working it off. Forty crates a week. My arms, Captain!
> [dax_done=paid & !dax_ack] I slept. I woke up, and I didn't check the window. Do you know how long it's been since I didn't check the window? !! set dax_ack 1
> [dax_done=self & !dax_ack] I told Saba. To her face. She wrote something in her book for a very long time. Then she asked if I wanted a job. !! set dax_ack 1
~ Three nines! And he had four! What are the odds? I'm asking, I really don't know the odds.
~ Losing's an art. You've got to look as if you were just about to stop.
~ Don't mind the door. I like to see the door.
^ Sure, sure. Sit. Watch the cards.
* You lose a lot. -> dax_lose
< I'm down again. That's all right. I'm always down.
- [saba_leak & !dax_told] Somebody tells the Scour when the convoy comes. -> dax_ask
- [runa_light=told & !dax_told] Somebody signals from the mesa on Wednesdays. -> dax_ask
- [dax_told & !dax_done] About you and the Scour. -> dax_what
. Keep your chair, Dax.

# dax_lose
> Every Thursday! I'm very consistent. I lose, I tip the bar, I go home. It's only money. It isn't even mine.
? wits 3 | Whose is it? | You could stop. | You tip after you lose. You're not playing to win. You're paying somebody, in public. -> dax_whose dax_stop dax_pay
@ Work out why he keeps losing
. Consistent.

# dax_whose
> Ha! Good one. Whose. ... Your deal.
. Not my game.

# dax_stop
> Everyone can stop, Captain. I've stopped dozens of times.
! mem 3 You told him he could stop
. Try one more.

# dax_pay
> ... You've got a very unlucky face, all of a sudden. Keep your voice down. Come and see me when it's empty in here.
! set saba_leak 1; mem 4 You worked out the cards
- It's empty enough. -> dax_ask
. I'll be back.

# dax_ask
> Do they? Terrible. Terrible people. ... Why are you looking at me like that?
? nerve 3 | No reason! | You're sweating, Dax. | Because you looked at the door, and I didn't come in by myself. -> dax_no dax_sweat dax_tell
@ Pressure him into telling you
? heart 3 | Just curious. | You can tell me. | Because you look like a man who'd like to be asked. -> dax_no dax_tell dax_tell
@ Coax him into telling you

# dax_no
> Then have a drink. Have mine. My hand's a bit shaky.
. No, thanks.

# dax_sweat
> It's a warm room! It's a very warm... Leave it, Captain. Please. I'll have to finish the week.
. Finish it soon.

# dax_tell
> I owed them two hundred. A year ago. They said, forget the money, just tell us a Thursday. And then there was another Thursday. Nobody's been hurt. They promised. Nobody's been hurt yet.
! set dax_told 1; mem 6 He told you about the Thursdays
- What do you owe now? -> dax_what

# dax_what
> The same two hundred. It never goes down. I used to be good at sums. What do I do?
- [cr>200] Here's two hundred. Pay them, and stop. -> dax_paid
- Go to Saba and say it to her face. -> dax_self
- I'm telling Rhea. You'll be safer. -> dax_rhea
. Let me think about it.

# dax_paid
> I can't... Two hundred. Just like that? You don't even like cards. ... I'll never be able to pay you back. I'll lift, I'll carry, I'll do anything but play.
! money -200; set dax_done paid; mem 26 You bought him out; tie saba 6; scour wary; chip The convoy's day is safe
. That's the deal. No cards.

# dax_self
> To her FACE? She's got such a straight face. ... All right. All right. If I'm not back, my chair's by the barrel, everything rolls there anyway.
! set dax_done self; mem 14 You made him face it; tie saba 14; town 1; chip The convoy's day is safe
. You'll be back.

# dax_rhea
> Rhea. ... She walked in the rain with me once. She won't even be angry, will she? She'll just write it down. That's worse.
! set dax_done watch; mem -4 You went to the Watch; tie rhea 12; tie saba 10; chip The Watch knows about Dax
. She'll ask how you are.

# dax_news
> [!clue:scour] East of the hauler, that's where they sit. Don't ask me how I know. They play a very mean game. !! clue scour
~ Ansel from the office played a hand once. He waited forty minutes to go first.
~ There's a boot collection behind the bar. Nobody ever comes back for the other one.
. Keep your chair.

# runa
= Asleep. | Mm. S'all right. Didn't hear it. Was asleep.
> [!met] Shh. It's night. ... It's my night. I work the dark ones. Runa. Whisper.
> [runa_light=told & dax_done & !runa_ack] It's gone. No light. I sat on the tank till four, and there was just stars. Boring. It was lovely. !! set runa_ack 1
> [night] Oh. You're up. Come and look, the sky's got its good coat on.
~ Mm? Is it dark yet? No? Then why are you here?
~ Had a dream I was awake. Very tiring.
~ You walk loud. Even your socks walk loud.
^ Mm. Five more minutes. Go on.
* What do you do at night? -> runa_night
- [t_runa_night & !runa_light] What light on the mesa? -> runa_light1
< I saw that light on the mesa again. It isn't a star.
* [night] Aren't you lonely, up here? -> runa_lonely
. Go back to sleep.

# runa_night
> Walk. Check taps. Turn lamps down. Listen for the pump. Somebody should. You'd be surprised what a town says when it thinks nobody's up.
- What does it say? -> runa_says
. I sleep better for it.

# runa_says
> Snoring, mostly. Somebody plays wire, under the clinic. Yara talks to someone. Ivo argues with a drawer. And there's a light on the mesa that isn't a star.
! mem 5 You asked what the town says at night
. That's a lot, for a quiet town.

# runa_light1
> Wednesdays. Three short, one long. I didn't tell. I thought, if I say it, then it's a real thing, and I've got to be scared of it on my own out there.
? survey 3 | Probably a star. | Which side of the mesa? | East end, low down. That can't be seen from town. It's meant for somebody past the wreck. -> runa_star runa_side runa_east
@ Work out who the light is for
- Tell Rhea. She'd walk with you. -> runa_rhea

# runa_star
> Stars don't spell.
. No.

# runa_side
> The low end. Where the sun comes up. ... You'd not see it from the road.
! mem 3 You believed her about the light
. Tell Rhea about it.

# runa_east
> For somebody else. ... So it isn't looking at me. Oh, that's better. That's so much better. Then I can say it. I'll say it to Rhea.
! set runa_light told; mem 16 You worked out who the light was for; tie rhea 8; clue mesa; chip The Watch knows about the light
. Whisper it.

# runa_rhea
> Walk with me? In the dark? She'd have to take ten steps off that post. ... I could ask her to. I'd have to be awake in the day, though. Ugh.
! set runa_light told; mem 10 You told her to speak up; tie rhea 8; chip The Watch knows about the light
. Set an alarm.

# runa_lonely
> At night? No. Everybody's here. They're just lying down. It's in the day that I'm lonely. You all talk so fast.
! mem 8 You asked if she was lonely
. I'll talk slower.

# runa_news
> [!clue:cave] There's a wind comes down from the red ledge, just before it's light. It smells of water. There's no water there. So there's a hole. !! clue cave
~ Teodor practises his laugh. Alone. About one in the morning. He does three kinds.
~ A grazer walked down the road last night. All the way. It looked in Marlo's window.
. Sleep well.

# tamsin
= Not in front of the children. | We say sorry in this house, and then we have a biscuit. Good.
> [!met] Boots off, voice down, and if someone asks, you're NOT a pirate. I'm Tamsin. There are seven of them. They're small, but they're quick.
> [tamsin_sea & !tamsin_ack] They've flooded the washroom. They're building "the sea". You did this. It's got a harbour, Captain. It's really quite good. !! set tamsin_ack 1
> [rain] They're all out in it with their mouths open. I should stop them. I'm going to go and join them.
~ Who took the... never mind. It's in your hair. Hold still. It's jam.
~ It's quiet. Oh no. It's quiet. Excuse me one second.
~ Somebody has drawn a ship on my wall. It's you. You've got eleven fingers.
^ Quick, while they're chewing.
* Who are all these children? -> tamsin_who
* What do you teach the children? -> tamsin_teach
- [t_tamsin_teach & !tamsin_sea & !tamsin_told] I could tell them what a sea is. -> tamsin_ask
* [senna_crate & ama_told] That crate from the depot is safe. It'll keep coming. -> tamsin_crate
. (Tiptoe out.)

# tamsin_who
> Two are the hauler crew's. Three are from Corrie, for the air. One walked in on his own, with a dog. One is mine. I've honestly stopped counting which.
! mem 5 You asked about the children
. And the dog?

# tamsin_teach
> We've got one book. "Boilers, Their Care and Repair." They can all read. They can also all fix a boiler. One of them asked me what a sea was. It's not in the book.
? wits 3 | It's big water? | I could find you a book. | A sea is a creek that got everything it ever asked for. -> tamsin_big tamsin_book tamsin_creek
@ Tell the children what a sea is
- I've seen one. I could tell them. -> tamsin_ask

# tamsin_big
> I said that. They looked at the bath. I could see them being polite about it.
. It's bigger.

# tamsin_book
> If you find one, bring it. If it's about boilers, burn it.
! mem 5 You offered to find a book
. No boilers.

# tamsin_creek
> ... I'm writing that down. I'm writing that on the wall, next to your fingers.
! set tamsin_sea 1; mem 14 You told them what a sea is; tie ama 4; town 1; chip Seven children are arguing about the sea
. All eleven of them.

# tamsin_ask
> You tell them! Sit there. No, lower. They'll want to climb. What do you say first?
- It's loud, and it never stops talking. -> tamsin_loud
- You can't see the other side. You just have to believe in it. -> tamsin_far
- It's where all the boilers go when they retire. -> tamsin_boil

# tamsin_loud
> "Like Vella?" says the little one. Yes, darling. Exactly like Vella.
! set tamsin_sea 1; mem 10 You told the children a story; tie vella 4; town 1; chip Seven children are arguing about the sea
. Exactly.

# tamsin_far
> ... It's gone quiet. A good quiet. Look at them. They're looking at the wall as if it wasn't there.
! set tamsin_sea 1; mem 18 You showed the children the other side; tie ama 6; town 1; chip Seven children want to be captains
. Somebody has to be.

# tamsin_boil
> They LOVE you. Oh, you've no idea what you've done. I'll be hearing about the boiler sea until I'm eighty.
! set tamsin_sea 1; mem 14 You told them about the boiler sea; town 1; chip Seven children love you
. You're welcome.

# tamsin_crate
> You know about that? ... They think it comes by itself. They call it the Good Crate. They leave it a drawing every month. Ama has forty-one drawings, Captain. She'd never say so.
! mem 12 You kept the Good Crate coming
. I won't tell her I know.

# tamsin_news
> [!clue:pool] The children want to see the big animals, at the pool where the creek stops, out west. At dusk. I've said yes, when somebody has a ship. I've been looking at you when I said it. !! clue pool
~ The dog has started bringing home left boots. Only left. I'm afraid to ask.
~ One of them says Runa isn't asleep, she's "loading". I've been reading them too much boiler.
. Good luck, Tamsin.

# gus
= Wrong door. | Right. Well. The door's open, isn't it? Come in, then, you're letting the dust in.
> [!met] If it's about the pipe, it's MY pipe. If it isn't about the pipe, hello. Gus.
> [petr_gus=peace & !gus_ack] First hour, every morning. He stands there and he waits while I fill up. He doesn't say a thing. It's the best conversation of my day. !! set gus_ack 1
~ Four years! Four years he's been drinking out of my wall!
~ I'm not shouting. This is my normal. You should hear my shouting.
~ I've mended the chair. Then I sat on it. Now I'm mending the chair.
^ WHAT? ... No, go on. That was my normal.
* You shout about that pipe a lot. What's wrong with it? -> gus_pipe
* [petr_said & !petr_gus] Petr says his pipe does take a little of your water. -> gus_little
* [petr_gus=peace] What will you shout about now? -> gus_now
. I'll shut the door.

# gus_pipe
> It leaks into his! By the wall! A cup an hour! I've measured it! I sat there all night with a cup!
? heart 3 | It's only a cup. | Why not just fix it? | You sat up a whole night with that pipe. Who put it in, Gus? -> gus_cup gus_fix gus_who
@ Find out why the pipe matters
. That's a long night.

# gus_cup
> ONLY! Twenty-four cups a day! Seven hundred a month! I'm a patient man!
. I can hear that.

# gus_fix
> You'd have to cut it. Nobody's cutting it.
- Why not? -> gus_who
. All right. No cutting.

# gus_who
> ... My father. He carried it from the ship on his back. In four pieces. It's got his thumb in the solder. Here. You see? That's him.
! set gus_said 1; mem 12 You asked who laid the pipe
- Does Petr know that? -> gus_know
. That's a good thumb.

# gus_know
> I told him it was MY pipe! ... I may not have said why. I may have only said it loudly.
. I'll have a word with him.

# gus_little
> HA! ... He said that? He admitted it? Four years, and he... Hm. I had a whole speech. It was about lying. I'll have to write a new one.
! mem 5 You brought him Petr's word
- What would you say, if you weren't shouting? -> gus_soft
. Write it small.

# gus_soft
> I'd say it's my father's, and he can have the water. It's the thumb I want him to know about. ... Don't you dare tell him I said it nicely.
! set gus_said 1; mem 10 You heard what was under the shouting
. I'll say you yelled it.

# gus_now
> The price of filters! The state of that road! The DOG! I've got a list, I'm not a sad case.
! mem 4 You asked what's next
. I never doubted you.

# gus_news
> [!clue:clearing] You want peace and quiet? Up the creek! In the cold trees! There's a clearing! I went there to shout once, and it was so quiet that I couldn't! !! clue clearing
~ That dog's had my left boot! I've three right boots now! What am I, a crab?
~ They want to number the houses! I know which house is mine! It's the one I'm IN!
. QUITE RIGHT.

# yara
= I've nothing to say, and you've nothing to look at. | Fine. But you stay on that side of the curtain.
> [!met] Yes? ... Sorry. I don't get visitors. I live alone. Quite alone. I'm Yara.
> [yara_guest=healed & !yara_ack] The fever broke. He asked for bread, and then he asked for more bread. He has a name. It's Tam. It's such a small name. !! set yara_ack 1
> [yara_guest=watch & !yara_ack] They took him to the bunk by the Watch. Rhea carried his boots. I was so angry with you, Captain. He's safe. I'm still a bit angry. !! set yara_ack 1
> [yara_guest=kept & !yara_ack] He's sitting up. He fixed my latch. He doesn't say much. He says "thank you" as if it's the first time he's tried it. !! set yara_ack 1
~ Two cups? That's... I like to have a choice of cup.
~ I was just talking to the kettle. You do, when you live alone. Quite alone.
~ Would you mind standing a little to the left? No reason. The draught.
^ If it's quick.
* That's a lot of water for one. -> yara_two
< Mind the bottles. And the bandages. I've just been to the depot.
- [t_yara_two & !yara_guest & !yara_told] Somebody's coughing behind that curtain. Who is it? -> yara_who
- [yara_told & !yara_guest] About the boy. -> yara_boy
* [yara_guest] Why did you take the boy in? -> yara_why
. I'll let you be. Quite alone.

# yara_two
> I'm a thirsty person. People are, in the desert. The bandages are just in case. And that noise was the kettle.
? wits 3 | Two whole people's worth? | And the bandages? | The kettle doesn't cough, Yara. -> yara_whole yara_band yara_cough
@ Get her to admit there's a guest
. Drink up.

# yara_whole
> I also water a plant.
. I don't see a plant.

# yara_band
> I'm... clumsy. I'm clumsy and thirsty.
! mem 2 You didn't push her
. Take care of yourself.

# yara_cough
> ... Shut the door behind you. All the way.
- Who is it? -> yara_who

# yara_who
> He's sixteen. He's got a red scarf and a hole in his side. He came to my door because it was the last one on the row. They left him, Captain. The Scour. He slowed them down, so they left him.
! set yara_told 1; mem 6 She told you about the boy
- What do you want to do? -> yara_boy

# yara_boy
> He's hot. He's so hot. I can't go to Miri, she'd have to say. I can't go to Rhea, that's her job. So I bought more water.
- Keep him hidden. I never saw a scarf. -> yara_kept
- Rhea has a bunk and a doctor. Let me fetch her. -> yara_watch
? med 3 | Er, more water? | Has he eaten? | Show me the wound. ... It needs cleaning, not hiding. Boil that needle. -> yara_more yara_eat yara_heal
@ Treat the boy's wound
+ Sefu | Sefu, there's someone behind that curtain. | Then I'm going behind that curtain. Boil water, please. I don't ask names. I never have.

# yara_more
> I've got water, Captain. I've got so much water.
. Let me think.

# yara_eat
> Bread. A corner of it. He put the rest in his pocket, for later. Nobody does that, unless there's not usually a later.
! mem 4 You asked if he'd eaten
. Keep him warm.

# yara_kept
> Thank you. ... You were never here. You're very good at not being here. I'll burn the scarf.
! set yara_guest kept; mem 14 You kept her secret
. What scarf?

# yara_watch
> No! ... No. You're right. I hate that. If he dies behind my curtain, he'll have died in a secret. Get her. Get Rhea.
! set yara_guest watch; mem -2 You sent for the Watch; tie rhea 10; chip The boy is in the Watch's care
. He won't die, Yara.

# yara_heal
> You've done this before. Your hands aren't shaking. ... He's holding on to your sleeve. Did you see? He won't let go of your sleeve.
! set yara_guest healed; mem 26 You sewed up the boy; tie miri 6; clue scour; chip He told you where the Scour sleep
. He can keep the sleeve.

# yara_why
> He knocked. That's all. In four years nobody had knocked. I'd forgotten what I do when somebody knocks. It turns out, I open it.
! mem 8 You asked why she opened the door
. It's a good door.

# yara_news
> [!clue:survey3] The last tenant here left papers. There was a survey, before the town. They went into Lowhollow with a case and they didn't come out. Past the scree. Take air, it says. Twice. !! clue survey3
~ Someone walks past at night and turns my lamp down when I've forgotten it. I never see who.
~ Ivo came by to count my windows. I said one. He said that's what he'd put.
. I never heard it.

# kofi
= Music's up. Can't hear you. | Ah, turn it down, turn it down. All right. We're good.
> [!met] Welcome to Kofi's! It says so on the sign! I made the sign! What did you break?
> [doran_peace & !kofi_ack] He came over. He had MY spanner. He'd POLISHED it. We didn't say a thing. We just fixed a pump till two in the morning. !! set kofi_ack 1
~ This song? It's about a truck. They're all about a truck. That's why they're good.
~ She's not old, she's experienced! Look at that patina! ... It's rust. It's mostly rust.
~ I gave the forklift a birthday. It's three. It cried oil.
^ Shout it over the drums!
* What happened with you two? -> kofi_bench
< See him over there, not waving? Doran. We used to share a bench!
* What would you do to my rover? -> kofi_rover
- [doran_soft & !kofi_said] Doran still puts your spanner out. -> kofi_span
* [emil_told] Go easy on Emil. There's something he needs to tell you. -> kofi_emil
. Keep it loud.

# kofi_bench
> Ask HIM! He'll say "hm"! ... I wanted people to come in. He wanted people to go away. You can't put that on one sign.
? heart 3 | He says you left. | Who was better? | You miss being told you're doing it wrong. -> kofi_left kofi_better kofi_wrong
@ Get him to talk about Doran
. It's a good sign.

# kofi_left
> I moved forty metres! I can see him from here! I wave! He thinks I'm swatting flies!
. Wave bigger.

# kofi_better
> With a wrench? ... Him. Easy. I'm quick, he's right. If you tell him I said that, I'll play the truck song at your ship. All of it.
! set kofi_said 1; mem 6 He told you who's better
. My lips are sealed.

# kofi_wrong
> ... Turn that down a second. ... Yeah. Everyone who comes in here says "great job, Kofi". It's never great! It's fine! HE'D tell me it's fine. He was the better one. There. It's out.
! set kofi_said 1; mem 14 You knew what he misses
. It's fine, Kofi.

# kofi_span
> Every morning? My spanner? The one with the tape? ... I thought I lost that. I bought a new one. I hate the new one. ... He was always better than me, you know.
! set kofi_said 1; mem 12 You told him about the spanner
. Go and tell him that.

# kofi_rover
> Lights! Big ones! Underneath! And a horn that does a tune!
? mech 3 | Does it need that? | How about the brakes? | Skip the lights. That left hub's running warm. Have you got a grease gun? -> kofi_need kofi_brake kofi_hub
@ Find what's wrong with the rover
+ Rook | Rook, does she want lights? | She wants grease in the left hub. She's too shy to say so. ... I wouldn't say no to the horn.
. No horn.

# kofi_need
> NEED? Does the sky need stars?
. I'll think about it.

# kofi_brake
> Brakes, brakes. Everyone wants to stop. Nobody asks how to START.
! mem 2 You asked about brakes
. I'm good at starting.

# kofi_hub
> ... You put your hand on it. You went and put your hand on it! Nobody does that! Here, seals, clamps, take them! You're a proper person!
! mem 12 You found the warm hub; item seal 1; item clamp 1
. Next time, the horn.

# kofi_emil
> The clutch? I know about the clutch! I've known for a month! I'm waiting for him to tell me. It's killing me. He goes white every time I pick up a screwdriver.
- He thinks you'll throw him out. -> kofi_throw
. He'll get there.

# kofi_throw
> Throw him... I broke FOUR, my first year! Doran kept them on a shelf, with labels! ... I'm going to put his clutch on a shelf. With a label. And a candle.
! set emil_ok 1; mem 10 You told him what Emil fears; tie emil 20; chip Emil's broken clutch has a birthday
. That'll do it.

# kofi_news
> [!clue:wreck] There's a hauler down behind the mesa, north-east! The drive's still in it! I'd marry that drive! Follow the scrap! !! clue wreck
~ Somebody asked me to fix a drip stand. I said, where is it? They said, that's the problem.
~ Vella wants a spring. A BIG spring. She wouldn't say what for. I gave her two.
. Turn it up again.

# emil
= (He drops something.) | Oh, good. I mean, thanks. I thought it was about something else.
> [!met] It wasn't me! ... Oh. Hello. You're not here about anything, are you? I'm Emil. I sweep.
> [emil_ok & !emil_ack] He put it on a SHELF. With my name on it! And a date! He's got a whole shelf! There's four of HIS up there! !! set emil_ack 1
~ I can whistle nine songs. I'm only allowed one a day. Wenna made a rule.
~ If you hear a noise in a second, it's the bucket. ... There it goes.
~ Is he looking? Don't look. Is he looking, though?
^ Yes! No. What was the question?
* You look worried. -> emil_worry
- [emil_told & !emil_ok] Have you told Kofi about the clutch? -> emil_tell
* Whistle me something. -> emil_song
< I whistle when I sweep. It keeps the broom going.
. Good sweeping.

# emil_worry
> I'm not! ... I broke the clutch. The old one. For the forklift. I hid it in the flour bin. It's been a month. And now there's flour in everything, and he keeps SNEEZING.
! set emil_told 1; mem 6 He told you about the clutch
? nerve 3 | Oh dear. Um. | You should tell him. | Walk in there, put it on his bench, and say one word. "Mine." I'll stand by the door. -> emil_dear emil_should emil_mine
@ Give Emil the courage to own up
- I'll have a word with him for you. -> emil_word

# emil_dear
> It is, isn't it! It's "oh dear"! I KNEW it!
. It'll be fine. Probably.

# emil_should
> I know. I practise it. I practise on the bucket.
! mem 3 You told him to own up
. How does the bucket take it?

# emil_mine
> "Mine." One word. I can do one word. Brann does it all day. ... You'll really stand there? ... MINE! ... I said it! I said it to you, but I SAID it!
! set emil_ok 1; mem 18 You stood by the door; tie kofi 10; chip Emil owned up
. Now say it to him.

# emil_word
> Would you? Would you find out if he's the kind of angry that throws, or the kind that sits?
! mem 4 You offered to talk to Kofi
. I'll find out.

# emil_tell
> I nearly did. I got as far as "K".
- What if he already knows? -> emil_knows
. It's a start.

# emil_knows
> Then why wouldn't he... Oh. He keeps leaving me alone with him. And he keeps coughing and saying "anything else?" ... Oh NO. He's being NICE.
! set emil_ok 1; mem 14 You made him see it; tie kofi 8; chip Emil owned up
. The worst kind.

# emil_song
> That's the one about the goat. Bex taught me the chorus. I don't know what a "Watch guard's beard" is.
! mem 3 You asked for a song
. Don't whistle it near the road.

# emil_news
> [!clue:cave] Lio says the red ledge breathes! There's a crack in it, and stones piled up to show the way! I'd go, but I'd break it! !! clue cave
~ I found an apple core in the engine. There aren't any apples here. So whose was it?
~ Doran smiled at me on Tuesday. I went to see Miri about it. She says it's normal.
. Mind the bucket.

# suri
= Close the door, you're letting the warm out. And yourself. | There. We can start again. Plants do it every year.
> [!met] Breathe in. That's leaf. You haven't smelled leaf in weeks, have you? Take your time. I'm Suri.
> [suri_tom=kids & !suri_ack] They cut it into seven, with a ruler. The smallest one cried, because it was gone. I've planted thirty more. !! set suri_ack 1
> [suri_tom=ansel & !suri_ack] He held it for an hour. Then he ate it like an apple, with his eyes shut. He says Ruth would have wanted salt. !! set suri_ack 1
> [suri_tom=seed & !suri_ack] We cut it open. Forty seeds, Captain. Jory cried. He'll say it was the onion. We don't have onions. !! set suri_ack 1
~ This one's sulking. That one's showing off. The one at the back, I think, is in love.
~ I sang to the beans. Then I read to them. They like it better if I just stand here.
~ It's a hand hotter in here than it should be. From below. I'm not complaining. The roots aren't, either.
^ Mm? Mind the seedlings. Go on.
* Is that a tomato? -> suri_tom1
- [t_suri_tom1 & !suri_tom] Have you decided who gets the tomato? -> suri_who
* How do you grow anything here? -> suri_how
. Goodbye, leaves.

# suri_tom1
> The first one in Halden. A hundred and four days. It's going to be ripe tomorrow, and there's one of it, and there are forty-three of us. I've not slept. I've been guarding it with a rake.
- Who gets it? -> suri_who
. I'll keep my distance.

# suri_who
> I thought the Guild man, for the price. I thought me, for the rake. I thought everybody, but then it's only a smell each. You tell me.
- The children in the hab. They've never tasted one. -> suri_kids
- Ansel, in the office. He's been waiting longest. -> suri_ansel
? survey 3 | You eat it? | Plant it. | Nobody. Cut it for seed. In a year, all forty-three get a plant. -> suri_you suri_seed suri_seed
@ Settle who gets the tomato
+ Mira | Mira, what would you do with one tomato? | Nobody eats the first one. You cut it, you dry it, you wait. I know. I'm no fun. Next year I'll be a lot of fun.

# suri_you
> With a rake in one hand? I'd never forgive me.
. Fair.

# suri_kids
> Seven children. One tomato. Oh, there'll be blood. ... Yes. Yes, of course. Who else is it for?
! set suri_tom kids; mem 14 You gave the first tomato to the children; tie tamsin 12; town 2; chip Seven children have tasted a tomato
. Bring a ruler.

# suri_ansel
> The man in the queue? He comes here on Sundays, and he stands by the door, and says it smells like her kitchen. ... Oh, Captain. That's who it's for.
! set suri_tom ansel; mem 16 You knew who it was for; tie ansel 18; chip Ansel has a tomato
. Tell him he's next.

# suri_seed
> Not even one bite? ... No. You're right. That's what Jory said, and I threw a pot at him. I'll have to go and say sorry to a man with a pot on his head.
! set suri_tom seed; mem 14 You thought of next year; tie jory 14; town 2; item forage 2; chip Halden will have tomatoes next year
. A whole year.

# suri_how
> You feed the soil, and you leave the plant alone. Everybody does it the other way round. With people, too.
! mem 4 You asked how things grow
. I'll remember that.

# suri_news
> [!clue:pool] There's green at the seep pool, out west, where the creek stops. Real green. I took a cutting, and a grazer watched me do it. I said thank you to it. !! clue pool
~ Petr stood at the window for an hour yesterday, looking at a bean. I think he was talking to it.
~ Something's warm under the floor. The roots all point the same way. Down, and a bit towards the clinic.
. Shut the door, I know.

# jory
= No. Whatever it is. No. | I've counted, and I can spare you one kind word. That was it.
> [!met] Don't touch the drawers. I know how many are in there. Jory. I keep the seed.
> [petr_seed & !jory_ack] He sent me a drawing of it. One green hair. He'd drawn it life-size. It's a dot, Captain. It's a very good dot. !! set jory_ack 1
~ Four thousand, two hundred and six. There were four thousand, two hundred and seven. Turn out your pockets.
~ Generous? I'm very generous. I've let you stand on the mat.
~ She's thrown a pot at me. It was MY pot. I've got the pieces.
^ That's one question. You've used the hello already.
* What are you saving all this seed for? -> jory_save
- [petr_wants & !petr_seed] Petr needs beans. -> jory_beans
* [petr_seed] Any regrets about the beans? -> jory_regret
. I touched nothing.

# jory_save
> For after. There's always an after. My people came down on the first ship with one tin of seed. The second year, they were hungry, and they ate it. All but a pocketful. I'm from the pocketful.
? heart 4 | You could sell some. | That's why you count. | A seed in a drawer isn't saved, Jory. It's just waiting to be let out. -> jory_sell jory_count jory_drawer
@ Get him to see what the seeds are for
. Keep counting.

# jory_sell
> SELL. Get off the mat.
! mem -6 You told him to sell seed
. Off the mat.

# jory_count
> That's why I count. If I stop counting, it's the second year again.
! mem 8 You understood the counting
. Then don't stop.

# jory_drawer
> ... Hm. My grandmother used to say that. She said it to the ones who wouldn't plant. I'd forgotten which side she was on.
! set jory_soft 1; mem 14 You sounded like his grandmother
. She was right.

# jory_beans
> The slow one? He'll drop them. He'll think about it, and he'll drop them.
- [jory_soft] He lost forty rows, and he's kept the stake. Let him have ten. -> jory_give
? trade 3 | Please? | What do you want for ten? | A loan. Ten out, twenty back after harvest. In writing. -> jory_please jory_want jory_loan
@ Borrow some seed
- [suri_tom=seed] Suri gave you forty. You're up. -> jory_give

# jory_please
> That's not a number.
. Ten?

# jory_want
> A promise. In a jar. With a lid on.
- He'll give back twice what he takes. -> jory_loan
. I'll look for a jar.

# jory_loan
> Twenty back. TWENTY. On paper. With his thumb. ... That's not giving them away. That's a drawer with legs. Take ten. Take them before I count them again.
! set petr_seed 1; mem 12 You talked him into lending; tie petr 20; town 1; chip Petr has ten beans
. I'll walk slowly.

# jory_give
> Ten. ... Ten. They've never been outside. Tell him they like it deep, and they like it warm, and they don't like to be looked at.
! set petr_seed 1; mem 16 You got him to open the drawer; tie petr 22; town 1; chip Petr has ten beans
. I'll tell him.

# jory_regret
> Four thousand, one hundred and ninety-six. It's the first time the number went down, and I slept.
! mem 6 You asked if he was sorry
. Good number.

# jory_news
> [!clue:survey3] The tin my people carried had a map in it. Lowhollow's on it, and a cross, past a slope of loose stone. "Survey left their case. Air bad. Do not wait." !! clue survey3
~ Somebody has eaten the label off a packet. Not the seeds. The label. I suspect the dog.
~ The Guild offered me a credit a seed. I showed them the mat. The outside one.
. That's two kind words.

# toby
= I've a bad leg and a worse mood. | Oh, go on. It's boring being angry sitting down.
> [!met] You're the one who got me out! I'd get up, but I'm not allowed. I'd not get up anyway. Toby.
> [toby_back & !toby_ack] I went in. I touched the shelf, and I said a very bad word to it, and I came out. It felt wonderful. !! set toby_ack 1
~ I've named the stick. It's called Ama. It taps me when I sit down.
~ Soup again. I'm more soup than man.
~ You know what itches? The bit you can't reach. It knows. It waits.
^ I'm not busy. I'm never going to be busy again.
* How's the leg? -> toby_leg
- [t_toby_leg & !toby_back] Have you been back in the store? -> toby_store
. Rest it, Toby.

# toby_leg
> It's still on. That's what I tell people. "It's still on!" Halvar says it's my best joke. It's my only joke.
? med 3 | Is it meant to be that colour? | Keep it up on something. | Push your heel down, ten times, every hour. It wants work, not rest. -> toby_colour toby_up toby_heel
@ Get his leg moving again
+ Sefu | Sefu, look at that leg. | It's healing beautifully, and he's sulking beautifully. Heel down, ten times an hour. Then stop telling people about it.
. It's a good joke.

# toby_colour
> What colour? WHAT COLOUR? Don't say that, and then look away!
. Purple's nice.

# toby_up
> On what? Everything's been eaten by that shelf.
! mem 2 You asked about his leg
. On the stick.

# toby_heel
> Ten. Ow. Nine. Ow. ... That's horrible. That's... that's better? Why is that better? Don't tell Ama. I want soup till the weekend.
! mem 10 You got his leg moving
. Moan louder, then.

# toby_store
> No. I mean, yes. I mean, I went up to the door. I could hear it. A shelf hasn't got a noise, has it? I could hear it, though.
? heart 3 | It's just a shelf. | It'll take time. | Then we go in together, you call it a name, and we leave. That's all. Ten seconds. -> toby_just toby_time toby_ten
@ Get him back into the store
. There's no rush.

# toby_just
> You weren't under it.
! mem -5 You said it was just a shelf
. No. I wasn't.

# toby_time
> That's what everybody says. How much, though? In hours?
! mem 3 You gave him time
. I'll ask Ivo for a form.

# toby_ten
> Ten seconds. And I'm allowed to swear at it. ... What's the worst word you know, Captain? ... Oh, that IS good. All right. Let's go and be rude to some furniture.
! set toby_back 1; mem 20 You went back in with him; tie ama 12; chip Toby isn't afraid of the store any more
. After you.

# toby_news
> [!clue:clearing] There's a forest camp up the creek. A clearing, for ships. We pack their crates. They always write "thank you" on the empties. In pencil! Who does that? !! clue clearing
~ I counted ceiling boards for a day. There's one more than there was. Think about that.
~ Yara asked Ama for boy's boots. Small ones. Yara lives alone. Everybody knows that. She tells them.
. Still on?
"""

## what each of them says as he passes: a stranger, somebody they know, a friend
const PASS := {
	"nadia": ["New dust.", "Still flying?", "Hey, boots."], "halvar": ["Seven out of ten.", "Watch your back, Captain. Not mine.", "There's my ten out of ten."],
	"senna": ["Mind the crates.", "Captain. On time, for once.", "I left a gap in the list for you."], "juno": ["Watch the hose.", "Your left strut's dry.", "Kettle's on. It's behind the coil."],
	"rhea": ["Keep moving.", "Captain. Road's clear.", "Good to see you on my road."], "wenna": ["Left foot first!", "Lamp one's lit for you.", "I dreamed about your landing. It was perfect."],
	"petr": ["Morning. Or so.", "You walk fast.", "I was hoping you'd come by. Sometime."], "ama": ["Feet!", "You're thinner.", "There's a pot on. I'm only saying."],
	"lio": ["Shh.", "Rock says hello.", "It asked about you. The rock."], "doran": ["Hm.", "Hm. Captain.", "Hm! ... Good hm."],
	"teodor": ["A customer walks like a customer!", "The jaw returns!", "My dear, dear friend, and your dear, dear purse!"], "saba": ["Three credits.", "Fair prices. Still.", "You get the shady side."],
	"marlo": ["Door's open.", "The usual chair?", "I kept you the good glass."], "bex": ["Hm hm hmm...", "You've got a verse now.", "It rhymes! You finally rhyme!"],
	"oren": ["There's a chair.", "Sun's on your side.", "I saved you the four o'clock seat."], "cass": ["Dry hole. You?", "Nine and counting.", "Sit, sit, don't stamp."],
	"ivo": ["Next!", "Your form's come back. It's lonely.", "I've put you down as a resident. In pencil."], "ansel": ["After me.", "Still next!", "I kept your place."],
	"miri": ["Bleeding?", "You're limping. No? You will.", "Good colour today."], "niko": ["Oh. Hi.", "Um. Hello again.", "I hoped it was you."],
	"lena": ["Mind the cart!", "Coming through, Captain!", "Hop on! No, don't. Hop on!"], "brann": ["...", "Mm.", "Captain."],
	"vella": ["Hot! Sharp! Hello!", "He says hi!", "Captain, hold this! No, the other end!"], "dax": ["Fancy a hand?", "Lucky face!", "Sit where I can see the door."],
	"runa": ["Whisper, please.", "Mm. Loud socks.", "Oh, it's you. Good dream."], "tamsin": ["Boots!", "They've been asking for you.", "Pirate ahoy. Sorry. They make me say it."],
	"gus": ["WHAT?", "OH. IT'S YOU.", "COME IN! I'M NOT SHOUTING!"], "yara": ["I'm just going in.", "Quiet day. Just me.", "You can knock, you know."],
	"kofi": ["What did you break?", "There she is! No, the rover. Hi, Captain.", "Turn it UP, the Captain's here!"], "emil": ["Wasn't me!", "Oh, phew, it's you.", "I didn't drop anything! Today!"],
	"suri": ["Mind the leaves.", "They perked up when you came in.", "I saved you a leaf to smell."], "jory": ["Hands where I can see them.", "I've counted since you left.", "You may stand on the good mat."],
	"toby": ["Still on!", "Ama says hello. The stick.", "Go on, ask me about the leg."],
}

## the four who hand out work: {lead: how they bring it up, take: he says yes, yes: they give in on the price, no: they don't, later: not now}
const WORK := {
	"senna": {"lead": "And I'm short a ship.", "take": "Taken. I'll write you in ink.", "yes": "%d. I'm rounding you up. I never round up.", "no": "No. That number's got a line under it already.", "later": "It stays on the list. Everything stays on the list."},
	"juno": {"lead": "And I've a job lying out in the sand, for somebody with a ship.", "take": "Good. Gloves on, and don't breathe the foam.", "yes": "%d. You'd better be good at walking.", "no": "I fix pumps, I don't grow money.", "later": "It's been lying there a while. It'll lie there tomorrow."},
	"rhea": {"lead": "And I've a job the Watch can't do.", "take": "Then I'll sleep tonight. Some.", "yes": "%d. The Watch will argue. I'll argue back.", "no": "That's what the Watch gave me. All of it. I asked twice.", "later": "Understood. I'll be here."},
	"ivo": {"lead": "And there's a job on the board that wants a ship.", "take": "Splendid. You're in the book. Your S is lovely.", "yes": "%d, then. I'll call it 'boots'.", "no": "I've a form for that. It takes a year.", "later": "I'll put it back under the pin. The pin likes it."},
}

## "Seen Kesh?", from the ones who haven't: each sends him on to somebody who has a word about her (%s)
const SEEN := {
	"senna": "Kesh? She owes me a crate strap. Try %s. And get the strap.", "juno": "She borrowed a lamp and talked to it. %s might know more.",
	"wenna": "Not since lamp six blinked. Oh, I knew that was somebody. Ask %s!", "petr": "She walked past while I was thinking of a word. %s was quicker, I expect.",
	"ama": "She left without her sandwiches. I've still got them. Go and ask %s, and take the sandwiches.", "doran": "Hm. No. %s.",
	"teodor": "The lady with the maps! She called my compass a paperweight. Do ask %s.", "saba": "She bought water for one day. One. Ask %s, quickly.",
	"bex": "She's in verse six. I don't know how it ends yet. %s might.", "oren": "Second stool, every Tuesday. It was empty. Ask %s.",
	"cass": "She read my dry hole and said 'ooh'. Haven't seen her since. Try %s.", "ivo": "She signed out. She never signed back in. I've left the line blank. Ask %s.",
	"ansel": "She was behind me in the queue once. She didn't wait. Perhaps %s?", "miri": "If I'd seen her, she'd be in a bed. Ask %s.",
	"niko": "No. Sorry. Bed one's made up, though. Just in case. Um. Ask %s?", "lena": "No! Is she hurt? Ask %s! I'll put soup on!",
	"brann": "%s knows.", "vella": "She said my horn was a good idea! She's the only one! You've got to find her! Ask %s!",
	"dax": "I'd have bet on her being back by now. That's a bad sign. Try %s.", "runa": "I saw her go. Her lamp, anyway. Out on the road. %s was up too.",
	"tamsin": "She promised them a rock each. They ask every morning. Please, try %s.", "gus": "SHE'S GOT MY LADDER! ... Is she all right? Ask %s!",
	"yara": "No one's been here. No one at all. %s, perhaps.", "kofi": "She turned my music DOWN! ... I miss her! Go and see %s!",
	"emil": "I didn't lose her! I mean, no. %s might have seen something?", "suri": "She brings me soil from wherever she's been. It's been a while. Ask %s.",
	"jory": "She returned a seed once that she found on her boot. Honest woman. %s talks more than I do.", "toby": "I can't see past the soup from here. %s gets about more.",
}
