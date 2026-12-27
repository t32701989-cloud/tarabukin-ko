"""Checks of the map and of the place file: python3 tools/check.py
faces that flicker, free ways to the lifts, unique names, a file that can be read back"""
import os
import re
import sys
import xml.etree.ElementTree as ET

import numpy as np

import lobby
from build import MODULES, ROOT
from scene import PARTS, walk

bad = 0


def fail(text):
    global bad
    bad += 1
    if bad < 40:
        print("PROBLEM", text)


root = lobby.build()
parts = [(n, path + n.name) for n, _, path in walk(root) if n.cls in PARTS]

# ---- two faces in one plane that look the same way and cover each other: they flicker (straight boxes only)
rows, info = [], []
for n, path in parts:
    p = n.props
    if p["shape"] or n.cls != "Part" or p["t"] >= 0.9:
        continue
    R, c = np.array(p["cf"].R), np.array(p["cf"].p)
    if np.abs(np.abs(R).max(axis=1) - 1).max() > 1e-6:
        continue
    half = np.abs(R) @ np.array(p["size"]) / 2
    rows.append(np.concatenate([c - half, c + half]))
    info.append((path, p["color"], p["mat"]))
B = np.array(rows)
for axis in range(3):
    others = [a for a in range(3) if a != axis]
    for side in (0, 3):
        plane = B[:, axis + side]
        order = np.argsort(plane)
        for k, i in enumerate(order):
            for j in order[k + 1:]:
                if plane[j] - plane[i] > 0.012:
                    break
                a = [min(B[i, o + 3], B[j, o + 3]) - max(B[i, o], B[j, o]) for o in others]
                if min(a) > 0.05 and a[0] * a[1] > 0.12 and info[i][1:] != info[j][1:]:
                    # nobody sees a face that is inside a third box
                    mid = [(min(B[i, o + 3], B[j, o + 3]) + max(B[i, o], B[j, o])) / 2 for o in range(3)]
                    mid[axis] = plane[i] + (0.03 if side else -0.03)
                    hidden = ((B[:, :3] <= mid) & (B[:, 3:] >= mid)).all(axis=1).any()
                    if not hidden and not (axis == 1 and side == 0 and plane[i] < 0.4):
                        fail("flicker %s / %s  %s=%.2f  %.1fx%.1f" % (info[i][0], info[j][0], "xyz"[axis], plane[i], *a))

# ---- nothing stands in the way: from the start to the hall and into every lift
solid = []
for n, path in parts:
    p = n.props
    if p["solid"]:
        half = np.abs(np.array(p["cf"].R)) @ np.array(p["size"]) / 2
        c = np.array(p["cf"].p)
        solid.append((c - half, c + half, path))


def free(lo, hi, name):
    for a, b, path in solid:
        if all(a[i] < hi[i] and b[i] > lo[i] for i in range(3)):
            fail("%s: %s is in the way" % (name, path))


free((-7, 0.6, -112), (7, 9, 66), "road")
for i, z in enumerate((-26, -26, -58, -58, -90, -90)):
    s = -1 if i % 2 == 0 else 1
    a, b = sorted((s * 6, s * 45.5))
    free((a, 0.6, z - 6.2), (b, 9, z + 6.2), "lift %d" % (i + 1))

# ---- the parts that the scripts need
lifts = [n for n, _, _ in walk(root) if n.cls == "Model" and n.name.startswith("Lift")]
if sorted(n.name for n in lifts) != ["Lift%d" % i for i in range(1, 7)]:
    fail("the lifts are " + str([n.name for n in lifts]))
for m in lifts:
    names = [c.name for c in m.children]
    for need in ("Zone", "Block", "Exit", "Screen", "Lamp", "DoorL", "DoorR", "Depth"):
        if names.count(need) != 1:
            fail("%s has %d %s" % (m.name, names.count(need), need))

# ---- the place file
tree = ET.parse(os.path.join(ROOT, "Bunker.rbxlx")).getroot()
refs = [i.get("referent") for i in tree.iter("Item")]
if len(refs) != len(set(refs)):
    fail("two things have one number")
scripts = {}
for item in tree.iter("Item"):
    src = item.find("Properties/ProtectedString[@name='Source']")
    if src is not None:
        scripts[item.find("Properties/string[@name='Name']").text] = src.text
for name in (*MODULES, "LobbyServer", "LobbyClient"):
    f = next(f for f in os.listdir(os.path.join(ROOT, "game")) if f.split(".")[0] == name)
    with open(os.path.join(ROOT, "game", f), encoding="utf-8") as g:
        if scripts.get(name) != g.read():
            fail("the script %s in the place differs" % name)
if sum(i.get("class") in PARTS for i in tree.iter("Item")) != len(parts):
    fail("the number of parts differs")
print("parts %d, scripts %d, problems %d" % (len(parts), len(scripts), bad))
sys.exit(1 if bad else 0)
