"""Checks: terrain dimensions, decoration zones, free pathway middle, gate headroom."""
import random
import sys

from rbx import Node, iter_parts
from terrain import (WORLD_COUNT, WORLD_LEN, PATH_HALF, LEDGE_X1, EDGE_X, LEDGE_TOP, PLATEAU_TOP, BLOCK,
                     floor_y, z0_of, TexRef, build_world)
from deco import build_deco

MID = 15 * BLOCK / 2        # middle 15 blocks of the pathway stay free


def corners(p):
    sx, sy, sz = p.props["size"]
    cf = p.props["cf"]
    pts = []
    for a in (-0.5, 0.5):
        for b in (-0.5, 0.5):
            for c in (-0.5, 0.5):
                pts.append(cf.point((a * sx, b * sy, c * sz)))
    return pts


def bbox(parts):
    xs, ys, zs = [], [], []
    for p in parts:
        for q in corners(p):
            xs.append(q[0]); ys.append(q[1]); zs.append(q[2])
    return (min(xs), max(xs)), (min(ys), max(ys)), (min(zs), max(zs))


def main():
    errs = []
    tex = TexRef({})
    for w in range(1, WORLD_COUNT + 1):
        world, deco = build_world(w, tex, random.Random(1))
        build_deco(w, deco, random.Random(100 + w))
        F = floor_y(w)
        z0 = z0_of(w)
        # terrain: everything on whole blocks except the 1-stud grass details and the field lines
        for p in iter_parts(world.children[0]):
            n = p.name
            if n.startswith(("GrassBand", "GrassDrip", "FieldLine")):
                continue
            (x0, x1), (y0, y1), (za, zb) = bbox([p])
            # 21-block pathway centred on x = 0: the block grid along X is shifted by half a block
            for v in (x0 - 2, x1 - 2, za, zb):
                if abs(v / BLOCK - round(v / BLOCK)) > 1e-6:
                    errs.append("w%d %s not block aligned: %s" % (w, n, v))
        for m in deco.children:
            parts = iter_parts(m)
            (x0, x1), (y0, y1), (za, zb) = bbox(parts)
            nm = m.name
            if nm in ("Gate", "FinaleCrown"):
                for p in parts:
                    (a0, a1), (b0, b1), _ = bbox([p])
                    if a1 > -MID and a0 < MID and b0 < F + 12 and nm == "Gate":
                        errs.append("w%d gate blocks the walkway: %s y=%.1f" % (w, p.name, b0))
                continue
            if nm.startswith("PathEdge"):
                if min(abs(x0), abs(x1)) < MID and x0 * x1 > 0:
                    errs.append("w%d %s enters the free middle: x %.1f..%.1f" % (w, nm, x0, x1))
                if max(abs(x0), abs(x1)) > PATH_HALF - 0.5:
                    errs.append("w%d %s touches the wall: x %.1f..%.1f" % (w, nm, x0, x1))
            elif nm.startswith("Ledge"):
                lo, hi = sorted((abs(x0), abs(x1)))
                if lo < PATH_HALF + 0.5 or hi > LEDGE_X1 - 0.5:
                    errs.append("w%d %s leaves the ledge: |x| %.1f..%.1f" % (w, nm, lo, hi))
                if y0 > LEDGE_TOP + 1.5:
                    errs.append("w%d %s floats over the ledge: y0 %.1f" % (w, nm, y0))
            else:
                lo, hi = sorted((abs(x0), abs(x1)))
                if lo < LEDGE_X1 + 1 or hi > EDGE_X:
                    errs.append("w%d %s leaves the plateau: |x| %.1f..%.1f" % (w, nm, lo, hi))
                if za < z0 - 2 or zb > z0 + WORLD_LEN + 2:
                    errs.append("w%d %s crosses the world boundary: z %.1f..%.1f" % (w, nm, za - z0, zb - z0))
                if y0 > PLATEAU_TOP + 1.5:
                    errs.append("w%d %s floats over the plateau: y0 %.1f" % (w, nm, y0))
    for e in errs[:80]:
        print(e)
    print("errors:", len(errs))
    return 1 if errs else 0


if __name__ == "__main__":
    sys.exit(main())
