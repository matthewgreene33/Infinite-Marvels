"""Turns ready-made animations into view/moves.json: for each clip, the way every limb points in each frame.
Fighter puts its own arm and leg lengths back in, so any body can use them. Both sets are free to use (CC0):
the Quaternius Universal Animation Library, and the clips of Mesh2Motion (github.com/Mesh2Motion/mesh2motion-app,
static/assets/human/animations), which tools/open_clips.mjs has to unpack first.
python3 -I tools/bake_moves.py AnimationLibrary_Godot_Standard.gltf <folder of unpacked Mesh2Motion clips> view/moves.json"""
import json, os, sys
import numpy as np

CLIPS = ["Idle_Loop", "Idle_Talking_Loop", "Walk_Loop", "Jog_Fwd_Loop", "Sprint_Loop", "Punch_Enter", "Punch_Jab", "Punch_Cross", "Hit_Chest", "Hit_Head",
         "Spell_Simple_Enter", "Spell_Simple_Idle_Loop", "Spell_Simple_Shoot", "Spell_Simple_Exit", "Pistol_Idle_Loop", "Pistol_Shoot", "PickUp_Table",
         "Push_Loop", "Fixing_Kneeling", "Sitting_Idle_Loop", "Sword_Attack", "Crouch_Idle_Loop", "Crouch_Fwd_Loop", "Interact", "Driving_Loop"]
MORE = {"flying-forward": "Fly_Loop", "flying-forward-super": "Fly_Super_Loop", "levitate-entrance": "Levitate_Enter", "levitate-idle": "Levitate_Loop",
        "freefall": "Freefall_Loop", "tumbling": "Fall_Tumbling_Loop", "glide": "Glide_Loop", "land-three-point": "Land_Three_Point", "ninjajump-land": "Ninja_Land",
        "attack-ground-pound": "Ground_Pound", "two-handed-overhead-slam": "Overhead_Slam", "jump-attack": "Jump_Attack", "two-hand-blast": "Two_Hand_Blast",
        "power-burst": "Power_Burst", "power-up": "Power_Up", "hit-knockback": "Hit_Knockback", "melee-hook": "Melee_Hook", "kick-front": "Kick_Front",
        "kick-roundhouse": "Kick_Roundhouse", "kick-side": "Kick_Side", "kick-spin": "Kick_Spin", "kick-breach": "Kick_Breach", "dodge-back": "Dodge_Back",
        "dodge-left": "Dodge_Left", "dodge-right": "Dodge_Right", "fighting-idle": "Fight_Idle_Loop", "backflip": "Backflip", "defend": "Defend",
        "overhandthrow": "Overhand_Throw", "laytoidle": "Get_Up", "meditate": "Meditate_Loop",
        "rope-pull": "Rope_Pull", "cheer-two-arms": "Raise_Both_Arms", "zombie-yell": "Roar", "angry": "Angry", "insult": "Taunt", "victory": "Victory",
        "dance-simple": "Dance_Loop", "dance-arm-pump": "Dance_Arm_Pump_Loop", "pray": "Pray_Loop", "kneel": "Kneel", "dizzy": "Dizzy_Loop", "confused": "Confused",
        "sit-ground-crying": "Cry_Loop", "tired-hunched": "Tired_Loop", "tired-kneeling": "Tired_Kneeling_Loop", "shiver": "Shiver_Loop", "sleeping": "Sleep_Loop",
        "drunk-walk": "Drunk_Walk_Loop", "idle-hurt": "Idle_Hurt_Loop", "zombie-walk": "Zombie_Walk_Loop", "zombie-idle": "Zombie_Idle_Loop", "zombie-scratch": "Zombie_Scratch",
        "death-a": "Fall_Down", "reject": "Reject"}
FPS = 30
LEG = 0.38      # of Fighter, to work out how fast a stride carries it
B = {"pelvis": "DEF-hips", "chest": "DEF-spine.003", "head": "DEF-head"}
for s in "LR":
    B.update({"sh" + s: "DEF-upper_arm." + s, "el" + s: "DEF-forearm." + s, "ha" + s: "DEF-hand." + s, "hip" + s: "DEF-thigh." + s, "kn" + s: "DEF-shin." + s, "ft" + s: "DEF-foot." + s})
LIMBS = [("pelvis", "neck"), ("neck", "head"), ("neck", "shL"), ("neck", "shR"), ("shL", "elL"), ("elL", "haL"), ("shR", "elR"), ("elR", "haR"),
         ("pelvis", "hipL"), ("pelvis", "hipR"), ("hipL", "knL"), ("knL", "ftL"), ("hipR", "knR"), ("knR", "ftR")]

C = {"pelvis": "pelvis", "chest": "spine_03", "head": "head"}      # the same bones in the other set
for s in "LR":
    t = "_" + s.lower()
    C.update({"sh" + s: "upperarm" + t, "el" + s: "lowerarm" + t, "ha" + s: "hand" + t, "hip" + s: "thigh" + t, "kn" + s: "calf" + t, "ft" + s: "foot" + t})

