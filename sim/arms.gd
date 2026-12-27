extends RefCounted
## What people arm themselves with, in one place for the city, the fights and whoever draws them.

const GUNS := ["pistol", "shotgun"]                  # these fire
const WEAPONS := ["shotgun", "pistol", "crowbar", "bat", "kitchen knife", "fake gun"]     # what can be had in a hand in a fight; a note cannot
## How hard each is to say no to across a counter. A fake gun looks like the real thing until somebody spots it.
const THREAT := {"shotgun": 0.7, "power": 0.6, "pistol": 0.55, "fake gun": 0.5, "crowbar": 0.32, "bat": 0.3, "kitchen knife": 0.3, "note": 0.18, "": 0.0}
## The powers that threaten somebody by themselves, so that nothing needs to be carried.
const POWERS := {"strength": "great strength", "angry_strength": "great strength", "fire": "fire", "body_fire": "a body on fire", "heat_eyes": "burning eyes",
	"strange_fire": "strange fire", "force_blast": "a force blast", "lightning": "lightning", "spikes": "spikes", "stretch": "stretching limbs"}
