"""Terrain of the 15-world strip (sections 2-4 of the brief).

Cross-section, mirrored (studs, 1 block = 4 studs):
  pathway 21 blocks (x -42..42), floor slab 2 blocks thick
  1st wall up to the ledge, ledge 8 blocks (x 42..74), top at y 44
  2nd wall 9 blocks above the ledge, outer plateau 26 blocks (x 74..178), top at y 80
  grass caps 2 blocks thick, grass band 1 stud thick over every wall top, drips below it
The spawn is at y = 0. It ends with a cliff (farm.py) over world 1 at y = -16, then every world is one step of 2 studs higher than the
one before it, so that all worlds are seen from the edge of the spawn. The tops of the walls are level, only the floor changes.
"""
import random
from rbx import T, part, texture, Node
from themes import WORLDS, floor_colors

BLOCK = 4
WORLD_COUNT = 15
WORLD_BLOCKS = 60
WORLD_LEN = WORLD_BLOCKS * BLOCK          # 240
FIELDS = 3
FIELD_LEN = WORLD_LEN // FIELDS           # 80
PATH_HALF = 21 * BLOCK / 2                # 42
LEDGE_W = 8 * BLOCK                       # 32
LEDGE_X1 = PATH_HALF + LEDGE_W            # 74
PLATEAU_W = 26 * BLOCK                    # 104
EDGE_X = LEDGE_X1 + PLATEAU_W             # 178
FLOOR_THICK = 2 * BLOCK                   # 8
GRASS = 2 * BLOCK                         # 8
LEDGE_TOP = 11 * BLOCK                    # 44 (11 blocks above the world-1 floor)
PLATEAU_TOP = LEDGE_TOP + 9 * BLOCK       # 80
BASE_BOTTOM = -100                        # solid dirt goes this deep
STRIP_LEN = WORLD_COUNT * WORLD_LEN       # 3600
FIRST_FLOOR = -16.0                       # floor of world 1, under the spawn
FLOOR_STEP = 2.0                          # every next world is higher by this


def floor_y(w):
    return FIRST_FLOOR + FLOOR_STEP * (w - 1)


def z0_of(w):
    return (w - 1) * WORLD_LEN


def inner_face(s):
    """Face of a +x/-x side part that looks toward the pathway."""
    return "Left" if s > 0 else "Right"


def outer_face(s):
    return "Right" if s > 0 else "Left"


class TexRef:
    """Puts textures on faces; url comes from texture_ids (image ids), empty until uploaded."""

    def __init__(self, ids):
        self.ids = ids or {}
        self.count = 0

    def put(self, p, face, key):
        url = None
        v = self.ids.get(key)
        if isinstance(v, dict):
            v = v.get("image")
        if v:
            url = "rbxassetid://%d" % int(v)
        texture(p, face, key, url)
        p.props["studs"][face] = "Studs"
        self.count += 1


