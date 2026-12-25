class_name PowerTouch
extends RefCounted
## What a power that throws nothing looks like: how the one who has it stands, what passes over, and how it takes hold.
## Make one with of(), then go() at the moment it goes over, and landed() if it really got through. tick() moves it.
## What it did is told by the body of the one it was done to, and that depends on the effect, not on the power.

const DUST := Vector3(0.075, 0.075, 0.075)
const PETAL := Vector3(0.17, 0.02, 0.12)
const SHARD := Vector3(0.045, 0.045, 0.2)
const BALL := Vector3(0.13, 0.13, 0.13)
const PUFF := Vector3(0.34, 0.3, 0.34)

## stance: see STANCES. from: hand, head, mouth, eyes, body, ground or sky. way: stream, draw (towards the one who has the power),
## fall, cloud, strings, flock (small animals, bit is how large) or none.
## with: something of its own: shadow, copies, double or swing.
const LOOKS := {
	# minds
	"mind_control": {"stance": "puppet", "way": "strings", "colours": ["#c77dff", "#8f4fe0"]},
	"possession": {"stance": "temple", "from": "head", "way": "stream", "colours": ["#c9a8ff", "#8f6ae0", "#efe2ff"], "bit": DUST, "glow": 0.5},
	"hypnosis": {"stance": "swing", "way": "none", "with": "swing"},
	"fear": {"stance": "loom", "way": "none", "with": "shadow"},
	"illusions": {"stance": "open", "way": "none", "with": "copies", "colours": ["#ff7ad9", "#6fe3ff", "#b58cff"]},
	"holograms": {"stance": "open", "way": "none", "with": "copies", "colours": ["#5fe0ff", "#7af0ff", "#3ab8e8"]},
	"confusion": {"stance": "temple", "way": "none", "with": "double", "colours": ["#ffb35a", "#7a8cff"]},
	"charm_people": {"stance": "open", "from": "body", "way": "stream", "colours": ["#ff9fc6", "#ffc4dc", "#ff7aa8"], "bit": PETAL},
	"love": {"stance": "open", "from": "body", "way": "stream", "colours": ["#ff5a7d", "#ff9fb4", "#ffd3dc"], "bit": PETAL},
	"beauty": {"stance": "proud", "way": "stream", "from": "body", "colours": ["#ffe3a8", "#ffc4dc", "#ffffff"], "bit": PETAL},
	"scent_charm": {"stance": "open", "from": "body", "way": "cloud", "colours": ["#f3a6d8", "#ffcdea", "#e58cc6"]},
	"emotions": {"stance": "temple", "from": "head", "way": "stream", "colours": ["#ff6a5a", "#ffd23a", "#5ab4ff", "#7ee08a"], "bit": BALL, "glow": 0.3, "round": true},
	"empathy": {"stance": "heart", "from": "body", "way": "stream", "colours": ["#7ee0c8", "#bff5e6", "#ffd9a0"], "bit": BALL, "glow": 0.3, "round": true},
	"calm_touch": {"stance": "palms_down", "way": "fall", "colours": ["#dff3ff", "#a9d8f5", "#ffffff"], "bit": DUST, "glow": 0.3},
	"courage": {"stance": "proud", "way": "none"},
	"sleep_touch": {"stance": "palms_down", "way": "fall", "colours": ["#8fa4ff", "#c3ceff", "#ffe9a8"], "bit": DUST, "glow": 0.6},
	"dreams": {"stance": "temple", "way": "fall", "colours": ["#b79cff", "#7fd4ff", "#ffd0f0"], "bit": DUST, "glow": 0.6},
	"despair": {"stance": "loom", "way": "fall", "colours": ["#39424f", "#59646f", "#2a3038"], "bit": SHARD},
	"laughter": {"stance": "laugh", "way": "none", "makes": "laugh"},
	"command_voice": {"stance": "shout", "from": "mouth", "way": "stream", "colours": ["#ffd75a", "#fff0b8"], "bit": SHARD, "glow": 0.5},
	"word_power": {"stance": "shout", "from": "mouth", "way": "stream", "colours": ["#ffffff", "#ffe08a"], "bit": SHARD, "glow": 0.8},
	"true_names": {"stance": "shout", "from": "mouth", "way": "stream", "colours": ["#9fe8c0", "#e0fff0"], "bit": SHARD, "glow": 0.6},
	"song": {"stance": "sing", "from": "mouth", "way": "stream", "colours": ["#7fe0ff", "#ffb3e6", "#fff2a8"], "bit": BALL, "glow": 0.4, "round": true},
	"mermaid": {"stance": "sing", "from": "mouth", "way": "stream", "colours": ["#4fd0c8", "#a8f0e4", "#e8fffb"], "bit": BALL, "glow": 0.3, "round": true},
	"voice_copy": {"stance": "shout", "way": "none"}, "liar": {"stance": "open", "way": "none"}, "leader": {"stance": "proud", "way": "none"}, "languages": {"stance": "open", "way": "none"},
	"quick_thinking": {"stance": "temple", "way": "none"}, "taunt": {"stance": "beckon", "way": "none"}, "rumors": {"stance": "open", "way": "none"},
	"dance": {"stance": "dance", "way": "none", "makes": "dance"},
	# time
	"time": {"stance": "stop", "way": "stream", "colours": ["#ffcf5a", "#7fd8ff", "#ffffff"], "bit": SHARD, "glow": 0.6, "from": "hand"},
	"time_loop": {"stance": "stop", "way": "stream", "colours": ["#ffcf5a", "#ff9a3a"], "bit": SHARD, "glow": 0.6, "from": "hand"},
	"haste_others": {"stance": "point", "way": "stream", "colours": ["#c08a4a", "#8a5a34", "#e0b070"], "bit": DUST, "from": "hand"},
	"age": {"stance": "point", "way": "stream", "colours": ["#b8a890", "#8f8270", "#d9ccb4"], "bit": DUST, "from": "hand"},
	"seasons": {"stance": "raise", "way": "fall", "colours": ["#e0842e", "#c9502a", "#e8b83a"], "bit": PETAL},
	# life and death
	"death_touch": {"stance": "point", "way": "stream", "from": "hand", "colours": ["#1c1a22", "#3a3346", "#5a6a4a"], "bit": DUST},
	"poison_touch": {"stance": "point", "way": "stream", "from": "hand", "colours": ["#8fd13a", "#5f9a2a", "#c3f06a"], "bit": BALL, "round": true},
	"drain": {"stance": "pull", "way": "none"}, "drain_life": {"stance": "pull", "way": "none"},
	"soul": {"stance": "pull", "way": "none"}, "hunger": {"stance": "pull", "way": "none"},
	"blood": {"stance": "point", "way": "stream", "from": "hand", "colours": ["#c81e3a", "#8f1428", "#ff4a5a"], "bit": BALL, "round": true},
	"infect": {"stance": "point", "way": "cloud", "colours": ["#9cc75a", "#6f9a3a"], "from": "mouth"},
	"trap_spirit": {"stance": "pull", "way": "stream", "from": "hand", "colours": ["#d8f0ff", "#8fc4f0"], "bit": DUST, "glow": 0.5},
	"freeze_body": {"stance": "stop", "way": "none"},
	# clouds and what gets into the eyes
	"stench": {"stance": "open", "from": "body", "way": "cloud", "colours": ["#a8a03a", "#7f7a2a", "#c4bc5a"]},
	"mushrooms": {"stance": "open", "from": "body", "way": "cloud", "colours": ["#d98a5a", "#f0c49a", "#b0603a"]},
	"smoke_cloud": {"stance": "raise", "from": "hand", "way": "cloud", "colours": ["#6d7078", "#8d9098", "#4d5058"]},
	"body_smoke": {"stance": "raise", "from": "body", "way": "cloud", "colours": ["#6d7078", "#8d9098", "#4d5058"]},
	"potions": {"stance": "point", "from": "hand", "way": "cloud", "colours": ["#a86be0", "#6fd0a0", "#e08ad0"]},
	"ash": {"stance": "point", "from": "hand", "way": "cloud", "colours": ["#6a6662", "#8a8682", "#4c4946"]},
	"fog": {"stance": "raise", "from": "body", "way": "cloud", "colours": ["#e4ecf0", "#cbd6dc", "#f4f8fa"]},
	"sand": {"stance": "point", "from": "hand", "way": "stream", "colours": ["#dcc08a", "#e8d0a0", "#c9ac75"], "bit": DUST},
	"body_sand": {"stance": "point", "from": "hand", "way": "stream", "colours": ["#dcc08a", "#e8d0a0", "#c9ac75"], "bit": DUST},
	"ink": {"stance": "point", "from": "hand", "way": "stream", "colours": ["#14131c", "#2a2836"], "bit": BALL, "round": true},
	"like_octopus": {"stance": "point", "from": "mouth", "way": "stream", "colours": ["#14131c", "#2a2836"], "bit": BALL, "round": true},
	"paint": {"stance": "point", "from": "hand", "way": "stream", "colours": ["#f04a5a", "#3aa0f0", "#ffd23a", "#4fc46a"], "bit": BALL, "round": true},
	"glow": {"stance": "open", "from": "body", "way": "stream", "colours": ["#fffbe0", "#fff0a8"], "bit": DUST, "glow": 1.5},
	"bubbles": {"stance": "point", "from": "hand", "way": "stream", "colours": ["#d8f4ff", "#a8e0ff", "#ffd8f4"], "bit": Vector3(0.16, 0.16, 0.16), "glow": 0.2, "round": true},
	"fairy": {"stance": "point", "from": "hand", "way": "fall", "colours": ["#ffe98a", "#c8ffd0", "#ffc4f0"], "bit": DUST, "glow": 0.9},
	"like_moth": {"stance": "open", "from": "body", "way": "fall", "colours": ["#c9b48f", "#e6d8b8", "#a58e68"], "bit": DUST},
	"plants": {"stance": "raise", "from": "hand", "way": "cloud", "colours": ["#f0dc6a", "#d8c24a", "#fff2a8"]},
	# what frightens because of how it looks
	"ghost": {"stance": "loom", "way": "none"}, "demon": {"stance": "loom", "way": "none"}, "skeleton": {"stance": "loom", "way": "none"}, "sea_monster": {"stance": "loom", "way": "none"}, "werewolf": {"stance": "loom", "way": "none"},
	"like_dog": {"stance": "loom", "way": "none"}, "like_bear": {"stance": "loom", "way": "none"}, "like_ape": {"stance": "loom", "way": "none"}, "like_dinosaur": {"stance": "loom", "way": "none"}, "inner_beast": {"stance": "loom", "way": "none"},
	"wake_dead": {"stance": "raise", "way": "none"}, "big_spirit": {"stance": "loom", "way": "none"}, "gorgon": {"stance": "stare", "way": "none"},
	# minds, chance and what people can do
	"memories": {"stance": "temple", "from": "head", "way": "stream", "colours": ["#bfe0ff", "#e8f4ff", "#8fb8e8"], "bit": Vector3(0.14, 0.1, 0.015)},
	"forgettable": {"stance": "open", "from": "body", "way": "fall", "colours": ["#c4ccd4", "#9aa4b0"], "bit": DUST},
	"take_knowledge": {"stance": "pull", "from": "head", "way": "draw", "colours": ["#ffe9a8", "#ffd05a", "#fff6da"], "bit": Vector3(0.14, 0.1, 0.015)},
	"take_senses": {"stance": "stop", "way": "stream", "colours": ["#2a2836", "#6a5f8a"], "bit": DUST},
	"send_image": {"stance": "temple", "way": "none", "with": "copies", "colours": ["#9fd0ff", "#c8b0ff", "#ffd0e8"]},
	"game_world": {"stance": "point", "way": "stream", "colours": ["#46e07a", "#ff4ac0", "#4ac8ff"], "bit": Vector3(0.12, 0.12, 0.12), "glow": 0.3},
	"stories": {"stance": "open", "way": "stream", "colours": ["#f6ecd0", "#e4d3a4"], "bit": Vector3(0.15, 0.2, 0.01)},
	"drawings": {"stance": "point", "way": "stream", "colours": ["#22232c", "#f04a5a", "#3aa0f0"], "bit": Vector3(0.03, 0.03, 0.2)},
	"tattoos": {"stance": "point", "way": "stream", "colours": ["#1f3a5a", "#2f6a7a", "#16202e"], "bit": Vector3(0.03, 0.03, 0.2)},
	"belief": {"stance": "raise", "from": "body", "way": "stream", "colours": ["#fff0b0", "#ffd86a"], "bit": DUST, "glow": 0.3},
	"godlike": {"stance": "raise", "from": "body", "way": "stream", "colours": ["#ffe9a0", "#ffffff", "#ffc93a"], "bit": SHARD, "glow": 0.4},
	"bargains": {"stance": "beckon", "way": "stream", "colours": ["#c81e3a", "#3a1220", "#ffb03a"], "bit": Vector3(0.14, 0.2, 0.012)},
	"corrupt": {"stance": "beckon", "way": "cloud", "colours": ["#2a1836", "#4a2358", "#120a18"]},
	"order_chaos": {"stance": "raise", "way": "stream", "colours": ["#ffffff", "#16161c"], "bit": Vector3(0.12, 0.12, 0.12)},
	"colors": {"stance": "raise", "way": "stream", "colours": ["#f0403a", "#ff9a2a", "#ffe03a", "#46c85a", "#3a90f0", "#9a5ae0"], "bit": BALL, "round": true, "glow": 0.1},
	"moon": {"stance": "raise", "way": "fall", "colours": ["#dfe8ff", "#aebfe8"], "bit": DUST, "glow": 0.4},
	"battle_mind": {"stance": "point", "way": "none"}, "fast_learner": {"stance": "point", "way": "none"}, "perfect_aim": {"stance": "point", "way": "none"}, "sword_master": {"stance": "point", "way": "none"},
	"reflexes": {"stance": "point", "way": "none"}, "luck": {"stance": "open", "way": "none"}, "no_pain": {"stance": "proud", "way": "none"}, "beast_partner": {"stance": "point", "way": "none"},
	"karma": {"stance": "stop", "way": "none"}, "sacrifice": {"stance": "heart", "way": "stream", "from": "body", "colours": ["#c81e3a", "#8f1428"], "bit": BALL, "round": true},
	"take_wounds": {"stance": "palms_down", "way": "none"},
	"cleanse": {"stance": "raise", "way": "fall", "colours": ["#ffffff", "#c8f0ff"], "bit": DUST},
	"drive_out": {"stance": "stop", "way": "stream", "colours": ["#ffffff", "#ffe9a0"], "bit": SHARD, "glow": 0.3},
	"blessings": {"stance": "raise", "way": "fall", "colours": ["#fff0b0", "#ffffff"], "bit": PETAL},
	"mind_shield": {"stance": "temple", "from": "head", "way": "stream", "colours": ["#8fb8ff", "#5a86e0"], "bit": SHARD},
	"magicproof": {"stance": "stop", "way": "stream", "colours": ["#9aa4b0", "#d0d6dc"], "bit": SHARD}, "turn_back": {"stance": "stop", "way": "stream", "colours": ["#9fd8ff", "#e0f4ff"], "bit": SHARD},
	"own_ground": {"stance": "palms_down", "from": "body", "way": "stream", "colours": ["#c98a4a", "#8a5a34"], "bit": SHARD},
	"swap_powers": {"stance": "pull", "way": "none"},
	"merge": {"stance": "pull", "way": "none"}, "random_power": {"stance": "pull", "way": "none"}, "body_swap": {"stance": "pull", "way": "none"},
	"curses": {"stance": "point", "way": "none"},
	"spells": {"stance": "point", "way": "stream", "colours": ["#b06aff", "#ffd86a", "#6ac8ff"], "bit": SHARD, "glow": 0.3},
	"reality": {"stance": "stop", "way": "stream", "colours": ["#ff5ab0", "#5ae0ff", "#fff05a"], "bit": Vector3(0.13, 0.13, 0.13)},
	"wishes": {"stance": "raise", "way": "stream", "colours": ["#ffe06a", "#ffffff"], "bit": SHARD, "glow": 0.3}, "genie": {"stance": "raise", "way": "stream", "colours": ["#6ad0ff", "#3a80e0", "#ffd86a"], "bit": DUST},
	# animals sent at somebody
	"animals": {"stance": "raise", "from": "sky", "way": "flock", "colours": ["#2a2a30", "#5a5048", "#d8d4cc"]}, "nature": {"stance": "raise", "from": "sky", "way": "flock", "colours": ["#8a6a3a", "#5a7a3a", "#d8c8a0"]},
	"like_bird": {"stance": "raise", "from": "sky", "way": "flock", "colours": ["#8a5a34", "#e8dcc4"]}, "like_bat": {"stance": "raise", "from": "sky", "way": "flock", "colours": ["#2d2533", "#4b3a53"]},
	"shared_eyes": {"stance": "raise", "from": "sky", "way": "flock", "colours": ["#2a2a30", "#5a5048"]}, "like_bee": {"stance": "point", "from": "body", "way": "flock", "colours": ["#f2c230", "#2a2420"], "bit": 0.3},
	"like_ant": {"stance": "point", "from": "ground", "way": "flock", "colours": ["#6b2f20", "#3a1810"], "bit": 0.3}, "body_swarm": {"stance": "point", "from": "body", "way": "flock", "colours": ["#2a2420", "#8a6618"], "bit": 0.3},
	"like_squirrel": {"stance": "point", "from": "ground", "way": "flock", "colours": ["#b5602a", "#c4703a"], "bit": 0.7},
	# what breaks, melts or changes things
	"dust_touch": {"stance": "point", "way": "stream", "colours": ["#a89c88", "#857a68", "#cfc4ae"], "bit": DUST},
	"melt": {"stance": "point", "way": "stream", "colours": ["#ff7a2a", "#c8c8d0", "#8a8a96"], "bit": BALL, "round": true},
	"transmute": {"stance": "point", "way": "stream", "colours": ["#ffd23a", "#b8c0c8", "#c47a3a"], "bit": Vector3(0.11, 0.11, 0.11)},
	"erase": {"stance": "stop", "way": "stream", "colours": ["#ffffff", "#e8e8f0"], "bit": Vector3(0.13, 0.13, 0.13)},
	"void": {"stance": "stop", "way": "draw", "colours": ["#2a1640", "#050308", "#5a2a8a"], "bit": SHARD},
	"crushing": {"stance": "crush", "way": "none"}, "weak_points": {"stance": "point", "way": "none"}, "limits": {"stance": "point", "way": "none"}, "numbers": {"stance": "temple", "way": "none"},
	"shrink_things": {"stance": "point", "way": "draw", "colours": ["#ff6ac0", "#ffb0e0"], "bit": BALL, "round": true},
	"nanobots": {"stance": "point", "way": "stream", "colours": ["#9aa6b2", "#3a444e", "#5ae0ff"], "bit": Vector3(0.05, 0.05, 0.05)},
	"escape": {"stance": "point", "way": "none"}, "doors": {"stance": "point", "way": "none"}, "copy_things": {"stance": "point", "way": "none"}, "silent": {"stance": "palms_down", "way": "none"},
	"disaster": {"stance": "raise", "way": "none"}, "earth": {"stance": "palms_down", "way": "none"}, "gravity": {"stance": "crush", "way": "none"}, "friction": {"stance": "palms_down", "way": "none"},
	"grow_things": {"stance": "raise", "from": "ground", "way": "stream", "colours": ["#5aa03a", "#8ac85a", "#3a7028"], "bit": PETAL},
	"flesh": {"stance": "crush", "way": "none"}, "sickness": {"stance": "point", "way": "none"},
	"garbage": {"stance": "raise", "from": "ground", "way": "stream", "colours": ["#6a7a5a", "#8a5a3a", "#c8c8d0", "#4a7aa0"], "bit": Vector3(0.14, 0.12, 0.13)},
	"detach": {"stance": "point", "way": "none"}, "hidden_pocket": {"stance": "point", "way": "none"}, "toys": {"stance": "point", "way": "none"}, "alive_things": {"stance": "puppet", "way": "strings", "colours": ["#ffe08a", "#ffc040"]}, "puppets": {"stance": "puppet", "way": "strings", "colours": ["#d8c8a8", "#a8906a"]},
	"teleport": {"stance": "stop", "way": "none"}, "phase": {"stance": "stop", "way": "none"}, "swap_places": {"stance": "stop", "way": "none"}, "banish": {"stance": "stop", "way": "none"}, "summon": {"stance": "raise", "way": "none"},
	"shed_skin": {"stance": "open", "way": "none", "with": "copies", "colours": ["#d8c8a0", "#c0b080", "#e8dcc0"]}, "doubles": {"stance": "open", "way": "none", "with": "copies", "colours": ["#8fd0ff", "#ffffff", "#b0c8e0"]},
	"bend_space": {"stance": "crush", "way": "none", "with": "double", "colours": ["#8f7aff", "#5ae0d0"]}, "sound": {"stance": "shout", "way": "none", "with": "double", "colours": ["#9fe0ff", "#ffffff"]},
	"mummy": {"stance": "loom", "way": "cloud", "colours": ["#d8c89a", "#b8a878"]}, "vampire": {"stance": "stare", "way": "none"},
	# other people's powers
	"block_power": {"stance": "stop", "way": "stream", "from": "hand", "colours": ["#7d8794", "#a9b2bd", "#4d5560"], "bit": SHARD},
	"copy_power": {"stance": "pull", "way": "none"}, "many_powers": {"stance": "pull", "way": "none"}, "all_power": {"stance": "pull", "way": "none"},
	"sealing": {"stance": "stop", "way": "stream", "from": "hand", "colours": ["#ffd23a", "#c9902a"], "bit": Vector3(0.12, 0.17, 0.015), "glow": 0.2},
	"signs": {"stance": "stop", "way": "stream", "from": "hand", "colours": ["#ff4a3a", "#ffb03a"], "bit": SHARD, "glow": 0.8}}

