extends RefCounted
## Turns events into sentences. It only reads. Every fact in a line comes from the event or
## from the people in it, so a line can never claim something that did not happen.

const Arms := preload("res://sim/arms.gd")
const SAY := {"no job": "with no job there would be no loan", "a police record": "the bank does not lend to people with a record", "a loan still unpaid": "the first loan is still unpaid", "too small a wage": "the wage is too small to cover it", "a debt never paid": "the bank knows about a debt that was never paid", "an empty vault": "there is not enough left in the vault"}

var w


func _init(world) -> void:
	w = world


func n(id: int) -> String:
	return w.people[id].name.split(" ")[0]


func he(id: int) -> String: return ["she", "he", "they"][w.people[id].pro]
func him(id: int) -> String: return ["her", "him", "them"][w.people[id].pro]
func his(id: int) -> String: return ["her", "his", "their"][w.people[id].pro]
func s(id: int, one: String, many: String) -> String: return many if w.people[id].pro == 2 else one


func at(place: int) -> String:
	return w.places[place].name if place >= 0 else "the street"


func _news(d: Dictionary) -> String:
	var where: String = " at " + at(d.at) if d.at >= 0 else ""
	return {"collapse": "the building that came down" + where, "rebuilt": "the building that stands again" + where, "holdup": "the robbery" + where, "loot": "the robbery" + where, "found_body": "the body that was found" + where, "death": "a death" + where,
		"car_thrown": "the car that was thrown", "outside_came": "the help from out of town", "lab_accident": "the accident" + where, "arrest": "an arrest", "sold_out": "the empty shelves" + where, "laid_off": "jobs that went" + where, "hired": "somebody new" + where, "crop_lost": "the lost crops" + where, "vault_short": "the bank that could not pay out", "short_pay": "thin wages" + where, "fight": "a fight" + where}[d.of]


## Who pays when it is built again.
func _builder(place: int) -> String: return "The city" if w.places[place].kind in ["clinic", "police"] else "The bank"


func _building(place: int) -> String:
	var l = w.places[w.map.lots[place].get("tower", place)]
	return l.address if l.kind in ["home", "flats"] else l.name


## "at home", "at Bolt & Hammer", "on the street", from one person's point of view.
func where(place: int, whose: int) -> String:
	if place < 0: return "on the street"
	if w.places[place].kind != "home": return "at " + at(place)
	return "at %s own door" % his(whose) if w.people[whose].home == place else "at " + at(place)


func names(ids: Array) -> String:
	var a := ids.map(n)
	if a.size() < 2: return "".join(a)
	return ", ".join(a.slice(0, -1)) + " and " + a[-1]


func listed(a: Array) -> String:
	return a[0] if a.size() == 1 else ", ".join(a.slice(0, -1)) + " and " + a[-1]


func clock(t: int) -> String:
	var m: int = (t % w.DAY) / w.MIN
	var h := m / 60
	return "%d:%02d %s" % [12 if h % 12 == 0 else h % 12, m % 60, "a.m." if h < 12 else "p.m."]


func debt_name(d: Dictionary) -> String:
	match d.kind:
		"rent": return "the rent"
		"bank": return "the bank loan"
		"shark": return "the pawnbroker's loan"
		"friend": return "a loan from a friend"
		"clinic": return "the clinic"
	return "for " + d.label


func money(x: int) -> String:
	return "$" + (str(x) if x < 1000 else "%d,%03d" % [x / 1000, x % 1000])


