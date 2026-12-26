#!/usr/bin/env python3
"""Writes looks/vfx/*.vfx.json, the effects of the powers, from examples of the maneki-vfx addon (MIT, Pluh Inc.).
Run from the project folder: python3 powers/looks/tools/make_vfx.py
Flying things and jets go along +x. A blow lands at the effect's own origin."""
import copy, json, os

SRC = "addons/maneki_vfx/examples/"
TEX = "res://addons/maneki_vfx/textures/flipbooks/"
OUT = "powers/looks/vfx/"


def take(file, *ids, shift=0.0):
    """Copies layers out of an example and starts them `shift` seconds earlier."""
    layers = {l["id"]: l for l in json.load(open(SRC + file + ".vfx.json"))["layers"]}
    out = []
    for i in ids:
        l = copy.deepcopy(layers[i])
        l.pop("comment", None)
        l["start"] = round(max(l.get("start", 0) - shift, 0), 4)
        out.append(l)
    return out


def change(layers, **by_id):
    for l in layers:
        l.update(by_id.get(l["id"], {}))
    return layers


def by_day(l):
    """Light added to a bright street washes out to white. Colored layers darken what is behind them first."""
    at = l if l["type"] == "burst" else l.get("material")
    if at is None or l["type"] in ("decal", "distortion", "light") or at.get("blend") == "mix":
        return
    at["backing"] = 0.6 if l.get("role") == "core" else 0.9
    if l.get("role") != "core":
        at["keep_hue"] = True


def save(name, seconds, palette, layers, **more):
    for l in layers:
        by_day(l)
    d = {"format": "maneki-vfx/0", "name": name, "space": "3d", "duration": seconds, "palette": palette,
         "glow": {"intensity": 0.9, "bloom": 0.03, "threshold": 1.0}, "preview": {"extent": 2.5}, "assets": {"puff": {"path": TEX + "smoke_puff_8x8.png", "tiles": "none"}, "fire": {"path": TEX + "fire_loop_8x8.png", "tiles": "none"}}, **more, "layers": layers}
    json.dump(d, open(OUT + name + ".vfx.json", "w"), indent=1)


def flat(color):
    return [[0, color], [1, color]]


HAND = {"from": [0, 0, 0], "to": [4, 0, 0]}
FORCE = {"core": "#fff4f6", "primary": "#ff4d6d", "secondary": "#d3103f", "accent": "#ffc2cd", "dark": "#2a0410"}
FIRE = {"core": "#fff6e0", "primary": "#ffa630", "secondary": "#ff4a14", "accent": "#ffd870", "dark": "#3a0a04"}
ICE = json.load(open(SRC + "magic/ice_burst_3d.vfx.json"))["palette"]
BOLT = {"core": "#ffffff", "primary": "#a9c8ff", "secondary": "#4a5cff", "accent": "#e2edff", "dark": "#050407"}
MIND = {"core": "#fff2ff", "primary": "#d98cff", "secondary": "#8a35ff", "accent": "#f2ccff", "dark": "#1a0630"}
EARTH = {"core": "#fff4e0", "primary": "#d8c8ae", "secondary": "#a89888", "accent": "#efe4d0", "dark": "#1c1815"}


def dust(name="dust", count=14, start=0.0, size=(0.35, 0.65), speed=(1.5, 3.2), color="#b5aa9a", **more):
    d = take("combat/ground_slam_3d", "dust")[0]
    d.update(id=name, start=start, count=count, size=list(size), speed=list(speed), color=[[0, color], [1, "#7d756b"]], **more)
    return d


# --- force blast ---
charge = take("energy/charged_beam_3d", "muzzle_light", "charge", "gather")
save("force_charge", 0.55, FORCE, change(charge, muzzle_light={"life": 0.55, "energy": {"curve": [[0, 0.1], [1, 2.2]]}},
     charge={"life": 0.55, "size": {"curve": [[0, 0.1], [0.8, 0.55], [1, 0.75]], "ease": "in"}}, gather={"life": 0.45, "rate": 80}), points={"from": [0, 0, 0]})
bolt = take("energy/charged_beam_3d", "sheath", "coil", "core", "head", "muzzle_flare", "muzzle_light", shift=0.25)
for l in bolt:
    if l["id"] != "head":
        l["life"] = 0.5
save("force_bolt", 0.55, FORCE, change(bolt, head={"size": 1.5, "life": 0.09},
     sheath={"width": {"curve": [[0, 0], [0.08, 1.7], [0.4, 1.35], [0.75, 0.6], [1, 0]], "ease": "out"}},
     core={"width": {"curve": [[0, 0], [0.08, 0.5], [0.5, 0.36], [1, 0]], "ease": "out"}}), points=HAND)
hit = take("impact_3d", "halo", "core", "rays", "shock_bend", "sparks", "sparks_fast", "smoke", shift=0.085)
for l in hit:
    if l["id"] == "shock_bend": l["size"] = {"curve": [[0, 0.4], [1, 2.2]], "ease": "expo_out"}
    if l["id"].startswith("sparks"): l["size"] = [0.06, 0.12]
save("force_hit", 1.1, {**FORCE, "smoke": "#9b9189"}, hit)
# a plain fist or foot: a puff and a glint
save("blow", 0.7, {**EARTH, "smoke": "#c9beae"}, change(take("impact_3d", "core", "rays", "smoke", shift=0.085), core={"size": {"curve": [[0, 0.7], [1, 0.05]], "ease": "out"}},
     rays={"size": {"curve": [[0, 0.9], [1, 1.7]], "ease": "out"}, "life": 0.11}, smoke={"size": [0.35, 0.6], "count": 8}))