def load(path):
    global d, data, parent, index, bones
    d = json.load(open(path))
    data = [open(os.path.join(os.path.dirname(path), b["uri"]), "rb").read() for b in d["buffers"]]
    parent = {c: i for i, n in enumerate(d["nodes"]) for c in n.get("children", [])}
    index = {n.get("name"): i for i, n in enumerate(d["nodes"])}
    bones = B if "DEF-hips" in index else C

def read(i):
    a = d["accessors"][i]
    v = d["bufferViews"][a["bufferView"]]
    n = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
    kind = {5126: np.float32, 5123: np.uint16, 5122: np.int16, 5121: np.uint8, 5120: np.int8}[a["componentType"]]
    out = np.frombuffer(data[v["buffer"]], kind, a["count"] * n, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, n).astype(float)
    return out / np.iinfo(kind).max if a.get("normalized") else out

def turn(q):
    x, y, z, w = q / np.linalg.norm(q)
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])

def at(times, vals, t, spin, step):
    k = int(np.clip(np.searchsorted(times, t) - 1, 0, len(times) - 1))
    j = min(k + 1, len(times) - 1)
    if step or j == k: return vals[k]
    u = np.clip((t - times[k]) / max(times[j] - times[k], 1e-6), 0, 1)
    b = vals[j] if not spin or np.dot(vals[k], vals[j]) >= 0 else -vals[j]
    return vals[k] * (1 - u) + b * u

def pose(tracks, t):
    done = {}
    def world(i):
        if i in done: return done[i]
        n = d["nodes"][i]
        get = {k: np.array(n.get(k, v), float) for k, v in [("translation", [0, 0, 0]), ("rotation", [0, 0, 0, 1]), ("scale", [1, 1, 1])]}
        for path, (times, vals, step) in tracks.get(i, {}).items(): get[path] = at(times, vals, t, path == "rotation", step)
        m = np.eye(4)
        m[:3, :3] = turn(get["rotation"]) * get["scale"]
        m[:3, 3] = get["translation"]
        done[i] = world(parent[i]) @ m if i in parent else m
        return done[i]
    p = {k: world(index[v])[:3, 3] for k, v in bones.items()}
    p["neck"] = (p["shL"] + p["shR"]) / 2
    return p

def tracks_of(a):
    out = {}
    for c in a["channels"]:
        s = a["samplers"][c["sampler"]]
        out.setdefault(c["target"]["node"], {})[c["target"]["path"]] = (read(s["input"])[:, 0], read(s["output"]), s.get("interpolation") == "STEP")
    return out

out = {}

def measure(rest):
    global high, legs
    high = rest["pelvis"][1]
    legs = np.linalg.norm(rest["hipL"] - rest["knL"]) + np.linalg.norm(rest["knL"] - rest["ftL"])

def bake(name, tr):
    long = max(v[0][-1] for n in tr.values() for v in n.values())
    n = max(2, round(long * FPS))
    frames, feet = [], []
    for k in range(n + 1):
        p = pose(tr, long * k / n)
        row = [p["pelvis"][0], p["pelvis"][1] / high, p["pelvis"][2]]
        for a, b in LIMBS:
            v = p[b] - p[a]
            row += list(v / np.linalg.norm(v))
        frames.append([round(float(x), 3) for x in row])
        feet.append([p["ftL"], p["ftR"]])
    # How fast the foot on the ground moves backward is how fast the body goes forward.
    f = np.array(feet)
    speed = 0.0
    if name in ["Walk_Loop", "Jog_Fwd_Loop", "Sprint_Loop", "Crouch_Fwd_Loop"]:
        back = -np.diff(f[:, :, 2], axis=0) * n / long
        low = np.minimum(f[1:, 0, 1], f[1:, 1, 1])
        low_foot = np.argmin(f[1:, :, 1], axis=1)
        speed = float(np.percentile([back[i, low_foot[i]] for i in range(n) if low[i] < f[:, :, 1].min() + 0.04], 80)) * 2 * LEG / legs
    out[name] = {"seconds": round(float(long), 3), "speed": round(speed, 2), "loop": name.endswith("_Loop"), "frames": frames}
    print(name, round(float(long), 2), "s", n, "frames, speed", round(speed, 2))

load(sys.argv[1])
by_name = {a["name"]: a for a in d["animations"]}
measure(pose(tracks_of(by_name["A_TPose"]), 0))
for name in CLIPS: bake(name, tracks_of(by_name[name]))
load(os.path.join(sys.argv[2], "rest-pose.gltf"))
measure(pose(tracks_of(d["animations"][0]), 0))
for clip, name in MORE.items():
    load(os.path.join(sys.argv[2], clip + ".gltf"))
    bake(name, tracks_of(d["animations"][0]))
json.dump(out, open(sys.argv[3], "w"), separators=(",", ":"))
print(os.path.getsize(sys.argv[3]))