func line(e: Dictionary) -> String:
	var d: Dictionary = e.d
	var a: String = n(e.who[0]) if e.who.size() > 0 else ""
	var b: String = n(e.who[1]) if e.who.size() > 1 else ""
	var i: int = e.who[0] if e.who.size() > 0 else 0
	var j: int = e.who[1] if e.who.size() > 1 else 0
	var pl := at(e.place)
	match e.kind:
		_ when e.kind in CityPowers.KINDS: return w.powers.tell(e.id)
		_ when e.kind in w.drama.KINDS: return w.drama.line(e, self)
		"marked": return "%s notices that %s %s." % [a, b, d.trace]
		"bill": return "%s gets the part for %s at %s: %s. %s" % [a, d.label, pl, money(d.amt), "%s %s cash." % [cap(he(i)), s(i, "pays", "pay")] if d.paid else "%s %s %s, so it goes on account for four days." % [cap(he(i)), s(i, "has", "have"), money(d.cash)]]
		"broke_down": return "%s's car will not start.%s" % [a, " %s will be late for work." % cap(he(i)) if d.late else ""]
		"vault_short": return "%s wants %s of %s own savings. %s can only give %s." % [a, money(d.want), his(i), cap(pl), money(d.amt)]
		"docked": return "%s pays %s %s instead of %s, for the hours %s missed." % [cap(pl), a, money(d.amt), money(d.wage), he(i)]
		"burst":
			if d.what == "boiler": return "The boiler gives out at %s. No heat for %s." % [pl, names(e.who)]
			return "A pipe bursts at %s%s, on %s." % [pl, " and ruins the food in the house" if d.food > 0 else "", names(e.who)]
		"fixed": return "%s fits the part. %s" % [a, {"car": "The car runs again.", "boiler": "There is heat again.", "pipes": "The pipe holds again."}[d.what]]
		"drives_again": return "%s drives to %s, %s." % [a, pl, "the same day the car broke down" if d.days < 1 else "%d day%s after the car broke down" % [d.days, "" if d.days == 1 else "s"]]
		"wake": return "%s %s at %s to mourn %s." % [names(e.who), "sits alone" if e.who.size() == 1 else "gather", pl, n(d.dead)]
		"cards":
			return "%s loses %s to %s at cards in %s%s." % [a, money(d.amt), b, pl, ", and has %s left" % money(d.left) if d.left < 60 else ""]
		"eyed_till": return "Paying at %s, %s notices about %s in the drawer." % [pl, a, money(snappedi(d.amt, 100))]
		"friend_loan": return "%s asks %s for help, and %s lends %s %s." % [a, b, b, him(i), money(d.amt)]
		"friend_refused":
			return "%s asks %s for %s. %s" % [a, b, money(d.amt), "%s does not have it to give." % b if d.broke else ("%s wants the last loan back first." % b if d.owes else "%s has the money and says no." % b)]
		"bank_loan": return "%s lends %s %s." % [cap(pl), a, money(d.amt)]
		"bank_refused": return "%s asks %s for %s. %s says no: %s." % [a, pl, money(d.amt), b, SAY[d.reason]]
		"pawned": return "%s sells %s %s at %s for %s." % [a, his(i), d.item, pl, money(d.amt)]
		"shark_loan": return "%s borrows %s from %s, the pawnbroker. %s in four days will be %s." % [a, money(d.amt), b, "The price", money(d.owe)]
		"crop_lost": return "%d beds at %s dry out. Nobody watered them, and %d meals are lost." % [d.beds, pl, d.meals]
		"sold_out": return "%s finds nothing left to eat at %s." % [a, pl]
		"food_relief": return "%s cannot pay for a meal at %s. The city pays for %s." % [a, pl, "one" if d.meals == 1 else "%d" % d.meals]
		"worn_out": return "%s's %s is worn out." % [a, d.what]
		"overdue": return "%s is late paying %s: %s." % [a, debt_name(d), money(d.amt)]
		"garnished": return "%s takes its money out of %s's wages at %s, starting with %s." % [cap(w.places[d.to].name) if d.to >= 0 else "The city", a, pl, money(d.amt)]
		"debt_paid": return "The last of what %s owes comes out of %s wages: %s." % [a, his(i), money(d.amt)] if d.get("wages", false) else "%s pays %s, %s%s." % [a, debt_name(d) if d.kind != "bill" else "what is owed " + debt_name(d), money(d.amt), "" if d.stolen == 0 else (", with stolen money" if d.stolen >= d.amt else ", partly with stolen money")]
		"written_off": return "Nobody expects %s to pay %s any more. %s is written off." % [a, debt_name(d), money(d.amt)]
		"threat": return "%s finds %s %s and tells %s what happens to people who owe %s." % [a, b, where(e.place, j), him(j), money(d.amt)]
		"cleaned_out": return "%s comes back and takes everything %s has, %s, and calls the %s debt closed." % [a, b, money(d.amt), money(d.owed)] if d.amt > 0 else "%s comes back for the %s, finds %s with nothing at all, and gives up on it." % [a, money(d.owed), b]
		"fight_start": return _start(e, d)
		"blow": return _blow(e, d) if d.move == "clash" else w.powers.tell(e.id) if d.move in ["gadget", "power"] or "fly" in d.get("power", []) or "leap" in d.get("power", []) or d.has("known") and not d.hit else _blow(e, d)
		"fight": return _fight(e, d)
		"bystander": return "%s is caught in it when %s's power goes off." % [a, b] if d.has("power") else "%s is in the way, and gets %s meant for someone else." % [a, {"pistol": "the bullet", "shotgun": "the shot", "": "the blow"}.get(d.tool, "the " + d.tool)]
		"got_supplies": return "%s buys %s at %s for %s: %s, from %s." % [a, d.label, pl, at(d.place), money(d.amt), {"till": "the till", "bank": "the bank, which owns the house", "city": "the city budget"}[d.payer]]
		"mended": return "%s mends %s %s." % [a, {"wall": "the hole in the wall of", "window": "the broken window of"}.get(d.what, "the broken %s in" % d.what), pl]
		"smashed":
			if d.has("car"): return "The car %s of %s." % ["smashes a window" if d.what == "window" else "breaks through the wall", pl]
			return "A window of %s breaks from the force of it." % pl if d.has("clash") else w.powers.tell(e.id) if d.has("power") else "%s goes through %s of %s." % [b, "a window" if d.what == "window" else "the wall", pl] if d.what in ["wall", "window"] else "%s crashes through a %s in %s." % [b, d.what, pl]
		"groans": return "%s groans. %s has broken too much of what holds it up." % [cap(_building(e.place)), a]
		"collapse":
			var after := []
			if not d.died.is_empty(): after.append("%s dead" % ("One person is" if d.died.size() == 1 else "%d people are" % d.died.size()))
			if not d.trapped.is_empty(): after.append("%s under the rubble" % ("one is" if d.trapped.size() == 1 else "%d are" % d.trapped.size()))
			return "%s comes down.%s" % [cap(_building(e.place)), " Nobody was inside." if d.inside == 0 else " Everybody inside gets out alive." if after.is_empty() else " %s." % cap(" and ".join(after))]
		"moves_in": return "%s has nowhere to live, and moves %s." % [a, "in with %s" % b if e.who.size() > 1 else "to " + at(e.place)]
		"job_gone": return "%s has no job any more, now that %s is a heap of rubble." % [a, pl]
		"back_to_work": return "%s goes back to work at %s, as %s." % [a, pl, d.role]
		"bank_wont_build": return "%s asks %s for a loan to build %s up again. The bank does not have the money." % [a, b, _building(d.place)]
		"loan_paid": return "%s has paid back what it cost to build %s up again." % [a, pl]
		"signs_for" when d.loan: return "%s asks the bank for a loan to build %s up again, and %s signs for it." % [a, _building(d.place), b]
		"signs_for" when d.get("city", false): return "%s looks at what is left of %s, and signs for the work: %s." % [a, _building(d.place), "the city will pay to have it cleared, and the bank builds with what is in the vault" if w.places[d.place].kind == "bank" else "the city will pay to have it cleared and built up again"]
		"signs_for": return "%s signs for the work on %s: the bank will pay to have it cleared and built up again." % [a, _building(d.place)]
		"buys_bricks": return "%s buys a load of bricks from %s for %s. %s pays %s." % [a, b, _building(d.place), _builder(d.place), money(d.amt)]
		"fetches_things": return "%s fetches what was dug out of %s: %s%s." % [a, _building(e.place), "one thing" if d.n == 1 else "%d things" % d.n, ", %d of them broken" % d.broken if d.broken > 0 and d.n > 1 else ", and it is broken" if d.broken > 0 else ""]
		"brings_bricks": return "%s brings back from %s %d load%s of bricks for %s. %s paid %s%s." % [a, d.town, d.n, "" if d.n == 1 else "s", _building(d.place), _builder(d.place), money(d.amt), " and %s for the trip" % money(d.wage) if d.get("wage", 0) > 0 else ""]
		"city_borrows": return "The city has spent nearly all it has on building. %s at %s lends it %s." % [a, _building(e.place), money(d.amt)]
		"bank_borrows": return "%s is running out of money for %s, and %s asks %s for help. They lend %s." % [cap(pl), _building(d.place), a, w.places[d.from].name, money(d.amt)]
		"site_cleared": return "The last of the rubble of %s is gone. %s%s" % [_building(e.place), "%d things that people owned come out of it, %d of them broken." % [d.found, d.broken] if d.found > 0 else "Nothing that people owned was left in it.", " The city keeps %s that nobody can account for." % money(d.cash) if d.cash > 0 else " The vault held, with %s in it." % money(d.vault) if d.get("vault", 0) > 0 else ""]
		"rebuilt": return "%s puts in the last bricks, and %s stands again, %d days after it fell. It cost %s." % [a, _building(e.place), d.days, money(d.cost)]
		"moves_back": return "%s moves back to %s." % [a, at(e.place)]
		"press_hears": return "%s asks %s what has happened, and hears of %s." % [a, b + " at the police station" if w.people[e.who[1]].role in ["officer", "detective"] else b,"one thing" if d.n == 1 else "%d things" % d.n]
		"police_notice": return "%s at the police station gives %s a notice to print: who saw the crime at %s? The city pays %s." % [a, b, at(d.at), money(d.amt)]
		"answers_notice": return "%s reads in the newspaper that the police want witnesses for the crime at %s, and decides to tell them what they saw." % [a, at(d.at)]
		"suspect_says": return "%s asks %s about %s. %s" % [b, a, _news(d), {"admits": "%s owns up to it." % a, "denies": ("%s says it was not them%s." if d.named else "%s says they know nothing%s.") % [a, ", which is a lie" if d.did_it else ""], "blames": "%s says it was %s, %s." % [a, n(e.who[-1]), "to keep the blame off themselves" if d.did_it else "out of spite"]}[d.how]]
		"brings_paper": return "%s comes back from %s with %d sheets of paper for %s, which paid %s." % [a, d.town, d.n, at(e.place).trim_prefix("at "), money(d.amt)]
		"tells_press": return "%s asks %s about %s. %s" % [b, a, _news(d), {"names": "It was %s, says %s." % [n(e.who[-1]), a], "silent": "%s will not say what they know." % a, "saw": "%s saw it, but cannot say who did it." % a, "was there": "%s was there." % a}[d.how]]
		"writes_up": return "%s writes a story about %s%s" % [a, _news(d), "." if e.who.size() < 2 else ", and it names %s." % b]
		"prints": return "%s prints %d copies of %s, with %s in it." % [a, d.n, pl, "only a notice" if d.stories == 0 else "one story" if d.stories == 1 else "%d stories" % d.stories]
		"papers_come": return "%s takes %d copies of the newspaper from %s to sell, for %s." % [b, d.n, a, money(d.amt)]
		"takes_ad": return "%s pays %s for an advertisement in the next newspaper." % [a, money(d.amt)]
		"named_in_paper": return "%s reads their own name in the newspaper, in the story about %s. %s" % [a, _news(d), "It is true." if d.right else "They had nothing to do with it."]
		"dug_out": return "%s digs %s out of the rubble after %s." % [b, a, _mins(d.minutes)]
		"broken_up": return "%s%s pulls %s and %s apart." % [a, ", on patrol," if d.get("law", true) else " steps in and", b, n(e.who[2])]
		"fight_move": return w.powers.tell(e.id) if d.what in Flying.MOVES + FightTricks.MOVES else _fight_move(e, d)
		"fire_call": return "%s calls the fire station about %s." % [a, pl]
		"fire_turnout": return "%s leaves for the fire%s." % [a, ", called in on a day off" if d.called_in else ""]
		"fire_arrives": return "%s gets to %s with a hose." % [a, pl]
		"rescued": return "%s carries %s out of the fire." % [a, b]
		"fire_starts": return "A fire starts in %s." % pl
		"fire_spreads": return "The fire jumps across to %s." % pl
		"burnt": return "The fire burns through a %s at %s." % [d.what, pl]
		"eaten": return "Acid eats through a %s at %s." % [d.what, pl]
		"fire_out_in": return "The fire at %s %s." % [pl, {"rain": "is put out by the rain", "burned out": "burns itself out", "doused": "is drenched and goes out", "frozen": "is frozen out"}[d.how]]
		"stock_burned": return "What was kept in %s burns with it." % pl
		"scorched": return "%s is burned in the fire." % a
		"flees_fire": return "%s gets out of the fire." % a
		"iced": return "%s freezes the ground there solid." % a
		"soaked": return "%s leaves water standing there." % a
		"acid_bites": return "%s's acid starts eating into %s." % [a, pl]
		"wiring_blown": return "%s's current burns out the wiring at %s. The lights and the alarm are dead." % [a, pl]
		"zapped": return "%s is standing in water when %s's current runs through it." % [a, b]
		"react": return {"run": "%s runs from the fight.", "hide": "%s takes cover from the fight.", "watch": "%s stops to watch the fight." if d.saw else "%s stops to listen.", "duck": "%s gets down behind a parked car." if d.at != d.from else "%s drops to the ground.", "film": "%s holds up a phone and films it.", "help": "%s goes to help " + n(e.who[-1]) + ".", "step_in": "%s goes to break it up."}[d.how] % a + (" %s screams." % a if d.loud else "")
		"filmed": return "%s has %d seconds of the fight on their phone." % [a, d.secs]
		"pulls_away": return "%s drags %s out of the way." % [a, b]
		"helped_up": return "%s stays with %s and helps them up." % [a, b]
		"sells_film": return "%s sells %s a picture of %s for $%d." % [a, b, _news(d), d.amt]
		"fight_call": return "%s calls the police about the fight.%s" % [a, "" if d.sent else " No officer will go into the fire." if d.get("burning", false) else " No officer is free to come."]
		"fight_law": return {"steps_in": "%s gets there and goes in to stop it.", "keeps_back": "%s gets there, sees what they can do, and keeps back.", "over": "%s gets there. The fight is over."}[d.how] % a
		"day_out" when d.get("errand", false): return "%s drives over to %s for %s." % [a, d.town, d.get("for", "bricks")]
		"day_out": return "%s %s to %s for the day and spends %s there." % [a, "walks out of the city and over" if d.get("on_foot", false) else "drives over", d.town, money(d.spent)]
		"visit": return "%s drives in from %s for %s." % [a, d.town, " and ".join(d["for"].map(at))]
		"visit_over": return "%s goes home to %s%s." % [a, d.town, " early, shaken" if d.scared else ""] + (" %s spent %s here." % [cap(he(i)), money(d.spent)] if d.spent > 0 else "")
		"taken_home": return "%s comes over from %s and takes %s home." % [a, d.town, " and ".join(e.who.slice(1).map(n))]
		"asked_outside": return "%s has counted %d things smashed across the city, and phones %s for help. %s" % [a, d.found, d.town, "%s can come, %d hours away." % ["One guard" if d.n == 1 else "%d guards" % d.n, d.hours] if d.n > 0 else "The city cannot pay for it." if d.why == "money" else "They have nobody left to send."]
		"outside_came": return "Help arrives from %s: %s.%s" % [d.town, ", ".join(e.who.map(n)), " %s has a power." % a if d.hero else ""]
		"outside_left": return "The people from %s go home after %s. %s%s" % [d.town, "a day" if d.days <= 1 else "%d days" % d.days, {"done": "Everything is mended.", "quiet": "Nothing newly broken is waiting to be mended.", "money": "The city cannot pay them any longer.", "time": "The days they agreed to are over."}[d.why], "" if d.lost.is_empty() else " %s will not be going back." % " and ".join(d.lost.map(n))]
		"finds_car": return "%s finds the car %s in the street." % [a, "wrecked" if d.state == "wrecked" else "lying bent"]
		"car_job": return "%s %s to %s." % [a, "leaves a note at the workshop, asking them" if d.note else "asks " + b, "clear away a car nobody has come for" if d.city else "take the wrecked car away" if d.state == "wrecked" else "repair the car" + ("" if d.note else ". It will cost %s" % money(d.amt))]
		"car_mended": return "%s has the car of %s back on its wheels and running. %s" % [a, b, "%s pays %s." % [b, money(d.amt)] if d.paid else "%s owes %s for it." % [b, money(d.amt)]]
		"car_scrapped": return "%s takes the car apart and clears it away.%s" % [a, " %s gets %s for the scrap." % [b, money(d.got)] if d.got > 0 else ""]
		"bought_car": return "%s buys a car in %s for %s, and drives it home." % [a, d.town, money(d.amt)]
		"asks_damage": return "%s asks %s who %s. %s" % [a, b, "threw the car" if d.get("car", -1) >= 0 else "brought down " + _building(d.place) if d.get("fell", false) else "broke things at " + at(d.place), {"names": "It was %s." % n(e.who[2]), "silent": "%s will not say." % b, "stranger": "%s saw it, but neither of them knows the face." % b,
			"face": "%s only knows the face, but from that %s knows it was %s." % [b, a, n(e.who[2])]}[d.how]]
		"demand": return "%s asks %s to pay %s for the damage %s. %s" % [a, b, money(d.amt), _where(d, d.get("place", -1)), {"pays": "%s pays it." % b, "agrees": "%s agrees, and will pay when there is money." % b, "refuses": "%s refuses." % b}[d.how]]
		"judgment": return "%s hears %s's claim against %s for the damage %s, and rules that %s" % [a, b, n(e.who[2]), _where(d, d.get("place", -1)), "%s owes %s." % [n(e.who[2]), money(d.amt)] if d.won else "there is not enough to go on."]
		"city_covers": return "%s asks for %s for what %s did %s on duty. The city pays." % [a, money(d.amt), b, _where(d, d.get("place", -1))]
		"claim_dropped": return "%s gives up on getting %s back for the damage %s. %s" % [a, money(d.amt), _where(d, e.place), {"dead": "%s is dead." % b, "unknown": "Nobody can say who did it.", "silent": "Somebody knows, and will not tell.", "never_in": "%s is never there when %s comes." % [b, a], "refused": "%s will not pay, and nobody has heard the claim." % b}[d.why]]
		"brake": return "%s brakes for %s." % [a, b + ", who is lying in the road" if d.lying else "the fight in the road"] if d.how == "wait" else "%s turns the car round and gets away from the fight." % a
		"car_thrown":
			var whose: String = "their own car" if e.who[2] == e.who[0] else "%s's own car" % b if e.who[2] == e.who[1] else "%s's car" % n(e.who[2])
			return ("%s lifts %s without touching it and throws it at %s.%s" if d.has("mind") else "%s picks up %s and throws it at %s.%s") % [a, whose, b, {"catch": " %s catches it and sets it down." % b, "punch": " %s punches it back." % b, "smash": " %s smashes it out of the air." % b}.get(d.get("counter", ""), ("" if d.hit else " %s dives under it." % b if d.get("dodge", "") == "under" else " %s gets clear." % b if d.get("dodge", "") == "side" else " It misses.")) + (" It folds round a %s." % d.posts[0] if d.has("posts") else "")]
		"car_wrecked": return "A car is left %s by the fight between %s and %s." % ["wrecked" if d.state == "wrecked" else "bent", a, b]
		"car_lands": return "The car hits %s at %d miles an hour." % [a, roundi(d.speed * 2.237)]
		"car_hit": return "%s cannot stop in time, and the car hits %s." % [a, b]
		"death": return _killed(e, d)
		"unmasked": return "The mask comes off. It was %s%s." % [a, " all along: %s" % d.name if d.name != "" else ""]
		"weather": return {"clear": "The sky clears.", "rain": "It starts to rain.", "storm": "A storm breaks over the block.", "fog": "Fog comes down. Nobody can see across the street.", "heat": "The heat settles in."}[d.kind]
		"stays_away": return "%s does not go in to %s today." % [a, pl]
		"thought":
			var idea: String = {"who": "%s had something to do with %s" % [b, _crime(d.crime)] if d.crime >= 0 else "", "danger": "something bad is coming at " + at(d.place) if d.place >= 0 else "", "peace": "it is time to let things go with " + b, "anger": "%s is against %s" % [b, him(i)], "guilt": "what %s did will not stay buried" % he(i), "see": "to go and find " + b, "go": "to go to " + at(d.place) if d.place >= 0 else ""}[d.tells]
			return "From above, a thought comes to %s: %s. %s" % [a, idea, ("%s it to heart." % cap(he(i) + " " + s(i, "takes", "take"))) if d.heeded else "%s it off." % cap(he(i) + " " + s(i, "shakes", "shake"))]
		"dropped_in": return "%s finds %s, and they talk for a while." % [a, b]
		"dream":
			var of: String = {"who": "%s's face, and what happened to %s" % [b, _crime(d.crime)], "danger": "something terrible at " + at(d.place), "peace": "making it up with " + b, "anger": "%s laughing at %s" % [b, him(i)], "guilt": "a door that will not close"}[d.tells]
			return "%s dreams of %s. %s" % [a, of, "It stays with %s." % him(i) if d.heeded else "By breakfast it is gone."]
		"blames": return "%s holds %s to blame for %s's death.%s" % [a, b, n(e.who[2]), "" if d.right else " %s had no part in it." % b]
		"found_body": return "%s finds %s's body and calls the police." % [a, b]
		"debt_dies":
			if d.owed_to: return "%s owed %s %s. Nobody is left to ask for it." % [a, b, money(d.amt)]
			return "%s still owed %s. Nobody will see that now." % [a, money(d.amt)] if e.who.size() < 2 else "%s still owed %s %s. %s will not see it now." % [a, b, money(d.amt), b]
		"funeral":
			return "%s arranges %s's funeral. It costs %s. %s" % [a, b, money(d.amt), "%s left %s." % [b, money(d.left)] if d.left > 0 else "%s left nothing." % b]
		"buried": return "%s is buried. There is nobody at home to pay for it." % a
		"treated":
			return "%s gets patched up by %s at %s. The bill is %s%s." % [a, b, pl, money(d.amt), ", and %s cannot cover it" % he(i) if d.paid < d.amt else ""]
		"short_pay": return "%s cannot make payroll. %s gets %s of %s." % [cap(pl), a, money(d.amt), money(d.wage)]
		"laid_off": return "The city cannot pay everyone at %s any more, and lets %s go." % [pl, a] if w.places[e.place].kind in ["clinic", "police"] else "%s cannot pay everyone any more, and lets %s go." % [cap(pl), a]
		"quit": return "%s quits as %s at %s." % [a, d.role, pl]
		"fired": return "%s fires %s, who is in a cell and not at work." % [cap(pl), a]
		"hired": return "%s takes on %s as %s%s%s." % [cap(pl), a, d.role, ", in the place %s left" % n(d.after) if d.after >= 0 else "", ", police record and all" if d.record > 0 else ""]
		"plan":
			var why: String = {"debt": "%s needs %s and has stopped looking for an honest way to get it" % [a, money(d.need)], "fear": "%s is more afraid of the lender than of the law" % a,
				"spite": "%s needs %s, and %s has already turned %s down" % [a, money(d.need), pl, him(i)], "greed": "%s does not need the money. %s %s it" % [a, cap(he(i)), s(i, "wants", "want")]}[d.motive]
			return "%s. %s %s to %s %s." % [why, cap(he(i)) if d.motive != "greed" else a, s(i, "decides", "decide") if d.motive != "greed" else "decides", "rob" if d.mode == "holdup" else "break into", pl]
		"cased":
			return "%s spends a few minutes in %s, looking. %s%s" % [a, pl, "Nobody is behind the counter" if d.staff == 0 else "%d behind the counter" % d.staff, (", the guard." if d.staff == 1 else ", one of them a guard.") if d.guard else (", and an alarm by the door." if d.alarm else ", no alarm.")]
		"joined": return "%s asks %s to come in on it. %s says yes%s." % [a, b, b, ", being broke too" if d.broke else ""]
		"refused_job": return "%s asks %s to come in on it. %s says no, and now knows." % [a, b, b]
		"lent_gun": return "%s lends %s a %s." % [b, a, d.item]
		"no_loan_gun": return "%s asks to borrow %s's %s. %s says no." % [a, b, d.item, b]
		"stole_gun": return "%s takes %s's %s from the empty home." % [a, b, d.item]
		"street_gun": return "%s buys a %s with no receipt from %s for %s." % [a, d.item, b, money(d.amt)]
		"spotted_fake": return "%s sees that %s's gun is a fake." % [a, b]
		"note_refused": return "%s reads the note and says no. %s leaves with nothing." % [a, b]
		"bought_tool": return "%s buys a %s from %s at %s for %s." % [a, d.item, b, pl, money(d.amt)]
		"postponed": return "%s puts it off: %s." % [a, "nobody goes out in this storm" if d.why == "storm" else "an officer is on the street" if d.why == "police around" else "%s has not turned up" % names(d.missing)]
		"no_show": return "%s never turns up. %s goes ahead without %s." % [b, a, him(j)]
		"dropped":
			var end: String = {"gone": "has nothing left to rob there, and lets the idea go", "too risky": "does not like the odds, and lets the idea go", "no free hour": "cannot find an hour to do it, and lets the idea go", "ran out of time": "keeps putting it off until it is no longer a plan",
				"thought": "thinks better of it, and lets the idea go", "no tool": "has nothing left to break in with, and gives up", "never showed up": "does not turn up for %s own robbery" % his(i), "police around": "gives up after finding police on the street again", "partner missing": "will not do it alone, and gives up", "money turned up": "does not need to do it any more, and lets the idea go", "closed": "finds the door shut, and goes home", "dream": "wakes from a dream about it, and lets the idea go", "dead": "will not be robbing anyone now"}[d.why]
			return "%s %s." % [a, end]
		"holdup":
			var arm: String = {"": "with nothing in %s hands" % his(i), "pistol": "with a pistol", "shotgun": "with a shotgun", "fake gun": "with a fake gun that looks real", "bat": "with a baseball bat", "crowbar": "with a crowbar", "kitchen knife": "with a kitchen knife", "shock baton": "with a shock baton", "note": "with a note for the teller"}[d.tool]
			if d.get("power", "") != "": arm = "with no weapon, counting on %s" % Arms.POWERS[d.power]
			var crowd := ""
			if not d.others.is_empty(): crowd = " %s %s inside too." % [names(d.others), "is" if d.others.size() == 1 else "are"]
			return "%s %s into %s in %s, %s.%s%s" % [names(e.who), "walks" if e.who.size() == 1 else "walk", pl, "a mask" if e.who.size() == 1 else "masks", arm, " %s %s on shift." % [names(d.staff), "is" if d.staff.size() == 1 else "are"] if not d.staff.is_empty() else " The counter is empty.", crowd]
		"broke_in": return "%s %s the lock of %s%s." % [names(e.who), "forces" if e.who.size() == 1 else "force", pl, " with a %s" % d.tool if d.tool in ["crowbar", "bat"] else ""] + _secret(e)
		"alarm": return "%s presses the silent alarm." % a if d.silent else "The alarm goes off."
		"stalled": return "%s stalls, slow with the keys." % a
		"loot":
			var got := "%s %s off with %s" % [names(e.who), "makes" if e.who.size() == 1 else "make", money(d.amt)]
			if d.clerk >= 0: got = "%s hands over %s" % [n(d.clerk), money(d.amt)]
			return got + (". It is not enough." if d.amt < d.need else ".")
		"left_tool": return "The %s stays behind." % d.item
		"panicked": return "%s loses %s nerve and runs with nothing." % [a, his(i)]
		"interrupted": return "%s comes through the door, and they run." % n(e.who[-1]) if e.who.size() > 2 else "%s comes into view, and %s runs." % [n(e.who[-1]), a]
		"got_home": return "%s gets home and hides the bag. It holds %s." % [a, money(d.amt)]
		"recognised" when not d.get("right", true): return "%s is sure it was %s. It was somebody who looked like %s." % [a, b, him(e.who[1])]
		"recognised": return "%s sees who it is: %s%s." % [a, b, "" if d.sure > 0.7 else ", or thinks so"] if not d.masked else "%s knows who is under the mask: %s%s." % [a, b, "" if d.sure > 0.7 else ", or thinks so"]
		"put_together": return "%s tells %s about %s. %s remembers what %s asked %s to do." % [n(e.who[2]), a, at(d.target), a, b, him(i)]
		"discovered": return "%s opens up %s and finds the lock broken." % [a, pl]
		"called" when d.how == "mind": return "%s speaks straight into the minds at the police station. No phone rings." % a
		"called": return "%s calls the police%s." % [a, {"saw": ", having seen it from outside", "witness": ", having seen it happen", "victim": "", "found": "", "noise": " about a noise", "shot": " about a gunshot", "alarm bell": " about the bell", "power": ". They know, because of their power", "foresaw": " at once. They knew it was coming"}[d.how]]
		"arrived":
			return "%s gets there %s." % [a, ("%s after the call. %s %s not gone anywhere" % [_mins(d.minutes), names(d.down), "has" if d.down.size() == 1 else "have"] if not d.down.is_empty() else "while it is still going on" if not d.late else ("%s after the call, too late" % _mins(d.minutes)))]
		"chase": return "%s spots %s running and goes after %s." % [a, b, him(j)]
		"lost_chase": return "%s loses the runner in the %s, and never sees a face." % [a, d.sky if d.sky in ["fog", "storm"] else "streets"]
		"found_casing": return "%s finds a bullet casing on the floor." % a
		"found_tool": return "%s takes the robber's note as evidence." % a if d.item == "note" else "%s picks up the %s from the floor." % [a, d.item]
		"interviewed": return "%s takes a statement from %s." % [a, b]
		"named": return "%s gives the police a name: %s." % [a, b]
		"kept_quiet": return "%s tells the police about the %s, but not that it was %s." % [a, "killing" if d.killing else "robbery", b]
		"tipped": return "%s walks into the police station and names %s." % [a, b]
		"asked_shop": return "%s asks %s who %s the %s. %s" % [a, b, "borrowed" if d.get("lent", false) else "bought", d.item + (" it came from" if d.casing else ""), "%s remembers: %s." % [b, n(e.who[2])] if d.tells else "%s says %s cannot recall." % [b, he(j)]]
		"questioned": return "%s questions %s%s" % [a, b, {"named": ", who has been named.", "thought": ", because of a thought that would not leave." + ("" if d.guilty else " It was not %s." % him(j)), "dream": ", because of a dream." + ("" if d.guilty else " It was not %s." % him(j)), "rumor": ", who people are talking about." + ("" if d.guilty else " It was not %s." % him(j)), "looks": ", who fits the description." + ("" if d.guilty else " It was not %s." % him(j))}[d.basis]]
		"alibi":
			var how := " on the phone" if d.phone else ""
			if d.lie: return "%s swears%s that %s was at home with %s. It is a lie, and %s believes it." % [a, how, b, him(i), n(e.who[2])]
			return "%s was with %s at the time, %s, and says so%s." % [a, b, "on the street" if e.place < 0 else "at " + pl, how]
		"search_hit": return "%s searches %s home and finds the bag, with %s still in it." % [a, his(j), money(d.amt)]
		"recovered": return "%s goes back to %s." % [money(d.amt), pl]
		"confessed": return "%s cracks under %s's questions and admits it." % [a, b]
		"hunch": return "%s has no proof, and nobody can say where %s was. That will do.%s" % [a, b, "" if d.guilty else " %s did not do it." % b]
		"let_go": return "%s has nothing solid and leaves. %s did it." % [a, b] if d.guilty else "%s finds nothing on %s, who will remember being asked." % [a, b]
		"arrest": return "%s arrests %s%s." % [a, b, {"scene": " where %s lies" % he(j) if w.people[j].pro != 2 else " where they lie", "chase": " in the street" if e.place < 0 else " indoors", "search": "", "confession": "", "hunch": ""}[d.how]] + (" They live in the same house." if d.home else "")
		"gave_up": return "In the cells, %s gives up %s." % [a, b]
		"held_tongue": return "%s will not say who else was there." % a
		"jailed": return "%s gets %d days%s." % [a, d.days, ", because someone is dead" if d.killed else (", longer because someone was hurt" if d.hurt else "")]
		"left_alone": return "%s is left alone %s, with all of the rent." % [a, "at " + pl]
		"solved":
			var t := "%s is closed after %s." % [_case(d.victim, pl), "a day" if d.days <= 1 else "%d days" % d.days]
			if not d.wrong.is_empty(): t += " %s did not do it." % names(d.wrong)
			if not d.missed.is_empty(): t += " Nobody is looking for %s." % names(d.missed)
			return t
		"cold": return "Nobody new to ask. %s goes cold%s." % [_case(d.victim, pl), ", and %s calls %s to say so" % [a, names(d.told.slice(0, 3))] if not d.told.is_empty() else ""]
		"rent_short": return "The rent is %s%s. %s has %s." % [money(d.amt), ", both halves of it" if d.double else "", a, money(d.cash)]
		"guess": return "%s never saw a face, but the description fits %s: same %s." % [a, b, listed(d.looks.keys())]
		"rumor":
			if d.mask >= 0: return "%s tells %s who is under the mask: %s.%s" % [a, b, n(e.who[2]), "" if d.right else " It is not."]
			return "%s tells %s it was %s.%s%s" % [a, b, n(e.who[2]), "" if d.right else " It was not.", " %s does not want to believe it." % b if d.doubt else ""]
		"lie": return "%s, who was there, tells %s that %s %s." % [a, b, n(e.who[2]), "killed " + n(d.victim) if d.victim >= 0 else "robbed " + at(d.target)]
		"fired_rumor": return "%s fires %s over the talk%s." % [b, a, "" if d.right else ". %s did nothing" % cap(he(i))]
		"says_innocent": return "%s says %s was never there. %s has heard that before." % [a, he(i), b]
		"lets_them": return "%s knows %s did not do it, and says nothing." % [a, b]
		"owned_up": return "%s walks into the station and tells %s it was %s." % [a, b, him(i)] if e.who.size() < 3 else "%s walks into the station and tells %s it was %s, not %s." % [a, b, him(i), n(e.who[2])]
		"cleared": return "%s is let out after %s for something %s never did%s." % [a, "a night" if d.days <= 1 else "%d days" % d.days, he(i), "" if d.job else ". The job is gone"]
		"mask_up": return "%s has had enough of waiting for the police. %s %s a %s coat and covers %s face." % [a, cap(he(i)), s(i, "finds", "find"), d.coat, his(i)] if w.people[i].pro != 2 else "%s has had enough of waiting for the police. They find a %s coat and cover their face." % [a, d.coat]
		"mask_named": return "%s, describing a %s coat and a covered face, calls the stranger %s." % [a, d.coat, d.name]
		"anon_call": return "A call comes in from nobody: there is a body, and it is %s." % b if d.dead else "A call comes in from nobody: %s is on the ground, waiting to be collected." % b
		"suspects_mask": return "%s %s" % [a, {"home": "sees %s come in late and hurt, and wonders" % b, "clinic": "has seen a lot of falls, and %s did not fall" % b, "mark": "sees the same mark on %s that the masked stranger had" % b, "seen": "thinks the way the mask moves looks like %s" % b, "gear": "knows the gear: %s bought it over that very counter" % b}[d.how]] + "."
		"knows_mask": return "%s is sure now. It is %s under the mask." % [a, b]
		"mask_visit": return "%s, masked, is at %s's door in the dark, asking about %s.%s" % [a, b, n(d.victim) if d.victim >= 0 else at(d.target), "" if d.guilty else " %s had nothing to do with it." % b]
		"believed": return "%s believes %s, and goes." % [a, b]
		"gave_back": return "%s hands over the bag. %s is left in it." % [a, money(d.amt)]
		"left_on_step": return "%s leaves %s on the step of %s." % [a, money(d.amt), pl]
		"mask_down":
			if d.why == "killed": return "%s never meant for %s to die. %s will not wear the mask again." % [a, b, cap(he(i))]
			return "The police have someone else for it. %s beat %s for nothing, and is done with the mask." % [a, b] if d.why == "wrong" else "%s cannot do another night of this. The mask stays off." % a
		"escapes": return "%s climbs out of what is left of %s, and walks away. %d days were still to come." % [a, _building(e.place), d.left]
		"new_cell": return "%s is led away from the ruins, to a locked room at %s." % [a, _building(e.place)]
		"slips_away": return "%s finds %s, who runs for it and gets away." % [b, a]
		"taken_back": return "%s finds %s %s and takes them back to a cell, for the %d days that are left." % [a, b, "in the street" if e.place < 0 else "at home" if w.people[e.who[1]].home == e.place else "at " + _building(e.place), d.days]
		"released": return "%s walks out of the cells." % a
		"split": return "%s gives %s an even share: %s." % [a, b, money(d.cut)] if d.even else "%s gives %s what is left in the bag: %s." % [a, b, money(d.cut)]
		"shortchanged": return "%s gives %s %s out of %s and calls it fair. %s was there. %s knows what was in the bag." % [a, b, money(d.cut), money(d.total), b, cap(he(j))]
		"cut_out": return "%s never gets round to giving %s a share. %s takes it as being cheated." % [a, b, b]
	return ""


