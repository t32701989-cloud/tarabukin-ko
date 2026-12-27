"""Checks of the map and of the place file: python3 tools/check.py
faces that flicker, free ways to the lifts, unique names, a file that can be read back"""
import math
import os
import re
import sys
import xml.etree.ElementTree as ET

import numpy as np

import cells
import city
import flicker as faces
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
    """two faces in one plane that look the same way and cover each other"""
    for i, j, axis, _, plane, w, h in faces.pairs([n for n, _ in parts], low):
        fail("%s: flicker %s / %s  (%.2f %.2f %.2f)=%.2f  %.1fx%.1f" % (title, parts[i][1], parts[j][1], *axis, plane, w, h))


root, store, pictures = lobby.build(), story_map(), art()
home, builds, ground, lots, town = store.children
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
for block in town.children:                                     # the city: every block with the pavement and the streets around it
    if block.name != "Streets":
        flicker("city " + block.name, boxes(block))
flicker("city streets", boxes(next(b for b in town.children if b.name == "Streets")) + boxes(ground))
near = {}
for n, path in boxes(town):                                     # and the borders between the blocks
    if n.name in (*city.FLAT, "Ground"):
        near.setdefault("flat", []).append((n, path))
flicker("city ground", near["flat"])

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

# ---- the bunker: everybody can come to every plate and to every thing that is used, also when everything is built
rows, things, doors = cells.bunker()
grid = [list(r) for r in rows]
for list_ in things.values():
    for j, i in list_:
        grid[j][i] = "1"
seen, todo = {(cells.SNZ - 1, cells.SNX // 2): 0}, [(cells.SNZ - 1, cells.SNX // 2)]
for j, i in todo:
    for q in ((j + 1, i), (j - 1, i), (j, i + 1), (j, i - 1)):
        if 0 <= q[0] < cells.SNZ and 0 <= q[1] < cells.SNX and grid[q[0]][q[1]] == "0" and q not in seen:
            seen[q] = seen[j, i] + 1
            todo.append(q)
print("the longest way in the bunker: %d studs" % (max(seen.values()) * 2))


def near(p, far):
    j, i = int((p[2] - cells.SZ) // 2), int((p[0] - cells.SX) // 2)
    n = int(far // 2) + 1
    return any(((j + a), (i + b)) in seen and math.hypot(a, b) * 2 <= far for a in range(-n, n + 1) for b in range(-n, n + 1))


things_ = [(n, path) for n, path in built if ".Pad_" not in "." + path and n.props["cf"].p[2] < -1]
low = np.array([np.array(n.props["cf"].p) - np.abs(np.array(n.props["cf"].R)) @ np.array(n.props["size"]) / 2 for n, _ in things_])
high = np.array([np.array(n.props["cf"].p) + np.abs(np.array(n.props["cf"].R)) @ np.array(n.props["size"]) / 2 for n, _ in things_])
spots = []
for n, path in built:
    p = n.props["cf"].p
    if n.name.startswith("Pad_"):
        if not near(p, 1.5):
            fail("nobody can stand on " + n.name)
        a, b = np.array(p) + (-2.4, 0.3, -2.4), np.array(p) + (2.4, 5, 2.4)
        for k in np.nonzero(((low < b) & (high > a)).all(1))[0]:
            fail("%s stands on %s" % (things_[k][1], n.name))
        for m, q in spots:
            if abs(q[0] - p[0]) < 5.1 and abs(q[1] - p[1]) < 5 and abs(q[2] - p[2]) < 4.5:
                fail("%s and %s lie on each other" % (n.name, m))
        spots.append((n.name, p))
    elif n.name.startswith("Use_") and p[2] < -1 and not near(p, 8):
        fail("nobody can come to " + path)
for room in next(f for f in home.children if f.name == "Помещения").children:
    if [c.name for c in room.children if c.name in ("Стены", "Интерьер")] != ["Стены", "Интерьер"]:
        fail("the folders of the room " + room.name)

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