# --- metal ---
save("metal_hit", 0.8, {**FIRE, "smoke": "#8a8a8a"}, change(take("impact_3d", "core", "flare", "sparks", "sparks_fast", shift=0.085),
     sparks={"count": 46, "gravity": -9.8}, core={"size": {"curve": [[0, 0.5], [1, 0.05]], "ease": "out"}},
     flare={"size": {"curve": [[0, 2.2], [1, 0.5]], "ease": "out"}}))

# --- dust: a skid, a take off, a landing ---
save("step_dust", 0.9, EARTH, [dust(count=5, size=(0.45, 0.8), speed=(0.4, 1.3), alpha_over_life=[[0, 0], [0.15, 0.5], [1, 0]])])
save("takeoff", 1.4, EARTH, [dust(count=26, size=(0.8, 1.4), speed=(3, 7)), dust("column", count=8, size=(0.7, 1.1), speed=(0.3, 1.2), gravity=1.6)] + take("combat/ground_slam_3d", "grit", shift=0.06))
# The cracks reach down to the road, which lies lower than the pavement, but not up onto whoever stands there.
save("slam", 2.6, EARTH, change(take("combat/ground_slam_3d", "cracks", "dust", "plume", "rocks", "grit", shift=0.06), cracks={"size": [4.2, 0.3, 4.2], "position": [0, -0.11, 0]}))

save("thump", 1.6, EARTH, take("combat/ground_slam_3d", "dust", "plume", "grit", shift=0.06))   # heavy, but nothing breaks

# --- fire ---
ball = take("combat/explosion_3d", "fireball")[0]
jet = {**ball, "id": "jet", "count": None, "rate": 130, "life": 1.0, "start": 0, "position": [0, 0, 0], "emit_size": [0.05, 0, 0], "radial": 0,
       "direction": [1, 0.04, 0], "spread": 0.07, "speed": [10, 12.5], "drag": 1.6, "gravity": 1.5, "lifetime": [0.4, 0.56], "size": [1.5, 2.1],
       "size_over_life": [[0, 0.16], [0.3, 0.6], [1, 1.4]], "alpha_over_life": [[0, 1], [0.7, 1], [1, 0]], "fps": 30, "random_frame": False,
       "color": [[0, "#ffe08a"], [0.2, "$accent"], [0.5, "$primary"], [0.85, "$secondary"], [1, "#4a2016"]], "emission": {"curve": [[0, 2.6], [0.6, 1.9], [1, 1.1]]}}
del jet["count"]
root = {**jet, "id": "root", "rate": 60, "size": [0.7, 0.95], "speed": [11, 13], "lifetime": [0.14, 0.2], "spread": 0.03, "color": [[0, "#fff0b8"], [1, "$accent"]], "emission": 2.2}
sparks = {"id": "sparks", "type": "burst", "role": "sparks", "life": 1.0, "rate": 45, "direction": [1, 0.1, 0], "spread": 0.12, "speed": [8, 13], "gravity": -3,
          "drag": 1.0, "lifetime": [0.4, 0.8], "size": [0.025, 0.05], "stretch": 0.03, "shape": "spark", "color": [[0, "$core"], [0.4, "$primary"], [1, "$secondary"]], "emission": 3}
glow = {"id": "light", "type": "light", "role": "light", "position": [1.5, 0.4, 0], "color": "$primary", "range": 5, "flicker": 0.4, "flicker_rate": 12,
        "life": 1.2, "energy": {"curve": [[0, 0], [0.1, 3], [0.8, 3], [1, 0]]}}
save("fire_jet", 1.7, FIRE, [glow, jet, root, sparks])
save("fire_stream", 9.0, FIRE, [{**l, "life": 8.0} for l in copy.deepcopy([glow, jet, root, sparks])])   # held
flames = take("environment/campfire_3d", "light", "flame_main", "flame_left", "flame_right", "flame_front", "embers", "smoke")
# A body burns all over: at the chest, the shoulders, the head and one leg. The origin is the middle of the body.
where = {"flame_main": ([0, 0.42, 0.12], 1.5), "flame_left": ([0.28, 0.2, 0.05], 1.35), "flame_right": ([-0.28, 0.3, 0.05], 1.35), "flame_front": ([0.08, -0.35, 0.2], 1.5)}
for l in flames:
    l["start"] = round(l["start"] * 0.3, 3)
    if l["id"] in where:
        l["position"], grow = where[l["id"]]
        for key in l["size"]["curve"]: key[1] = [round(v * grow, 3) for v in key[1]]
        l["material"].update(depth_test=True)
save("burning", 6.4, FIRE, flames)
save("scorch", 6.0, FIRE, change(take("combat/explosion_3d", "scorch"), scorch={"start": 0}))

# --- ice ---
stream = {"id": "stream", "type": "burst", "role": "smoke", "life": 0.9, "rate": 110, "direction": [1, 0, 0], "spread": 0.07, "speed": [9, 11], "drag": 1.4,
          "lifetime": [0.4, 0.6], "size": [0.8, 1.3], "size_over_life": [[0, 0.2], [1, 1.5]], "alpha_over_life": [[0, 0], [0.1, 0.8], [1, 0]], "shape": "smoke",
          "blend": "mix", "color": [[0, "#f4fbff"], [1, "#a9d4f2"]], "emission": 1.1}
