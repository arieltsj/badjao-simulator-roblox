"""Seamless begging floor-sit loop from the generated clip's first frame (beg_sit_base.json).

- Arms: solved on the R15 rig, relaxed shoulders, hands in front of the lower chest; right = mirror of
  left (the generated right shoulder sat ~10 degrees high), so both hands hold the sign level.
- Arms stay still (the sign is welded to the right hand); breathing, a slow head sway and a tiny hip sway
  are sine waves whose periods divide the clip length, so the last frame equals the first.

Usage: python make_beg_sit.py  ->  beg_sit_loop.json (convert with to_rbxmx.py)
"""

import json
import math
import os

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
LENGTH, STEP = 6.0, 0.25

base = json.load(open(os.path.join(HERE, "beg_sit_base.json")))["root"]


def to_mat(c):
    m = np.eye(4)
    m[:3, 3] = c[:3]
    m[:3, :3] = np.array(c[3:]).reshape(3, 3)
    return m


def to_c(m):
    return [round(float(v), 5) for v in list(m[:3, 3]) + list(m[:3, :3].reshape(-1))]


def mirror(c):
    """Reflect a joint transform across the character's YZ plane (left <-> right)."""
    s = np.diag([-1.0, 1.0, 1.0])
    m = to_mat(c)
    out = np.eye(4)
    out[:3, :3] = s @ m[:3, :3] @ s
    out[:3, 3] = s @ m[:3, 3]
    return to_c(out)


def rot(axis, deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    m = np.eye(4)
    i, j = {"x": (1, 2), "y": (2, 0), "z": (0, 1)}[axis]
    m[i, i], m[i, j], m[j, i], m[j, j] = c, -s, s, c
    return m


def index(p, out):
    out[p["n"]] = p
    for k in p["k"]:
        index(k, out)
    return out


poses = index(base, {})
# Arms solved on a real R15 rig in Studio (grid search over the joint transforms, checked with a
# registered test sequence): hands in front of the mid chest at (+-0.6, 0.05, -1.25) in UpperTorso
# space, elbows relaxed below the shoulders. Right = mirror of left, so both hold the sign level.
IDENT = [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1]
poses["LeftUpperArm"]["c"] = [0, 0, 0, 0.86603, 0, -0.5, -0.08682, 0.98481, -0.15038, 0.4924, 0.17365, 0.85287]
poses["LeftLowerArm"]["c"] = [0, 0, 0, 1, 0, 0, 0, 0, -1, 0, 1, 0]  # elbow bent 90
poses["LeftHand"]["c"] = IDENT
for part in ("UpperArm", "LowerArm", "Hand"):
    poses["Right" + part]["c"] = mirror(poses["Left" + part]["c"])

# Standard R15 nesting. The generated clip nested the arms under Spine > Chest > Clavicle bones that
# R15 rigs don't have, and the animator then placed the arms differently from the joint maths.
R15 = ("HumanoidRootPart", [("LowerTorso", [
    ("UpperTorso", [("Head", []), ("LeftUpperArm", [("LeftLowerArm", [("LeftHand", [])])]),
                    ("RightUpperArm", [("RightLowerArm", [("RightHand", [])])])]),
    ("LeftUpperLeg", [("LeftLowerLeg", [("LeftFoot", [])])]),
    ("RightUpperLeg", [("RightLowerLeg", [("RightFoot", [])])]),
])])


def rebuild(node):
    name, kids = node
    p = poses[name]
    return {"n": name, "w": p["w"], "c": p["c"], "k": [rebuild(k) for k in kids]}


base = rebuild(R15)


def motion(name, t):
    w3, w6 = 2 * math.pi * t / 3.0, 2 * math.pi * t / 6.0
    if name == "UpperTorso":
        return rot("x", 1.4 * math.sin(w3))  # breathing
    if name == "Head":
        return rot("y", 7.0 * math.sin(w6)) @ rot("x", 2.5 * math.sin(w3 + 1.0))  # looking around a little
    if name == "LowerTorso":
        return rot("z", 0.8 * math.sin(w6))
    return None


def frame_pose(p, t):
    m = motion(p["n"], t)
    c = p["c"] if m is None else to_c(to_mat(p["c"]) @ m)
    return {"n": p["n"], "w": p["w"], "c": c, "k": [frame_pose(k, t) for k in p["k"]]}


n = int(round(LENGTH / STEP))
frames = [{"name": "Keyframe", "t": round(i * STEP, 4), "root": frame_pose(base, i * STEP)} for i in range(n + 1)]
data = {"name": "BegSitLoop", "loop": True, "priority": 2, "easingStyle": 0, "easingDir": 0, "frames": frames}
json.dump(data, open(os.path.join(HERE, "beg_sit_loop.json"), "w"), separators=(",", ":"))
first, last = frames[0]["root"], frames[-1]["root"]
assert json.dumps(first) == json.dumps(last), "loop seam"
print(f"{len(frames)} keyframes over {LENGTH}s, seamless")
