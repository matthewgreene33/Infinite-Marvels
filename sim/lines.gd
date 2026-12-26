extends RefCounted
## What people can say. voices.gd picks from these and fills them in.
##   "flag flag|words"   the line is only possible when every flag is true of this moment
##   {fact}              filled in from the simulation. Without that fact the line is not possible
##   [, {foe}]           left out when the fact is missing
## So a line may only claim what a flag or a fact in it stands for. Anything else must be a threat, a question,
## a feeling or an order, never a new fact. voices.gd says what each flag and fact means.
## Flags for how somebody talks: hot, cold, scared, dry, warm.
##
## People mean what they say. No quips, no winking, nothing that sounds like a film being clever about itself.
## When there is nothing sincere to say, leave the pool without a line and they stay quiet.

const POOLS := {

	# ---- before a fight

	"debt.a": ["You owe me {owed}[, {foe}].", "{owed}[, {foe}]. Now.", "warned|I told you {when} what happens.", "warned|I asked nicely {when}. This is not that.", "cold|{owed}. You had your chance to do this the easy way.",
		"hot|Where is my money[, {foe}]?!", "hot warned|You think I was joking {when}?", "warm|I don't enjoy this[, {foe}]. But it's {owed}."],
	"debt.b": ["foe_broke|I don't have it! {cash}.", "nothing|I've got nothing. Nothing!", "lostjob|I lost my job[, {foe}]! What do you want from me?", "Not here. Please.", "scared|Please. I just need more time.", "scared|Don't. Don't, please.",
		"hot|Touch me and see what you get.", "hot|You want it? Come and take it.", "cold|You will get it when I have it.", "warm|We can talk about this[, {foe}]."],
	"debt.c": ["We're done talking.", "hot|Wrong answer.", "cold|That's a shame.", "Then I'll take it out of you."],

	"grudge.a": ["You know why I'm here[, {foe}].", "hot|You! Turn around!", "hot|I've been looking all over for you!", "cold|There you are.", "scared|I'm not letting this go. Not this time.",
		"killed|You killed {dead}.", "killed|{dead} is dead because of you!", "killed hot|Say {dead}'s name. SAY IT!", "killed cold|{dead} had a name. I want to hear you say it.", "killed warm|{dead} is gone. And you're just walking around.",
		"beaten|You beat me down {when}. My turn.", "beaten|Remember {when}? I do.", "beaten hot|You should have finished it {when}!", "beaten cold|I still feel it from {when}. Your turn.",
		"gothit|I had nothing to do with that fight, and you hit me!", "gothit|You didn't even look at who you hit {when}.",
		"cheated|{cut}? Out of {total}?", "cheated|I was there[, {foe}]. I know what was in that bag: {total}.", "cheated hot|You gave me {cut} and called it FAIR?", "cheated cold|{total}. You gave me {cut}. Do the math.",
		"fired|You fired me over gossip.", "fired innocent|You took my job for something I never did!", "fired hot|I lost my job because you listened to a RUMOR!",
		"robbed|You took everything I had. {took}.", "robbed cold|{took}. Every last bit of it. I counted.",
		"sold|You gave them my name.", "sold hot|You sold me out to the police!", "sold cold|One name[, {foe}]. You had to keep one name to yourself.",
		"controlled|You were in my head!", "controlled|That was my body. Mine! And you wore it.",
		"unpaid|You broke it and you won't pay for it.", "unpaid hot|You wreck the place and then you tell me NO?",
		"printed|You put my name in the paper.", "printed innocent|You printed a lie about me!",
		"heat hot|It's too hot for this and I'm too angry not to!"],
	"grudge.b": ["Walk away[, {foe}].", "You don't want to do this.", "scared|Stay back! I mean it!", "scared|Please, let's just talk!", "hot|Come on then!", "hot|You picked the wrong day.", "cold|Think carefully about your next step.", "warm|I don't want to hurt you[, {foe}].",
		"killed unjust|I never touched {dead}!", "killed unjust|You've got the wrong person. I swear it.", "killed just|Nothing I say brings {dead} back.", "killed just cold|{dead} is gone. Don't join the list.",
		"beaten|You want to lose twice?", "beaten cold|It ended one way {when}. It'll end that way again.", "beaten warm|It was over {when}. Leave it there.",
		"cheated|You got your share.", "cheated hot|You got {cut}. Be glad you got that!",
		"robbed|You owed it.", "sold|They'd have worked it out without me.", "sold scared|They kept asking! What was I supposed to do?", "mytool|{mytool} beats nothing. Back off."],
	"grudge.c": ["Too late for that.", "hot|SHUT UP!", "cold|No more talking.", "killed|This is for {dead}.", "scared|I have to do this.", "beaten|Not this time."],

	"robbery.a": ["Nobody be a hero! The money!", "Just open it! Open it!", "hot|MOVE! The money, NOW!", "cold|Empty it. Slowly.", "scared|Please, just give me the money!", "warm|Nobody has to get hurt. Just the money.", "mytool|You see this {mytool}? Then open it!"],
	"robbery.b": ["No.", "Get out. Get OUT!", "hot|Over my dead body!", "cold|You're not leaving with it.", "scared|I'm... I'm not giving you anything!", "warm|You don't have to do this.",
		"robbedbefore|Not again. NOT AGAIN!", "robbedbefore|I stood here for this {before}. Never again.", "robbedbefore cold|The last one stood right there, too. No.", "owner|This is MY place!", "owner|I own this place. You don't get to take it.", "guard|This is what they pay me for. Drop it!", "guard|Hands where I can see them!", "tool|Put the {tool} down."],
	"robbery.c": ["Bad idea.", "hot|You asked for it!", "cold|Brave. Stupid, but brave.", "scared|Why couldn't you just open it?!", "need|I need {need}! I'm not going home without it!", "desperate|I don't have a choice! Do you hear me?"],

	"stop.a": ["That's far enough.", "bag|Put it back.", "bag|Drop the bag.", "This ends here.", "cold|You picked the wrong night.", "hot|HEY! Going somewhere?", "warm|You don't have to do this. Put it down.", "scared|S-stop! Stop right there!",
		"place|{place} isn't yours to take from.", "place cold|You should have walked past {place}.", "tool|Drop the {tool}.", "stops|You're number {stops}. Ask the others how it went.", "seenbefore|You again."],
	"stop.b": ["Who the hell are you?", "Out of my way!", "newmask|What are you supposed to be?", "newmask scared|What... what do you want?", "hot|Get lost, freak!", "scared|Oh no. No, no, no.", "cold|You're making a mistake.", "warm|Please. Just let me go.",
		"mask|{mask}. So you're real.", "mask|It's {mask}!", "mask hot|I'm not scared of you, {mask}!", "mask scared|No... not {mask}...", "desperate need|I owe {need}! You don't know what they'll do to me!", "need|I need {need}. Are YOU going to pay it?", "beatenby|Not you again!", "mytool|I've got a {mytool}! Stay back!", "record|I'm not going back to a cell!", "knowsface|Take off the mask, {face}. I know it's you."],
	"stop.c": ["Last chance.", "cold|I'm the one who stays.", "hot|Then we do it the hard way!", "warm|I'm trying to help you.", "scared|I'm not moving.", "Not while I'm standing here.", "newmask|Someone who's had enough.", "wronged|I lost something too. I didn't do this."],

	"visit.a": ["We need to talk.", "place|{place}. That was you.", "place cold|{place}. Start talking.", "place hot|You robbed {place}! Where is it?!", "place warm|They need that money back at {place}.", "victim|{victim}. Tell me what you did.", "victim cold|{victim} is dead. Were you there?"],
	"visit.b": ["unjust place|I never set foot in {place} that night!", "unjust|It wasn't me! You've got the wrong door!", "unjust hot|You come to MY door and call me a thief?!", "unjust scared|I didn't do it! I swear, I didn't!", "just|Prove it.", "just hot|Get off my doorstep!", "just cold|You should leave. While you can.", "just scared|How did you... Who told you?", "mask|{mask}. At my door.", "knowsface|{face}? Is that you under there?", "newmask|Who ARE you?"],
	"visit.c": ["Last chance.", "hot|Liar!", "cold|I was hoping you'd be honest.", "warm|Please don't make me do this.", "scared|I... I don't believe you."],

	"arrest.b": ["Police! On the ground!", "Police! Don't move!", "Stop right there! It's over!", "tool|Police! Drop the {tool}!", "warm|It's over. Come quietly[, {foe}].", "cold|Hands. Now.", "hot|I said DOWN!", "place|I know about {place}. Hands up."],
	"arrest.a": ["You'll have to make me.", "I'm not going with you.", "hot|Come and get me!", "scared|No, no, stay away from me!", "cold|You should have brought more people.", "record|I'm not going back in there!", "need|I needed {need}! That's all it was!", "mytool|One step and I use this {mytool}!", "warm|I can't. I'm sorry."],
	"arrest.c": ["Have it your way.", "hot|Wrong choice!", "cold|Fine.", "warm|Don't do this to yourself.", "scared|Backup! I need backup!"],

	"any.a": ["You and me. Right now.", "hot|Come here!"], "any.b": ["Bring it on.", "scared|Leave me alone!"], "any.c": ["Enough talk."],

	# ---- during it. `me` did it, `foe` had it done to them, unless the name says otherwise

	"hit.me": ["Stay down!", "hot|How does THAT feel?!", "cold|You're slowing down.", "warm|Just stop! Please!", "scared|Oh god, sorry! No, not sorry!", "over_debt|That's a down payment!", "over_debt|Where's my {owed}?!", "killed|That's for {dead}!", "beaten olden|That's for {when}!", "cheated|That's for the {total}!", "fired|That's for my job!", "robbed|That's for my {took}!", "mask_me over_stop|You're done.", "law_me|Stay on the ground!", "over_robbery|I SAID the money!", "winning|Give up. You can't win this."],
	"hit.foe": ["hot|I'll KILL you for that!", "cold|...Again.", "scared|Stop! Please, stop!", "warm|You don't have to do this!", "arm|My arm!", "leg|My leg...!", "head|Ugh... everything's spinning.", "losing|I can't... I can't take much more."],
	"wall.me": ["hot|GET BACK HERE!", "cold|Walls won't save you.", "scared|I... I didn't know I could do that.", "warm|Stay down! Please stay down!"],
	"wall.foe": ["Through the... wall...", "What... what ARE you?", "hot|That's it. THAT'S IT!", "scared|I can't... make it stop..."],
	"dodge": ["Missed.", "Too slow!", "scared|Whoa! WHOA!", "warm|Stop swinging and talk to me!"],
	"catch.me": ["Got it.", "cold|No.", "hot|My turn!", "scared|I... I caught it?", "warm|Stop. I don't want this.", "over_stop|Are you finished?"], "catch.foe": ["Let go of my hand!", "How did you...?", "hot|Let GO!", "scared|Uh oh."],
	"clash.me": ["You're strong. I'll give you that.", "Not bad.", "hot|AAARGH!", "cold|Finally, somebody who can fight.", "scared|I can't hold it...!"],
	"up": ["I'm not done.", "hot|You're going to PAY for that!", "cold|Again.", "scared|Get up... get up...", "warm|I'm still here."],
	"disarm.me": ["Not with this, you don't.", "I'll take that {gone}.", "cold|Now it's just you.", "scared|Got it! I've got it!"], "disarm.foe": ["Hey! Give that back!", "scared|Oh no.", "hot|I don't need it!"],
	"draw.me": ["Don't make me use this!", "Back up. BACK UP!", "cold|Look at it. Now look at me.", "scared|I'll do it! I swear I'll do it!", "hot|You want to see if it's loaded?!"], "draw.foe": ["Easy. Easy...", "Put it down. Nobody has to die.", "hot|Do it, then!", "scared|Oh god. Oh god.", "cold|You won't.", "mask_me|I've been waiting for you to do that."],
	"shoot.miss": ["You SHOT at me!", "scared|Gun! GUN!", "cold|You missed. Last mistake.", "hot|You're dead!"], "shoot.hit": ["I'm... I'm hit...", "Oh... that's a lot of... oh.", "hot|You SHOT me!", "scared|I don't want to die..."],
	"hold.me": ["Got you!", "Stop. Moving.", "law_me|Stop resisting!", "cold|It's over. Breathe.", "hot|Where are you going, huh?!", "warm|I've got you. Just stop."], "hold.foe": ["Get OFF me!", "Let go!", "scared|I can't breathe!", "hot|I'll break your arm!"],
	"free": ["Not today!", "Nice try.", "hot|Get your hands OFF me!", "scared|Let go let go let GO!"],
	"cornered": ["Stay away from me!", "hot|Fine. FINE! Come on!", "scared|There's no way out...", "cold|You shouldn't corner people."],
	"shout": ["HELP! Somebody!", "Somebody call the police!", "scared|HELP ME! PLEASE!", "named|HELP! {foe}'s gone crazy!"],
	"surrender": ["Okay! Okay! You win!", "Enough... I give up.", "scared|Please, no more! Please!", "hot|Fine! FINE! I'm done!", "cold|...You've made your point.", "over_debt|I'll get your money! I'll get it!", "over_arrest|Okay! Cuff me! Just stop!", "mask|You win, {mask}. You win."],
	"flee.me": ["I'm out of here!", "scared|No no no no no!", "cold|Another time.", "hot|This isn't over!"], "flee.foe": ["Get back here!", "over_stop|You can't outrun me!", "law_me|Suspect is running!", "cold|Run, then.", "over_debt|I know where you live[, {foe}]!", "warm|Just stop running!", "mask_me|There's nowhere to go!"],
	"lift.me": ["Going up.", "cold|Look down.", "hot|Let's see you fight up HERE!", "warm|Hold still, or we both fall."], "lift.foe": ["Put me down! PUT ME DOWN!", "scared|Don't let go! Don't let go!", "hot|You'd better not drop me!"],
	"fly.foe": ["You can FLY?", "Oh, come on. That's not fair.", "scared|That's not possible...", "hot|Get down here and fight!"], "fly.crowd": ["Look! Up there!", "Somebody's flying! Look!", "scared|That's... that's a person up there."],
	"car.me": ["hot|TRY AND STOP THIS!", "cold|I did warn you."], "car.foe": ["No. No no no!"], "car.owner": ["MY CAR!", "That's my car! THAT'S MY CAR!"], "car.crowd": ["They just threw a CAR!", "Did you see that?! A whole car!", "scared|Run! Everybody run!"],
	"swing.me": ["Catch this!", "You leave me no choice!", "cold|This will do.", "warm|Don't make me swing this!", "scared|Get back! I'll use this {thing}!"], "swing.foe": ["Put that down!", "hot|Enough!"],

	# powers, seen for the first time by the one on the other end
	"power.foe": ["What ARE you?!", "How... how did you do that?", "That's not possible!", "scared|Stay away from me! What are you?!", "warm|You don't have to use that on people!",
		"p_speed|I can't even SEE you!", "p_speed|Too fast...!", "p_strength|Nobody is that strong. NOBODY!", "p_ignite|I'm on FIRE! I'M ON FIRE!", "p_shock|That was... lightning?!", "p_freeze|So... c-cold...", "p_blind|My eyes! I can't see!", "p_deafen|What? WHAT? I can't hear!", "p_bind|I can't move!", "p_paralyze|I can't... move...", "p_petrify|My hands... they're turning to STONE!", "p_teleport_other|Where... how did I get HERE?", "p_invisible|Where did you go?!", "p_heavy_other|I can't... lift... my arms...", "p_choke|Can't... breathe...", "p_block_power|My power! What did you do to my power?!", "p_take_power|Give it back! That's MINE!", "p_quake|The ground! THE GROUND!", "p_poison|What did you put in me?", "p_panic|Get them off me! GET THEM OFF ME!", "p_illusion|There's... how many of you ARE there?", "p_slow_time|Everything's... so... slow...", "p_stop_time|You were just over THERE!", "p_double|There are TWO of you?!", "p_scream|My EARS!"],
	"power.me": ["Now you know.", "I didn't want to use this.", "cold|You were warned.", "scared|I don't know how to stop it!", "warm|I'm sorry. Stay down!", "strong|There's more where that came from.", "weak|Come on... work... WORK!", "p_strength|I've been holding back.", "p_ignite|Burn.", "p_shock|Feel that?", "over_stop|Last warning. Give it up."],
	"power.both": ["You too?", "So I'm not the only one.", "cold|Finally. A real fight.", "hot|You think you're the only one who can do that?!", "warm|You're like me. We don't have to do this!"],
	"power.crowd": ["Did you SEE that?!", "scared|What is THAT?", "They're not human!", "scared|Run! RUN!", "warm|Get inside! Everybody!", "mask|It's {mask}!"],

	"bystander.hurt": ["AAH!", "What did I DO?!", "Watch it! AH!", "scared|I just... I was just standing here...", "hot|What is WRONG with you people?!"], "bystander.me": ["No! I didn't mean...", "Get back! Everyone, get BACK!", "protect|No! Get them out of here!", "cold|Shouldn't have been standing there.", "hot|MOVE, people!"],
	"smashed.owner": ["My place! Look what you've DONE to it!", "Hey! That's MY wall!", "hot|YOU'RE PAYING FOR THAT!", "scared|Please, not my place...", "warm|Is anyone hurt in there?!"],
	"help.me": ["Hey! That's enough!", "Break it up!", "law_me|Police! Break it up!", "hot|Both of you, KNOCK IT OFF!", "warm|Stop it! Somebody's going to get hurt!", "friend|Leave {friend} alone!"],
	"broken_up": ["That's ENOUGH! Both of you!", "law_me|Break it up! Walk away, both of you!", "warm|It's over. Go home.", "hot|Are you two out of your MINDS?"],

	# ---- after it

	"win": ["It's over.", "hot|Anyone ELSE?!", "cold|Done.", "scared|Is it... is it over?", "warm|Why did you make me do that?",
		"over_stop call|Stay there. The police are on their way.", "over_stop call warm|Help is coming. Don't move.", "over_stop bag|This goes back to {place}.", "over_stop bag cold|{place} will want this back.", "over_stop stops|That makes {stops}.", "over_stop|Not in my city.", "over_stop fled|Run. I'll find you.",
		"over_debt|{owed}. I haven't forgotten.", "over_debt later|I'll be back {later}. Have it ready.", "over_debt later cold|{later}. {owed}. All of it.", "over_grudge|We're even.", "over_grudge killed|It doesn't bring {dead} back.", "over_grudge killed|That was for {dead}.", "over_grudge beaten|Now we're even.", "over_grudge cheated|Keep the money. I feel better.",
		"over_robbery robber|Should have just opened it!", "over_robbery clerk|Get OUT of here!", "over_robbery clerk|Somebody call the police!", "over_robbery clerk owner|Nobody robs my place. NOBODY!", "over_robbery clerk scared|I... I did it. I actually did it.",
		"over_arrest law_me|You're under arrest.", "over_arrest law_me|Got one. Bringing them in.", "over_arrest law_me warm|It's done. Breathe. You're under arrest.", "over_arrest robber|Tell them I said no.", "over_visit just|Now. {place}. The truth.", "over_visit gave|This goes back tonight.",
		"fled hot|Yeah, RUN!", "fled cold|Let them go.", "killedhim|Get up. ...Get up.", "killedhim|No... no, no, no.", "killedhim cold|...It's done.", "killedhim hot|I told you! I TOLD you!", "killedhim warm|What have I done?", "killedhim quits|What have I done? I'm finished. No more.", "killedhim law_me|No, no... stay with me!"],
	"lose": ["Okay... okay.", "Just... leave me alone.", "hot|This isn't over!", "cold|I'll remember this.", "scared|Please don't hurt me anymore.", "warm|You didn't have to do that.",
		"over_stop|I just needed the money...", "over_stop need|{need}. That's all I needed. {need}.", "over_stop mask|{mask}... why couldn't you look away?", "over_stop hot|I'll find out who you are!", "over_debt|I'll find it. I'll find the money.", "over_debt nothing|You can't take what I don't have.", "over_arrest record|Not again...", "over_arrest|All right. I'm done.", "over_visit unjust|I told you. It wasn't me.", "over_visit gave|Take it! {back}. It's all there is.", "over_grudge killed just|I'm sorry about {dead}. I am.", "over_grudge killed unjust|I didn't... kill {dead}..."],
	"after.clerk": ["Thank you. Whoever you are... thank you!", "mask|{mask}... you saved us.", "hot|YES! Get them!", "scared|Is it safe? Can I come out?", "warm|Are you hurt? You're hurt."],
	"after.crowd": ["Is it over?", "Somebody check on them!", "mask|That was {mask}!", "mask|Did you see {mask}?!", "newmask|Who WAS that?", "powers|Did you see what they did?", "scared|I want to go home.", "warm|Is everybody all right?", "killedhim|They're dead... Oh god, they're dead."],
	"after.close": ["No... NO! {dead}!", "{dead}! Get up! Please get up!", "hot|You killed {dead}! YOU KILLED {dead}!"],
	"even": ["Another time.", "We're not finished.", "hot|You got lucky!", "cold|Later, then.", "scared|Just... stay away from me.", "warm|Can we stop now?"],

	# ---- the rest of the city

	"threat.a": ["You're late[, {foe}]. {amt}.", "{amt}. I won't ask nicely twice.", "cold|I like you[, {foe}]. I like my {amt} more.", "hot|{amt}! You think I run a charity?!", "warm|Just pay the {amt}[, {foe}]. Please don't make me come back."], "threat.b": ["I'll get it. I just need time.", "scared|I'll get it! I promise!", "hot|Get off my back!", "cold|I heard you.", "lostjob|I've got no job! Where am I supposed to get it?", "nothing|I don't have a dollar to my name."],
	"cleaned_out.a": ["Empty your pockets.", "I'll take what you've got. All of it."], "cleaned_out.b": ["That's all I had...", "hot|You'll be sorry for this!"],
	"shark_loan.a": ["I need {amt}. Nobody else will help me.", "scared|{amt}. Please."], "shark_loan.b": ["{amt}. In four days it's {owe}.", "cold|{owe}, in four days. Don't be late."],
	"friend_loan.a": ["Can you lend me {amt}? I hate to ask.", "I'm short, {foe}. {amt}."], "friend_loan.b": ["Here. Take it.", "warm|Of course. That's what friends are for."],
	"friend_refused.a": ["Can you lend me {amt}? I hate to ask.", "I'm in trouble, {foe}. I need {amt}."], "friend_refused.b": ["broke|I would, but I'm broke too.", "broke warm|I wish I could. I'm counting coins myself.", "owes|You still owe me from last time.", "rich|No. I'm sorry. No.", "rich cold|That's not my problem."],
	"joined.a": ["{target}. You and me. Are you in?", "I need somebody for a job. {target}."], "joined.b": ["I'm in.", "scared|Okay. Okay. I'm in.", "broke|I'm broke. So yes.", "cold|Fine. But we do it right."],
	"refused_job.a": ["{target}. You and me. Are you in?"], "refused_job.b": ["No. And I wish you hadn't told me.", "hot|Are you out of your mind?", "warm|Don't do it, {foe}. Please."],
	"holdup.a": ["This is a robbery! Nobody move!", "hot|HANDS UP! EVERYBODY!", "cold|Stay calm, and this will be quick.", "scared|Okay, uh... nobody move! Please!", "mytool|Nobody move! I've got a {mytool}!"], "holdup.b": ["Okay! Okay! Don't hurt anyone!", "scared|Oh god, please...", "hot|You've got to be kidding me!", "cold|You're making a mistake.", "robbedbefore|Not again..."],
	"loot.b": ["Take it! Just take it and go!", "Here! That's {amt}! Take it!", "cold|{amt}. I hope it's worth it.", "scared|Please, just go..."], "loot.a": ["Nobody follows us!", "GO! Go go go!", "short|That's IT? That's all?!", "cold|Good choice."], "loot.alone": ["Grab it and GO!", "short|That's all there is?!"],
	"stalled.a": ["It's stuck... the key's stuck...", "Give me a second, my hands are shaking!"], "stalled.b": ["Hurry UP!", "Faster!"],
	"panicked.a": ["Forget it! FORGET IT!", "I can't do this. I can't!"],
	"interrupted.a": ["Hey! What's going on here?!"], "interrupted.b": ["Go! GO!", "Somebody's here! Run!"],
	"called.a": ["victim|Hello, police? We've been robbed! {scene}!", "saw|I'm outside {scene}. Somebody's robbing it!"],
	"arrived.a": ["missed|Too late. They're gone.", "caught|You, on the floor. Stay there.", "ontime|Police! Nobody move!"],
	"chase.a": ["Police! STOP!", "You! Stop right there!"], "lost_chase.a": ["Lost them...", "Where did they go?"],
	"recognised.a": ["sure|{who1}. That's {who1} under there.", "sure cold|I know you, {who1}.", "unsure|Is that... {who1}?", "unsure|Wait. {who1}?"],
	"questioned.a": ["Where were you when {target} was hit?", "Mind if I ask you a few questions?", "victim|Where were you when {victim} died?", "named|Somebody gave us your name[, {foe}].", "rumor|People are talking about you[, {foe}].", "looks|You fit a description."], "questioned.b": ["guilty|I've got nothing to say.", "guilty scared|M-me? Why me?", "innocent|It wasn't me.", "innocent hot|Me?! Are you serious?!", "innocent warm|I'll help however I can. But it wasn't me."],
	"confessed.a": ["All right! It was me. It was me.", "I did it. I'm so tired of hiding it."], "confessed.b": ["Thank you. Turn around, please.", "I know."],
	"let_go.a": ["That's all. For now.", "Don't leave town."], "let_go.b": ["innocent|I told you it wasn't me.", "innocent hot|That's IT? No apology?"],
	"arrest.x": ["You're under arrest[, {foe}].", "warm|Come on. Let's go.", "cold|Hands behind your back."], "arrest.y": ["scared|What happens to me now?", "hot|Get your hands off me!", "cold|I want a lawyer.", "record|Here we go again.", "All right. All right."],
	"mask_visit.a": ["place|{place}. I know what you did.", "place|Tell me about {place}.", "victim|Tell me about {victim}."], "mask_visit.b": ["scared|Who... who are you?", "mask|{mask}...", "innocent|I don't know anything about it! I swear!", "guilty|I don't know what you're talking about.", "What do you want?"],
	"believed.a": ["I believe you. Lock your door tonight.", "Then I'm sorry I came."], "believed.b": ["Who ARE you?", "Just go."],
	"gave_back.a": ["Here! Take it! {amt}, that's all that's left!", "Take the bag. Just leave me alone."], "gave_back.b": ["It's going back where it came from.", "Don't make me come back."],
	"found_body.a": ["Oh no. Oh no, no... {who1}?", "Somebody! SOMEBODY HELP!", "{who1}? Can you hear me? {who1}!"],
	"blames.a": ["It was {who1}. I know it was {who1}.", "hot|{who1} is going to PAY for this.", "cold|{who1}. All right, then."],
	"rumor.a": ["place|You know who hit {place}? {who2}.", "It was {who2}. That's what I heard.", "doubt|I hate to say it, but... {who2}."], "rumor.b": ["{who2}? Really?", "Who told you that?", "warm|Poor {who2}. What a mess.", "cold|{who2}. I'll remember that.", "doubt|No. Not {who2}. I don't believe it.", "hot|I KNEW it."],
	"lie.a": ["place|{place}? That was {who2}.", "It was {who2}. I'm telling you."], "lie.b": ["{who2}? Are you sure?"],
	"told_of_mask.a": ["Did you hear what {name} did?", "{name} is real. I'm telling you.", "People keep talking about {name}.", "hot|You have GOT to hear about {name}!", "warm|There's somebody out there looking out for us. {name}."], "told_of_mask.b": ["{name}? Come on.", "Wait. {name} is a real person?", "cold|I'll believe it when I see it.", "hot|About time somebody did something!", "scared|A person in a mask? That doesn't make me feel safer.", "warm|Thank god for that."],
	"mask_named.a": ["{name}. That's what I'd call them.", "A {coat} coat and a mask... {name}."],
	"unmasked.x": ["It's... it's {who0}.", "{who0}? It was {who0} all along?"],
	"mask_up.a": ["If the police can't do it... I will.", "Never again. Not in this city."],
	"has_power.a": ["protect|I can do things nobody else can. So I have to try.", "protect|Somebody has to look out for these people.", "protect warm|If I can help, I have to help.", "profit|All that money, sitting behind such thin little doors.", "profit cold|I could take anything I want.", "rule|One day this whole city will be mine.", "rule cold|They'll kneel. They just don't know it yet.", "revenge|I know exactly who deserves this.", "carry_on|I just want a normal life."],
	"awakened.a": ["What... what's happening to me?", "What did I just do?", "hot|Oh, this changes EVERYTHING.", "scared|Make it stop. Make it stop!", "protect|I could help people with this.", "profit|I'll never be broke again.", "rule|Now they'll listen to me.", "revenge|Now I can make them pay."],
	"power_surge.a": ["It's getting stronger...", "What's happening? It's too much!"], "second_power.a": ["Another one? ANOTHER one?!", "It's not just the one anymore."],
	"teamed_up.a": ["shared|You're like me. I know what you can do.", "We'd be stronger together."], "teamed_up.b": ["I'm in.", "Then we do this together."],
	"called_hero.a": ["cold|I didn't do it for that.", "warm|They call me a hero..."],
	"react.a": ["run|Run! RUN!", "run|Get out of here!", "run hot|Everybody MOVE!", "run power|What is THAT?! Run!", "run gun|Gun! GUN! RUN!", "hide|Get down!", "hide|Quick, inside!", "hide scared|Don't look, don't look...", "watch saw|Are you seeing this?", "watch saw|Fight! There's a fight!", "watch saw warm|Somebody should stop them!", "watch saw hot|Come on, HIT 'em!", "watch saw mask|Is that {mask}?", "watch saw mask|{mask}! It's {mask}!", "hide loud|AAAH! Get inside! GET INSIDE!", "run loud|AAAAH!", "duck|Get down! Stay down!", "duck scared|Please don't see me, please don't see me...",
		"film|Nobody's going to believe this.", "film|Keep going, keep going... I'm getting all of this.", "film mask|{mask}! Look over here!", "help hurt|{hurt}! Hold on, I'm coming!", "help|Somebody's hurt! Let me through!", "help warm|Hold on! I'm coming to you!",
		"step_in|That's ENOUGH!", "step_in hot|HEY! Pick on somebody your own size!", "step_in warm|Stop! Please, both of you!", "run again|Okay, no. Now I'm leaving!", "hide again|It's coming this way!", "watch heard|What was that noise?", "watch heard|Did you hear that?"],
	"pulls_away.a": ["I've got you. Come on, come ON!", "Hold on to me!", "scared|Please be light, please be light..."], "pulls_away.b": ["My... my everything hurts.", "Don't leave me here!"],
	"helped_up.a": ["Easy. Can you stand?", "Up you come. Slowly.", "warm|You're okay. I'm right here."], "helped_up.b": ["Thank you...", "I'm fine. I'm fine. Thank you."],
	"sells_film.a": ["{amt}, and the picture's yours.", "I was there. I've got it all on film."], "sells_film.b": ["Let me see. ...Oh, that's the front page.", "Deal."],
	"fight_call.a": ["Police! Two people are fighting out here!", "sent|Police? Send somebody! They're going to kill each other!", "unsent|What do you mean, nobody's free?!"],
	"fight_law.a": ["steps_in|Police! Break it up!", "steps_in warm|Hey! HEY! That's enough!", "keeps_back|I'm not going near that. Everybody stay back!", "keeps_back|Everyone get back! Give them room!", "over|All right, what happened here?", "over|Police. Is anybody hurt?", "over hot|Who started it? WHO?", "over cold|Nobody leaves until I have names.", "over warm|It's okay. It's over. Talk to me."],
	"brake.a": ["lying|There's somebody in the road!", "turns|Nope. Turning around. NOPE.", "waits|What the...? Get out of the road!", "waits hot|MOVE! Get out of the ROAD!"],
	"car_hit.a": ["I didn't see them! I couldn't stop!", "Oh god. Oh god, are you okay?!"],
	"groans.x": ["The building's coming down! Get OUT!", "Do you hear that? MOVE!"], "collapse.x": ["It's gone... the whole building...", "Was anybody in there?!", "scared|Oh my god. Oh my god."],
	"dug_out.b": ["I've got you! I've got you!", "You're okay. You're out."], "dug_out.a": ["Thank you... thank you...", "I thought nobody was coming."],
	"asks_damage.a": ["Who did this? Did you see?", "Tell me you saw who did this."], "asks_damage.b": ["names|It was {who2}.", "face|I know the face. Not the name.", "stranger|Never seen them before.", "silent|I didn't see anything.", "silent scared|I don't want any trouble."],
	"demand.a": ["You broke it, you pay for it. {amt}.", "{amt}[, {foe}]. For the damage."], "demand.b": ["pays|Here. We're square.", "agrees|You'll get it when I have it.", "refuses|I'm not paying you a cent.", "refuses hot|{amt}?! Get out of my face!", "wrongone|It wasn't me!"],
	"fired_rumor.b": ["I've heard things. I can't have you here.", "You're fired. Don't make this harder."], "fired_rumor.a": ["innocent|I didn't do it! Who told you that?!", "innocent hot|Over GOSSIP?!", "guilty|You can't prove anything.", "You'll regret this."],
	"escapes.a": ["The wall's gone... I'm out. I'm OUT!"], "taken_back.a": ["Nice walk? Let's go.", "Back you go[, {foe}]."], "taken_back.b": ["It was nice while it lasted.", "hot|Not again!"],
	"released.a": ["Fresh air.", "Never going back in there.", "grudges cold|I have a list."],
}