needles = {"id": "needles", "type": "burst", "role": "core", "life": 0.9, "rate": 90, "direction": [1, 0, 0], "spread": 0.05, "speed": [11, 14], "lifetime": [0.3, 0.42],
           "size": [0.08, 0.16], "stretch": 0.05, "shape": "spark", "color": [[0, "$core"], [1, "$primary"]], "emission": 2.2}
save("ice_jet", 1.5, ICE, [stream, needles])
rise = take("magic/ice_burst_3d", "frost", "mist", *["crystal_%d" % i for i in range(1, 10)], "shards", "glitter", shift=0.06)
for l in rise:
    if l["id"].startswith("crystal"):
        l["life"] = 5.0
        l["position"] = [round(l["position"][0] * 1.5, 3), l["position"][1], round(l["position"][2] * 1.5, 3)]
        for n in l["material"]["nodes"]:
            if n["id"] == "grow": n["end"]["curve"][1][0] = 0.03
        l["material"]["blend"] = "mix"
save("ice_rise", 5.4, ICE, change(rise, frost={"life": 5.2}))

# --- lightning ---
hop = take("energy/chain_lightning_3d", "hand_light", "hop1_glow", "hop1_core", "t1_light", "t1_flare", "t1_zap_1", "t1_zap_2", "t1_ground", "t1_sparks", shift=0.1)
for l in hop:
    for k in ("from", "to", "follow"):
        if l.get(k) == "hand": l[k] = "from"
        if l.get(k) == "t1": l[k] = "to"
    if l["id"] == "hop1_glow": l["width"] = {"curve": [[0, 1.3], [0.3, 1.0], [1, 0.5]], "ease": "out"}
    if l["id"] == "hop1_core": l["width"] = {"curve": [[0, 0.26], [0.3, 0.2], [1, 0.09]], "ease": "out"}
    if l["type"] == "beam" and l["id"].startswith("hop"): l["opacity"] = {"curve": [[0, 1], [0.3, 0.55], [0.4, 1], [0.6, 0.6], [0.7, 0.95], [1, 0]], "ease": "hold"}
    if "zap" in l["id"] or l["id"] == "t1_ground": l["width"] = 0.06
save("arc", 0.55, BOLT, hop, points=HAND)
crawl = take("energy/chain_lightning_3d", "t1_zap_1", "t1_zap_2", "t1_sparks", shift=0.13)
for i, l in enumerate(crawl):
    l.pop("follow", None)
    if l["type"] == "beam": l.update({"from": [0, 0.35 - 0.6 * i, 0.16], "width": 0.07, "life": 0.4})
save("crackle", 0.5, BOLT, crawl)

# --- mind and jump ---
save("lift_motes", 2.6, MIND, [{"id": "pebbles", "type": "burst", "role": "debris", "life": 1.6, "rate": 16, "emit_shape": "ring", "emit_size": [1.6, 0, 0], "direction": [0, 1, 0],
     "spread": 0.05, "speed": [0.5, 1.3], "lifetime": [0.8, 1.0], "size": [0.03, 0.07], "mesh": {"shape": "sphere", "radius": 1, "segments": 4}, "orient": "tumble", "spin": [60, 200],
     "shade": 0.6, "color": "#77706a", "blend": "mix", "emission": 1}])
gone = [{"id": "in", "type": "burst", "role": "sparks", "life": 0.18, "rate": 700, "emit_shape": "box", "emit_size": [0.35, 0.95, 0.25], "speed": 0, "attract": 1, "attract_to": [0, 0, 0],
         "lifetime": [0.16, 0.22], "size": [0.06, 0.14], "stretch": 0.05, "shape": "spark", "color": [[0, "$secondary"], [1, "$core"]], "emission": 3},
        {"id": "slit", "type": "sprite", "role": "core", "start": 0.1, "life": 0.22, "size": {"curve": [[0, [1.7, 2.8]], [0.5, [0.45, 3.2]], [1, [0.05, 0.6]]]},
         "material": {"nodes": [{"id": "g", "op": "shape", "shape": "glow", "radius": 1, "thickness": 1.2},
                                {"id": "ramp", "op": "gradient_map", "in": "g", "gradient": [[0, "$secondary"], [0.5, "$primary"], [0.85, "$core"]]}], "color": "ramp", "alpha": "g", "emission": 3}}]
JUMP = {"core": "#f2fff9", "primary": "#4df0b4", "secondary": "#0aa87c", "accent": "#c4ffe8", "dark": "#02271c"}
save("vanish", 0.7, JUMP, gone)
back = copy.deepcopy(gone)
back[0].update(speed=[2, 5], radial=1, drag=5, emit_size=[0.15, 0.8, 0.15], lifetime=[0.25, 0.4])
del back[0]["attract"], back[0]["attract_to"]
back[1].update(start=0, size={"curve": [[0, [0.2, 3.2]], [0.4, [1.7, 2.8]], [1, [0.2, 0.8]]]})
save("appear", 0.7, JUMP, back)

# --- water ---
WATER = {"core": "#f4fdff", "primary": "#58c3ee", "secondary": "#1c7fc4", "accent": "#c4efff", "dark": "#0b3b63"}
gush = {"id": "gush", "type": "burst", "role": "core", "life": 0.95, "rate": 150, "direction": [1, 0.1, 0], "spread": 0.045, "speed": [11, 13], "drag": 0.7, "gravity": -3.5,
        "lifetime": [0.38, 0.5], "size": [0.75, 1.1], "size_over_life": [[0, 0.3], [0.4, 0.8], [1, 1.5]], "alpha_over_life": [[0, 0.95], [0.75, 0.9], [1, 0]], "shape": "smoke",
        "blend": "mix", "color": [[0, "$accent"], [0.35, "$primary"], [1, "$secondary"]], "emission": 1.0}
