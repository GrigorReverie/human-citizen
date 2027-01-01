class_name V3FolkCrew
extends RefCounted
## The squad and Kesh, in their own words (the form is told in V3Tales). The squad is a tight crew: nobody holds a
## grudge and nobody finishes his sentences (Grigor 12-24). Rook's bolt for his girl is V3Asks' story: it may be
## mentioned here, never told again.

const TEXT := """
# kaia
> [!met] Sure. I can talk and watch the ridge. I do it all the time.
> [storm] Talk louder. And stand on this side of me, you're letting the wind in.
> [wenna_flew=seat & !kaia_wenna] You let Wenna sit in the left seat. I saw her hands after. She held them like something had been put in them. !! set kaia_wenna 1
> [dax_done & !kaia_dax] That card player looked at the door forty times. I knew by the tenth. I should've said so. Next time I'll say so at ten. !! set kaia_dax 1
~ That ledge would hold one of us. Not two.
~ My boots are finally the shape of my feet. That means they've got a month left.
~ Somebody's walked here since morning. Small, quick, carrying something. A child with a dog, I think.
^ I'm still listening. I'm just doing it sideways.
* Do you always count the ways out? -> kaia_count
< Three ways off this spot. Four, if you like falling.
- [day:t_kaia_count & !kaia_door] That place with only one way out. Where was it? -> kaia_door1
* [kaia_door] How are you with doors, these days? -> kaia_after
* What do you look at, out there? -> kaia_look
- I need something from you. -> @asks
. Keep an eye out.

# kaia_look
> The bit that's wrong. There's always one. A bird that isn't landing. A shadow with nobody in it. Mostly it turns out to be a rock.
? survey 3 | How do you tell? | What's wrong today? | That dust to the east isn't moving with the wind. -> kaia_tell kaia_today kaia_dust
@ Learn to see what Kaia sees
. Good. I like rocks.

# kaia_tell
> You get it wrong for ten years. Then you get it wrong less.
. Only ten.

# kaia_today
> Today? You. You're walking like you slept on your arm.
! mem 3 You asked what she sees
. I did, actually.

# kaia_dust
> ... Huh. No, it isn't. Grazers. Six of them. You got there before me. Don't let it go to your head, I'll need you to do it again.
! mem 10 You saw it before she did
. I'll never mention it again.

# kaia_count
> Always. Rooms, ships, canyons. I was in a place once that only had one. Ask me another day, I'll tell you. Not on an empty stomach.
. Another day, then.

# kaia_door1
> A survey hut, up on ice. Four of us. The heater went, the roof went, and there was one door. I was nearest. I was out first. I held it for the others, until I couldn't feel my hands. Two came. I still count from the third.
? heart 4 | You did all you could. | Who was the third? | You held it till your hands went. That isn't being first out. -> kaia_all kaia_third kaia_held
@ Help her with the memory of the door
- Is that why you go ahead of us? -> kaia_ahead

# kaia_all
> People say that. It's kind. It bounces off, a bit.
! set kaia_door 1; mem 3 She told you about the door
. Then I'll just stay here a while.

# kaia_third
> Bo. Bo sang when it was cold. Terrible voice. I've met Bex, so I can say that.
! set kaia_door 1; mem 12 You asked for Bo's name
. Bo. I'll remember.

# kaia_held
> ... No. I suppose it isn't. Eleven years, and I've been telling it from the wrong side of the door. Give me a minute, Captain. Look at the ridge for me.
! set kaia_door 1; mem 22 You told it from the other side of the door
. I've got the ridge.

# kaia_ahead
> If I'm in front, I know how many ways out there are before you need one. It's not brave. It's arithmetic.
! set kaia_door 1; mem 10 You know why she goes first
. It's a bit brave.

# kaia_after
> In the cantina, last night. My back to the door, a whole dinner. I only looked round twice. Odile counted. She bought me a pudding.
! mem 6 You asked about the door
. Twice is nothing.

# rook
> [!met] Talk? I can talk. Hand me that rag first. No, that's my sandwich. The other rag.
> [juno=cleared & !rook_juno] Juno shook my hand. For the seal. You know what she said? "Adequate." I'm having it engraved. !! set rook_juno 1
> [doran_peace & !rook_dor] You hear them two arguing, across the road? That's the sound of a good workshop. I nearly wept. !! set rook_dor 1
> [vella_horn & !rook_horn] That horn's on a spring. I told her, springs! Well, one of us told her. !! set rook_horn 1
~ Burro's making a new noise. I like it. I don't trust it, but I like it.
~ I've got three jobs on, and I'm enjoying the wrong one.
~ You know the difference between fixed and finished? No? Me neither. Nobody's ever paid me for finished.
^ Yeah, go on, I'm only pretending to be busy.
* Why do you call the rover "Burro"? -> rook_burro
* What are you writing? -> rook_letter
< Don't look at that paper. It isn't finished.
- [day:t_rook_letter & !rook_sent] Did you finish the letter to your girl? -> rook_finish
* [rook_sent] Did your girl write back? -> rook_back
- I need something from you. -> @asks
. Eat your sandwich.

# rook_burro
> Because she's stubborn, she eats more than she should, and she'll carry you home when you're too stupid to walk. And she bites, if you put your hand under the left side. I do love her.
? mech 3 | It's just a rover. | What's under the left side? | She pulls left because you load her left. You always throw your bag on that side. -> rook_just rook_left rook_bag
@ Work out why the rover pulls left
. I'll be polite to her.

# rook_just
> Shh! SHH! ... She heard that. We'll be walking by Friday.
. Sorry, Burro.

# rook_left
> A bracket with a burr on it. I could file it off. But then she wouldn't bite, and she wouldn't be her.
! mem 4 You asked about the rover
. Leave the burr.

# rook_bag
> I do n... I do. I do! It's been ME! All those track rods! Six months I've been apologising for her in front of people, and it was my BAG!
! mem 12 You found out why the rover pulls left; item clamp 1
. She forgives you.

# rook_letter
> To my girl. She's nine. I've got as far as "Dear". It's a good "Dear". But she asks real questions, that one. She asked, "Is it dangerous, or do you just say it is so I'll think you're brave?"
? wits 3 | Just say it's safe. | Tell her about the food. | Tell her: some of it. And that I count six of you every night before I sleep. -> rook_safe rook_food rook_some
@ Help him write the letter home
- What do you want to say? -> rook_want
. Write her back.

# rook_safe
> She'd know. She can hear me lying through paper.
. Then don't.

# rook_food
> The food IS the dangerous bit. Ha. That's a start. "Dear, the food is the dangerous bit."
! set rook_sent 1; mem 8 You helped him start the letter
. Send it.

# rook_want
> That I'm coming home. But I've said it before, and then it was four months. So now I just say what I fixed.
- Then say what you fixed, and who it was for. -> rook_for
. She likes that, I bet.

# rook_for
> Who it was for. ... "Dear. Today I fixed a pump, and an old lady had a bath." She'd like that. She'd draw that.
! set rook_sent 1; mem 14 You found his letter for him
. Let me see the drawing.

# rook_some
> You do? You count us? ... Every night? ... I'm putting that in. She'll sleep better. So will I, come to think of it. Go away, I've got something in my eye. It's grease.
! set rook_sent 1; mem 22 He knows you count them every night
. It's always grease.

# rook_finish
> I've got four versions. One's got a drawing of a gasket. Read me the first line of something. Anything. I'm stuck on the first line.
- "Today I fixed a pump, and an old lady had a bath." -> rook_for
- "The food here is the dangerous bit." -> rook_food

# rook_back
> One line. "Dad, that's a much better letter, who helped you?" The cheek of it! NINE! She wants you to know your spelling's good.
! mem 6 You asked about his girl
. Tell her thanks.

# mira
> [!met] Yes, of course. Just don't sit on that. It's either a lichen or it's lunch.
> [rain] Smell that? That's soil waking up. There's a word for it, and the word isn't good enough.
> [suri_tom & !mira_suri] Suri showed me the plant. The PLANT, Captain. I was very professional. I only touched one leaf. All right, four leaves. !! set mira_suri 1
> [yara_guest=healed & !mira_yara] That boy will be fine. I left some soup by the door. Nobody asked me anything, and I didn't say anything. It's a nice way to do it. !! set mira_yara 1
~ I've named a beetle. It's called Beetle. I was tired.
~ You haven't had water since breakfast. I'm not counting. Yes, I am.
~ This whole valley was wet once. You can taste it. Please don't taste it.
^ Mm-hm. Keep going. I'm only labelling.
* What do you miss most from home? -> mira_miss
- [t_mira_miss & !mira_seed] Show me that seed from your mother's garden. -> mira_seed1
* [mira_seed] How's your pear seed? -> mira_grow
* Could this whole place be green again? -> mira_green
- I need something from you. -> @asks
. Label away.

# mira_green
> With water? In sixty years. Without? In six thousand. I'd like to see either. I'd settle for a nice moss.
? survey 3 | So, no? | Where would you start? | The creek's cutting back to its old bed. If it's allowed to, it'll do half of it for you. -> mira_no mira_start mira_creek
@ Read the creek with her
. I'll look out for moss.

# mira_no
> I said sixty! That's nearly a yes!
. Nearly.

# mira_start
> In a ditch. Everything good starts in a ditch. Nobody ever puts that on a poster.
! mem 4 You asked where she'd start
. I'd buy that poster.

# mira_creek
> ... You've been looking at the banks. You HAVE. Oh, I could hug you, but I've got spores on me. Let it wander, that's right. Everybody wants to put a wall on it.
! mem 14 You read the creek the way she does
. No walls.

# mira_miss
> Dirt. Black dirt. My mother's garden had so much of it, you'd lose a shoe. I've got one seed from there. It's in my pocket. It's been in every pocket I've had for eight years.
! mem 4 You asked what she misses
. That's a lucky seed.

# mira_seed1
> There. It's a pear. I know. It's silly. You'd need soil, and twenty years, and somebody who's going to stay put. That's three things we haven't got.
- Give it to Suri. She's got the soil, and she stays. -> mira_suri1
- Plant it by the creek. It'll be here when we come back. -> mira_creek1
- Keep it. It's not silly. -> mira_keep

# mira_suri1
> And visit it? Like an aunt? ... I'd be a dreadful aunt. I'd write to it. Yes. Yes, let's. Quickly, before I put it back in the pocket.
! set mira_seed suri; mem 16 You found a home for her seed; tie suri 14; chip A pear tree is growing in Halden
. Aunt Mira.

# mira_creek1
> Out there? By itself? With the wind, and the goats... and the whole sky. ... It'd either die or be magnificent. I like that. I'm terrified. Hold the lamp.
! set mira_seed creek; mem 16 You planted it with her; chip There's a pear pip by the creek
. Magnificent, then.

# mira_keep
> You don't think it's silly? ... Rook thought it was a button. He tried to sew it on. He was so nice about it.
! set mira_seed kept; mem 10 You didn't think it was silly
. It'd make a good button.

# mira_grow
> [mira_seed=suri] Suri writes to me. I mean, she leaves notes. "It's thinking about it." We're both unbearable about it.
> [mira_seed=creek] I went back to look. There's a ring of little stones round it. I didn't put them there. I think it was Petr.
> In the pocket. Where it's warm. I told it about you.
! mem 5 You asked about the seed
. Good.

# odile
> [!met] Talk's free. I like a thing that's free. Sit on that crate, it's the strong one.
> [saba_loan & !odile_saba] You own a hundredth of a market stall. I read the paper. It's a good paper. I'd have asked for a fiftieth. !! set odile_saba 1
> [cass_seam=told & !odile_cass] A whole town sitting on a fortune, on purpose, doing nothing. I've been smiling all day. My face hurts. !! set odile_cass 1
> [oren_bar=half & !odile_bar] Those two at the cantina gave me a free drink. Each. Neither of them knew about the other's. I said nothing. It's a good bar. !! set odile_bar 1
~ I've repacked the hold. It's beautiful. Nobody's allowed to take anything out of it.
~ Teodor tried to sell me my own hat.
~ My shoulder says it'll be a dry week. My shoulder's never paid out on a wet one.
^ Go on. I've got a hand free.
* Where did you learn to haggle? -> odile_hag
- [day:t_odile_hag & !odile_free] I saw you counting something last night. -> odile_count
* [odile_free] You've got your own money now. What did you buy? -> odile_buy
* What's the heaviest thing you ever lifted? -> odile_heavy
- I need something from you. -> @asks
. Mind your back.

# odile_heavy
> A piano. Up a ramp, on a moon. They got it up there, and nobody could play. So the whole crew learned one song each. Eleven songs. Best run I ever did.
- What was yours? -> odile_song
. Light work, then.

# odile_song
> Something slow. I've got big fingers. I'm told people cried. It might've been the tuning.
! mem 6 You asked about her song
. I'd like to hear it.

# odile_hag
> At home. There were six of us, and a ship with a debt on it as long as your arm. My mother sent me to the market with half of what things cost. You learn fast, when you're the one who carries home the dinner.
? trade 3 | That sounds hard. | Did you ever come back with nothing? | You started low, and you let them feel generous on the way up. -> odile_hard odile_none odile_low
@ See how she won the haggle
. You learned well.

# odile_hard
> It was dinner.
! mem 2 You asked about her family
. Fair.

# odile_none
> Once. I told them I'd lost the money. My brother gave me half of his. He'd got nothing on his plate, and he gave me half of it. We still laugh about that.
! mem 10 You asked about the bad day
. Half of nothing.

# odile_low
> Ha! No. You start HIGH, and you look sad about it. But you've got the idea. We'll make a market man of you.
! mem 6 You talked shop with her
. I can look sad.

# odile_count
> You saw that? ... The debt. My family's ship. Fifteen years I've been sending my share. I sent the last one from Halden. It's done. It's ours. I sat on that crate, and I counted what I had left, and it was all mine, and I didn't know what to DO.
? heart 4 | Buy a hat? | That's wonderful. | Fifteen years of carrying. You put it down, and your arms don't know where to go. -> odile_hat odile_won odile_arms
@ Understand why the money feels strange
- What would you want, if nobody needed anything? -> odile_want

# odile_hat
> I've got a hat. Teodor keeps selling it to me.
. A second hat.

# odile_won
> It is. It is wonderful. I keep saying it. Say it again, it's better when you do it.
! set odile_free 1; mem 10 You were happy for her
. It's wonderful, Odile.

# odile_arms
> ... That's it. That's exactly it. I keep picking things up. I picked up Sefu yesterday. Sefu didn't mind. ... I'll get used to it. I'll get used to having my hands free.
! set odile_free 1; mem 22 You knew what putting it down feels like
. Pick up whoever you like.

# odile_want
> A chair. That's stupid. A really good chair. One that's nobody's but mine, and it stays where I put it.
! set odile_free chair; mem 16 You asked what she wants
. Then let's find you a chair.

# odile_buy
> [odile_free=chair] A chair. Forty credits, he wanted sixty. It's in the hold, tied down with six straps. Sit in it, and I'll break your arm. ... You can sit in it. You. On a Sunday.
> A pastry. I ate the whole thing by myself, standing up, in the road. I didn't halve it. It was the best thing I ever ate, and I missed my brother the whole time.
! mem 6 You asked what she bought
. You earned it.

# sefu
> [!met] Good. Sit. You talk better sitting. Everyone does.
> [miri_vet=told & !sefu_miri] Miri stood on a chair and told them all. I've known generals who couldn't have done that. I made some tea and I took it over. !! set sefu_miri 1
> [toby_back & !sefu_toby] Toby has sworn at a shelf. I've written it down as treatment. !! set sefu_toby 1
> [ivo_ack & charter=sent & !sefu_ivo] Ivo slept nine hours. Nine! I'd like to frame that. !! set sefu_ivo 1
~ Nobody's bleeding. I've been round twice. I may have to take up a hobby.
~ You're holding your breath again. Let it out. There. That's free.
~ I've been watching an ant. It's got further than we have today, and it hasn't complained once.
^ I'm in no hurry. Neither are you, if you'd only admit it.
* How did you come to be on a ship? -> sefu_ship
- [day:t_sefu_ship & !sefu_hand] You hide your left hand. -> sefu_hand1
* [sefu_hand] How's the hand? -> sefu_after
- [!cap_home] Ask me something, for a change. -> sefu_ask
- I need something from you. -> @asks
. Thank you, Sefu.

# sefu_ship
> I worked in a very large hospital. There was a corridor so long, you could get tired in it. One day I noticed I knew everybody's numbers, and nobody's name. So I left. On a ship, there are six of you. I know all your names.
? heart 4 | You must be bored now. | Do you miss it? | You know a lot more than our names. -> sefu_bored sefu_missit sefu_names
@ Get him to say what he really watches for
. I'm glad you did.

# sefu_bored
> I hope so. I work very hard to be bored.
. Long may it last.

# sefu_missit
> The soup. And one nurse, who used to hum. That's all, from twenty years. Isn't that odd? Soup, and humming.
! mem 5 You asked about the hospital
. Not that odd.

# sefu_names
> Yes. Rook sleeps on his left. Kaia doesn't sleep before two. Mira forgets to eat, and Odile notices. And you stand at the ramp, last thing at night, and your lips move. I've never asked what you're counting.
! mem 14 He told you what he notices
. You know what I'm counting.

# sefu_hand1
> Ah. You saw that. It shakes. Only a little. Only the last two fingers. It began in that corridor. A surgeon with a hand like that is a kind man with a bag. So here I am. I've told nobody else. I thought you should know who's sewing you up.
? med 3 | Should I be worried? | Does it hurt? | It didn't shake when you stitched up my arm. I was watching. -> sefu_worry sefu_hurt sefu_still
@ Set his mind at rest about his hand
- You're the best medic I've ever had. -> sefu_best

# sefu_worry
> A little. That's healthy. I worry a little too.
! set sefu_hand 1; mem 3 He told you about his hand
. Then we're both healthy.

# sefu_hurt
> No. It's only rude. It's like a guest who taps on the table.
! set sefu_hand 1; mem 8 You asked if it hurt
. Let him tap.

# sefu_still
> ... It didn't? ... No. It didn't, did it? I was thinking about your arm. I wasn't thinking about my hand. ... Well. Well! You've just told an old doctor something. Let me sit with that.
! set sefu_hand 1; mem 24 You saw that his hand was steady
. Take your time.

# sefu_best
> How many have you had?
- One. -> sefu_one

# sefu_one
> Ha! Then I'm also the worst. Thank you, Captain. I'll carry that around with me for a while. In the good hand.
! set sefu_hand 1; mem 12 You made him laugh about it
. In either.

# sefu_after
> Still tapping. But I gave it a job. It holds the cup now. It turns out it was only bored.
! mem 5 You asked after his hand
. Good hobby.

# sefu_ask
> All right. When all of this is done. The jobs, the dust, the shooting at lamps. Where do you see yourself putting your boots?
- Under a table that's mine, with all of you round it. -> sefu_table
- On the next ramp. I don't think I stop. -> sefu_ramp
- I don't know. Nobody's ever asked me that. -> sefu_dunno

# sefu_table
> Six chairs. ... Odile will want to choose hers. That's a good answer. I'll remember it, on the days when you forget.
! set cap_home table; mem 12 You told him where you're going
. Remind me.

# sefu_ramp
> No. I didn't think so. Then somebody had better make sure your knees last. I'll put it on my list. You're not a man who stops. You're a man who should stretch.
! set cap_home ramp; mem 12 You told him you won't stop
. I'll stretch.

# sefu_dunno
> No. They ask you everything else. Then take it with you, there's no rush. It's a good thing to have in a pocket. Ask Mira.
! set cap_home dunno; mem 14 You told him you don't know
. I'll keep it warm.

# ines
> [!met] You came all the way up here to talk to the pilot? Sit. Not that one, that's the good seat. Fine, that one.
> [storm] Hear that? That's the hull telling me where the wind is. She's a chatterbox in weather.
~ I logged forty minutes of flying today and three hours of waiting to fly. That's a good day.
~ The left pod hums a half note flat. Tomas says it's fine. I say it's a half note flat.
~ Somebody put a mint in my cup holder. I know it was Odile. I'm keeping it for an emergency.
^ Still here. Still sitting. Ask.
* Why do you always land facing the wind? -> ines_wind
< I set her down nose into the breeze. Every time. Don't let anyone tell you it doesn't matter.
* Where did you learn to fly? -> ines_learn
- How does she feel today? -> ines_feel
. Keep her warm for me.

# ines_wind
> Because the day you don't is the day a gust gets under her tail and you meet the ground sideways. I've met it sideways once. It wasn't polite.
? wits 3 | Sounds like superstition. | So it's about the gusts? | And it gives you a clean climb out the same way, if you have to leave fast. -> ines_super ines_gust ines_leave
@ Understand how she lands
. Nose into the wind. Noted.

# ines_super
> Call it what you like. I call it never being upside down.
. Fair.

# ines_gust
> Mostly. And the dust goes behind us, not into the intakes. Tomas thanks me for that every week. Silently.
! mem 4 You asked how she lands
. I'll tell him to say it out loud.

# ines_leave
> ... Yes. That's the real reason. Nobody's ever said it back to me. If we ever have to run, she's already pointing the right way. You'd make a pilot, Captain. A slow one.
! mem 12 You worked out why she lands into the wind
. I'll take slow.

# ines_learn
> Cargo hops on a moon with no air. You learn to land without wind on a moon. Then you come somewhere with weather and learn it all again, with your stomach.
- Do you miss it? -> ines_miss
. Glad you stayed.

# ines_miss
> The quiet, a little. Not the company. Here somebody always asks if I've eaten. Up there the ship asked, and she was usually wrong.
! mem 8 You asked where she learned
. Have you eaten?

# ines_feel
> Heavy in the nose. We've too much in the forward locker again. Fly her yourself one day and you'll feel it in your wrists.
. I'll check the locker.

# tomas
> [!met] Mind the cable. And the other cable. Actually just stand there. What do you need?
> [storm] Grit in everything. I'll be cleaning filters till next week. I don't mind. Filters don't argue.
~ I rewired the galley lamp. It's brighter now. Sefu says it makes him look tired. It does.
~ Power's steady. Which means I've got time to worry about the thing that isn't broken yet.
~ I've got a list of what's wearing out. It's a long list. It's a good list. Nothing on it is on fire.
^ Go on. My hands are busy, my ears aren't.
* What's the thing that isn't broken yet? -> tomas_next
< There's always something that's going to break next. I like to meet it first.
* Why engines? -> tomas_why
- How is she holding up? -> tomas_ship
. Don't let me keep you from the cable.

# tomas_next
> The coupling on the rear lift fan. It clicks on start-up. One click is fine. Two clicks is a conversation. Three is a long walk.
? mech 3 | Then replace it. | How many clicks today? | Check the mount first. A loose mount makes a sound coupling click. -> tomas_replace tomas_clicks tomas_mount
@ Help him find the click
. Count the clicks for me.

# tomas_replace
> With what? Spares are a story we tell ourselves. Next town with a parts counter, I'll buy two.
. Two, then.

# tomas_clicks
> One and a half. I'm calling it one. Ask me again after the next landing.
! mem 4 You asked about the clicking fan
. I'll ask.

# tomas_mount
> The mount. ... Hold this. Hold it still. ... Hah. Two bolts finger-loose. That's my click. You've saved me a week of crawling about in the fan housing.
! mem 12 You found the click in the lift fan; item clamp 1
. Buy me a coffee with it.

# tomas_why
> Because they tell you the truth. People say they're fine. An engine that's not fine tells you, loud, right away. I find that restful.
- And the crew? -> tomas_crew
. Very restful.

# tomas_crew
> The crew I check differently. I listen at dinner. Who's quiet, who's eating. Same as engines, really, just don't tell them.
! mem 8 You asked why he does what he does
. Your secret's safe.

# tomas_ship
> Hull's fair, power's good, the landing legs could use grease. If you want the long version I'll need a chair and an hour.
. The short one will do.

# kesh
> [kst=lost & !t_kesh_leg] Captain, isn't it? I'd wave, but I'm holding on to the leg. It's Kesh. I expect somebody's cross.
> [kst=lost] Still here. I've been getting on very well with this rock.
> [kst=wait & case=have] You're back, and you're all in one piece. I'd started writing your name on a rock.
> [kst=wait] That case is down there. I can feel it being down there.
> [kst=town & rhea=calm] A bad week, you told her. She's told me. She's told me eleven times. I'd sooner be at my own fire, Captain.
> [kst=town] Rhea's had two cups of tea into me already. If I stay for a third, I'll have to join the Watch.
> [kst=fire & kesh_plan] Leg's better. I've got the rope, and I've drawn the slot from memory. I keep adding a door to it.
> [kst=fire] Sit, if you like. There's always something on the fire. Today it's a boot. It's drying, I'm not that far gone.
^ Ask. I've had two days with nobody to talk to but stones.
- [kst=wait & !case=have] Tell me the way down to the case again. -> kesh_where
* [kst=lost] What happened to the leg? -> kesh_leg
* [kst=wait] What happened to the leg? -> kesh_leg
* [kst=lost] Rhea sent me. She's worried sick. -> kesh_rhea
* What did you hear? -> kesh_water
< And I heard something in that rock, Captain. I keep hearing it.
* [kst=town] How do you know Rhea? -> kesh_how
* [kst=fire] You and Rhea go back a long way? -> kesh_how
- [kst=fire & !kesh_plan & t_kesh_water] You're going back into that cave. -> kesh_back
< Leg's nearly right. Another week, and it'll hold me on a rope.
* [kst=fire & kesh_plan] What do you think is behind the water? -> kesh_behind
. I'll let you rest.

# kesh_where
> Up the loose slope to the ledge. Your rope goes on the iron stake, then it's straight down to their camp. If you've no rope, a climber left one by the last cairns.
. Rope, stake, down.

# kesh_leg
> A ledge in the slot gave way. I was reading the wall, and not my feet. I've told a hundred people to read their feet. I'd like nobody to hear about that part.
? med 3 | Looks bad. | Can you feel your toes? | You've splinted it with a survey staff. That's good work. -> kesh_bad kesh_toes kesh_splint
@ Look after her leg
+ Sefu | Sefu, have a look? | You splinted this yourself? In the dark? It's better than mine. I'll have to be nicer to you than I planned.
. I heard nothing.

# kesh_bad
> It looks worse than it is. It feels exactly as bad as it looks.
. Easy, then.

# kesh_toes
> All five. They're complaining, one after the other. It's like a meeting.
! mem 4 You asked about her toes
. Good. Complaining's good.

# kesh_splint
> Marked in centimetres, too. I can tell you just how much of an idiot I am. It's forty-one.
! mem 10 You liked her splint
. Not a centimetre more.

# kesh_rhea
> Is she shouting?
- Not yet. She's saving it up. -> kesh_save
- She's gone quiet. -> kesh_quiet

# kesh_save
> Oh, good. If she's saving it, she's all right. When Rhea stops shouting at you, that's when you worry.
! mem 5 You brought word from Rhea
. She'll be loud.

# kesh_quiet
> ... Oh, no. That's bad. That's four-lines-of-orders quiet. Let's not make her wait any longer than we have to, Captain.
! mem 6 You told her the truth about Rhea
. Let's not.

# kesh_how
> We came in on the same convoy. She was guarding it, and I was lost. On a convoy. She found me in the wrong truck, asleep on the maps. She's been finding me ever since. I think she'd be bored if I stopped.
! mem 6 You asked about her and Rhea
. Don't stop, then.

# kesh_water
> Water. Moving. Under all of this. The old survey heard it too, it's in their log. "Went on through the water. Back by dark." Three people, Captain. And nobody ever wrote down that they came out.
? survey 3 | Perhaps they came out somewhere else? | How deep? | If the water moves, it goes somewhere. The creek runs warmer below the red ledge. -> kesh_else kesh_deep kesh_warm
@ Work out where the water goes
+ Kaia | Kaia, what does that sound like to you? | A way out. Water always knows one. If they followed it, I'd start looking at the other end.
. That's a cold thought.

# kesh_else
> That's what I tell myself. At four in the morning I even believe it.
! mem 4 You gave her a kinder ending
. Keep believing it.

# kesh_deep
> I dropped a stone. I counted to three, and then I heard it swim.
. That's deep.

# kesh_warm
> Warmer? ... BELOW it? Then it comes out! It comes out in the creek! They didn't have to come back the way they went! Oh, somebody give me a pencil!
! mem 16 You worked out where the water goes; clue survey3
. Here. It's a short one.

# kesh_back
> Of course I am. Leg first, then rope, then slot. Don't tell her.
- I'll tell her myself, and I'll come with you. -> kesh_with
- Take somebody. Lio's been listening to that rock for forty years. -> kesh_lio
- Don't. Not for three people who are long gone. -> kesh_dont

# kesh_with
> You would? ... Then I'll wait for you. I've never waited for anybody in my life. Rhea's going to want that in writing.
! set kesh_plan you; mem 18 You said you'd go with her
. I'll sign it.

# kesh_lio
> The old one, with the pockets? He'd walk straight up and wish it good morning. ... You know, nobody's ever thought of asking it nicely. All right. Lio.
! set kesh_plan lio; mem 12 You found her company; tie lio 12; chip Lio and Kesh will go back in together
. Mind his knees.

# kesh_dont
> Long gone. Yes. But they wrote "back by dark", Captain. Somebody should at least go and tell them that it's dark.
! set kesh_plan alone; mem 2 You asked her not to
. Take two ropes.

# kesh_behind
> Honest answer? Another door. There's always another door. And I'd like to be standing in front of it when I'm ninety, with a stick, being told off by Rhea.
! mem 6 You asked what she hopes for
. She'll bring tea.
"""

## what this one says when someone else is asked for (nothing here is a grudge)
const ROLE := {"kaia": "Scout", "rook": "Mechanic", "mira": "Ecology", "odile": "Loadmaster", "sefu": "Medic"}