const STANCES := {
	"puppet": {"lean": 0.08, "drop": 0.08, "twist": 0.0, "stance": 0.2, "wide": 0.24, "nod": 0.05, "l": Vector3(0.24, 0.3, 0.5), "r": Vector3(-0.24, 0.3, 0.5)},
	"temple": {"lean": 0.06, "drop": 0.06, "twist": 0.4, "stance": 0.24, "wide": 0.2, "nod": 0.12, "l": Vector3(0.36, -0.2, 0.3), "r": Vector3(-0.15, 0.42, 0.14)},
	"swing": {"lean": 0.08, "drop": 0.05, "twist": 0.2, "stance": 0.2, "wide": 0.2, "nod": 0.08, "l": Vector3(0.3, -0.44, 0.0), "r": Vector3(-0.04, 0.3, 0.56)},
	"loom": {"lean": 0.3, "drop": 0.0, "twist": 0.0, "stance": 0.36, "wide": 0.32, "nod": 0.2, "l": Vector3(0.5, 0.52, 0.26), "r": Vector3(-0.5, 0.52, 0.26)},
	"open": {"lean": -0.04, "drop": 0.03, "twist": 0.0, "stance": 0.18, "wide": 0.2, "nod": -0.05, "l": Vector3(0.56, 0.02, 0.26), "r": Vector3(-0.56, 0.02, 0.26)},
	"proud": {"lean": -0.1, "drop": 0.0, "twist": 0.0, "stance": 0.12, "wide": 0.3, "nod": -0.12, "l": Vector3(0.36, -0.22, -0.02), "r": Vector3(-0.36, -0.22, -0.02)},
	"heart": {"lean": 0.1, "drop": 0.05, "twist": 0.0, "stance": 0.2, "wide": 0.2, "nod": 0.12, "l": Vector3(0.05, 0.04, 0.2), "r": Vector3(-0.04, 0.14, 0.62)},
	"palms_down": {"lean": 0.1, "drop": 0.05, "twist": 0.0, "stance": 0.2, "wide": 0.22, "nod": 0.08, "l": Vector3(0.24, 0.0, 0.56), "r": Vector3(-0.24, 0.0, 0.56)},
	"laugh": {"lean": -0.3, "drop": 0.08, "twist": 0.0, "stance": 0.2, "wide": 0.26, "nod": -0.35, "l": Vector3(0.12, -0.16, 0.24), "r": Vector3(-0.12, -0.16, 0.24)},
	"shout": {"lean": 0.32, "drop": 0.1, "twist": 0.0, "stance": 0.44, "wide": 0.24, "nod": -0.12, "l": Vector3(0.4, -0.34, -0.2), "r": Vector3(-0.08, 0.2, 0.64)},
	"sing": {"lean": -0.12, "drop": 0.02, "twist": 0.0, "stance": 0.18, "wide": 0.2, "nod": -0.24, "l": Vector3(0.44, 0.08, 0.38), "r": Vector3(-0.08, -0.02, 0.2)},
	"beckon": {"lean": -0.12, "drop": 0.05, "twist": 0.35, "stance": 0.26, "wide": 0.24, "nod": -0.12, "l": Vector3(0.44, -0.4, -0.04), "r": Vector3(-0.12, 0.1, 0.6)},
	"dance": {"lean": 0.0, "drop": 0.1, "twist": 0.7, "stance": 0.3, "wide": 0.14, "nod": 0.0, "l": Vector3(0.5, 0.5, 0.0), "r": Vector3(-0.5, 0.0, 0.2)},
	"stop": {"lean": 0.14, "drop": 0.14, "twist": 0.55, "stance": 0.42, "wide": 0.24, "nod": 0.0, "l": Vector3(0.42, -0.3, -0.12), "r": Vector3(-0.02, 0.18, 0.68)},
	"point": {"lean": 0.16, "drop": 0.12, "twist": 0.6, "stance": 0.38, "wide": 0.22, "nod": 0.0, "l": Vector3(0.42, -0.36, -0.1), "r": Vector3(0.0, 0.1, 0.68)},
	"raise": {"lean": -0.1, "drop": 0.05, "twist": 0.0, "stance": 0.24, "wide": 0.28, "nod": -0.18, "l": Vector3(0.36, 0.56, 0.2), "r": Vector3(-0.36, 0.56, 0.2)},
	"pull": {"lean": -0.2, "drop": 0.2, "twist": 0.2, "stance": 0.46, "wide": 0.26, "nod": 0.05, "l": Vector3(0.2, 0.06, 0.34), "r": Vector3(-0.12, 0.12, 0.6)},
	"crush": {"lean": 0.2, "drop": 0.16, "twist": 0.0, "stance": 0.4, "wide": 0.28, "nod": 0.05, "l": Vector3(0.12, 0.12, 0.5), "r": Vector3(-0.12, 0.12, 0.5)},
	"stare": {"lean": 0.24, "drop": 0.08, "twist": 0.0, "stance": 0.36, "wide": 0.26, "nod": 0.0, "l": Vector3(0.4, -0.4, -0.12), "r": Vector3(-0.4, -0.4, -0.12)}}