foam = {**gush, "id": "foam", "rate": 70, "size": [0.3, 0.5], "spread": 0.07, "color": [[0, "$core"], [1, "$accent"]], "alpha_over_life": [[0, 0.9], [0.7, 0.7], [1, 0]]}
drops = {"id": "drops", "type": "burst", "role": "sparks", "life": 0.95, "rate": 170, "direction": [1, 0.15, 0], "spread": 0.1, "speed": [9, 13], "gravity": -9.8, "ground": -1.0, "on_ground": "die",
         "lifetime": [0.5, 0.9], "size": [0.03, 0.07], "stretch": 0.03, "orient": "velocity", "shape": "dot", "blend": "mix", "color": [[0, "$core"], [1, "$primary"]], "emission": 1.2}
save("water_jet", 1.8, WATER, [gush, foam, drops])
save("water_hit", 1.6, WATER, [{**drops, "id": "crown", "life": 0.6, "rate": 260, "direction": [0.5, 0.8, 0], "spread": 0.5, "speed": [3, 8], "drag": 0.6},
     {**foam, "id": "splash", "life": 0.55, "rate": 60, "direction": [0.4, 0.5, 0], "spread": 0.6, "speed": [1.5, 4], "drag": 3, "size": [0.6, 1.1], "lifetime": [0.35, 0.6]}])

# --- beams: thin and steady from the eyes, broad and clean for light, full and gold for life energy, violet for plasma ---
def beam(name, colours, widths, seconds=0.85):
    ls = take("energy/laser_3d", "beam_outer", "beam_glow", "beam_core", "impact_light", "impact_flare", "contact_sparks", "spark_stream", "smoke", shift=0.3)
    for l in ls:
        if l["type"] == "beam":
            w = widths[l["id"]]
            l["life"] = seconds
            l["width"] = {"curve": [[0, 0], [0.04, w * 1.5], [0.14, w], [0.5, w * 0.92], [0.85, w], [1, 0]], "ease": "out"}
        elif l["id"] == "smoke":
            l["life"] = seconds
    save(name, seconds + 0.6, {**colours, "smoke": "#8c8580"}, ls, points=HAND)
EYES = {"core": "#fff3e0", "primary": "#ff3a1c", "secondary": "#d00f0a", "accent": "#ffb08a", "dark": "#2a0402"}
SUN = {"core": "#ffffff", "primary": "#ffe26a", "secondary": "#ffb21f", "accent": "#fff6c8", "dark": "#3a2600"}
beam("eye_beam", EYES, {"beam_outer": 0.34, "beam_glow": 0.17, "beam_core": 0.06})
beam("light_beam", SUN, {"beam_outer": 1.0, "beam_glow": 0.6, "beam_core": 0.3}, 0.6)
LIFE = {"core": "#ffffff", "primary": "#4fb4ff", "secondary": "#1f5cff", "accent": "#d2f0ff", "dark": "#04123a"}
def coloured(name, was, colours):
    d = json.load(open(OUT + was + ".vfx.json"))
    d["name"] = name
    d["palette"].update(colours)
    return d
for name, was in [("life_charge", "force_charge"), ("life_bolt", "force_bolt"), ("life_hit", "force_hit")]:
    d = coloured(name, was, LIFE)
    for l in d["layers"]:
        if was == "force_bolt" and l["type"] == "beam":          # a wave of it: half again as thick, and it lasts
            l["life"] = 1.0
            grow = {"core": 0.95, "sheath": 1.0}.get(l["id"], 1.3)
            for key in l["width"]["curve"]: key[1] = round(key[1] * grow, 3)
        if was == "force_charge" and l["id"] == "charge":
            for key in l["size"]["curve"]: key[1] = round(key[1] * 1.7, 3)
    if was == "force_bolt": d["duration"] = 1.05
    json.dump(d, open(OUT + name + ".vfx.json", "w"), indent=1)

# --- an explosion. No cracks: those only when the ground really broke ---
boom = take("combat/explosion_3d", "light", "scorch", "smoke", "core", "fireball", "shock_bend", "sparks", "embers", "dust", shift=0.045)
save("boom", 3.0, {**json.load(open(SRC + "combat/explosion_3d.vfx.json"))["palette"]}, boom)

# --- glass, a cut, a card ---
GLASS = {"core": "#ffffff", "primary": "#bdf0f2", "secondary": "#6fc3cf", "accent": "#e6ffff", "dark": "#0d3a40"}
splinters = {"id": "splinters", "type": "burst", "role": "debris", "life": 0.1, "count": 34, "direction": [-0.4, 0.6, 0], "spread": 0.8, "speed": [2, 6], "gravity": -9.8, "ground": -1.0, "on_ground": "bounce",
             "bounce": 0.25, "friction": 0.5, "lifetime": [0.9, 1.5], "size": [0.09, 0.22], "shape": "diamond", "orient": "tumble", "spin": [300, 900], "blend": "mix", "color": [[0, "$core"], [1, "$primary"]], "emission": 1.3}
