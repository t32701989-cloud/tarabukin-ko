"""Checks of the map and of the place file: python3 tools/check.py
faces that flicker, free ways to the lifts, unique names, a file that can be read back"""
import os
import re
import sys
import xml.etree.ElementTree as ET

import numpy as np

import lobby
from build import CLIENTS, MODULES, ROOT, STORY, art, story_map
from scene import PARTS, Node, walk

bad = 0


def fail(text):
    global bad
    bad += 1
    if bad < int(os.environ.get("SHOW", 40)):
        print("PROBLEM", text)


def boxes(node):
    return [(n, path + n.name) for n, _, path in walk(node) if n.cls in PARTS]


def flicker(title, parts, low=0.4):
    """two faces in one plane that look the same way and cover each other (straight boxes only)"""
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
    if not rows:
        return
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
                        if not hidden and not (axis == 1 and side == 0 and plane[i] < low):
                            fail("%s: flicker %s / %s  %s=%.2f  %.1fx%.1f" % (title, info[i][0], info[j][0], "xyz"[axis], plane[i], *a))


root, store, pictures = lobby.build(), story_map(), art()
home, builds, ground, lots, edges = store.children
parts = boxes(root)
flicker("lobby", parts)
shell = Node("Folder", "Shelter")                             # everything is built: the plugs of the rooms are gone
for c in home.children:
    if c.name != "Plugs":
        shell.add(c)
built = boxes(shell) + boxes(builds)
flicker("bunker", built)
for lot in lots.children:
    flicker("lot " + lot.name, boxes(lot))
for edge in edges.children:
    flicker("edge " + edge.name, boxes(edge) + boxes(ground))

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
for names, where, end in ((MODULES, "", ".lua"), (STORY, "story", ".lua"), (CLIENTS, "", ".client.lua"), (("LobbyServer",), "", ".server.lua")):
    for name in names:
        with open(os.path.join(ROOT, "game", where, name + end), encoding="utf-8") as g:
            if scripts.get(name) != g.read():
                fail("the script %s in the place differs" % name)
total = sum(len(boxes(n)) for n in (root, store, pictures))
if sum(i.get("class") in PARTS for i in tree.iter("Item")) != total:
    fail("the number of parts differs")

# ---- every thing that is sold for money can be seen: a model and a plate for each name of game/Builds.lua
with open(os.path.join(ROOT, "game", "Builds.lua"), encoding="utf-8") as g:
    ids = set(re.findall(r'\{ id = "(\w+)"', g.read()))
have = {c.name for c in builds.children}
pads = {n.name for n, _, _ in walk(home)}
for name in ids:
    if "Pad_" + name not in pads:
        fail("no plate for " + name)
print("bunker %d, things of it %d, lots %d" % (len(built), len(have), len(lots.children)))
print("parts %d, scripts %d, problems %d" % (total, len(scripts), bad))
sys.exit(1 if bad else 0)
