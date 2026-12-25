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
save("slam", 2.6, EARTH, take("combat/ground_slam_3d", "cracks", "dust", "plume", "rocks", "grit", shift=0.06))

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
print(len(os.listdir(OUT)), "effects")