func _mins(m: int) -> String:
	return "moments" if m < 1 else ("a minute" if m == 1 else ("%d minutes" % m if m < 90 else "%d hours" % roundi(m / 60.0)))


const PARTS := {"head": "head", "body": "ribs", "arm": "arm", "leg": "leg"}


func _start(e: Dictionary, d: Dictionary) -> String:
	var a := n(e.who[0])
	var b := n(e.who[1])
	var j: int = e.who[1]
	var arm: String = ", with a %s in %s hand" % [d.tool, his(e.who[0])] if d.tool != "" else ""
	match d.over:
		"debt": return "%s finds %s %s and starts swinging." % [a, b, where(e.place, j)]
		"robbery": return "%s fights back." % b
		"arrest": return "%s will not go quietly, and turns on %s%s." % [a, b, arm]
		"stop": return "%s, masked, runs %s down%s." % [a, b, ". %s has a %s" % [b, d.tool] if d.tool != "" else ""]
		"day_out" when d.get("errand", false): return "%s drives over to %s for %s." % [a, d.town, d.get("for", "bricks")]
		"day_out": return "%s %s to %s for the day and spends %s there." % [a, "walks out of the city and over" if d.get("on_foot", false) else "drives over", d.town, money(d.spent)]
		"visit": return "It comes to blows between the masked %s and %s." % [a, b]
		"shakedown": return "%s goes over the counter after %s%s." % [a, b, arm]
		"showdown": return "It comes to blows between the masked %s and %s%s." % [a, b, " in the street" if e.place < 0 else ""]
		"snatch": return "%s will not be taken, and fights %s off." % [b, a]
		"rescue": return "%s and %s go at each other, with somebody's life in the next corner." % [a, b]
	return "%s finds %s %s and goes for %s%s." % [a, b, where(e.place, j), him(j), arm]


