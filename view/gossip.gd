class_name Gossip
extends RefCounted
## What two neighbours say to each other while nothing is happening. Only what is so, and only what the speaker could
## have heard: something they saw or were in the know about, or, a few hours on, what the whole street can see.

const PUBLIC := ["arrest", "jailed", "death", "collapse", "fire_starts", "fight_start", "holdup", "broke_in", "loot"]
const ANSWERS := {
	"arrest": ["About time.", "Did they go quietly?", "I'd never have thought it."],
	"jailed": ["That's the last of them for a while.", "Good.", "I wouldn't swap places."],
	"death": ["No. When?", "I only just saw them.", "What is happening to this town?"],
	"collapse": ["With people in it?", "I felt it from here.", "That was a good building."],
	"fire_starts": ["I smelt the smoke.", "Is everybody out?", "That could have been us."],
	"fight_start": ["Who started it?", "I'd have stayed well clear.", "Those two again?"],
	"holdup": ["In broad daylight?", "Was anybody hurt?", "I'd have handed it all over."],
	"broke_in": ["They want better locks.", "Did anyone see?", "That makes me nervous."],
	"loot": ["Again?", "Who did it, does anyone know?", "Nobody's safe."]}


## Two lines, or none when there is nothing to pass on: [{who, words, weight, thought, loud}].
static func between(w, story, voices, a, b, told: Dictionary) -> Array:
	for i in range(w.events.size() - 1, -1, -1):
		var e: Dictionary = w.events[i]
		if w.tick - e.t > w.DAY * 3: break
		if e.kind not in PUBLIC or told.has(i) or a.id in e.who or b.id in e.who: continue
		if not (voices and voices.knows(a, e)) and w.tick - e.t < w.DAY / 4: continue
		var words := _news(w, story, e)
		if words == "": continue
		told[i] = true
		var back: Array = ANSWERS[e.kind]
		return [_line(a.id, words), _line(b.id, back[absi(hash([i, b.id])) % back.size()])]
	return []


static func _news(w, story, e: Dictionary) -> String:
	var place := ""
	if e.place >= 0 and w.places[e.place].kind not in ["home", "park"]: place = w.places[e.place].name
	var first: String = w.people[e.who[0]].name.get_slice(" ", 0) if not e.who.is_empty() else ""
	match e.kind:
		"arrest": return "They've arrested %s." % w.people[e.who[-1]].name.get_slice(" ", 0) if e.who.size() > 1 else ""
		"jailed": return "%s's been sent to jail." % first if first != "" else ""
		"death": return "Did you hear? %s is dead." % first if first != "" and w.people[e.who[0]].status == "dead" else ""
		"collapse": return "Did you hear? %s came down." % story.cap(place) if place != "" else "A whole building came down."
		"fire_starts": return "There was a fire at %s." % place if place != "" else "There's been a house on fire."
		"fight_start": return "%s and %s had a fight." % [first, w.people[e.who[1]].name.get_slice(" ", 0)] if e.who.size() > 1 else ""
		"holdup": return "Somebody held up %s." % place if place != "" else ""
		"broke_in": return "Somebody broke into %s." % place if place != "" else ""
		"loot": return "%s got robbed." % story.cap(place) if place != "" else ""
	return ""


static func _line(who: int, words: String) -> Dictionary:
	return {"who": who, "words": words, "weight": 1, "thought": false, "loud": false}