save("glass_hit", 1.7, GLASS, [splinters])
AIR = {"core": "#ffffff", "primary": "#d6f3f2", "secondary": "#8fc9cf", "accent": "#ffffff", "dark": "#112233"}
save("cut_hit", 0.6, AIR, [{"id": "line", "type": "sprite", "role": "core", "life": 0.26, "size": {"curve": [[0, [0.5, 0.7]], [0.3, [3.4, 0.5]], [1, [4.2, 0.04]]], "ease": "out"}, "rotation": [0, 0, 32],
     "material": {"nodes": [{"id": "g", "op": "shape", "shape": "glow", "radius": 1, "thickness": 0.9}], "color": "$core", "alpha": "g", "emission": 3}},
     {**sparks, "id": "bits", "life": 0.1, "rate": 220, "direction": [0.6, 0.4, 0], "spread": 0.4, "color": [[0, "$core"], [1, "$secondary"]]}])
CARD = {"core": "#fff4ff", "primary": "#ff62d8", "secondary": "#b01fd0", "accent": "#ffc4f4", "dark": "#2a0430"}
json.dump(coloured("card_hit", "force_hit", CARD), open(OUT + "card_hit.vfx.json", "w"), indent=1)
save("card_glow", 0.9, CARD, [{**sparks, "id": "trail", "life": 0.6, "rate": 120, "direction": [-1, 0, 0], "spread": 0.2, "speed": [0.5, 2], "drag": 2, "lifetime": [0.2, 0.4], "gravity": 0}])

# --- a scream: the air itself bends, and dust is swept along the road ---
bends = []
for i in range(9):          # pushes of air, each wider and further along than the last
    d = take("impact_3d", "shock_bend")[0]
    x = 0.5 + 0.5 * i
    d.update(id="bend_%d" % i, start=round(0.02 + x / 21, 3), life=0.24, position=[x, 0, 0], size={"curve": [[0, 0.5 + 0.35 * x], [1, 0.8 + 0.6 * x]], "ease": "out"})
    bends.append(d)
save("scream", 1.3, EARTH, bends + [dust("swept", count=44, size=(0.5, 1.0), speed=(9, 17), color="#d8d0c2", position=[0.6, -1.2, 0], direction=[1, 0.06, 0], spread=0.16, radial=0, drag=1.6, emit_size=[0.25, 0, 0])])

# --- the same shapes in other matter: a stream, a splash or a blast is told apart by its colours, weight and speed ---
def recoloured(name, was, colours, **by_id):
    d = coloured(name, was, colours)
    change(d["layers"], **by_id)
    json.dump(d, open(OUT + name + ".vfx.json", "w"), indent=1)
ODD_FIRE = {"core": "#f4ffd8", "primary": "#4df07c", "secondary": "#6a2bd0", "accent": "#c8ff8a", "dark": "#12042a"}
odd = [[0, "#eaffb0"], [0.2, "$accent"], [0.5, "$primary"], [0.85, "$secondary"], [1, "#1e1038"]]
recoloured("odd_fire_jet", "fire_jet", ODD_FIRE, jet={"color": odd}, root={"color": [[0, "#f4ffd8"], [1, "$accent"]]})
recoloured("odd_burning", "burning", ODD_FIRE)
PLASMA = {"core": "#ffffff", "primary": "#e25cff", "secondary": "#7a2bff", "accent": "#ffc9ff", "dark": "#18043a"}
beam("plasma_beam", PLASMA, {"beam_outer": 0.9, "beam_glow": 0.42, "beam_core": 0.14}, 0.5)
RAYS = {"core": "#fbffd8", "primary": "#a6ff1f", "secondary": "#3f9e1f", "accent": "#e6ff9a", "dark": "#0c2404"}
beam("ray_beam", RAYS, {"beam_outer": 1.2, "beam_glow": 0.3, "beam_core": 0.05}, 0.9)
def matter(name, colours, over=None, foamy=None, dripping=None):
    ls = [{**gush, **(over or {})}]
    if foamy is not False: ls.append({**foam, **(foamy or {})})
    if dripping is not False: ls.append({**drops, **(dripping or {})})
    save(name, 1.8, colours, ls)
STEAM = {"core": "#ffffff", "primary": "#eef3f5", "secondary": "#cfd9de", "accent": "#ffffff", "dark": "#7d8a92"}
matter("steam_jet", STEAM, {"gravity": 2.5, "size": [1.0, 1.5], "size_over_life": [[0, 0.18], [1, 1.7]], "alpha_over_life": [[0, 0.75], [0.6, 0.5], [1, 0]]}, {"gravity": 2.5}, False)
MUD = {"core": "#a9825a", "primary": "#7b5636", "secondary": "#54391f", "accent": "#94704a", "dark": "#2b1c0e"}
OIL = {"core": "#6a6480", "primary": "#1b1a1e", "secondary": "#0c0b0f", "accent": "#4a4658", "dark": "#050507"}
matter("mud_jet", MUD, {"alpha_over_life": [[0, 1], [0.8, 1], [1, 0]], "gravity": -5, "color": [[0, "$primary"], [1, "$secondary"]]}, {"color": [[0, "$accent"], [1, "$primary"]]}, {"color": [[0, "$primary"], [1, "$secondary"]], "size": [0.05, 0.12]})
recoloured("mud_hit", "water_hit", MUD, crown={"color": [[0, "$primary"], [1, "$secondary"]], "size": [0.05, 0.13]}, splash={"color": [[0, "$accent"], [1, "$secondary"]]})
matter("oil_jet", OIL, {"alpha_over_life": [[0, 1], [0.8, 1], [1, 0]], "gravity": -5, "color": [[0, "$primary"], [1, "$secondary"]]}, {"color": [[0, "$accent"], [1, "$primary"]]}, {"color": [[0, "$primary"], [1, "$secondary"]], "size": [0.05, 0.12]})
recoloured("oil_hit", "water_hit", OIL, crown={"color": [[0, "$primary"], [1, "$secondary"]], "size": [0.05, 0.13]}, splash={"color": [[0, "$accent"], [1, "$secondary"]]})
LAVA = {"core": "#fff2b0", "primary": "#ff7a1a", "secondary": "#c22a0c", "accent": "#ffc24a", "dark": "#2a0a06"}
matter("lava_jet", LAVA, {"alpha_over_life": [[0, 1], [0.85, 1], [1, 0]], "gravity": -6, "size": [0.55, 0.85], "color": [[0, "$core"], [0.3, "$accent"], [0.6, "$primary"], [1, "$secondary"]], "emission": 2.0},
       False, {"color": [[0, "$accent"], [0.6, "$primary"], [1, "#4a1a10"]], "size": [0.05, 0.12], "emission": 2.4})