func _blow(e: Dictionary, d: Dictionary) -> String:
	var a := n(e.who[0])
	var b := n(e.who[1])
	var on: String = PARTS.get(d.part, "")
	var walls: int = d.get("through", []).filter(func(q): return q.n < 0).size()
	if (walls > 0 or d.has("out")) and d.move != "clash":
		var how: String = {"throw": "throws", "slam": "throws", "shove": "shoves", "strike": "hits", "smash": "hits", "tackle": "tackles", "takedown": "tackles"}.get(d.move, "sends")
		if d.has("out"):
			var way := "a hole in the wall" if walls == 0 else "a window" if d.through.filter(func(q): return q.n < 0)[-1].what == "window" else "the wall"
			return "%s %s %s out through %s. %s falls %d feet to the street." % [a, how, b, way, b, roundi(d.from_up * 3.281)]
		return "%s %s %s through %s." % [a, how, b, ("a window" if d.through.filter(func(q): return q.n < 0)[0].what == "window" else "a wall") if walls == 1 else "%d walls" % walls]
	match d.move:
		"fire": return "%s's fire catches %s." % [a, b]
		"breath": return "%s breathes fire over %s." % [a, b]
		"bolt": return "%s blasts %s in the %s." % [a, b, on]
		"spike": return "%s's quills stick in %s's %s." % [a, b, on]
		"slab": return "%s rips up the street and throws it into %s." % [a, b]
		"car": return "%s throws a car into %s." % [a, b]
		"wall": return "A wall comes down in %s's fight with %s." % [a, b]
		"block": return "%s blocks %s's punch%s." % [b, a, " and slides back %d feet" % roundi(d.metres * 3.281) if d.get("metres", 0.0) >= 0.9 else ""]
		"catch": return "%s catches %s's fist." % [b, a]
		"clash":
			var apart: String = " Both are thrown back." if d.get("metres", 0.0) >= 0.9 and d.has("back") else ""
			if d.with == "fists": return "%s and %s swing at the same moment, and their fists meet.%s" % [a, b, apart]
			return "%s and %s fire at each other, and the two powers meet. %s" % [a, b, "Neither gives way." + apart if d.winner < 0 else "%s's gets through." % n(d.winner)]
		"strike":
			if d.has("finisher"): return "%s finishes a chain of %d with %s to %s's %s%s" % [a, d.chain + 1, "a huge kick" if d.get("limb", "") == "kick" else "a huge punch", b, on, ". %s goes back %d feet." % [b, roundi(d.metres * 3.281)] if d.metres >= 0.9 else "."]
			if d.get("limb", "") == "kick": return "%s kicks %s in the %s." % [a, b, on]
			if d.get("lands", 0) == 2 and d.tool == "": return "%s and %s swing together. %s is hit in the %s." % [a, b, b, on]
			if d.get("speed", 0.0) >= 4.0 and d.tool == "": return "%s %s in and hits %s in the %s%s" % [a, "swoops" if d.get("aloft", false) else "runs", b, on, ". %s hits the %s." % [b, d.into] if d.into != "" else ". %s goes back %d feet." % [b, roundi(d.metres * 3.281)] if d.metres >= 0.9 else "."]
			if d.tool == "kitchen knife": return "%s cuts %s in the %s." % [a, b, on]
			if d.tool != "": return "%s hits %s in the %s with the %s." % [a, b, on, d.tool]
			return "%s hits %s in the %s." % [a, b, on]
		"dodge": return "%s gets out of %s's way." % [a, b]
		"shove": return "%s %s %s into the %s." % [a, "runs" if d.get("speed", 0.0) >= 4.0 else "shoves", b, d.into] if d.into != "" and d.hit else "%s runs %s back %d feet." % [a, b, roundi(d.metres * 3.281)] if d.hit and d.get("speed", 0.0) >= 4.0 else "%s shoves %s back." % [a, b] if d.hit else "%s shoves at %s, who does not move." % [a, b]
		"throw": return "%s throws %s into the %s." % [a, b, d.into] if d.get("into", "") != "" and d.hit else "%s throws %s down." % [a, b] if d.hit else "%s tries to throw %s, and cannot." % [a, b]
		"smash": return "%s breaks a %s over %s." % [a, d.thing, b] if d.broke else ("%s catches %s in the %s with a %s." % [a, b, on, d.thing] if d.hit else "%s swings a %s at %s and misses." % [a, d.thing, b])
		"hurl": return "%s throws a %s. It hits %s in the %s." % [a, d.thing, b, on] if d.hit else "%s throws a %s at %s and misses." % [a, d.thing, b]
		"clinch": return "%s has %s in %s %s." % [a, b, "an" if d.hold == "arm lock" else "a", d.hold] if d.hit else "%s grabs at %s and misses." % [a, b]
		"reverse": return "%s turns the hold around on %s." % [a, b] if d.hit else "%s fights for the hold. %s keeps it." % [a, b]
		"break_free": return "%s breaks out of the hold." % a if d.hit else "%s cannot get loose." % a
		"slam": return "%s slams %s into the %s." % [a, b, d.into] if d.into != "" else ("%s slams %s down." % [a, b] if d.hit else "%s tries to lift %s, and cannot." % [a, b])
		"takedown": return "%s takes %s to the ground." % [a, b] if d.hit else "%s goes for the legs, and %s stays up." % [a, b]
		"tackle": return "%s brings %s down from behind." % [a, b] if d.hit else "%s dives after %s and gets nothing." % [a, b]
		"pin": return "%s holds %s down." % [a, b]
		"grab": return "%s gets hold of %s." % [a, b] if d.hit else "%s grabs at %s and misses." % [a, b]
		"disarm": return "%s gets the %s away from %s." % [a, d.tool, b] if d.hit else "%s goes for the %s and cannot get it." % [a, d.tool]
		"draw": return "%s points the %s at %s." % [a, d.tool, b]
		"shoot": return "%s fires. It hits %s in the %s." % [a, b, on] if d.hit else "%s fires at %s and misses." % [a, b]
		"flee": return "%s gets free of %s." % [a, b] if d.hit else "%s tries to run, and cannot get past %s." % [a, b]
	return "%s has had enough." % a


