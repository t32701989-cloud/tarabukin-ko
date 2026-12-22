"""Places the decorations of every world.

Layout per world (z0 = world start, players walk toward +Z):
  gate      - across the pathway at z0+6, posts on the pathway edges (|x| ~ 36)
  edge      - pathway edges x = +-36, alternating edge/small items; the middle 15 blocks stay free
  ledge     - a row along the middle of each ledge, x = +-58
  landmark  - plateau, x = s*126, z0+120 (side alternates by world)
  building  - plateau, opposite side, z0+180; a second building on the landmark side at z0+40
  trees     - plateau rows with small items between them
Field 1 is normal, field 2 and 3 use bigger variants (scale 1.15 / 1.3).
"""
import math
import random

from kit import M, PI
from rbx import T, RY, iter_parts
from terrain import (LEDGE_X1, EDGE_X as MAP_EDGE, WORLD_COUNT, WORLD_LEN, FIELD_LEN, LEDGE_TOP, PLATEAU_TOP, STRIP_LEN, floor_y, z0_of)
from deco_a import THEMES_A
from deco_b import THEMES_B
from deco_c import THEMES_C, Dragon

THEMES = THEMES_A + THEMES_B + THEMES_C
assert len(THEMES) == WORLD_COUNT

EDGE_X = 36
LEDGE_X = 58
LAND_X = 126


def field_scale(z0, z):
    f = int((z - z0) // FIELD_LEN)
    return (1.0, 1.15, 1.3)[max(0, min(2, f))]


def yaw_for(s):
    """Model -Z faces the pathway."""
    return s * PI / 2


def place(parent, name, fn, x, y, z, yaw, k=1.0):
    m = M(parent, name, T(x, y, z) * RY(yaw), k)
    fn(m)
    return m


def footprint(m):
    xs, zs = [], []
    for p in iter_parts(m.node):
        sx, sy, sz = p.props["size"]
        cf = p.props["cf"]
        for a in (-0.5, 0.5):
            for b in (-0.5, 0.5):
                for c in (-0.5, 0.5):
                    q = cf.point((a * sx, b * sy, c * sz))
                    xs.append(q[0]); zs.append(q[2])
    return min(xs), max(xs), min(zs), max(zs)


def place_fit(parent, name, fn, x, y, z, yaw, k, xlim, zlim):
    """Place, then shift back inside |x| in xlim and z in zlim (models never cross walls or world ends)."""
    m = place(parent, name, fn, x, y, z, yaw, k)
    x0, x1, z0, z1 = footprint(m)
    lo, hi = (x0, x1) if x > 0 else (-x1, -x0)
    dx = 0.0
    if hi > xlim[1]:
        dx = -(hi - xlim[1])
    if lo + dx < xlim[0]:
        dx += xlim[0] - (lo + dx)
    dz = 0.0
    if z1 > zlim[1]:
        dz = zlim[1] - z1
    if z0 + dz < zlim[0]:
        dz += zlim[0] - (z0 + dz)
    if dx or dz:
        parent.children.remove(m.node)
        sx = 1 if x > 0 else -1
        m = place(parent, name, fn, x + sx * dx, y, z + dz, yaw, k)
    return m


def build_deco(w, deco, rng):
    th = THEMES[w - 1]
    F = floor_y(w)
    z0 = z0_of(w)
    land_s = 1 if w % 2 else -1
    # gate; the entrance of world 1 is the big sign of the spawn, a gate there would hide the view into the canyon
    if w > 1:
        place(deco, "Gate", th.gate, 0, F, z0 + 6, 0.0, 1.0)
    # pathway edges
    n = 0
    for s in (-1, 1):
        for i in range(9):
            z = z0 + 20 + 26 * i
            fn = th.edge if (i + (s > 0)) % 2 == 0 else th.small
            n += 1
            place(deco, "PathEdge%02d" % n, fn, s * EDGE_X, F, z, yaw_for(s) + rng.uniform(-0.15, 0.15), field_scale(z0, z))
    # ledges
    n = 0
    for s in (-1, 1):
        for i in range(6):
            z = z0 + 24 + 40 * i
            n += 1
            place(deco, "Ledge%02d" % n, th.ledge, s * LEDGE_X, LEDGE_TOP, z, yaw_for(s), field_scale(z0, z))
    # plateau: landmark, buildings
    lim = ((LEDGE_X1 + 3, MAP_EDGE - 3), (z0 + 2, z0 + WORLD_LEN - 2))
    place_fit(deco, "Landmark", th.landmark, land_s * LAND_X, PLATEAU_TOP, z0 + 120, yaw_for(land_s), 1.0, *lim)
    place_fit(deco, "Building1", th.building, -land_s * 124, PLATEAU_TOP, z0 + 184, yaw_for(-land_s), 1.25, *lim)
    place_fit(deco, "Building2", th.building, land_s * 130, PLATEAU_TOP, z0 + 36, yaw_for(land_s), 1.0, *lim)
    keep_out = [(land_s * LAND_X, z0 + 120, 38), (-land_s * 124, z0 + 184, 26), (land_s * 130, z0 + 36, 20)]
    # plateau trees and small items
    n = 0
    for s in (-1, 1):
        for xi, x in enumerate((90, 110, 132, 152, 168)):
            for zi in range(12):
                z = z0 + 10 + zi * 20 + (8 if xi % 2 else 0)
                if z > z0 + WORLD_LEN - 6:
                    continue
                xx = s * x + rng.uniform(-3, 3)
                zz = z + rng.uniform(-3, 3)
                if any(math.hypot(xx - kx, zz - kz) < r for kx, kz, r in keep_out):
                    continue
                if rng.random() > 0.55:
                    continue
                n += 1
                k = field_scale(z0, zz)
                lim = ((LEDGE_X1 + 3, MAP_EDGE - 3), (z0 + 2, z0 + WORLD_LEN - 2))
                if rng.random() < 0.72:
                    place_fit(deco, "Tree%02d" % n, th.tree, xx, PLATEAU_TOP, zz, rng.uniform(0, 2 * PI), k * rng.uniform(1.0, 1.25), *lim)
                else:
                    place_fit(deco, "Plant%02d" % n, th.small, xx, PLATEAU_TOP, zz, rng.uniform(0, 2 * PI), k * 1.3, *lim)
    if w == WORLD_COUNT:
        place(deco, "FinaleCrown", Dragon.finale, 0, F, STRIP_LEN - 12, 0.0, 1.0)