## How somebody stands once an effect has got through to them, and how they move in it: [side, twist, how fast].
const TAKEN := {
	"charm": [{"lean": 0.06, "drop": 0.0, "nod": 0.0, "side": 0.1, "stance": 0.06, "wide": 0.14, "l": Vector3(0.26, -0.5, 0.06), "r": Vector3(-0.26, -0.5, 0.06)}, [0.05, 0.0, 2.0]],
	"calm": [{"lean": 0.0, "drop": 0.02, "nod": 0.22, "stance": 0.06, "wide": 0.16, "l": Vector3(0.28, -0.48, 0.1), "r": Vector3(-0.28, -0.48, 0.1)}, [0.0, 0.0, 1.0]],
	"sleep": [{"lean": 0.26, "drop": 0.22, "nod": 0.75, "stance": 0.1, "wide": 0.18, "l": Vector3(0.24, -0.5, 0.18), "r": Vector3(-0.24, -0.5, 0.18)}, [0.16, 0.0, 2.6]],
	"paralyze": [{"lean": -0.1, "drop": 0.08, "nod": -0.15, "stance": 0.16, "wide": 0.2, "l": Vector3(0.36, -0.16, 0.24), "r": Vector3(-0.36, -0.1, 0.24)}, [0.012, 0.03, 40.0]],
	"panic": [PowerPoses.SCARED, [0.03, 0.12, 22.0]],
	"illusion": [{"lean": -0.08, "drop": 0.14, "nod": -0.05, "stance": 0.24, "wide": 0.24, "l": Vector3(0.4, 0.16, 0.38), "r": Vector3(-0.4, 0.16, 0.38)}, [0.05, 0.9, 5.0]],
	"poison": [{"lean": 0.5, "drop": 0.2, "nod": 0.35, "stance": 0.16, "wide": 0.2, "l": Vector3(0.05, -0.2, 0.2), "r": Vector3(-0.05, -0.2, 0.2)}, [0.06, 0.05, 6.0]],
	"blind": [{"lean": 0.2, "drop": 0.08, "nod": 0.4, "stance": 0.2, "wide": 0.2, "l": Vector3(-0.05, 0.38, 0.24), "r": Vector3(0.05, 0.38, 0.24)}, [0.1, 0.3, 5.0]],
	"deafen": [{"lean": 0.25, "drop": 0.12, "nod": 0.3, "stance": 0.16, "wide": 0.2, "l": Vector3(0.17, 0.4, 0.06), "r": Vector3(-0.17, 0.4, 0.06)}, [0.08, 0.0, 9.0]],
	"choke": [{"lean": 0.3, "drop": 0.2, "nod": -0.2, "stance": 0.14, "wide": 0.2, "l": Vector3(0.05, 0.2, 0.17), "r": Vector3(-0.05, 0.2, 0.17)}, [0.05, 0.1, 13.0]],
	"block_power": [PowerPoses.HURT, [0.0, 0.05, 8.0]],
	"kept_out": [{"lean": 0.12, "drop": 0.14, "nod": 0.1, "stance": 0.36, "wide": 0.24, "l": Vector3(0.24, 0.0, 0.34), "r": Vector3(-0.24, 0.0, 0.34)}, [0.0, 0.55, 17.0]]}