func _fight_move(e: Dictionary, d: Dictionary) -> String:
	var a := n(e.who[0])
	match d.what:
		"pant": return "%s stays down, panting." % n(e.who[0])
		"up": return "%s gets back up." % a
		"door": return "%s slams the door behind them." % a
		"topple": return "%s pulls a %s over behind them." % [a, d.thing]
		"cornered": return "%s has nowhere left to run, and turns around." % a
		"shout": return "%s shouts for help." % a
		"help": return "%s runs over." % n(d.who)
		"take": return "%s snatches up a %s." % [a, d.thing]
	return "%s keeps moving." % a


func _fight(e: Dictionary, d: Dictionary) -> String:
	if d.winner < 0:
		return "It ends there, with nothing settled between %s and %s." % [n(e.who[0]), n(e.who[1])]
	var x := n(d.winner)
	var y := n(d.loser)
	var harm: int = maxi(d.hurt, d.state)
	var bad := "badly hurt" if harm >= 45 else ("hurt" if harm >= 25 else ("bruised" if harm >= 8 else "more shaken than hurt"))
	match d.how:
		"dead": return "%s is still standing. %s is not." % [x, y]
		"gave_up": return "%s gives up, %s. %s lets go." % [y, bad, x] if d.over != "arrest" else "%s gives up, %s." % [y, bad]
		"fled": return "%s breaks away from %s, %s." % [y, x, bad]
		"pinned": return "%s has %s on the ground, %s." % [x, y, bad]
		"down": return "%s goes down and does not get up, %s. %s stops." % [y, bad, x]
		"held": return "%s cannot move, %s. %s has won." % [y, bad, x]
		"sent_away": return "%s is gone, %s. %s has won." % [y, bad, x]
		"made_point": return "%s stops there. %s is %s." % [x, y, bad]
	return "Neither has anything left. %s has the worse of it, %s." % [y, bad]


