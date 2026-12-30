class_name V3FolkTown
extends RefCounted
## What everyone in Halden has to say, each in their own voice (Grigor 12-30: "It would be nice for that to be the way
## for all NPC", "a bit more evolved conversations that are also not the same over many characters"). Nobody shares a
## line with anybody. Everyone wants something, and what he does for one changes what others say.
## How to write one is told in V3Tales; V3FolkMore has the people indoors, V3FolkCrew the squad and Kesh.

const TEXT := """
# nadia
= You again. No. | All right. I've walked off worse.
> [!met] You walk like someone with a ship. Don't look so surprised, I count boots.
> [nadia_letter=given & !nadia_ack] He read it. Standing up. Then he sat down. Then he bought me soup.
! [nadia_letter=given] set nadia_ack 1
> [storm] You feel that? Third time this month. I'm staying where the walls are.
~ Which way's the wind? No, don't tell me. I like guessing.
~ Still here. That's four days. I don't do four days.
~ Did you come in from the east? You've got the red dust.
^ What else?
* What keeps you in Halden? -> nadia_why
< I should have moved on days ago.
- [day:t_nadia_why & !nadia_letter] Halvar's letter. Is it still in your boot? -> nadia_boot
* [nadia_letter=given] Now the letter's delivered, where will you go? -> nadia_next
* [nadia_letter=burned] Do you regret burning that letter? -> nadia_regret
. Mind the wind.

# nadia_why
> A letter. It's in my boot. It's for Halvar, over there. His brother gave it to me two valleys back. I've been here four days and I haven't handed it over.
- What's in it? -> nadia_what
? heart 3 | Just give it to him. | Are you scared of what it says? | You've read it. That's why it's still in your boot. -> nadia_shrug nadia_what nadia_read
@ Find out why she kept the letter
- That's between you two. -> nadia_shrug

# nadia_shrug
> Is it? You're standing here too, now. That makes three of us who know.
. Fair point.

# nadia_what
> Stig said, "Give him this, and don't stay to watch." Who says that about good news?
- I'll take it to him. -> nadia_mine
- Give it to him yourself. I'll stand with you. -> nadia_with
- Then lose it. Letters get lost. -> nadia_burn
. I need to think about it.

# nadia_read
> I steamed it. I'm not proud. Stig isn't coming back. He's well, he's married, he's got a boat. He just isn't coming. Halvar keeps a bed made for him.
! mem 8 You saw through her, kindly
- He should know. I'll take it to him. -> nadia_mine
- We'll do it together. -> nadia_with
- Let him keep the bed made. -> nadia_burn
. Give me a day.

# nadia_boot
> Where else would it be? I've started limping.
- Give it here. I'll take it to him. -> nadia_mine
- Come on. Both of us, now. -> nadia_with
- Burn it. -> nadia_burn
. Tomorrow, then.

# nadia_mine
> Would you? Here. It's a bit warm. Tell him Stig looked happy. Tell him that first.
! set nadia_letter carried; chip You carry Stig's letter for Halvar
. That first. Got it.

# nadia_with
> Now? Now. All right. You talk if I stop talking.
! set nadia_letter given; set halvar_told both; mem 16 You stood beside her; tie halvar 10; chip Halvar has his letter
. After you.

# nadia_burn
> There's a stove in Marlo's. It would take a second. Hm. You're a harder person than your boots say.
! set nadia_letter burned; mem -4 You told her to burn it; chip- Halvar will never read it
. It's kinder.

# nadia_next
> North, I thought. Then Senna asked if I could lift. I can lift. Is that how people end up staying?
! mem 4 You asked where she was going
- That's exactly how. -> nadia_stay
- There's a berth going on a good ship one day. -> nadia_berth

# nadia_stay
> Nobody warns you, do they?
! set nadia_stay 1
. Never.

# nadia_berth
> Don't say that to a person with one boot on. I might hold you to it.
. I hope you do.

# nadia_regret
> Ask me when Halvar stops making that bed. He did it again this morning.
- It isn't too late to tell him. -> nadia_tellit
. Then I'll ask later.

# nadia_tellit
> Without the letter? With what, my honest face? Hm. It's the only one I've got. All right.
! set nadia_letter given; set halvar_told late; tie halvar 4; mem 6 You talked her back round
. It'll do.

# nadia_news
> [!clue:wreck] There's a hauler down past the mesa, north-east. I walked its junk for half a day. Follow what it dropped, and look for crows. !! clue wreck
> [!clue:clearing] Want somewhere green? Go up the creek until your breath shows. There's a clearing in the trees a ship could sit in. !! clue clearing
~ A man in a red scarf paid for water with a Watch button. Where does a Scour get a Watch button?
~ Somebody's been moving the cairns by the red ledge. One stone at a time. Who has the patience?
. Good eyes.

# halvar
= I can't hear you. It's my back. | Ah, get on with it. My back's too sore to hold a grudge.
> [!met] Seven out of ten! Your landing. I score them all. You lost two for the bounce and one for luck.
> [halvar_told & !halvar_ack] A boat, Captain. My brother gets seasick in the bath, and he's bought a boat.
! [halvar_told] set halvar_ack 1
> [door & !halvar_door] Toby's got a stick now. I told Toby, a bad back is better, nobody can check it. !! set halvar_door 1
~ Don't make me laugh. If I laugh, I lie down.
~ Best landing I ever saw was a nine. The pilot cried. So did I. It was the dust.
~ I'm not leaning on this wall. We're supporting each other.
^ Go on. I've got all day, and half of it's sitting.
- [nadia_letter=carried] I've a letter for you. From Stig. -> halvar_letter
* What happened to your back? -> halvar_back
< I'd get up, but it's my back.
* You score every landing. How do I get a ten? -> halvar_ten
* [day:t_halvar_back & !halvar_told] Who was the other one? -> halvar_stig
< There used to be two of us working this pad, you know.
* [day:halvar_told] What did you do with it? -> halvar_bed
< I kept a bed made for Stig, six years. I looked at it again this morning.
. Straight back, Halvar.

# halvar_back
> A crate of ship's cat food. Not even a heavy one. I turned to say something clever, and my back went on without me.
? med 3 | Have you tried, uh, stretching? | Heat might help. Warm stones? | Lie on the floor, knees up on a crate, ten minutes. Twice a day. -> halvar_bad halvar_warm halvar_fix
@ Fix his back
+ Sefu | Sefu, have a look at him? | On the floor, please. Knees on that crate. Ten minutes. And no clever remarks while you lift.
- What was the clever thing? -> halvar_clever

# halvar_bad
> Stretching! Why did nobody think of that? I'll tell the doctor. She'll be thrilled.
. Forget I spoke.

# halvar_warm
> Miri says that too. I tell her I live in a desert, I've got warm stones for the rest of my life.
! mem 3 You worried about his back
. Use a few of them.

# halvar_fix
> On the floor? In front of people? ... Oh. Oh, that's lovely. Leave me here. Tell Senna I'm working.
! set halvar_fixed 1; mem 14 You fixed his back; tie senna 4; chip Halvar can lift again
. Ten minutes, Halvar.

# halvar_clever
> That's the tragedy. I forgot it on the way down.
. A great loss.

# halvar_ten
> A ten? Nose to the wind, touch on the rear feet, and cut the engines before I spill my tea. There's a fellow at Corrie got nine and a half. I spilled a drop.
- I'll bring you a saucer. -> halvar_saucer
. I'll practise.

# halvar_saucer
> Ha! No, don't, don't. Ow. Worth it.
! mem 4 You made him laugh, and it hurt
. Sorry.

# halvar_stig
> Stig and me. He did the lamps, I did the ropes. He went off for a season. That's six years. I keep his bed made. It's only polite.
? heart 4 | Six years is a long season. | You miss him. | It's a good thing, a made bed. It says somebody's expected. -> halvar_long halvar_miss halvar_bedgood
@ Get him to talk about Stig
. He knows where it is.

# halvar_long
> It is. Thank you for doing the sum.
! mem -4 You counted the years for him
. I didn't mean it that way.

# halvar_miss
> He whistled. All day. It drove me mad. You'd be amazed how loud it is without it.
! mem 5 You asked about Stig
. I believe it.

# halvar_bedgood
> That's it. That's just it. Everybody else tells me to rent it out.
! mem 12 You understood about the bed
. Keep it made.

# halvar_letter
> Stig's? That's his writing. He never could close an S. Did you read it?
- No. He looked happy, I'm told. That comes first. -> halvar_read
? wits 3 | Uh. No. A bit. | I know roughly what's in it. | I know enough to stay while you read it. -> halvar_nosy halvar_read halvar_stay
@ Stay while he reads it

# halvar_nosy
> A bit! It's a bit of a letter, is it? Give it here.
! set nadia_letter given; set halvar_told you; mem -3 You read his letter; tie nadia 6
. Sorry.

# halvar_read
> He's not coming, then. Married! Him! ... Well. At least I can stop washing the sheets.
! set nadia_letter given; set halvar_told you; mem 12 You brought him Stig's letter; tie nadia 10
. I'm sorry, Halvar.

# halvar_stay
> ... Read me the end again. "You'd like the boat. It has a second bunk." The daft fool. He's made up a bed for me.
! set nadia_letter given; set halvar_told you; mem 22 You stayed while he read it; tie nadia 12
. Sounds polite of him.

# halvar_bed
> [nadia_stay] Nadia's in it. Don't tell her it's made for someone. She thinks I'm just tidy.
> Still made. For guests, now. It's a good bed. It was never about the bed.
! mem 4 You asked about the bed
. Sleep well, Halvar.

# halvar_news
> [!clue:clearing] The forest camp takes our crates. Fly up the creek till it's cold, there's a clearing. The last pilot got a six there. Trees. !! clue clearing
~ A ship went over last night with no lamps. No lamps! I couldn't even score it.
~ They're raising the pad fee again. For what, I ask. I'm the best thing on it.
. I'll watch my landings.

# senna
= You're not on my list today. | You're back on the list. In pencil.
> [!met] Name, ship, tonnage. Sorry. Habit. Hello. Then the tonnage.
> [senna_crate=told & !senna_ack] Twelve crates a year, for children, and nobody tells me. I'd have signed for it. I'd have signed!
! [senna_crate=told] set senna_ack 1
> [halvar_fixed & !senna_hal] Halvar lifted a crate this morning. By himself. I wrote down the time. !! set senna_hal 1
~ Don't talk, I'm counting. ... There. Lost it. Talk.
~ If it's about the netting, it's third on the list. If it isn't, go ahead.
~ You've got two minutes. That's one more than Halvar got.
^ One more item. Go.
* Forty-one in and forty out? -> senna_count
< Forty-one crates in, forty out. Every month.
- [senna_look & ama_told & !senna_crate] I know where your missing crates go. -> senna_knows
* You've always got that list. What's on it? -> senna_list
* [senna_crate] How's the crate count now? -> senna_after
. I'll let you count.

# senna_list
> One, crates. Two, crates. Three, netting. Four, sleep. I never get to four.
? wits 3 | Try, um, five? | Move sleep to three. | Put sleep first and call it equipment maintenance. -> senna_five senna_three senna_maint
@ Get sleep onto her list
. Good luck with three.

# senna_five
> There is no five. Five is how lists get out of hand.
. Of course.

# senna_three
> And let the netting win? No. But I like that you looked at the order.
! mem 3 You read her list
. Any time.

# senna_maint
> Equipment maintenance. ... The equipment is overdue. That's in the rules. That's my own rule! I'm going to bed at nine.
! mem 12 You got sleep onto the list; chip Senna sleeps tonight
. Sign for it.

# senna_count
> One crate a month goes missing. A year now. Always rations, never tools. People say Oren. He drifts, he's hungry, he was here. I don't like it when it fits that easily.
! set senna_look 1
- I'll keep my eyes open. -> senna_eyes
- It's probably Oren. -> senna_oren
? trade 3 | Maybe it fell in a hole? | Have you checked who signs them out? | Rations, one a month, on a steady day. That isn't a thief, that's a delivery. -> senna_hole senna_sign senna_deliv
@ Work out where the rations go
+ Odile | Odile, what does that look like to you? | A steady hand. Thieves take what's near the door. Somebody picks that crate, and carries it to someone.

# senna_eyes
> Good. Start with who isn't hungry and should be.
. I'll look around.

# senna_oren
> Then I'll have to say it to him. Out loud. I was hoping you'd argue.
! set oren_blame 1; tie oren -12; mem -3 You blamed Oren; chip- Oren will hear about that
. It fits.

# senna_hole
> A hole. For twelve crates. I'll add it to the list. Under "no".
. Just a thought.

# senna_sign
> Ama signs. Ama signs everything. Ama's never been wrong by a spoon.
. Maybe ask Ama, then.

# senna_deliv
> A delivery. To who? The book's Ama's. ... If you find out, tell me first. Not the office. Me.
! mem 8 You read the pattern
. You first.

# senna_knows
> Say it, then. I have a pencil.
- Ama feeds the hab's children with it. -> senna_true
- It went to the Scour. You won't see it again. -> senna_lie
- It's nothing bad. Can you let it go? -> senna_trust

# senna_true
> Ama. Ama! ... The Guild would call that theft. I call it a line I forgot to put in the book. There. It's in the book.
! set senna_crate told; set ama_safe 1; tie ama 14; tie tamsin 8; tie oren 8; mem 14 You told her the truth about the crate; town 2; chip Oren's name is clear
. That's a good line.

# senna_lie
> The Scour. Then I need a lock, and Oren owes me nothing. Fine. I hate locks.
! set senna_crate lied; tie ama 6; tie oren 6; mem 2 You named the Scour; chip Nobody blames Oren now
. Better safe.

# senna_trust
> Let it go. You're asking me to let go of a number. ... For you. Once. I'll write "mice".
! set senna_crate mice; tie ama 10; tie oren 8; mem 6 She trusted you with a number
. Big mice.

# senna_after
> [senna_crate=told] Forty-one in, forty-one out. One of them says "children" next to it. Best line on the page.
> [senna_crate=mice] Forty-one in, forty out, one for the mice. I sleep fine. I tell myself.
> Forty-one in, forty-one out, and a lock I have to open eighty times a day.
. A good count.

# senna_news
> [!clue:clearing] The forest run lands in a clearing, up the creek, past where the trees start. Forty-metre circle. I measured it from the photograph. !! clue clearing
~ The Corrie convoy is late. Two days. The Guild says one. The Guild rounds down.
~ Somebody painted a face on crate nineteen. It's a good face. I haven't reported it.
. Noted.

# juno
= Hand me nothing and say less. | Hm. Hold this. There. We're even.
> [!met] Mind the power unit, she's in a mood. So am I. Juno.
> [doran_peace & !juno_peace] Doran and Kofi are sharing a bench. I had to sit down. I was already sitting down. !! set juno_peace 1
> [juno=cold] What do you want.
~ Listen to that. That tick. That's a bearing asking nicely. It asks once.
~ If it's leaking, burning or singing, tell me. If it's just ugly, leave it.
~ I had breakfast. It had a washer in it. Mine, I think.
^ Go on. My hands are busy, not my ears.
* What are you fixing? -> juno_fix
* [t_juno_fix] Who taught you all this? -> juno_taught
* [juno_2 & juno=cleared] Tell me about Oriel. -> juno_oriel
* [juno_2 & juno=kind] Tell me about Oriel. -> juno_oriel
* [juno_2 & juno=truth] Tell me about Oriel. -> juno_oriel
. I'll leave you to it.

# juno_fix
> Everything. In this order: what kills us, what cools us, what Marlo complains about. This one's the first kind, and it ticks. Hear that tick?
? mech 3 | Did you hit it? | Is it the pump side? | The tick's on the up-stroke. That's the guide, not the bearing. -> juno_hit juno_pump juno_guide
@ Find what's ticking in the pump
+ Rook | Rook, you hear that tick? | Up-stroke. It isn't your bearing, it's the guide. She's leaning.
- What does Marlo complain about? -> juno_marlo

# juno_hit
> Twice. You'd be surprised. No, you wouldn't. You would've hit it first.
. Probably.

# juno_pump
> Near it. You've got one good ear, then. That's one more than most pilots.
! mem 3 You listened to her machine
. I'll take it.

# juno_guide
> The guide? ... Ha. The guide. She's leaning! Eleven days I've been blaming that bearing. Here, take a fuse. I owe the bearing an apology.
! mem 12 You heard what was wrong; item fuse 1
. Give it my best.

# juno_marlo
> His freezer. It has worked perfectly since spring. He just likes to be visited.
. Don't we all.

# juno_taught
> My mother. She could tell a pump's age by putting her hand on it. She did it with people too. It was unbearable.
- What would she say about my hand? -> juno_hand
. She sounds formidable.

# juno_hand
> Give it here. ... Hm. More miles than years. Somebody's looked after you. Don't tell me who, I'll get sentimental.
! mem 5 She read your hand
. My secret.

# juno_oriel
> She flew too heavy and laughed too loud. She owed me nine credits. I keep the note. I was going to say something at the grave, and there isn't one.
? heart 3 | You could still get the nine credits. | We could put up a stone. | There's a wreck with a good view of the mesa. I'd fly you out. -> juno_nine juno_stone juno_fly
@ Help her say goodbye to Oriel
. I'm sorry I never met her.

# juno_nine
> ... Ha. She'd have liked that one. She'd have liked it more than I do.
. Too soon.

# juno_stone
> A stone. By the road, where the haulers pass. I'd have to work out what to write. "Too heavy." No. "Worth it."
! mem 10 You thought of a stone for Oriel
. Worth it is good.

# juno_fly
> Not yet. But keep the seat. I'll knock on your hull one day, with a bottle and a speech, and you won't ask questions.
! mem 16 You offered to fly her to Oriel; item cell 1
. I'll keep the seat.

# juno_news
> [!clue:wreck] There's a wreck past the mesa. Oriel's. It shed parts for a mile. If you go, bring me anything that's stamped with a J. !! clue wreck
~ The tower pump sounds wrong. Nobody asked me. When it stops, they'll ask me.
~ Kofi put a new clutch in and called it a birthday. For the rover. There was a candle.
. I'll listen out.

# rhea
= Move along. | Moving on is also in the orders. Go ahead. Speak.
> [!met] Halt. That's the first line. You halted. Good. We'll get on.
> [rhea=none & !home] The road's that way, Captain.
> [home & !rhea_k2] Kesh is eating my rations and telling me about rocks. I've never been so happy to be bored. !! set rhea_k2 1
> [runa_light=told & !rhea_light] Runa told me about the light on the mesa. She said you made her. Good. !! set rhea_light 1
~ Road's clear. I've said that nine times today, and it was true every time.
~ You're on the second line. "Observe strangers." I'm observing.
~ Quiet. I like quiet. I don't trust it, but I like it.
^ Make it short. I'm on post.
* What are your four lines? -> rhea_lines
< My orders are four lines long. I know them by heart.
* [t_rhea_lines] Have you ever fired that rifle? -> rhea_gun
- [saba_leak & !dax_done] The Scour know the convoy's day. -> rhea_leak
* [day:t_rhea_ten] Did you try it? Ten steps off the post. -> rhea_step
. As you were.

# rhea_lines
> Halt strangers. Observe strangers. Hold the post. Report. That's all of it. I've held this post for five hundred and six days.
? nerve 3 | You could, er, sit down? | Who holds you to it? | Who's the post for, if you never see the town behind it? -> rhea_sit rhea_who rhea_for
@ Get her to look past the rules
. That's a long line three.

# rhea_sit
> Sitting isn't in the lines.
. Of course not.

# rhea_who
> Corrie does. On paper. The paper came once.
! mem 2 You asked who gives the orders
. Once.

# rhea_for
> ... I know every boot that goes out. I don't know what they eat. I don't know who sings in there at night.
! mem 10 You asked who the post is for
. That's Bex.

# rhea_gun
> No. I clean it every day. I've drawn it once. It was a goat. We both stood very still.
? heart 4 | A goat! | That must have been a long minute. | You're glad it was only a goat. So am I. -> rhea_goat rhea_min rhea_glad
@ Understand about her gun
. The goat got lucky.

# rhea_goat
> It was dark. It had a beard. Leave it.
. It's left.

# rhea_min
> The longest. I could hear my own hands.
! mem 5 She told you about the goat
. I know that sound.

# rhea_glad
> Every night. If somebody ever makes me, I'd like to have been the person who waited. Does that make sense?
! mem 12 You understood about the gun; set rhea_gun_k 1
- It makes you the right one to hold it. Take ten steps off the post tonight. Have a drink with them. -> rhea_ten
. It does.

# rhea_ten
> Ten steps. Line three says hold it. It doesn't say with both feet.
! mem 4 You told her to take ten steps
. That's the spirit.

# rhea_step
> Eleven steps. I counted. Marlo gave me water, and Bex sang something rude about the Watch. I observed it closely.
! mem 6 She stepped off the post; tie bex 4
. For the report.

# rhea_leak
> The convoy's day is known to six people. If you know who talks, say the name. I'll do it properly. No goats.
- [dax_told] It's Dax. He owes them, at cards. -> rhea_dax
- I don't have a name yet. -> rhea_noname
- [dax_told] I'd rather handle it myself. -> rhea_self

# rhea_dax
> Dax. He once walked my shift with me because it rained. ... I'll talk to him before I write anything down.
! set dax_done watch; tie dax -20; tie saba 10; mem 10 You gave her the name; scour wary; chip The convoy changes its day
. That's all I ask.

# rhea_noname
> Then bring me one. Look for who's losing and still smiling.
. I know a card table.

# rhea_self
> You have until the convoy. Then it's mine.
. Fair.

# rhea_news
> [!clue:scour] Scour camp, east of the wreck. They shoot at lamps. If you go, go dark. I didn't suggest it. !! clue scour
> [!clue:pool] Grazers go to the seep pool at dusk. West, where the creek ends. If they aren't there, something else is. !! clue pool
~ Somebody's lamp was on the north road at two. It went out when I looked at it. That's not how lamps work.
~ The office wants my report in blue ink. I have black ink. There will be no report.
. Good watch.

# wenna
= The lamps say no. | The lamps say you're all right. I just work here.
> [!met] Did you touch down left foot first? Tell me you did. It's a left-foot sort of day.
> [pump & !wenna_pump] The tower's singing again. You did that. I've put your name under lamp one. For luck. !! set wenna_pump 1
> [wenna_flew & !wenna_ack] I dreamed the whole checklist. In order! I woke up with my hand on the lamp switch. !! set wenna_ack 1
> [storm] No whistling. Not in this. I mean it.
~ Lamp six blinked at me. Twice is a visitor. Three times is a bill.
~ I touch wood for every ship. Out here that means I touch the crate.
~ Careful, you're standing on the lucky plate. No, stay. You look like you need it.
^ Tell me. I'll knock on something first.
* Two hundred and twelve ships? -> wenna_ships
< Two hundred and twelve ships have used this pad. I've got them all in a book.
* [t_wenna_ships] Do you ever want to fly a ship yourself? -> wenna_fly
* [wenna_flew] Have you told her about the flying? -> wenna_aunt
< I keep thinking about my aunt. She always said I was the ground.
* All this luck of yours. Does it work? -> wenna_luck
. Left foot first.

# wenna_ships
> I wrote down every one. Name, day, which way they went. Two hundred and nine of them I waved to twice.
- And the other three? -> wenna_three
. That's a good book.

# wenna_three
> They only landed here once. One was a Brask with a broken nose. One was painted yellow. One was Oriel. I keep lamp six for them. It's not broken, you know. I let it blink.
! mem 6 You asked about the three ships
. Then don't fix it.

# wenna_fly
> Me? I'm the ground. Somebody has to be the ground. ... I know the checklist, though. All of it. I say it when you go.
? nerve 3 | Flying's, um, very hard. | You could learn. | Then say it from the left seat. Now. I'll stand behind you. -> wenna_hard wenna_learn wenna_seat
@ Dare her to try the seat
? heart 3 | You'd be scared. | What stops you? | Who told you that you were the ground? -> wenna_hard wenna_learn wenna_who
@ Find out who talked her out of it
. The ground's a good thing to be.

# wenna_hard
> Yes. That's what my aunt says. She's never been wrong, and she's never been anywhere.
! mem -3 You sounded like her aunt
. Hm.

# wenna_learn
> People say that. "You could learn." It's what people say when they're going.
. I'll be back.

# wenna_who
> My aunt. I was nine. I'd built wings out of a tarp. ... I was going to jump off the depot. She may have had a point, that day.
! mem 8 You asked who told her that; set wenna_flew talk
- You're not nine. And I've got better wings. -> wenna_seat
. About the tarp, yes.

# wenna_seat
> Now? In your... Left foot first. Battery. Pumps. Pods to zero. Oh, it's warm. The seat's warm. Is it always this warm?
! set wenna_flew seat; mem 20 You sat her in the pilot's seat; chip Wenna knows your checklist
. That one's yours now.

# wenna_aunt
> [wenna_flew=seat] I told her I sat in the seat. She said nothing for a whole minute. Then she asked what it smelled like. She wanted to go too, Captain. All her life!
> I haven't told her. I built a small wing. For the shelf. Only for the shelf.
! mem 4 You asked about her aunt
. Tell her hello.

# wenna_luck
> Two hundred and twelve ships, and nobody's died on my pad. Either it works, or I'm good at lamps.
? wits 3 | It's just chance. | Maybe a bit of both. | Luck's what people call it when somebody checks the lamps every night. -> wenna_chance wenna_both wenna_check
@ See who keeps the pad safe
. I won't argue with it.

# wenna_chance
> Shh! It can hear you.
. Sorry, luck.

# wenna_both
> That's what I tell the crate.
. Wise crate.

# wenna_check
> ... Nobody ever put it like that. I'm still going to knock on the crate.
! mem 9 You saw who keeps the pad safe
. You should.

# wenna_news
> [!clue:clearing] Pilots say there's a clearing up the creek, in the cold trees. They all touch the same tree before they go. I like that tree. !! clue clearing
~ A bird sat on lamp two all morning. That's a letter coming. Or a bird.
~ Somebody whistled by the hangar yesterday, and we lost a seal. I'm not saying who. Emil. It was Emil.
. I'll knock on something.

# petr
= Dry ground, Captain. Nothing grows here for you. | Well. Rain comes, if you wait.
> [!met] Morning. Is it morning? The light says so. I'm slow. You'll get used to it.
> [petr_gus=peace & !petr_ack] Gus came over. He brought a cup. His own cup. We drank out of the pipe we fought about. !! set petr_ack 1
> [rain] Stand still a minute. Hear that? That's the ground saying thank you.
~ Good soil takes ten years. Bad soil takes an afternoon.
~ I was going somewhere. It'll come back to me. Walk with me till it does.
~ The creek's lower than last week. Two fingers. I put my fingers in it every day.
^ There's no hurry. Ask.
* What did you grow? -> petr_farm
< I used to have a farm, down by the creek.
* [!petr_gus] What's between you and Gus? -> petr_gus1
< Gus has been shouting at my wall again.
- [gus_said & !petr_gus] Gus says that water pipe was his father's. -> petr_pipe
* [petr_seed] How are Jory's beans doing? -> petr_grow
. Go slowly, Petr.

# petr_farm
> Beans. Forty rows, by the wet side of the creek. One spring the creek got up and walked. Two hundred metres. It didn't even look back. We couldn't carry the soil.
? survey 3 | Creeks can't walk. | Couldn't you follow it? | It moved because the bank upstream gave way. It'll swing back, in time. -> petr_no petr_follow petr_back
@ Give Petr hope for the creek
+ Kaia | Kaia, why would a creek move? | The bank slumped upstream. You can see the old bend from the air. It'll come back round. They always do.
- I'm sorry about the beans. -> petr_beans

# petr_no
> This one did. I was standing in it.
. I believe you.

# petr_follow
> We talked about it. By the time we'd finished talking, there was a town.
. Slow and steady.

# petr_back
> Come back? ... My wife always said so. She put a stake in the ground, the last day. "Here's where we stop," she said, "until it's done sulking."
! mem 12 You said the creek will come back
- Then you'll want seed. Jory keeps seed. Ask him. -> petr_seedy
. Then keep the stake.

# petr_seedy
> Jory? Jory wouldn't lend his own mother a pip. ... You could ask. He might like your boots.
! set petr_wants 1
. I'll ask.

# petr_beans
> They were good beans. Nobody's said sorry for them before. People say sorry for the house.
! mem 7 You were sorry about the beans
. Houses are just boxes.

# petr_gus1
> Water. He says my pipe drinks from his. It does, a little. I've been meaning to tell him, for four years.
! set petr_said 1
? wits 3 | Just turn yours off. | Tell him now, then. | Four years of thinking about it. Is that slow, or is that scared? -> petr_off petr_now petr_slow
@ Get Petr to face the quarrel
. That's a long meaning-to.

# petr_off
> And wash in what?
. Right.

# petr_now
> Now is very soon.
. It's been four years.

# petr_slow
> ... Hm. From the outside they look the same, don't they? You've a sharp spade, Captain. Go and see him. Tell him I said a little.
! set petr_owns 1; mem 6 You told slow from scared
. A little. I'll tell him.

# petr_pipe
> His father's? He never said. He only shouted. I thought it was a pipe.
- Give him the first hour of water. Every morning. -> petr_hour
- He'll get over it. -> petr_over

# petr_hour
> The first hour. It's the coldest. It's the best. ... Yes. That's right. That's what it's worth.
! set petr_gus peace; mem 14 You ended the water quarrel; tie gus 20; town 1; chip Petr and Gus share the water
. I'll leave you to tell him.

# petr_over
> He won't. I've seen him not get over a hat.
. Hm.

# petr_grow
> I don't dig them up to look. I want to. Every day I want to. There's a green hair, Captain. One.
! mem 6 You asked about the seeds; tie jory 6
. Don't touch it.

# petr_news
> [!clue:pool] Go west along the creek, right to where it gives up. There's a pool, and at dusk the grazers come. Sit down first. They count anything standing. !! clue pool
> [!clue:cave] There's a slot in the red ledge. My goat used to stand at it all summer. It breathes, that rock. Cold. !! clue cave
~ Suri's growing tomatoes behind the office. I went to look at one. Just to look. It took an hour.
~ The ground's humming, by the tower. In my feet. It's been a week.
. Slow news is good news.

# ama
= The depot's shut. To you. | It's open. Wipe your feet.
> [!met] Feet. Wipe them. I'm Ama, that's my floor, and whatever you're after is on the third shelf.
> [senna_crate=told & !ama_ack] You told Senna. I didn't sleep. And she came in, and she didn't say a word, and she put a second crate on the trolley. !! set ama_ack 1
> [senna_crate=mice & !ama_ack] Senna wrote "mice" in my book. In front of me. Slowly. She knows. You did that, didn't you? !! set ama_ack 1
> [door=broke & !ama_door] There's a sheet hung where my door was. It flaps. Toby likes it. I don't. !! set ama_door 1
> [door=saved & !ama_door] The door goes up like a feather. I open it when nobody needs anything. !! set ama_door 1
~ Have you eaten? That isn't a question. You haven't.
~ Third shelf's straight. Who straightened my third shelf? I had it how I wanted it.
~ Lift with your knees, talk with your mouth shut, and we'll be done by noon.
^ What is it now, dear?
- [senna_look & !ama_told] Senna is one crate short, every month. -> ama_crate
* How long have you run the depot? -> ama_long
* [ama_told] How are the children in the hab? -> ama_kids
* [door] How's Toby doing? -> ama_toby
. Thank you, Ama.

# ama_long
> Nineteen years. Four managers. I was here before the shelves. I was here when it was one tent and an argument.
- Who won the argument? -> ama_won
. It shows. In a good way.

# ama_won
> Who's still here?
! mem 4 You asked who won
. Understood.

# ama_crate
> Is she. Well. Numbers slip.
? heart 4 | So you're the thief. | Your numbers never slip, Ama. | Who's hungry, Ama? -> ama_thief ama_slip ama_hungry
@ Get her to tell you about the crate
- They're saying it's Oren. -> ama_oren
. I expect they do.

# ama_thief
> Out. Out of my depot. Nineteen years, and you come in here with your dusty feet.
! mem -14 You called her a thief
. (Go.)

# ama_slip
> No. They don't. ... Come back when there's nobody on the ladder.
! mem 2 You caught her book
- There's nobody on it now. -> ama_hungry
. I'll come back.

# ama_oren
> Oren? He wouldn't take a biscuit without leaving a note! Oh, that's not right. That's not what I wanted at all.
- Then who is it for? -> ama_hungry

# ama_hungry
> There are seven children in that hab. The Guild's ration sheet has a box for "adults" and a box for "tools". I asked for a third box. For six years. So, one crate a month falls off the trolley.
! set ama_told 1; mem 8 She told you about the crate
- Senna should know. She'd understand. -> ama_senna
- I didn't hear any of that. -> ama_quiet
? trade 3 | You could, um, sell something? | Ask the Guild again. | Enter it as "packing material". Nobody audits packing material. -> ama_sell ama_again ama_pack
@ Find a way to feed them on paper
+ Odile | Odile, how would you book that crate? | As breakage. One in forty breaks. The Guild's own table says so. Nobody has ever checked it.

# ama_senna
> She'd have to write it down. That woman can't leave a thing unwritten. ... You tell her. I can't look at her face and do it.
. I'll talk to her.

# ama_quiet
> Good. Then take a meal, and you didn't eat that either.
! mem 10 You kept her secret; item meal 1
. Eat what?

# ama_sell
> Sell what, the floor?
. No. Sorry.

# ama_again
> I've asked six times. The last letter came back with the stamp on upside down.
. Then keep the trolley.

# ama_pack
> Packing... "Breakage and packing." ... Nineteen years, and I never thought of cheating properly. Sit down. You're eating something.
! set senna_crate book; set ama_safe 1; mem 20 You hid the crate in plain sight; tie tamsin 8; item meal 2; chip The children's crate is safe
. I'll have what they're having.

# ama_kids
> Loud. Sticky. One of them asked me if you're a pirate. I said it depends on the day.
! mem 3 You asked after the children
. It does.

# ama_toby
> Moaning. It's wonderful. He moans about the leg, he moans about the stick. I bring him soup, and he moans about the soup.
! mem 3 You asked after Toby
. A good sign.

# ama_news
> [!clue:pool] We send barrels to the seep pool in dry months. Out west, end of the creek. Mind the big animals. They queue better than people. !! clue pool
~ Somebody bought eight lamp cells and paid in old coin. Really old. I kept one. Look at it. Whose face is that?
~ Yara buys water for two. There's only one of her. I don't ask. I give her the good bottles.
. I'll keep it to myself.

# lio
= The rock's got nothing to say to you. | Hm. The rock says forgive him. The rock's soft.
> [!met] Shh. ... No. It stopped. It was just getting to the good part. Who are you, then?
> [home & !lio_home] They got Kesh out. I told that red rock to give her back. I was quite firm. !! set lio_home 1
> [lio_mark=ivo & !lio_ack] Ivo wrote it in the big book. "Found by Lio." They spelled it right and everything. !! set lio_ack 1
~ This one's from the bottom of a sea. Look at it. It doesn't know it's a desert now.
~ Have we met? We have. You had different dust on.
~ I put a stone in my pocket every day. By evening I walk in a circle.
^ I was listening. Not to you. Go on, though.
* What does the rock say? -> lio_says
< I listen to rock. It's slow, but it doesn't lie.
* [t_lio_says] What sort of mark? -> lio_mark1
< There's a mark on that wall in Lowhollow, too. I don't tell everybody that.
- [has:sample & t_lio_says] I brought you a rock. -> lio_rock
* [teo_fake] Teodor sells old relics. Are they real? -> lio_teo
. Tell the rock hello.

# lio_says
> Mostly it says "wait". That's most of what rock knows. But there's a wall in Lowhollow that's been cut. Straight. Rock doesn't do straight.
? survey 3 | Maybe it's just a crack? | Could be the old survey. | Cut from which side? If the chips lie inside, somebody was digging out. -> lio_crack lio_survey lio_out
@ Work out who cut the wall
+ Kaia | Kaia, what do you make of a straight cut? | Ask which side the chips are on. If they're on the inside, nobody was digging in. They were digging out.
. I'll look for it.

# lio_crack
> A crack! With corners! Ha. You're young. It wears off.
. I hope so.

# lio_survey
> 2209? They had drills. Drills leave a curl. This has no curl.
! mem 3 You took the wall seriously
. Then who?

# lio_out
> ... On the inside. The chips are on the inside. Forty years I've known that wall, and I never asked which way it was going. Sit down. No, you stay up. I'll sit down.
! mem 16 You asked which way the wall was cut; clue cave; chip Somebody dug their way out of Lowhollow
. Who digs out of a cave?

# lio_mark1
> A hand. Pressed in, when the clay was wet. Small. Six fingers, or five and a story. I told the office. They gave me a form.
- Tell Ivo. Ivo reads the forms. -> lio_ivo
- Keep it secret. People would break it off and sell it. -> lio_secret
? heart 3 | You're sure it wasn't you? | That must be something to see. | You put your own hand on it, didn't you? -> lio_you lio_see lio_hand
@ Get him to talk about the hand

# lio_you
> I counted mine first. Obviously.
. Obviously.

# lio_see
> It is. It's like a door that's very polite.
! mem 4 You believed him about the hand
. I'd like to see it.

# lio_hand
> ... It fitted. Not the size. The way of it. Somebody was tired, and leaned on the wall. That's all. You can be a thousand years old, and still have been tired.
! mem 14 You understood about the hand
. We should all be so lucky.

# lio_ivo
> Ivo. The one with the eyes? All right. If you say so. I'll take him the good drawing, not the other one.
! set lio_mark ivo; tie ivo 8; mem 5 You sent him to Ivo; chip The hand goes into the town's book
. The good one.

# lio_secret
> Yes. Yes! That's what the rock said. It said "wait".
! set lio_mark secret; mem 8 You kept the hand secret
. Then we wait.

# lio_rock
> Give it. ... Oh, that's a proud one. That's been somewhere. Here, I don't need the light, I've got the feel. Take these.
! take sample 1; item cell 2; mem 10 You brought him a rock
. It suits you.

# lio_teo
> Those! He makes them in a bucket. I taught him the clay. I thought it was for pots.
! set teo_known 1; mem 2 You asked him about the relics
. In a bucket.

# lio_news
> [!clue:cave] Lowhollow's in the red ledge, north of the road's end. Somebody's stacked stones for you to follow. Cold comes out of it at dawn. Say good morning. !! clue cave
> [!clue:wreck] A hauler fell on some very old rock, past the mesa. The rock's fine. !! clue wreck
~ It'll rain. Or it won't. The rock only said "wet". It might mean itself.
~ The creek's cutting into a red layer now. Last time it did that, there were no people here to see.
. I'll listen for it.

# doran
= Bench is busy. | ... Pass me that. No, that. Fine.
> [!met] That your rover? Hm. Hm. No, nothing. Hm.
> [doran_peace & !doran_ack] He put my tools back in the wrong order. On purpose. It's nice to have somebody to hate again. !! set doran_ack 1
~ It's not broken. It's resting. I'm the one that's broken.
~ Three things wrong with it. I'll tell you two.
~ Kofi would've replaced that. I fixed it. Write that down somewhere.
^ Hm?
* You don't like Kofi much. -> doran_kofi
< That noise over there is Kofi's garage. He says it's music.
* What's wrong with my rover? -> doran_rover
< I had a look at your rover. Hm.
- [kofi_said & !doran_peace] Kofi says you were the better mechanic. -> doran_better
* [doran_peace] What are you and Kofi building? -> doran_build
. Hm, yourself.

# doran_rover
> Left front. She's proud on that side. You brake late, and you brake left. She's learned it off you.
? mech 3 | Is that bad? | I can adjust that, right? | Half a turn on the track rod, then drive her straight for a week. -> doran_bad doran_adj doran_half
@ Set the rover's steering right
+ Rook | Rook, is Doran right? | Half a turn on the track rod. I've been saying. Nobody listens to me, but now there's two of us.
. I'll brake right.

# doran_bad
> No. It's manners. She'll throw a wheel one day, very politely.
. I'll look at it.

# doran_adj
> You can. The question is whether she'll let you.
. We'll have a talk.

# doran_half
> Half a turn. Hm. ... Hm! Take that clamp. The good one. I don't give those out.
! mem 12 You knew your own rover; item clamp 1
. I'll look after it.

# doran_kofi
> We had one bench. Him and me. He wanted a door, and a sign, and music. I wanted it to stay fixed. He took the door. I kept the bench.
! set doran_said 1
? heart 4 | So you're jealous. | Do you miss it? | You kept the bench. Who's on the other side of it? -> doran_jeal doran_miss doran_side
@ Get him to talk about Kofi
. A bench is a bench.

# doran_jeal
> Of a sign?
! mem -5 You called him jealous
. Forget it.

# doran_miss
> I miss the music. Don't tell him that. It was terrible music.
! mem 6 He told you he misses the music
. Not a word.

# doran_side
> ... Nobody. I still put his spanner out in the mornings. Then I put it back. That's not a story. That's just stupid.
! set doran_soft 1; mem 12 You asked who's on the other side of the bench
. It's a bit of a story.

# doran_better
> He said that? With his mouth? In front of people?
- He said it over the music. But he said it. -> doran_come
? nerve 3 | Well, maybe not exactly. | He meant it. | He said it, and he's too proud to say it to you. Sound familiar? -> doran_doubt doran_come doran_proud
@ Get the two of them talking

# doran_doubt
> Hm. Thought so.
. He did mean it.

# doran_come
> ... Tell him the bench has two sides. No. Tell him his spanner's in my way.
! set doran_peace 1; mem 14 You got two mechanics to talk; tie kofi 16; tie juno 6; town 1; chip Doran and Kofi share a bench again
. I'll tell him exactly that.

# doran_proud
> Hm. Hmmm. ... I'm going over there. If I'm not back in an hour, it went well.
! set doran_peace 1; mem 20 You saw through both of them; tie kofi 18; tie juno 6; town 1; chip Doran and Kofi share a bench again
. Take the spanner.

# doran_build
> A pump. For when the other pump stops. He wants to paint it. I said no. It's going to be blue.
! mem 4 You asked about the pump; item seal 1
. Blue's good.

# doran_news
> [!clue:wreck] Dead hauler, past the mesa. Good plate on it. Follow the junk. Take gloves. !! clue wreck
~ Tower pump's dying. I told them. In writing. I wrote "hm".
~ Brann in the shed said a whole sentence today. We all stopped work.
. Hm.

# teodor
= The Guild regrets that it has never heard of you. | The Guild has a short memory, when it's polite. Welcome back!
> [!met] Captain! What a jacket! What a jaw! You have the look of a person about to own something very old.
> [teo_fake=saved & !teo_ack] My friend! My silent, tactful, expensive friend. How is business? Don't answer. !! set teo_ack 1
> [teo_fake=told & !teo_ack] "Hand-made in Halden." You made me write that on the sign. I've sold more since. I'm furious. !! set teo_ack 1
~ Ah! The one customer in Halden with both money and taste. Which did you bring today?
~ Touch nothing, admire everything, and we shall part as brothers.
~ I was about to raise my prices. For you, I was about to pause.
^ But of course there's more! With me there is always more!
* What's that old thing on the counter? -> teo_relic
- [t_lio_teo & !teo_fake2] Lio says you make your relics in a bucket. -> teo_bucket
- [t_teo_damp & !t_lio_teo & !teo_fake2] That old cup of yours was still damp, Teodor. -> teo_again
* You speak for the Guild. What does it want here? -> teo_guild
* What's selling? -> teo_sell
. A pleasure, Teodor.

# teo_relic
> A cup! From the first wave! Held by a hand that saw the first sunrise on this world! Ninety credits. I weep to say so little.
? wits 3 | Wow. Really? | Where was it found? | It's still damp, Teodor. -> teo_wow teo_where teo_damp
@ Tell whether the cup is real
- [cr>90] I'll take it. -> teo_buy
. Too rich for me.

# teo_wow
> Really! I would swear it on this very cup.
! set teo_fake 1
. I'll think about it.

# teo_where
> In a... place. Of depth. The finder wishes to remain a mystery, as do I.
! set teo_fake 1
. How deep.

# teo_buy
> Sold! To a person of history! Don't wash it. It's very old. And, ah, somewhat soluble.
! set teo_fake 1; money -90; mem 6 You bought the cup; chip One very old cup, probably
. Soluble.

# teo_damp
> ... The ancients were a moist people. ... Captain. Captain. Lower your voice. I have a daughter in Corrie, and a landlord with no poetry in him.
! set teo_fake 1; set teo_known 1; mem 4 You felt the clay
- Then sell them as what they are. They're good cups. -> teo_told
- Your secret's safe. -> teo_saved
- [cr>1] What's silence worth? -> teo_black

# teo_bucket
> A bucket? What bucket? I know no bucket. ... Was it Lio? He's a genius, he's a child, he can't be left alone with the truth.
! set teo_fake2 1
- Sell them as what they are. They're good cups. -> teo_told
- Your secret's safe. -> teo_saved
- What's silence worth? -> teo_black

# teo_again
> I had hoped you'd slept on it, and forgotten. It's drying beautifully, thank you. What will you do?
- Sell them as what they are. They're good cups. -> teo_told
- Nothing. Your secret's safe. -> teo_saved
- What's silence worth? -> teo_black

# teo_told
> "Hand-made in Halden." It has no romance. It has no... hm. Hand-made. By a hand. In Halden! Captain, get out, I must write a sign!
! set teo_fake told; set teo_fake2 1; mem 14 You liked his cups; tie lio 6; tie saba 6
. Two Ls in Halden? One.

# teo_saved
> I knew it, the moment I saw that jaw. Here. A filter. A real one. The sticker's false, but the filter is real.
! set teo_fake saved; set teo_fake2 1; mem 8 You kept his secret; item filter 1; tie saba -4
. Good to know.

# teo_black
> Oh, now we're speaking Guild. Forty. And I shall think less of you, in a nice voice.
! set teo_fake saved; set teo_fake2 1; money 40; mem -12 You took money for silence
. Pleasure.

# teo_guild
> Order! Trade! Forms in three colours! Officially. Unofficially, a road, so that Corrie eats, and I get my percentage of the eating.
? trade 3 | So it's a bit like a club? | And Halden's share? | A road that only runs one way isn't trade, it's a drain. -> teo_club teo_share teo_drain
@ Make Teodor see the Guild's bad side
+ Odile | Odile, you've read their terms? | Every page. It says Halden pays for the road twice. Once to use it, and once to be allowed to.
. I'll use the air.

# teo_club
> With worse songs!
. I've heard Bex.

# teo_share
> Halden's share is that I am in it. ... You didn't laugh. Nobody laughs at that one.
. I wonder why.

# teo_drain
> ... I said that, once. At a dinner, in Corrie. That's how I came to be posted here. More wine for that captain, they'd say. And then: less.
! mem 12 You said what he once said
. It suits you out here.

# teo_sell
> Water, food, cells, filters! I also buy, with a heavy heart and a light purse. Hold your finger on me, and we'll deal.
. Then we'll deal.

# teodor_news
> [!clue:mesa] The flat mountain on the north rim! The first surveyors stood on it and said, "Good heavens, what a lot of nothing!" Superb view. !! clue mesa
> [!clue:scour] Scour, east of the dead hauler. Dreadful people. They pay promptly. You didn't hear that. !! clue scour
~ They say the convoy brings lemons. Lemons! I haven't been this moved since my wedding.
~ Saba undersold me on seals by one credit. One! It's not the money. It's the poetry of it.
. You should write.

# saba
= Sold out. | Back in stock. Don't make me count it twice.
> [!met] Prices are on the board. They're fair. If you want a story, he's next door.
> [saba_leak & dax_done & !saba_ack] The convoy came a day early. Nobody met it. That's never happened before. I put your name in my book, on the good side. !! set saba_ack 1
~ The filters are new. The seals are old. The price doesn't care.
~ He's shouting about jaws again. It's good for my sales.
~ I had eleven customers. Nine bought something. You're the twelfth. No pressure.
^ Yes?
* Why three credits? -> saba_three
< Three credits, whatever it is.
* [t_saba_three] You're not with the Guild, are you? -> saba_guild
- [day:t_saba_guild & !saba_leak] What's wrong with the convoy? -> saba_worry
< I've done a sum about the convoy. I don't like the answer.
- [t_saba_guild & tie>12 & !saba_leak] What about the convoy? -> saba_worry
< It's the convoy. I've been doing sums about it all night.
. Fair prices, Saba.

# saba_three
> Two is what it costs. One is for me. Everybody else out here adds a story, and the story costs nine.
? trade 3 | So, two fifty? | What about bulk? | You could charge four, and they'd still come. You know that. -> saba_two saba_bulk saba_four
@ See through her price
+ Odile | Odile, is three fair? | It's too fair. I've checked twice. I'd like to shake that hand.
. I like that.

# saba_two
> Three.
. Three.

# saba_bulk
> Bulk is also three. You just have to say it more times.
! mem 2 You asked about bulk
. Clear.

# saba_four
> I know. I did the sum. At four, two families stop buying filters. So it's three.
! mem 10 You saw the sum behind the price
. Then it's three.

# saba_guild
> I buy my own stock. I rent this counter from the Guild, the roof from the Guild, and the shade by the hour. In one year I'll have enough for my own counter. In the sun, but mine.
- [cr>120] Take a hundred. Make it eleven months. -> saba_loan
? wits 3 | Shade by the hour? | Eleven months, if you skip the shade. | Set it up on the pad side. That's Watch land. The Guild can't charge there. -> saba_hour saba_skip saba_pad
@ Get her out from under the Guild
. I'll shop here, then.

# saba_loan
> ... I don't take gifts. I take loans. Written down. There. You own a hundredth of a counter.
! money -100; set saba_loan 1; mem 18 You own a hundredth of her counter
. My finest hundredth.

# saba_hour
> Twenty minutes left. Then I hold my hat.
. Nice hat.

# saba_skip
> I tried it for a week. I sold a man his own boots. Heat does things.
. Keep the shade.

# saba_pad
> Watch land. ... Rhea wouldn't charge me. Rhea would observe me. That's three months gone from the sum. Here, take a seal. That's a business expense.
! mem 16 You found her a free spot; item seal 1; tie rhea 4
. You'll need a big hat.

# saba_worry
> The convoy gets robbed. Not every time. Only when it's carrying something good. So somebody tells the Scour the day. I've worked it out on paper: it's somebody who plays cards in there on Thursdays.
! set saba_leak 1; mem 6 She trusted you with her sums
- I'll look at who's losing. -> saba_go
- Isn't that for Rhea? -> saba_rhea

# saba_go
> Look at who's losing and doesn't mind.
. Thursdays. Got it.

# saba_rhea
> Rhea needs a name. All I've got is a Thursday.
. Then I'll find a name.

# saba_news
> [!clue:mesa] The old survey mark's on the mesa, north rim. You can see the convoy from there a day before it lands. I did the angles. !! clue mesa
~ Water's gone up two credits in Corrie. Here it hasn't. I noticed. Now you've noticed.
~ Ivo bought a pillow. A good one. Somebody should check on Ivo.
. I'll do the sum.

# bex
= I wrote you a verse. It's not a nice verse. | I'll change the last line. You're welcome.
> [!met] Don't tell me your name yet. Walk up again, slower. I'm trying to find what rhymes with you.
> [niko_song=yes & !bex_ack] Niko PLAYS. Niko's been playing under the clinic for a year, and nobody told me! We're terrible together. It's glorious. !! set bex_ack 1
> [storm] Listen to that wind. It's in G. It's always in G.
~ I need a word for the colour of the road at six. "Orange" has never helped anybody.
~ Two lines and a hum. That's today. Yesterday was only the hum.
~ Marlo pays me in soup and asks me to stop. It's a balance.
^ Quick, before I lose the tune.
- Have you got a song about me? -> bex_song
* What do you sing about? -> bex_what
* [niko_told & !niko_song] Somebody plays music in the clinic at night. -> bex_niko
* [t_bex_what] Do you ever sing outside Halden? -> bex_out
. Keep humming.

# bex_song
> [juno=cleared & home] "The captain read a dead machine, and Juno slept that night. And went into the hollow stone, and led the lost to light." It needs a drum.
> [home] "The Watch stood still, the Watch stood tall, and somebody went instead. They brought back Kesh, all dust and leg, and Rhea shook her head."
> [juno=sold] "What price a voice, the captain said, and put it on the scale." It's not finished. Nor are you, I hope.
> [juno=cold] "The captain talked to Juno once." That's all. It's quite a sad one.
> [door=broke] "They saved young Toby from the shelf, and what about the door? The door, my friends, was very brave. The door is now the floor."
> [door=saved] "Up went the door, and out came Toby, swearing like the sea." I can't sing the rest near children.
> [petr_gus=peace] "Two old men and half a pipe, four years, and not a word." It ends with a cup. You'd like the end.
> "A captain came. The captain went." It's a bit thin. Go and do something, will you? I'm begging you.
. I'd buy it.

# bex_what
> People. Marlo and his soup. Rhea and the goat. One true thing and one false thing each, and I never say which. It keeps everybody polite.
? wits 3 | Is that allowed? | So the goat's true? | Rhea and the goat. The beard's false, the gun is true. -> bex_allow bex_goat bex_know
@ Work out which song is true
. Remind me to be polite.

# bex_allow
> Nobody's stopped me. Marlo tried. He's in verse four.
. Poor Marlo.

# bex_goat
> I said I never say.
. Worth asking.

# bex_know
> ... You've talked to Rhea. She never talks to anyone! All right. I'll make the goat kinder. Don't tell her I went soft.
! mem 12 You worked out her song; tie rhea 5
. Your secret's safe.

# bex_out
> Once. Corrie, a real stage, real lamps. I opened my mouth, and out came nothing. So now I sing where the chairs don't match.
? heart 3 | You should try again. | Stages are strange places. | Then it isn't you that's wrong. It's the chairs. -> bex_try bex_stage bex_chairs
@ Give her heart for the stage
. The chairs here are lucky.

# bex_try
> That's what the poster said, too.
. Fair.

# bex_stage
> Aren't they? So clean. Who can sing in a place that clean?
! mem 4 You asked about the stage
. Not me.

# bex_chairs
> "It isn't me, it is the chairs..." Oh, that's good. That's mine now. You can have a tenth of it.
! mem 14 You gave her a line
. I'll take a tenth.

# bex_niko
> In the CLINIC? That sad little string sound at night? I thought that was the plumbing. Who is it?
- Niko. He'd die if you knew. -> bex_go
- I promised not to say. -> bex_promise

# bex_go
> Then he'll have to die, and then he'll have to play. I'm going over there with a chair.
! set niko_song yes; tie niko 8; mem 10 You found her a player; chip- You told Niko's secret
. Be gentle.

# bex_promise
> Oh, a promise. I respect that. I'm going to sit outside the clinic every night and sing the other half until somebody cracks.
! set niko_song yes; tie niko 16; mem 14 You kept a promise and still told her enough
. That should do it.

# bex_news
> [!clue:scour] There's a song the Scour sing, out east by the dead hauler. You can hear it when the wind's right. It's catchy. I hate that. !! clue scour
~ Oren did the washing-up last night, for nothing. Nobody mentions that when they mention Oren.
~ Runa saw a light on the mesa. She told me in her sleep. I mean she was asleep.
. That's half a verse.
"""