# you can't see wind, only what it carries: streaks of dust in the air, and dust along the road
gusts = {"id": "gusts", "type": "burst", "role": "trail", "life": 0.7, "rate": 60, "seed": 17, "emit_shape": "sphere", "emit_size": [0.45, 0, 0], "direction": [1, 0.05, 0], "spread": 0.1, "speed": [11, 17], "drag": 1.0, "orbit": [-260, 260], "orbit_axis": [1, 0, 0],
         "lifetime": [0.35, 0.55], "ribbon": 0.16, "ribbon_segments": 10, "size": [0.06, 0.14], "alpha_over_life": [[0, 0], [0.2, 0.75], [0.7, 0.6], [1, 0]], "color": "#f2efe6", "blend": "mix", "emission": 1.1}
save("wind_jet", 1.3, EARTH, bends[::2] + [gusts, dust("swept", count=60, size=(0.5, 1.1), speed=(10, 18), color="#dcd6ca", position=[0.4, -1.0, 0], direction=[1, 0.12, 0], spread=0.2, radial=0, drag=1.3, emit_size=[0.4, 0, 0])])
# what small hard things do when they land, by colour: gold, bullets, blades, playing cards
for name, light, dark in [("gold_hit", "#fff2a8", "#e0a020"), ("paper_hit", "#ffffff", "#d8ccaa"), ("steel_hit", "#ffffff", "#93a3b2")]:
    save(name, 1.7, {**GLASS, "core": light, "primary": dark}, [{**splinters, "count": 18}])
save("muzzle", 0.5, FIRE, take("combat/muzzle_flash_3d", *[l["id"] for l in json.load(open(SRC + "combat/muzzle_flash_3d.vfx.json"))["layers"]]))
save("sparkle_hit", 2.2, {**CARD, "accent": "#ffe45c", "smoke": "#b9b2c4"}, [{"id": "burst_%d" % i, "type": "burst", "role": "sparks", "start": 0.12 * i, "life": 0.05, "count": 44, "radial": 1, "emit_shape": "sphere", "emit_size": [0.05, 0, 0],
     "position": [0.5 * (i - 1), 0.35 * (i % 2), 0.4 * (1 - i)], "speed": [4, 7], "drag": 3, "gravity": -3, "lifetime": [0.6, 1.1], "size": [0.05, 0.1], "stretch": 0.04, "shape": "spark", "color": [[0, "$core"], [0.25, c], [1, c]], "emission": 3.2}
     for i, c in enumerate(["#ff4f8b", "#ffd93d", "#2fb7ff"])])
ACID = {"core": "#f2ffb0", "primary": "#a5e01e", "secondary": "#5b9a12", "accent": "#d6ff5a", "dark": "#1c2e05"}
matter("acid_jet", ACID, {"alpha_over_life": [[0, 1], [0.8, 1], [1, 0]], "gravity": -5, "color": [[0, "$accent"], [0.5, "$primary"], [1, "$secondary"]]}, {"color": [[0, "$core"], [1, "$primary"]]}, {"color": [[0, "$accent"], [1, "$primary"]], "size": [0.05, 0.11]})
recoloured("acid_hit", "water_hit", ACID, crown={"color": [[0, "$accent"], [1, "$secondary"]], "size": [0.05, 0.12]}, splash={"color": [[0, "$accent"], [1, "$secondary"]]})
AURA = {"core": "#fffbe0", "primary": "#ffd23a", "secondary": "#ff9d14", "accent": "#fff09a", "dark": "#7a4a04"}
recoloured("aura", "burning", AURA)
# one flame with no light of its own, for hands, head and shoulders
for name, was in [("lick", "burning"), ("aura_lick", "aura")]:
    d = json.load(open(OUT + was + ".vfx.json"))
    d["name"] = name
    d["layers"] = [l for l in d["layers"] if l["id"] in ("flame_main", "flame_left")]
    json.dump(d, open(OUT + name + ".vfx.json", "w"), indent=1)