def box(parent, name, x0, x1, y0, y1, z0, z1, color, collide=True):
    return part(parent, name, (x1 - x0, y1 - y0, z1 - z0), T((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), color,
                collide=collide)


def drip_runs(rng, cells):
    """Irregular runs of 2-6 grid cells with gaps; each cell hangs 1 or 2 blocks."""
    runs = []
    i = rng.randint(0, 2)
    while i < cells:
        n = rng.randint(2, 6)
        cols = []
        for c in range(i, min(cells, i + n)):
            cols.append((c, rng.choice((1, 1, 2))))
        if cols:
            runs.append(cols)
        i += n + rng.randint(1, 4)
    return runs


def add_drips(parent, tex, key, rng, axis, face_pos, out, a0, a1, y_top, color):
    """Grass drips under a band. axis 'z': the wall face is the plane x = face_pos (drips run along z).
    axis 'x': the plane z = face_pos. out: +1/-1, the side where the earth is."""
    cells = int((a1 - a0) // BLOCK)
    t0 = face_pos - out * 1.0
    lo, hi = (t0, face_pos) if t0 < face_pos else (face_pos, t0)
    front = (("Left" if out > 0 else "Right") if axis == "z" else ("Front" if out > 0 else "Back"))
    ends = ("Front", "Back") if axis == "z" else ("Left", "Right")
    for run in drip_runs(rng, cells):
        pieces = [(run[0][0], run[-1][0], y_top - BLOCK, y_top)]          # top row across the whole run
        k = 0
        while k < len(run):                                                # second row where cells hang 2 blocks
            if run[k][1] == 2:
                j = k
                while j + 1 < len(run) and run[j + 1][1] == 2:
                    j += 1
                pieces.append((run[k][0], run[j][0], y_top - 2 * BLOCK, y_top - BLOCK))
                k = j + 1
            else:
                k += 1
        for c0, c1, ya, yb in pieces:
            b0, b1 = a0 + c0 * BLOCK, a0 + (c1 + 1) * BLOCK
            if axis == "z":
                p = box(parent, "GrassDrip", lo, hi, ya, yb, b0, b1, color)
            else:
                p = box(parent, "GrassDrip", b0, b1, ya, yb, lo, hi, color)
            for f in (front, "Bottom") + ends:
                tex.put(p, f, key)


def build_world(w, tex, rng):
    wid, folder_name, ru, floor, dirt, grass = WORLDS[w - 1]
    tag = "w%02d_" % w
    F = floor_y(w)
    z0 = z0_of(w)
    z1 = z0 + WORLD_LEN
    world = Node("Folder", "%02d_%s" % (w, folder_name))
    terr = world.folder("Terrain")
    deco = world.folder("Decorations")
    # pathway: 3 fields, each its own shade, thin white neon line at the end of every field
    for f in (1, 2, 3):
        fz0 = z0 + (f - 1) * FIELD_LEN
        p = box(terr, "Pathway_Field%d" % f, -PATH_HALF, PATH_HALF, F - FLOOR_THICK, F, fz0, fz0 + FIELD_LEN, floor_colors(w, f)[0])
        tex.put(p, "Top", tag + "floor%d" % f)
        line = box(terr, "FieldLine%d" % f, -PATH_HALF, PATH_HALF, F, F + 0.2, fz0 + FIELD_LEN - 0.9, fz0 + FIELD_LEN - 0.1,
                   (255, 255, 255), collide=False)
        line.props["material"] = "Neon"
    # solid ground under the whole strip
    box(terr, "Bedrock", -EDGE_X, EDGE_X, BASE_BOTTOM, F - FLOOR_THICK, z0, z1, dirt[1])
    for s in (-1, 1):
        side = "R" if s > 0 else "L"

        def X(a, b):
            return (a, b) if s > 0 else (-b, -a)
        # ledge: dirt wall + grass cap
        x0, x1 = X(PATH_HALF, LEDGE_X1)
        p = box(terr, "LedgeDirt" + side, x0, x1, F - FLOOR_THICK, LEDGE_TOP - GRASS, z0, z1, dirt[0])
        tex.put(p, inner_face(s), tag + "dirt")
        p = box(terr, "LedgeGrass" + side, x0, x1, LEDGE_TOP - GRASS, LEDGE_TOP, z0, z1, grass[0])
        tex.put(p, "Top", tag + "grasstop")
        # outer plateau: dirt wall + grass cap, also textured on the map edge
        x0, x1 = X(LEDGE_X1, EDGE_X)
        p = box(terr, "PlateauDirt" + side, x0, x1, F - FLOOR_THICK, PLATEAU_TOP - GRASS, z0, z1, dirt[0])
        tex.put(p, inner_face(s), tag + "dirt")
        tex.put(p, outer_face(s), tag + "dirt")
        p = box(terr, "PlateauGrass" + side, x0, x1, PLATEAU_TOP - GRASS, PLATEAU_TOP, z0, z1, grass[0])
        tex.put(p, "Top", tag + "grasstop")
        tex.put(p, outer_face(s), tag + "grassside")
        # grass band (1 stud) over each wall face, as tall as the cap, and drips below it
        for wall_x, top in ((PATH_HALF, LEDGE_TOP), (LEDGE_X1, PLATEAU_TOP)):
            bx0, bx1 = X(wall_x - 1, wall_x)
            p = box(terr, "GrassBand" + side, bx0, bx1, top - GRASS, top, z0, z1, grass[0])
            tex.put(p, inner_face(s), tag + "grassside")
            tex.put(p, "Top", tag + "grasstop")
            tex.put(p, "Bottom", tag + "grassside")
            add_drips(terr, tex, tag + "grassside", rng, "z", s * wall_x, s, z0, z1, top - GRASS, grass[0])
    return world, deco


def build_caps(tex, rng):
    """Solid walls closing the strip: the start of world 1 and the end of world 15."""
    out = Node("Folder", "StripCaps")
    for which, w, za, zb, face, out_sign in (("Start", 1, -8, 0, "Back", -1), ("End", WORLD_COUNT, STRIP_LEN, STRIP_LEN + 8, "Front", 1)):
        _, _, _, _, dirt, grass = WORLDS[w - 1]
        tag = "w%02d_" % w
        p = box(out, which + "WallDirt", -EDGE_X, EDGE_X, BASE_BOTTOM, PLATEAU_TOP - GRASS, za, zb, dirt[0])
        tex.put(p, face, tag + "dirt")
        p = box(out, which + "WallGrass", -EDGE_X, EDGE_X, PLATEAU_TOP - GRASS, PLATEAU_TOP, za, zb, grass[0])
        tex.put(p, "Top", tag + "grasstop")
        tex.put(p, face, tag + "grassside")
        face_z = zb if which == "Start" else za
        bz0, bz1 = (face_z, face_z + 1) if which == "Start" else (face_z - 1, face_z)
        p = box(out, which + "GrassBand", -LEDGE_X1, LEDGE_X1, PLATEAU_TOP - GRASS, PLATEAU_TOP, bz0, bz1, grass[0])
        tex.put(p, face, tag + "grassside")
        tex.put(p, "Top", tag + "grasstop")
        tex.put(p, "Bottom", tag + "grassside")
        add_drips(out, tex, tag + "grassside", rng, "x", face_z, out_sign, -LEDGE_X1 + 2, LEDGE_X1 - 2, PLATEAU_TOP - GRASS, grass[0])
    return out
