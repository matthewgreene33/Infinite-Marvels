class_name PowerTouch
extends RefCounted
## What a power that throws nothing looks like: how the one who has it stands, what passes over, and how it takes hold.
## Make one with of(), then go() at the moment it goes over, and landed() if it really got through. tick() moves it.
## What it did is told by the body of the one it was done to, and that depends on the effect, not on the power.


## stance: see STANCES. from: hand, head, mouth, eyes, body, ground or sky.
## way: send (over to the other one), take (out of them, to the one who has the power), strings, flock (small animals, bit is how large) or none.
## What is sent: fly, an effect that finds its own way over. jet, one that is thrown straight. things, ready-made models, how many and how big in metres,
## in the colours of the power with tint. hit is what then happens around the one it reaches. See tools/make_vfx.py for the effects.
## with: something of its own: shadow, copies, double or swing.
const LOOKS := {
	# minds
	"mind_control": {"stance": "puppet", "way": "strings", "colours": ["#c77dff", "#8f4fe0"]},
	"possession": {"stance": "temple", "from": "head", "way": "send", "colours": ["#c9a8ff", "#8f6ae0", "#efe2ff"], "fly": "comets", "hit": "coil", "things": ["ghost"], "big": 0.62},
	"hypnosis": {"stance": "swing", "way": "none", "with": "swing"},
	"fear": {"stance": "loom", "way": "none", "with": "shadow"},
	"illusions": {"stance": "open", "way": "none", "with": "copies", "colours": ["#ff7ad9", "#6fe3ff", "#b58cff"]},
	"holograms": {"stance": "open", "way": "none", "with": "copies", "colours": ["#5fe0ff", "#7af0ff", "#3ab8e8"]},
	"confusion": {"stance": "temple", "way": "none", "with": "double", "colours": ["#ffb35a", "#7a8cff"]},
	"charm_people": {"stance": "open", "from": "body", "way": "send", "colours": ["#ff9fc6", "#ffc4dc", "#ff7aa8"], "fly": "hearts", "hit": "coil"},
	"love": {"stance": "open", "from": "body", "way": "send", "colours": ["#ff5a7d", "#ff9fb4", "#ffd3dc"], "fly": "hearts", "hit": "coil"},
	"beauty": {"stance": "proud", "from": "body", "way": "send", "colours": ["#ffe3a8", "#ffc4dc", "#ffffff"], "fly": "comets", "hit": "coil", "things": ["petal"], "many": 9, "big": 0.2},
	"scent_charm": {"stance": "open", "from": "body", "way": "send", "colours": ["#f3a6d8", "#ffcdea", "#e58cc6"], "fly": "cloud_roll", "hit": "cloud_stay", "things": ["petal"], "many": 7, "big": 0.18},
	"emotions": {"stance": "temple", "from": "head", "way": "send", "colours": ["#ff6a5a", "#ffd23a", "#5ab4ff", "#7ee08a"], "fly": "comets", "hit": "coil"},
	"empathy": {"stance": "heart", "from": "body", "way": "send", "colours": ["#7ee0c8", "#bff5e6", "#ffd9a0"], "fly": "comets", "hit": "coil"},
	"calm_touch": {"stance": "palms_down", "way": "send", "colours": ["#8fcff5", "#5aa0d8", "#e8f8ff"], "fly": "comets", "hit": "coil"},
	"courage": {"stance": "proud", "way": "none"},
	"sleep_touch": {"stance": "palms_down", "way": "send", "colours": ["#8fa4ff", "#5a68c8", "#ffe9a8"], "fly": "cloud_roll", "hit": "cloud_stay"},
	"dreams": {"stance": "temple", "way": "send", "colours": ["#b79cff", "#7f7ae0", "#ffd0f0"], "fly": "cloud_roll", "hit": "cloud_stay"},
	"despair": {"stance": "loom", "way": "send", "colours": ["#39424f", "#59646f", "#2a3038"], "fly": "dark_comets", "hit": "dark_coil"},
	"laughter": {"stance": "laugh", "way": "none", "makes": "laugh"},
	"command_voice": {"stance": "shout", "from": "mouth", "way": "send", "colours": ["#ffd75a", "#fff0b8"], "fly": "scream", "hit": "coil"},
	"word_power": {"stance": "shout", "from": "mouth", "way": "send", "colours": ["#ffd98a", "#e0a040", "#ffffff"], "fly": "scream", "hit": "coil"},
	"true_names": {"stance": "shout", "from": "mouth", "way": "send", "colours": ["#6fe0a8", "#2fa070", "#e0fff0"], "fly": "scream", "hit": "coil"},
	"song": {"stance": "sing", "from": "mouth", "way": "send", "colours": ["#7fe0ff", "#ffb3e6", "#fff2a8"], "fly": "notes", "hit": "coil"},
	"mermaid": {"stance": "sing", "from": "mouth", "way": "send", "colours": ["#4fd0c8", "#a8f0e4", "#e8fffb"], "fly": "notes", "hit": "coil"},
	"voice_copy": {"stance": "shout", "way": "none"}, "liar": {"stance": "open", "way": "none"}, "leader": {"stance": "proud", "way": "none"}, "languages": {"stance": "open", "way": "none"},
	"quick_thinking": {"stance": "temple", "way": "none"}, "taunt": {"stance": "beckon", "way": "none"}, "rumors": {"stance": "open", "way": "none"},
	"dance": {"stance": "dance", "way": "none", "makes": "dance"},
	# time
	"time": {"stance": "stop", "from": "hand", "way": "send", "colours": ["#ffcf5a", "#d08a2a", "#fff2c0"], "fly": "comets", "hit": "coil", "things": ["gear"], "many": 5, "big": 0.48},
	"time_loop": {"stance": "stop", "from": "hand", "way": "send", "colours": ["#ff9a3a", "#c85a1a", "#ffd8a0"], "fly": "comets", "hit": "coil", "things": ["gear"], "many": 5, "big": 0.48},
	"haste_others": {"stance": "point", "from": "hand", "way": "send", "colours": ["#ffb84a", "#e07a20", "#fff0c0"], "fly": "comets", "hit": "coil"},
	"age": {"stance": "point", "from": "hand", "way": "send", "colours": ["#b8a890", "#8f8270", "#d9ccb4"], "fly": "grains", "hit": "crumble"},
	"seasons": {"stance": "raise", "way": "send", "colours": ["#e0842e", "#c9502a", "#e8b83a"], "fly": "grains", "things": ["petal"], "many": 18, "big": 0.2, "tint": true, "hit": "crumble"},
	# life and death
	"death_touch": {"stance": "point", "from": "hand", "way": "send", "colours": ["#3a3346", "#1c1a22", "#8fae6a"], "fly": "dark_comets", "hit": "dark_coil", "things": ["skull"], "big": 0.4},
	"poison_touch": {"stance": "point", "from": "hand", "way": "send", "colours": ["#8fd13a", "#5f9a2a", "#c3f06a"], "jet": "mud_jet", "hit": "water_hit"},
	"drain": {"stance": "pull", "way": "take", "colours": ["#ff5a5a", "#c01e3a", "#ffc0a8"], "fly": "comets"}, "drain_life": {"stance": "pull", "way": "take", "colours": ["#6fe06a", "#2f9a3a", "#e0ffc8"], "fly": "comets"},
	"soul": {"stance": "pull", "way": "take", "colours": ["#9fd8ff", "#4a90d8", "#f0faff"], "fly": "comets", "things": ["ghost"], "big": 0.6}, "hunger": {"stance": "pull", "way": "take", "colours": ["#ffa04a", "#c85a1a", "#ffe0b0"], "fly": "comets"},
	"blood": {"stance": "point", "from": "hand", "way": "send", "colours": ["#c81e3a", "#8f1428", "#ff4a5a"], "jet": "mud_jet", "hit": "water_hit"},
	"infect": {"stance": "point", "from": "mouth", "way": "send", "colours": ["#9cc75a", "#6f9a3a"], "fly": "cloud_roll", "hit": "cloud_stay"},
	"trap_spirit": {"stance": "pull", "from": "hand", "way": "take", "colours": ["#d8f0ff", "#8fc4f0"], "fly": "comets", "things": ["ghost"], "big": 0.6},
	"freeze_body": {"stance": "stop", "way": "send", "colours": ["#a8e0f0", "#5aa8c8", "#ffffff"], "fly": "comets", "hit": "coil"},
	# clouds and what gets into the eyes
	"stench": {"stance": "open", "from": "body", "way": "send", "colours": ["#a8a03a", "#7f7a2a", "#c4bc5a"], "fly": "cloud_roll", "hit": "cloud_stay"},
	"mushrooms": {"stance": "open", "from": "body", "way": "send", "colours": ["#d98a5a", "#f0c49a", "#b0603a"], "fly": "cloud_roll", "hit": "cloud_stay", "things": ["mushroom", "mushroom_2"], "many": 6, "big": 0.32},
	"smoke_cloud": {"stance": "raise", "from": "hand", "way": "send", "colours": ["#6d7078", "#8d9098", "#4d5058"], "fly": "cloud_roll", "hit": "cloud_stay", "things": ["smokebomb"], "big": 0.26},
	"body_smoke": {"stance": "raise", "from": "body", "way": "send", "colours": ["#6d7078", "#8d9098", "#4d5058"], "fly": "cloud_roll", "hit": "cloud_stay"},
	"potions": {"stance": "point", "from": "hand", "way": "send", "colours": ["#a86be0", "#6fd0a0", "#e08ad0"], "hit": "cloud_stay", "things": ["bottle", "bottle_green"], "many": 2, "big": 0.55},
	"ash": {"stance": "point", "from": "hand", "way": "send", "colours": ["#6a6662", "#8a8682", "#4c4946"], "fly": "grains", "hit": "cloud_stay"},
	"fog": {"stance": "raise", "from": "body", "way": "send", "colours": ["#e4ecf0", "#cbd6dc", "#f4f8fa"], "fly": "cloud_roll", "hit": "cloud_stay"},
	"sand": {"stance": "point", "from": "hand", "way": "send", "colours": ["#dcc08a", "#e8d0a0", "#c9ac75"], "fly": "grains", "hit": "cloud_stay"},
	"body_sand": {"stance": "point", "from": "hand", "way": "send", "colours": ["#dcc08a", "#e8d0a0", "#c9ac75"], "fly": "grains", "hit": "cloud_stay"},
	"ink": {"stance": "point", "from": "hand", "way": "send", "colours": ["#14131c", "#2a2836"], "jet": "mud_jet", "hit": "water_hit"},
	"like_octopus": {"stance": "point", "from": "mouth", "way": "send", "colours": ["#14131c", "#2a2836"], "jet": "mud_jet", "hit": "water_hit"},
	"paint": {"stance": "point", "from": "hand", "way": "send", "colours": ["#f04a5a", "#3aa0f0", "#ffd23a"], "jet": "mud_jet", "hit": "water_hit"},
	"glow": {"stance": "open", "from": "body", "way": "send", "colours": ["#ffe88a", "#ffc23a", "#fffbe0"], "fly": "comets", "hit": "shine"},
	"bubbles": {"stance": "point", "from": "hand", "way": "send", "colours": ["#8fdcff", "#c8a8ff", "#ffd8f4"], "fly": "bubbles"},
	"fairy": {"stance": "point", "from": "hand", "way": "send", "colours": ["#ffe06a", "#7ae0a0", "#fff8d0"], "fly": "comets", "hit": "coil"},
	"like_moth": {"stance": "open", "from": "body", "way": "send", "colours": ["#c9b48f", "#e6d8b8", "#a58e68"], "fly": "cloud_roll", "hit": "cloud_stay"},
	"plants": {"stance": "raise", "from": "hand", "way": "send", "colours": ["#f0dc6a", "#d8c24a", "#fff2a8"], "fly": "cloud_roll", "hit": "cloud_stay", "things": ["petal"], "many": 7, "big": 0.16},
	# what frightens because of how it looks
	"ghost": {"stance": "loom", "way": "none"}, "demon": {"stance": "loom", "way": "none"}, "skeleton": {"stance": "loom", "way": "none"}, "sea_monster": {"stance": "loom", "way": "none"}, "werewolf": {"stance": "loom", "way": "none"},
	"like_dog": {"stance": "loom", "way": "none"}, "like_bear": {"stance": "loom", "way": "none"}, "like_ape": {"stance": "loom", "way": "none"}, "like_dinosaur": {"stance": "loom", "way": "none"}, "inner_beast": {"stance": "loom", "way": "none"},
	"wake_dead": {"stance": "raise", "way": "none"}, "big_spirit": {"stance": "loom", "way": "none"}, "gorgon": {"stance": "stare", "way": "none"},
	# minds, chance and what people can do
	"memories": {"stance": "temple", "from": "head", "way": "send", "colours": ["#8fb8f8", "#5a7ed0", "#e8f4ff"], "fly": "comets", "hit": "coil"},
	"forgettable": {"stance": "open", "from": "body", "way": "send", "colours": ["#c4ccd4", "#9aa4b0", "#e8ecf0"], "fly": "cloud_roll", "hit": "cloud_stay"},
	"take_knowledge": {"stance": "pull", "from": "head", "way": "take", "colours": ["#ffe9a8", "#ffd05a", "#fff6da"], "fly": "comets", "things": ["book"], "many": 5, "big": 0.55},
	"take_senses": {"stance": "stop", "way": "send", "colours": ["#5a4f7a", "#2a2836", "#a89ad0"], "fly": "dark_comets", "hit": "dark_coil"},
	"send_image": {"stance": "temple", "way": "none", "with": "copies", "colours": ["#9fd0ff", "#c8b0ff", "#ffd0e8"]},
	"game_world": {"stance": "point", "way": "send", "colours": ["#46e07a", "#ff4ac0", "#4ac8ff"], "fly": "comets", "hit": "coil", "things": ["cube"], "many": 26, "big": 0.13, "tint": true},
	"stories": {"stance": "open", "way": "send", "colours": ["#e8c878", "#b08a48", "#fff4d8"], "fly": "comets", "things": ["book"], "many": 5, "big": 0.55, "hit": "coil"},
	"drawings": {"stance": "point", "way": "send", "colours": ["#22232c", "#3aa0f0", "#f04a5a"], "fly": "dark_comets", "hit": "dark_coil"},
	"tattoos": {"stance": "point", "way": "send", "colours": ["#1f3a5a", "#2f6a7a", "#16202e"], "fly": "dark_comets", "hit": "dark_coil"},
	"belief": {"stance": "raise", "from": "body", "way": "send", "colours": ["#ffd86a", "#e0a030", "#fff6d0"], "fly": "comets", "hit": "shine"},
	"godlike": {"stance": "raise", "from": "body", "way": "send", "colours": ["#ffc93a", "#ff9a1a", "#fff4c8"], "fly": "comets", "hit": "shine"},
	"bargains": {"stance": "beckon", "way": "send", "colours": ["#c81e3a", "#3a1220", "#ffb03a"], "fly": "dark_comets", "hit": "dark_coil"},
	"corrupt": {"stance": "beckon", "way": "send", "colours": ["#4a2358", "#1c0f26", "#c06ae0"], "fly": "dark_comets", "hit": "dark_coil"},
	"order_chaos": {"stance": "raise", "way": "send", "colours": ["#e8e8f0", "#3a3a48", "#ffffff"], "fly": "comets", "hit": "dark_coil"},
	"colors": {"stance": "raise", "way": "send", "colours": ["#f0403a", "#3a90f0", "#ffe03a"], "fly": "comets", "hit": "coil"},
	"moon": {"stance": "raise", "way": "send", "colours": ["#aebfe8", "#6a80c8", "#f4f8ff"], "hit": "shine", "fly": "comets"},
	"battle_mind": {"stance": "point", "way": "none"}, "fast_learner": {"stance": "point", "way": "none"}, "perfect_aim": {"stance": "point", "way": "none"}, "sword_master": {"stance": "point", "way": "none"},
	"reflexes": {"stance": "point", "way": "none"}, "luck": {"stance": "open", "way": "none"}, "no_pain": {"stance": "proud", "way": "none"}, "beast_partner": {"stance": "point", "way": "none"},
	"karma": {"stance": "stop", "way": "none"}, "sacrifice": {"stance": "heart", "from": "body", "way": "send", "colours": ["#c81e3a", "#7a0f22", "#ff5a6a"], "jet": "mud_jet", "hit": "water_hit"},
	"take_wounds": {"stance": "palms_down", "way": "none"},
	"cleanse": {"stance": "raise", "way": "send", "colours": ["#9fe4ff", "#4ab0e0", "#ffffff"], "hit": "shine", "fly": "comets"},
	"drive_out": {"stance": "stop", "way": "send", "colours": ["#ffe08a", "#e0b040", "#ffffff"], "fly": "comets", "hit": "shine"},
	"blessings": {"stance": "raise", "way": "send", "colours": ["#ffe08a", "#f0b840", "#fffbe8"], "hit": "shine", "fly": "comets"},
	"mind_shield": {"stance": "temple", "from": "head", "way": "send", "colours": ["#8fb8ff", "#5a86e0"], "fly": "comets", "hit": "coil"},
	"magicproof": {"stance": "stop", "way": "send", "colours": ["#9aa4b0", "#d0d6dc"], "fly": "comets", "hit": "coil"}, "turn_back": {"stance": "stop", "way": "send", "colours": ["#9fd8ff", "#e0f4ff"], "fly": "comets", "hit": "coil"},
	"own_ground": {"stance": "palms_down", "from": "body", "way": "send", "colours": ["#c98a4a", "#8a5a34"], "fly": "grains", "hit": "crumble"},
	"swap_powers": {"stance": "pull", "way": "take", "colours": ["#ff9a4a", "#4a9aff", "#fff0d8"], "fly": "comets"},
	"merge": {"stance": "pull", "way": "none"}, "random_power": {"stance": "pull", "way": "none"}, "body_swap": {"stance": "pull", "way": "none"},
	"curses": {"stance": "point", "way": "send", "colours": ["#5a2a6a", "#201028", "#9ae05a"], "fly": "dark_comets", "hit": "dark_coil"},
	"spells": {"stance": "point", "way": "send", "colours": ["#a86aff", "#5a4ae0", "#ffe08a"], "fly": "comets", "hit": "coil"},
	"reality": {"stance": "stop", "way": "send", "colours": ["#ff5ab0", "#5ae0ff", "#fff05a"], "fly": "comets", "hit": "coil", "things": ["cube"], "many": 26, "big": 0.13, "tint": true},
	"wishes": {"stance": "raise", "way": "send", "colours": ["#ffd84a", "#ffa82a", "#fff6c8"], "fly": "stars", "hit": "shine"}, "genie": {"stance": "raise", "way": "send", "colours": ["#6ad0ff", "#3a80e0", "#ffd86a"], "fly": "cloud_roll", "hit": "coil"},
	# animals sent at somebody
	"animals": {"stance": "raise", "from": "sky", "way": "flock", "colours": ["#2a2a30", "#5a5048", "#d8d4cc"]}, "nature": {"stance": "raise", "from": "sky", "way": "flock", "colours": ["#8a6a3a", "#5a7a3a", "#d8c8a0"]},
	"like_bird": {"stance": "raise", "from": "sky", "way": "flock", "colours": ["#8a5a34", "#e8dcc4"]}, "like_bat": {"stance": "raise", "from": "sky", "way": "flock", "colours": ["#2d2533", "#4b3a53"], "things": ["bat"], "big": 0.42},
	"shared_eyes": {"stance": "raise", "from": "sky", "way": "flock", "colours": ["#2a2a30", "#5a5048"]}, "like_bee": {"stance": "point", "from": "body", "way": "flock", "colours": ["#f2c230", "#2a2420"], "bit": 0.3, "things": ["bee"], "big": 0.24},
	"like_ant": {"stance": "point", "from": "ground", "way": "flock", "colours": ["#6b2f20", "#3a1810"], "bit": 0.3}, "body_swarm": {"stance": "point", "from": "body", "way": "flock", "colours": ["#2a2420", "#8a6618"], "bit": 0.3},
	"like_squirrel": {"stance": "point", "from": "ground", "way": "flock", "colours": ["#b5602a", "#c4703a"], "bit": 0.7},
	# what breaks, melts or changes things
	"dust_touch": {"stance": "point", "way": "send", "colours": ["#a89c88", "#857a68", "#cfc4ae"], "fly": "grains", "hit": "crumble"},
	"melt": {"stance": "point", "way": "send", "colours": ["#ff7a2a", "#c23a10", "#ffd070"], "jet": "lava_jet", "hit": "crumble"},
	"transmute": {"stance": "point", "way": "send", "colours": ["#ffd23a", "#c47a1a", "#fff4c0"], "fly": "comets", "hit": "coil"},
	"erase": {"stance": "stop", "way": "send", "colours": ["#e8e8f8", "#b8b8d8", "#ffffff"], "fly": "comets", "hit": "crumble"},
	"void": {"stance": "stop", "way": "take", "colours": ["#3a1a5a", "#0a0610", "#9a5ae0"], "fly": "dark_comets", "hit": "dark_coil"},
	"crushing": {"stance": "crush", "way": "none"}, "weak_points": {"stance": "point", "way": "none"}, "limits": {"stance": "point", "way": "none"}, "numbers": {"stance": "temple", "way": "none"},
	"shrink_things": {"stance": "point", "way": "send", "colours": ["#ff6ac0", "#c03a90", "#ffd0ec"], "fly": "comets", "hit": "coil"},
	"nanobots": {"stance": "point", "way": "send", "colours": ["#8a96a2", "#3a444e", "#5ae0ff"], "fly": "grains", "hit": "crumble"},
	"escape": {"stance": "point", "way": "none"}, "doors": {"stance": "point", "way": "none"}, "copy_things": {"stance": "point", "way": "none"}, "silent": {"stance": "palms_down", "way": "none"},
	"disaster": {"stance": "raise", "way": "none"}, "earth": {"stance": "palms_down", "way": "none"}, "gravity": {"stance": "crush", "way": "none"}, "friction": {"stance": "palms_down", "way": "none"},
	"grow_things": {"stance": "raise", "from": "ground", "way": "send", "colours": ["#6ac84a", "#3a8a2a", "#e0ffb0"], "fly": "comets", "hit": "coil", "things": ["petal"], "many": 8, "big": 0.2},
	"flesh": {"stance": "crush", "way": "none"}, "sickness": {"stance": "point", "way": "send", "colours": ["#b0c06a", "#7a8a3a", "#e0e8a8"], "fly": "cloud_roll", "hit": "cloud_stay"},
	"garbage": {"stance": "raise", "from": "ground", "way": "send", "colours": ["#6a7a5a", "#8a5a3a", "#c8c8d0", "#4a7aa0"], "things": ["bottle", "bottle_green", "takeout", "corn_dog", "can", "burger", "cocktail", "bone"], "many": 24, "big": 0.42},
	"detach": {"stance": "point", "way": "none"}, "hidden_pocket": {"stance": "point", "way": "none"}, "toys": {"stance": "point", "way": "none"}, "alive_things": {"stance": "puppet", "way": "strings", "colours": ["#ffe08a", "#ffc040"]}, "puppets": {"stance": "puppet", "way": "strings", "colours": ["#d8c8a8", "#a8906a"]},
	"teleport": {"stance": "stop", "way": "none"}, "phase": {"stance": "stop", "way": "none"}, "swap_places": {"stance": "stop", "way": "none"}, "banish": {"stance": "stop", "way": "none"}, "summon": {"stance": "raise", "way": "none"},
	"shed_skin": {"stance": "open", "way": "none", "with": "copies", "colours": ["#d8c8a0", "#c0b080", "#e8dcc0"]}, "doubles": {"stance": "open", "way": "none", "with": "copies", "colours": ["#8fd0ff", "#ffffff", "#b0c8e0"]},
	"bend_space": {"stance": "crush", "way": "none", "with": "double", "colours": ["#8f7aff", "#5ae0d0"]}, "sound": {"stance": "shout", "way": "none", "with": "double", "colours": ["#9fe0ff", "#ffffff"]},
	"mummy": {"stance": "loom", "way": "send", "colours": ["#d8c89a", "#b8a878"], "fly": "cloud_roll", "hit": "cloud_stay"}, "vampire": {"stance": "stare", "way": "none"},
	# other people's powers
	"block_power": {"stance": "stop", "from": "hand", "way": "send", "colours": ["#7d8794", "#a9b2bd", "#4d5560"], "fly": "dark_comets", "hit": "dark_coil"},
	"copy_power": {"stance": "pull", "way": "take", "colours": ["#5ad8c8", "#2a8a98", "#e0fff8"], "fly": "comets"}, "many_powers": {"stance": "pull", "way": "take", "colours": ["#c86aff", "#4a7aff", "#ffe0a0"], "fly": "comets"}, "all_power": {"stance": "pull", "way": "take", "colours": ["#ffd04a", "#ff7a2a", "#ffffff"], "fly": "comets"},
	"sealing": {"stance": "stop", "from": "hand", "way": "send", "colours": ["#ffd23a", "#c9802a", "#fff0b0"], "fly": "comets", "hit": "coil"},
	"signs": {"stance": "stop", "from": "hand", "way": "send", "colours": ["#ff5a3a", "#c8281a", "#ffd08a"], "fly": "comets", "hit": "coil"}}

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
	"shout": {"clip": ["Roar", 0.9, 1.3], "lean": 0.32, "drop": 0.1, "twist": 0.0, "stance": 0.44, "wide": 0.24, "nod": -0.12, "l": Vector3(0.4, -0.34, -0.2), "r": Vector3(-0.08, 0.2, 0.64)},
	"sing": {"lean": -0.12, "drop": 0.02, "twist": 0.0, "stance": 0.18, "wide": 0.2, "nod": -0.24, "l": Vector3(0.44, 0.08, 0.38), "r": Vector3(-0.08, -0.02, 0.2)},
	"beckon": {"lean": -0.12, "drop": 0.05, "twist": 0.35, "stance": 0.26, "wide": 0.24, "nod": -0.12, "l": Vector3(0.44, -0.4, -0.04), "r": Vector3(-0.12, 0.1, 0.6)},
	"dance": {"clip": ["Dance_Arm_Pump_Loop", 0.0, 1.3], "lean": 0.0, "drop": 0.1, "twist": 0.7, "stance": 0.3, "wide": 0.14, "nod": 0.0, "l": Vector3(0.5, 0.5, 0.0), "r": Vector3(-0.5, 0.0, 0.2)},
	"stop": {"clip": ["Two_Hand_Blast", 0.0, 0.35], "lean": 0.14, "drop": 0.14, "twist": 0.55, "stance": 0.42, "wide": 0.24, "nod": 0.0, "l": Vector3(0.42, -0.3, -0.12), "r": Vector3(-0.02, 0.18, 0.68)},
	"point": {"clip": ["Spell_Simple_Shoot", 0.0, 0.5], "lean": 0.16, "drop": 0.12, "twist": 0.6, "stance": 0.38, "wide": 0.22, "nod": 0.0, "l": Vector3(0.42, -0.36, -0.1), "r": Vector3(0.0, 0.1, 0.68)},
	"raise": {"clip": ["Raise_Both_Arms", 0.2, 1.0], "lean": -0.1, "drop": 0.05, "twist": 0.0, "stance": 0.24, "wide": 0.28, "nod": -0.18, "l": Vector3(0.36, 0.56, 0.2), "r": Vector3(-0.36, 0.56, 0.2)},
	"pull": {"clip": ["Rope_Pull", 0.1, 1.0], "lean": -0.2, "drop": 0.2, "twist": 0.2, "stance": 0.46, "wide": 0.26, "nod": 0.05, "l": Vector3(0.2, 0.06, 0.34), "r": Vector3(-0.12, 0.12, 0.6)},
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
## The free recorded move that goes with some of them, for the upper body: name, from which second, how fast.
const ACTS := {"illusion": ["Confused", 0.5, 1.2], "poison": ["Tired_Loop", 0.0, 1.0], "blind": ["Cry_Loop", 0.0, 1.0], "panic": ["Shiver_Loop", 0.0, 1.0]}
const LONG := 1.25
const ARRIVES := 0.42        # when what was sent gets there
const STAYS := ["coil", "dark_coil", "cloud_stay", "shine"]      # these go with the one they are around
const SCARY := Color("#0d0812")