# --- magic that runs from one person to another, and what it does around the one it reaches ---
# These are drawn in whatever colours a power has: PowerShow.play and home take them. The violet here is only a stand-in.
# What homes starts at the hand, bows out and arrives where PowerShow.home sends it.
PICTURES = {n: {"path": "res://powers/looks/pictures/%s.png" % n, "tiles": "none", "srgb": True} for n in ("heart", "note", "smoke", "star", "bubble", "wish_star", "grit")}
PICTURES["puff"] = {"path": TEX + "smoke_puff_8x8.png", "tiles": "none"}
def shape(name, seconds, *layers): save(name, seconds, MIND, copy.deepcopy(list(layers)), assets=PICTURES)
FADE = [[0, 0], [0.12, 1], [0.75, 0.9], [1, 0]]
homing = {"type": "burst", "emit_shape": "sphere", "emit_size": [0.06, 0, 0], "radial": 1, "speed": [3.5, 7], "drag": 2.5, "attract": 1, "attract_to": [4, 0, 0], "attract_power": 1.7, "lifetime": [0.42, 0.6]}
comets = {**homing, "id": "comets", "role": "trail", "life": 0.6, "rate": 30, "seed": 5, "ribbon": 0.24, "ribbon_segments": 12, "size": [0.15, 0.26], "size_over_life": [[0, 0.4], [0.2, 1], [1, 0.8]],
          "color": [[0, "$accent"], [0.4, "$primary"], [1, "$secondary"]], "emission": 2.0}
heads = {**homing, "id": "heads", "role": "core", "life": 0.6, "rate": 30, "seed": 5, "shape": "dot", "size": [0.12, 0.2], "color": [[0, "$core"], [0.3, "$accent"], [1, "$primary"]], "emission": 1.7}
glitter = {**homing, "id": "glitter", "role": "sparks", "life": 0.6, "rate": 70, "seed": 8, "speed": [4, 9], "lifetime": [0.45, 0.75], "attract": 0.9, "shape": "texture", "texture": "star", "size": [0.08, 0.16], "flicker": 0.4,
           "color": [[0, "$core"], [0.5, "$accent"], [1, "$primary"]], "emission": 2.4}
hand_glow = {"id": "light", "type": "light", "role": "light", "position": [0.3, 0.6, 0], "color": "$primary", "range": 4, "life": 0.8, "energy": {"curve": [[0, 0], [0.15, 0.9], [0.7, 0.6], [1, 0]]}}
shape("comets", 1.35, hand_glow, comets, heads, glitter)
MIX = {"blend": "mix", "emission": 1.0}
wisp = {**homing, "id": "wisp", "role": "smoke", "life": 0.6, "rate": 60, "seed": 6, "lifetime": [0.45, 0.65], "shape": "texture", "texture": "smoke", "size": [0.4, 0.7], "size_over_life": [[0, 0.35], [0.5, 1], [1, 0.7]],
        "alpha_over_life": [[0, 0], [0.15, 0.85], [0.8, 0.8], [1, 0]], "spin": [-160, 160], "color": [[0, "$primary"], [1, "$secondary"]], **MIX}
shape("dark_comets", 1.35, wisp, {**comets, "ribbon": 0.28, "size": [0.14, 0.24], "color": [[0, "$secondary"], [1, "$dark"]], **MIX}, {**glitter, "rate": 26, "color": [[0, "$accent"], [1, "$primary"]], "emission": 1.6})
roll = {**homing, "id": "roll", "role": "smoke", "life": 0.75, "rate": 70, "seed": 7, "speed": [1.5, 4], "attract": 0.92, "attract_power": 1.2, "lifetime": [0.6, 0.95], "shape": "texture", "texture": "smoke", "size": [1.0, 1.5],
        "size_over_life": [[0, 0.2], [0.6, 0.9], [1, 1.25]], "alpha_over_life": [[0, 0], [0.12, 0.8], [0.7, 0.7], [1, 0]], "spin": [-60, 60], "color": [[0, "$accent"], [0.4, "$primary"], [1, "$secondary"]], **MIX}
shape("cloud_roll", 1.75, roll)
shape("cloud_stay", 2.0, {"id": "stay", "type": "burst", "role": "smoke", "life": 1.0, "rate": 34, "seed": 3, "emit_shape": "box", "emit_size": [0.45, 0.75, 0.45], "radial": 1, "speed": [0.2, 0.7], "gravity": 0.15, "orbit": [20, 60], "lifetime": [0.6, 0.95],
      "shape": "texture", "texture": "smoke", "size": [0.8, 1.35], "size_over_life": [[0, 0.5], [1, 1.2]], "alpha_over_life": [[0, 0], [0.2, 0.6], [0.7, 0.5], [1, 0]], "spin": [-50, 50], "color_random": [[0, "$primary"], [0.5, "$accent"], [1, "$secondary"]], "color": "#ffffff", **MIX})
coils = take("magic/buff_spirals_3d", "spiral", "spiral_back")
for l, many, size in zip(coils, (16, 12), ([0.12, 0.18], [0.07, 0.1])):
    l.update(rate=many, prewarm=False, life=0.9, position=[0, -0.95, 0], speed=[1.7, 2.3], lifetime=[0.75, 0.95], ribbon=0.32, size=size)
    l["orbit"] = [round(o * 1.7) for o in l["orbit"]]
motes = {"id": "motes", "type": "burst", "role": "ambient", "life": 0.9, "rate": 40, "seed": 33, "emit_shape": "box", "emit_size": [0.35, 0.8, 0.35], "direction": [0, 1, 0], "spread": 0.2, "speed": [0.3, 0.9], "lifetime": [0.5, 0.8],
         "shape": "texture", "texture": "star", "size": [0.07, 0.14], "flicker": 0.4, "alpha_over_life": FADE, "color": [[0, "$core"], [0.5, "$accent"], [1, "$primary"]], "emission": 2.6}