func _killed(e: Dictionary, d: Dictionary) -> String:
	var a := n(e.who[0])
	var b := n(e.who[1])
	if d.over == "poison": return "%s dies %s. The poison came from %s." % [a, where(e.place, e.who[0]), b]
	if d.tool == "rubble": return "%s dies when %s comes down." % [a, _building(e.place)]
	if d.over == "accident": return "%s dies in the road, hit by %s's car." % [a, b]
	return ("%s dies %s. %s" % [a, where(e.place, e.who[0]), _how_killed(e, d, b, him(e.who[0]))]).strip_edges()


## What did it, read from the event that killed them. Where nothing fits, it says only who.
func _how_killed(e: Dictionary, d: Dictionary, b: String, them: String) -> String:
	var tool: String = {"pistol": "%s shot %s." % [b, them], "kitchen knife": "%s had the knife." % b, "shotgun": "%s shot %s." % [b, them], "bat": "%s had the bat." % b, "fake gun": "%s had a fake gun to hit with." % b, "crowbar": "%s had the crowbar." % b, "car": "%s threw a car, and it hit %s." % [b, them]}.get(d.tool, "")
	if tool != "": return tool
	var c: Dictionary = w.events[e.causes[0]] if not e.causes.is_empty() else {"kind": "", "d": {}}
	if d.over == "fire": return "%s set %s on fire." % [b, them]
	if d.over == "blaze": return "The fire %s started killed %s." % [b, them]
	if c.d.get("fall", 0.0) > 0.0: return "It was the fall, in the fight with %s." % b
	if c.d.has("power"): return "%s's power did it." % b
	if c.d.get("thing", "") is String and c.d.get("thing", "") != "": return "%s hit %s with a %s." % [b, them, c.d.thing]
	if c.kind != "blow": return "%s did it." % b
	if not c.d.get("through", []).is_empty(): return "%s threw %s through a %s." % [b, them, c.d.through[0].what]
	if c.d.get("into", "") in ["wall", "tree", "lamp post"]: return "%s threw %s into a %s." % [b, them, c.d.into]
	if c.d.get("tool", "") != "" or c.d.has("thing") or c.d.move in ["gadget", "drop", "shoot", "hurl", "slam"]: return "%s did it." % b
	return "%s did it with bare hands." % b