var power: String
var strength: float
var show: PowerShow
var me: Fighter
var foe: Fighter
var over := false
var _look: Dictionary
var _streams: Array = []
var _arrived := false
var _since := 0.0            # like _clock, but it does not start again when it takes hold
var _strings: Array = []
var _clock := -1.0           # since it went over
var _end := Vector3.ZERO     # where it goes if it misses
var _hits := false
var _taken: Array = []
var _next := 0.0
var _acted := false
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


## The one who has the power does what goes with it. A recorded move has the arms, if there is one that fits.
func act() -> void:
	var how := stance().duplicate()
	var move: Array = how.get("clip", [])
	how.erase("clip")
	me.pose(how, 14.0)
	if move.is_empty(): me.let_pose()
	else: me.play(move[0], move[1], move[2])


## It goes over. `end` is where it passes if it does not get to them.
func go(hits: bool, end: Vector3) -> void:
	_hits = hits
	_end = end
	_clock = 0.0
	var k := size()
	var colours: Array = _look.get("colours", [])
	var to: Vector3 = foe.pts[Fighter.CHEST] if hits else end
	if _look.way == "flock":
		var many := int(7 + 0.22 * strength)
		if _look.has("things"): _streams = [PowerStream.things(show, many, _look.things[0], _look.big * k)]
		else: _streams = [PowerStream.make(show, many, Vector3(0.52, 0.05, 0.22) * _look.get("bit", 1.0) * k, colours, 0.0, false, true)]
	elif _look.way in ["send", "take"]:
		# Nothing is taken out of somebody it did not reach.
		if _look.way == "send" or hits:
			var from := _source() if _look.way == "send" else to
			var goal := to if _look.way == "send" else _source()
			if _look.get("fly", "") == "scream": show.play("scream", from, strength, goal - from)
			elif _look.has("fly"): show.resize_to(show.home(_look.fly, from, goal, strength, colours), k, goal)
			if _look.has("jet"): show.jet(_look.jet, from, goal, strength, _source, colours)
			var kinds: Array = _look.get("things", [])
			for i in kinds.size():
				_streams.append(PowerStream.things(show, maxi(1, roundi(_look.get("many", 1) * (0.6 + 0.006 * strength) / kinds.size())), kinds[i], _look.big * k, colours if _look.has("tint") else [], i + 1))
				_streams[-1]._late = kinds.size() > 1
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
			var spot := foe.root + Vector3(cos(a), 0, sin(a)) * (1.3 + 0.1 * (i % 2))
			_shade(me, Color(_look.colours[i % 3]), 1.5, 0.75, 1.0, spot - me.root)