## Two powers whose hold on somebody shows in what they make them do.
const MAKES := {"laugh": [{"lean": 0.34, "drop": 0.14, "nod": -0.3, "stance": 0.14, "wide": 0.24, "l": Vector3(0.08, -0.2, 0.2), "r": Vector3(-0.08, -0.2, 0.2)}, [0.04, 0.12, 17.0]],
	"dance": [{"lean": 0.0, "drop": 0.1, "nod": -0.1, "stance": 0.24, "wide": 0.16, "l": Vector3(0.46, 0.5, 0.05), "r": Vector3(-0.46, 0.1, 0.2)}, [0.2, 0.9, 6.0]]}
const LONG := 1.25
const SCARY := Color("#0d0812")

var power: String
var strength: float
var show: PowerShow
var me: Fighter
var foe: Fighter
var over := false
var _look: Dictionary
var _stream: PowerStream
var _strings: Array = []
var _clock := -1.0           # since it went over
var _end := Vector3.ZERO     # where it goes if it misses
var _hits := false
var _taken: Array = []
var _next := 0.0
var _swing: Node3D


## `effects` are what this use does. Animals only come if it sends any.
static func of(of_power: String, how_strong: float, on: PowerShow, who: Fighter, at: Fighter, effects := []) -> PowerTouch:
	if not LOOKS.has(of_power): return null
	var t := PowerTouch.new()
	t.power = of_power
	t.strength = how_strong
	t.show = on
	t.me = who
	t.foe = at
	t._look = LOOKS[of_power]
	if t._look.way == "flock" and not effects.is_empty() and "animals" not in effects: t._look = {"stance": t._look.stance, "way": "none"}
	return t