func _where(d: Dictionary, place: int) -> String:
	return "to the car" if d.get("car", -1) >= 0 else "at " + at(place)


func _crime(id: int) -> String:
	if id < 0: return ""
	var plan: Dictionary = w.plans[id]
	return n(plan.killed[0]) if plan.mode == "killing" else at(plan.target)


func _case(victim: int, pl: String) -> String:
	return "%s's killing" % n(victim) if victim >= 0 else "The %s case" % pl.trim_prefix("the ")


func _secret(e: Dictionary) -> String:
	return " Nobody sees." if e.seen.is_empty() else ""


func cap(t: String) -> String:
	return t[0].to_upper() + t.substr(1)


# ---- why

## The straight line from an event back to its first cause, newest first.
func why(id: int) -> Array:
	var out := [id]
	while not w.events[id].causes.is_empty():
		id = w.events[id].causes[0]
		out.append(id)
	return out


## Every event that had a part in it, oldest first.
func roots(id: int) -> Array:
	var seen := {}
	var stack := [id]
	var out := []
	while not stack.is_empty():
		var x: int = stack.pop_back()
		if seen.has(x): continue
		seen[x] = true
		if w.events[x].causes.is_empty(): out.append(x)
		stack.append_array(w.events[x].causes)
	return out


## Shoves and misses. Real, but too small to print in a story.
func minor(e: Dictionary) -> bool:
	return e.kind in ["visit", "day_out"] or e.kind == "visit_over" and not e.d.scared or e.kind in ["fight_move", "react", "brake"] or e.kind == "blow" and e.d.small