body_light = {"id": "light", "type": "light", "role": "light", "position": [0, 0.6, 0], "color": "$primary", "range": 3.5, "life": 1.4, "energy": {"curve": [[0, 0], [0.1, 1.0], [0.6, 0.6], [1, 0]]}}
shape("coil", 1.9, body_light, *coils, motes)
dark_coils = copy.deepcopy(coils)
for l in dark_coils: l.update(color=[[0, "$secondary"], [1, "$dark"]], size=[round(s * 1.7, 3) for s in l["size"]], **MIX)
shape("dark_coil", 1.9, *dark_coils, {"id": "smoke", "type": "burst", "role": "smoke", "life": 0.9, "rate": 24, "seed": 9, "emit_shape": "box", "emit_size": [0.3, 0.75, 0.3], "direction": [0, 1, 0], "spread": 0.2, "speed": [0.3, 0.9], "lifetime": [0.6, 0.9],
      "shape": "texture", "texture": "smoke", "size": [0.45, 0.8], "spin": [-80, 80], "alpha_over_life": [[0, 0], [0.2, 0.7], [1, 0]], "color": [[0, "$primary"], [1, "$secondary"]], **MIX})
light_from_above = take("magic/level_up_3d", "column", "streaks", "sparkles_down", shift=0.08)
for l in light_from_above:
    l["position"] = [0, l.get("position", [0, 0, 0])[1] - 0.95, 0]
    if l["type"] == "mesh_shell": l.update(life=round(l["life"] * 1.4, 2), opacity=0.6)
shape("shine", 1.9, body_light, *light_from_above)
# bits that come off somebody and blow away from the one who does it, which is along +x
crumbs = {"id": "crumbs", "type": "burst", "role": "debris", "life": 0.8, "rate": 230, "seed": 12, "emit_shape": "box", "emit_size": [0.22, 0.85, 0.28], "direction": [1, 0.35, 0], "spread": 0.35, "speed": [0.6, 2.6], "gravity": -1.2, "lifetime": [0.5, 0.9],
          "size": [0.04, 0.11], "mesh": {"shape": "sphere", "radius": 1, "segments": 4}, "orient": "tumble", "spin": [100, 500], "shade": 0.6, "size_over_life": [[0, 1], [0.6, 1], [1, 0]], "color_random": [[0, "$primary"], [0.5, "$accent"], [1, "$secondary"]], "color": "#ffffff", **MIX}
shape("crumble", 1.8, crumbs, {"id": "haze", "type": "burst", "role": "smoke", "life": 0.8, "rate": 22, "seed": 13, "emit_shape": "box", "emit_size": [0.25, 0.7, 0.25], "direction": [1, 0.3, 0], "spread": 0.3, "speed": [0.5, 1.6], "lifetime": [0.5, 0.9],
      "shape": "texture", "texture": "smoke", "size": [0.5, 0.9], "alpha_over_life": [[0, 0], [0.2, 0.45], [1, 0]], "color": "$primary", **MIX})
# grains in a hurry: sand, ash and rust
grains = {**homing, "id": "grains", "role": "debris", "life": 0.8, "rate": 700, "seed": 14, "speed": [2, 5], "attract": 0.95, "attract_power": 1.3, "lifetime": [0.4, 0.65], "size": [0.04, 0.09], "stretch": 0.02, "orient": "velocity", "shape": "dot",
          "color_random": [[0, "$primary"], [0.5, "$accent"], [1, "$secondary"]], "color": "#ffffff", **MIX}
shape("grains", 1.5, grains, {**roll, "life": 0.7, "rate": 60, "size": [0.75, 1.15], "alpha_over_life": [[0, 0], [0.12, 0.75], [0.7, 0.65], [1, 0]]})
def pictures(name, picture, size, **more):
    fly = {**homing, "id": "fly", "role": "core", "life": 0.65, "rate": 22, "seed": 15, "lifetime": [0.55, 0.8], "shape": "texture", "texture": picture, "size": size, "size_over_life": [[0, 0.3], [0.3, 1], [1, 0.9]],
           "color_random": [[0, "$primary"], [0.5, "$accent"], [1, "$secondary"]], "color": "#ffffff", "blend": "mix", "emission": 1.15, **more}
    shape(name, 1.5, {**comets, "rate": 14, "size": [0.05, 0.08]}, fly, {**glitter, "rate": 26, "size": [0.05, 0.1]})
pictures("hearts", "heart", [0.75, 1.15])
pictures("notes", "note", [0.6, 0.9])
pictures("stars", "wish_star", [0.85, 1.25])
# round, thin and shiny, and they pop where they arrive
shape("bubbles", 1.7, {**homing, "id": "skins", "role": "core", "life": 0.7, "rate": 40, "seed": 16, "speed": [2, 5], "attract": 0.93, "lifetime": [0.6, 0.95], "shape": "texture", "texture": "bubble", "size": [0.35, 0.85],
      "size_over_life": [[0, 0.3], [0.4, 1], [1, 1.1]], "alpha_over_life": [[0, 0.9], [0.95, 0.9], [1, 0]], "color_random": [[0, "$primary"], [0.5, "$accent"], [1, "$secondary"]], "color": "#ffffff", "blend": "mix", "emission": 1.3})
# a way to somewhere else: it stands up in front of them, is open for a moment and closes. It faces along x.
gate = take("energy/portal_3d", "void", "haze", "swirl", "rim_glow", "inflow", "motes")
for l in gate:
    l["life"] = 1.5
    if l["type"] == "burst": l["prewarm"] = False
    else: l["size"] = {"curve": [[0, 0.05], [0.18, l["size"] * 1.1], [0.8, l["size"] * 1.1], [1, 0.02]], "ease": "in_out"}
save("portal", 1.8, json.load(open(SRC + "energy/portal_3d.vfx.json"))["palette"], gate)
print(len(os.listdir(OUT)), "effects")