## For a power that has another look already: only what it does to the one it reaches.
static func plain(of_power: String, how_strong: float, on: PowerShow, who: Fighter, at: Fighter) -> PowerTouch:
	var t := PowerTouch.new()
	t.power = of_power
	t.strength = how_strong
	t.show = on
	t.me = who
	t.foe = at
	t._look = {"stance": "open", "way": "none"}
	return t


## Bigger and thicker with every point.
func size() -> float: return 0.55 + 0.45 * PowerShow.size(strength)


func stance() -> Dictionary: return STANCES[_look.stance]


## It goes over. `end` is where it passes if it does not get to them.
func go(hits: bool, end: Vector3) -> void:
	_hits = hits
	_end = end
	_clock = 0.0
	var k := size()
	if _look.way == "flock":
		_stream = PowerStream.make(show, int(7 + 0.22 * strength), Vector3(0.34, 0.05, 0.15) * _look.get("bit", 1.0) * k, _look.colours, 0.0, false, true)
	if _look.way in ["stream", "fall", "draw"]:
		_stream = PowerStream.make(show, int(44 + 0.5 * strength), _look.bit * k, _look.colours, _look.get("glow", 0.0), _look.get("round", false))
	elif _look.way == "cloud":
		_stream = PowerStream.make(show, int(14 + 0.2 * strength), PUFF * k, _look.colours, 0.0, true)
	elif _look.way == "strings":
		for i in 5:
			var mi := PowerShow.solid(BoxMesh.new(), Color(_look.colours[i % 2]), 0.8)
			mi.top_level = true
			mi.visible = false
			show.add_child(mi)
			_strings.append(mi)
	if _look.get("with", "") == "swing":
		_swing = PowerShow.solid(SphereMesh.new(), Color("#ffd23a"), 0.3)
		_swing.top_level = true
		_swing.scale = Vector3.ONE * 0.12
		show.add_child(_swing)
	if _look.get("with", "") == "shadow":
		# It towers behind the one who sends it, on the side the other one sees.
		var big := 1.5 + 0.012 * strength
		_shade(me, SCARY, 1.5, 0.85, big, -me.ahead() * 0.7)
	if hits and _look.get("with", "") == "copies":
		for i in 3 + int(strength / 34.0):
			var a := TAU * (i + 0.5) / (3 + int(strength / 34.0))
			var to := foe.root + Vector3(cos(a), 0, sin(a)) * (1.3 + 0.1 * (i % 2))
			_shade(me, Color(_look.colours[i % 3]), 1.5, 0.75, 1.0, to - me.root)