# ---- one robbery as a story

## Everything that led to this plan, and everything that came of it, in order.
## `after` is the start of any later robbery it helped cause.
func chain(plan: Dictionary) -> Dictionary:
	var inside := {}
	var stack: Array = [plan.ev]
	while not stack.is_empty():
		var id: int = stack.pop_back()
		if inside.has(id): continue
		inside[id] = true
		stack.append_array(w.events[id].causes)
	var after := []
	for e in w.events:
		if e.id <= plan.ev or inside.has(e.id): continue
		for c in e.causes:
			if inside.has(c) and c >= plan.ev:
				if e.kind == "plan": after.append(e.id)
				else: inside[e.id] = true
				break
	for id in inside.keys():     # a masked stranger needs an introduction
		if w.events[id].kind in ["mask_visit", "mask_down"] or w.events[id].kind == "fight" and w.events[id].d.over == "stop":
			for x in w.personas:
				if x.wearer == w.events[id].who[0]: inside[x.ev] = true
	var ids := inside.keys().filter(func(id): return not minor(w.events[id]))
	ids.sort()
	return {"ids": ids, "after": after}


func title(plan: Dictionary) -> String:
	if plan.mode == "killing": return "The death of %s" % n(plan.killed[0])
	var lead := n(plan.leader)
	var pl := at(plan.target)
	if plan.step == "dropped": return "The robbery %s never did" % lead
	if plan.loot_ev < 0: return "%s leaves %s with nothing" % [lead, pl]
	return "%s and %s from %s" % [lead, money(plan.loot), pl]


func about(id: int) -> String:
	var p = w.people[id]
	var t := []
	for k in [["temper", "quick-tempered", "calm"], ["honesty", "honest", "light-fingered"], ["nerve", "steady", "easily scared"], ["greed", "greedy", "generous"], ["loyalty", "loyal", "loyal to nobody"]]:
		var v: float = p.get(k[0])
		if v > 0.7: t.append(k[1])
		elif v < 0.3: t.append(k[2])
	return "%s, %d. %s%s." % [p.name, p.age, cap(p.began), "; " + ", ".join(t.slice(0, 3)) if not t.is_empty() else ""]


func full_log() -> String:
	var out := "Seed %d\n\n%s\n" % [w.seed_used, w.map.picture()]
	for p in w.people:
		out += about(p.id) + "\n"
	var day := -1
	for e in w.events:
		if minor(e):
			continue
		if e.t / w.DAY != day:
			day = e.t / w.DAY
			out += "\nDAY %d\n" % (day + 1)
		out += "%10s  %s\n" % [clock(e.t), line(e)]
	return out