## What really got through, from the effects the simulation names.
func landed(did: Array) -> void:
	for what in did:
		if TAKEN.has(what):
			_taken = MAKES[_look.makes] if _look.has("makes") and what in ["calm", "charm", "paralyze"] else TAKEN[what]
			_clock = 0.0
			if ACTS.has(what) and not _look.has("makes"): foe.play(ACTS[what][0], ACTS[what][1], ACTS[what][2])
			_acted = ACTS.has(what) and not _look.has("makes")
			return


func off() -> void:
	for s in _streams: s.off()
	for s in _strings: s.queue_free()
	if _swing: _swing.queue_free()
	_strings.clear()
	_streams.clear()
	_swing = null
	if _acted and not foe.ragdoll: foe.let_pose()
	over = true


func tick(dt: float) -> void:
	if _clock < 0.0 or over: return
	_clock += dt
	_since += dt
	if _clock >= LONG:
		off()
		return
	var share := minf(_clock * 7.0, 1.0) * clampf((LONG - _clock) * 4.0, 0.0, 1.0)
	var to: Vector3 = foe.pts[Fighter.CHEST] if _hits else _end
	var from := _source()
	match _look.way:
		"flock": _streams[0].swarm(from, to, clampf(_clock * 1.4, 0.0, 1.0), 0.65 + 0.4 * size(), share, dt)
		"send", "take":
			if _hits and not _arrived and _look.has("hit") and _since >= ARRIVES:
				_arrived = true
				var stays: Callable = foe.middle if _look.hit in STAYS else Callable()
				show.resize_to(show.play(_look.hit, foe.middle(), strength, foe.middle() - me.middle(), stays, _look.colours), size())
			for s in _streams:
				if _look.way == "send": s.cross(from, to, _since / (ARRIVES + 0.1), dt)
				elif _hits: s.cross(to, from, _since / (ARRIVES + 0.25), dt)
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