## What really got through, from the effects the simulation names.
func landed(did: Array) -> void:
	for what in did:
		if TAKEN.has(what):
			_taken = MAKES[_look.makes] if _look.has("makes") and what in ["calm", "charm", "paralyze"] else TAKEN[what]
			_clock = 0.0
			return


func off() -> void:
	if _stream: _stream.off()
	for s in _strings: s.queue_free()
	if _swing: _swing.queue_free()
	_strings.clear()
	_stream = null
	_swing = null
	over = true


func tick(dt: float) -> void:
	if _clock < 0.0 or over: return
	_clock += dt
	if _clock >= LONG:
		off()
		return
	var share := minf(_clock * 7.0, 1.0) * clampf((LONG - _clock) * 4.0, 0.0, 1.0)
	var to: Vector3 = foe.pts[Fighter.CHEST] if _hits else _end
	var from := _source()
	match _look.way:
		"stream": _stream.flow(from, to, share, dt)
		"draw": _stream.flow(to, from, share, dt)
		"flock": _stream.swarm(from, to, clampf(_clock * 2.0, 0.0, 1.0), 0.55 + 0.35 * size(), share, dt)
		"fall": _stream.fall((foe.pts[Fighter.HEAD] if _hits else _end) + Vector3.UP * 0.55, 0.5 * size(), foe.root.y, share, dt)
		"cloud": _stream.billow(from, to, clampf(_clock * 2.2, 0.0, 1.0), 0.75 * size(), share, dt)
		"strings": _pull_strings(share)
	if _swing:
		_swing.global_position = me.pts[Fighter.HA_R] + Basis(Vector3.UP, me.heading) * Vector3(sin(_clock * 6.0) * 0.17, -0.3 + 0.05 * absf(sin(_clock * 6.0)), 0.06)
		_swing.scale = Vector3.ONE * 0.13 * maxf(share, 0.01)
	if _taken.is_empty() or foe.ragdoll: return
	if _look.get("with", "") == "double":
		_next -= dt
		if _next <= 0.0:
			_next = 0.16
			var side := foe.ahead().cross(Vector3.UP) * (0.16 + 0.002 * strength) * sin(_clock * 7.0)
			show.ghost(foe, Color(_look.colours[0]), 0.3, 0.5, side)
			show.ghost(foe, Color(_look.colours[1]), 0.3, 0.5, -side)
	var how: Array = _taken[1]
	var p: Dictionary = _taken[0].duplicate()
	var wave := sin(_clock * how[2])
	p.side = p.get("side", 0.0) + how[0] * wave
	p.twist = p.get("twist", 0.0) + how[1] * wave
	if _swing: p.twist += 0.35 * sin(_clock * 6.0)           # the eyes follow it, and the head goes with them
	if _look.way == "strings":                               # like something on strings, one arm and then the other
		p.l = Vector3(0.44, 0.24 + 0.2 * sin(_clock * 9.0), 0.2)
		p.r = Vector3(-0.44, 0.24 - 0.2 * sin(_clock * 9.0), 0.2)
	foe.pose(p, 14.0)


func _source() -> Vector3:
	match _look.get("from", "hand"):
		"head": return me.pts[Fighter.HEAD] + Vector3.UP * 0.05
		"mouth": return me.pts[Fighter.HEAD] + me.ahead() * 0.2 - Vector3.UP * 0.05
		"body": return me.pts[Fighter.CHEST]
		"ground": return me.root + me.ahead() * 0.5 + Vector3.UP * 0.1
		"sky": return me.root - me.ahead() * 1.5 + Vector3.UP * 4.0
	return me.pts[Fighter.HA_R]


func _pull_strings(share: float) -> void:
	var ends := [Fighter.HEAD, Fighter.HA_L, Fighter.HA_R, Fighter.KN_L, Fighter.KN_R]
	for i in _strings.size():
		var a: Vector3 = me.pts[Fighter.HA_L if i in [1, 3] else Fighter.HA_R]
		var b: Vector3 = foe.pts[ends[i]] if _hits else _end + Vector3(0, 0.15 * (i - 2), 0)
		b = a.lerp(b, minf(_clock * 6.0, 1.0))
		var long := a.distance_to(b)
		_strings[i].visible = long > 0.01 and share > 0.0
		if long <= 0.01: continue
		var way := (b - a) / long
		var thick := 0.014 * size() * share
		_strings[i].global_transform = Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT) * Basis.from_scale(Vector3(thick, thick, long)), (a + b) * 0.5)


## A print of somebody, larger and somewhere else, that fades.
func _shade(who: Fighter, colour: Color, seconds: float, thick: float, large: float, off_by: Vector3) -> void:
	show.ghost(who, colour, seconds, thick)
	var mi: MeshInstance3D = show._ghosts[-1][0]
	mi.scale = Vector3.ONE * large
	mi.position = who.root - who.root * large + off_by
