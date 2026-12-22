"""Checks the farm: free ground to walk on, reachable pens, nothing floating, no leaks. python3 farm_qc.py"""
import math
import sys
from collections import deque

import farm as fm
from qc import bbox
from rbx import iter_parts

BODY_H, R, STEP = 5.5, 1.5, 2.0          # height, half-width and step height of a character


def walk(solids):
    """grid flood fill from the spawn: which 2-stud cells can a character stand on"""
    boxes = [bbox([p]) for p in solids]
    cell = 2
    grid = {}
    for b in boxes:
        for i in range(int((b[0][0] - R) // cell), int((b[0][1] + R) // cell) + 1):
            for j in range(int((b[2][0] - R) // cell), int((b[2][1] + R) // cell) + 1):
                grid.setdefault((i, j), []).append(b)

    def top(i, j, y):
        """ground under the cell centre reachable from height y, None if blocked"""
        x, z = (i + 0.5) * cell, (j + 0.5) * cell
        near = grid.get((i, j), ())
        under = [b[1][1] for b in near if b[0][0] <= x <= b[0][1] and b[2][0] <= z <= b[2][1] and b[1][1] <= y + STEP]
        if not under:
            return None
        g = max(under)
        for b in near:
            if b[0][0] < x + R and b[0][1] > x - R and b[2][0] < z + R and b[2][1] > z - R and b[1][1] > g + STEP and b[1][0] < g + BODY_H:
                return None
        return g if g > y - 6 else None
    start = (int(fm.SPAWN[0] // cell), int(fm.SPAWN[1] // cell))
    seen = {start: top(*start, fm.G + 1)}
    q = deque([start])
    while q:
        c = q.popleft()
        for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (c[0] + d[0], c[1] + d[1])
            if n in seen or abs(n[0]) > 100 or not -200 < n[1] < 5:
                continue
            g = top(*n, seen[c])
            if g is not None:
                seen[n] = g
                q.append(n)
    return {((i + 0.5) * cell, (j + 0.5) * cell): g for (i, j), g in seen.items()}


def flicker(parts, eps=0.015, pairs=None):
    """faces of different colours in one plane fight for the same pixels: {(name, name): points}"""
    ps = [p for p in parts if p.props.get("transparency") != 1]
    if not ps:
        return {}
    boxes = [bbox([p]) for p in ps]
    floor = min(b[1][0] for b in boxes)
    grid = {}
    for i, b in enumerate(boxes):
        if (b[0][1] - b[0][0]) * (b[2][1] - b[2][0]) > 3000:
            grid.setdefault("big", []).append(i)
            continue
        for gx in range(int(b[0][0] // 8), int(b[0][1] // 8) + 1):
            for gz in range(int(b[2][0] // 8), int(b[2][1] // 8) + 1):
                grid.setdefault((gx, gz), []).append(i)

    def local(p, q):
        cf = p.props["cf"]
        d = [q[k] - cf.p[k] for k in range(3)]
        return [sum(cf.R[k][i] * d[k] for k in range(3)) for i in range(3)]

    def inside(p, q, m=0.0):
        l, h = local(p, q), [v / 2 for v in p.props["size"]]
        if any(abs(l[i]) > h[i] + m for i in range(3)):
            return False
        return p.cls != "WedgePart" or l[1] / h[1] <= l[2] / h[2] + m
    found = {}
    for i, p in enumerate(ps):
        h, cf = [v / 2 for v in p.props["size"]], p.props["cf"]
        for ax in range(3):
            u, v = [k for k in range(3) if k != ax]
            for sg in (-1, 1):
                if cf.R[1][ax] * sg < -0.99 and boxes[i][1][0] < max(floor, fm.G) + 0.15:       # stands on the ground, never seen
                    continue
                if p.cls == "WedgePart" and (ax, sg) in ((1, 1), (2, -1)):
                    continue
                n = [cf.R[k][ax] * sg for k in range(3)]
                nu, nv = (max(3, min(30, int(h[k] * 1.5))) for k in (u, v))
                for a in range(nu):
                    for b in range(nv):
                        l = [0, 0, 0]
                        l[ax], l[u], l[v] = h[ax] * sg, h[u] * (2 * (a + 0.5) / nu - 1), h[v] * (2 * (b + 0.5) / nv - 1)
                        if p.cls == "WedgePart" and l[1] / h[1] > l[2] / h[2]:
                            continue
                        q = cf.point(l)
                        near = grid.get((int(q[0] // 8), int(q[2] // 8)), []) + grid.get("big", [])
                        out = [q[k] + n[k] * 0.04 for k in range(3)]
                        same, near_ = None, 0.004 if p.name == "Goods" else eps
                        for j in near:
                            if j == i or any(not boxes[j][k][0] - 0.1 < q[k] < boxes[j][k][1] + 0.1 for k in range(3)):
                                continue
                            o = ps[j]
                            if inside(o, out):
                                same = None
                                break
                            if o.props["color"] == p.props["color"] or not inside(o, q, near_):
                                continue
                            lo, ho = local(o, q), [x / 2 for x in o.props["size"]]
                            for k in range(3):
                                s2 = 1 if lo[k] > 0 else -1
                                if o.cls == "WedgePart" and (k, s2) in ((1, 1), (2, -1)):
                                    continue
                                if abs(abs(lo[k]) - ho[k]) < near_ and sum(o.props["cf"].R[m][k] * s2 * n[m] for m in range(3)) > 0.999:
                                    same = o
                        if same:
                            key = (p.name, same.name, "XYZ"[ax] + "-+"[sg > 0], p.props["color"], same.props["color"])
                            found[key] = found.get(key, 0) + 1
                            if pairs is not None:
                                pairs.append((p, same))
    return found


def main():
    errs = []
    root, wall, farm = fm.build_farm()
    folders = {f.name: f for f in root.children}
    parts = iter_parts(root)
    solids = [p for p in parts + iter_parts(wall) if p.props["collide"]]
    # 1. walking
    reach = walk(solids)
    inside = lambda x0, x1, z0, z1: sum(1 for (x, z) in reach if x0 < x < x1 and z0 < z < z1)
    pens = folders["Pens"].children
    for pen in pens:
        area = next(p for p in pen.children if p.name == "Area")
        (x0, x1), (y0, y1), (z0, z1) = bbox([area])
        total = (x1 - x0) * (z1 - z0) / 4
        got = inside(x0, x1, z0, z1)
        print("%s: free area %d x %d studs, reachable %.0f%%" % (pen.name, x1 - x0, z1 - z0, 100 * got / total))
        if got < total * 0.98:
            errs.append(pen.name + " is not fully reachable")
        for q in pen.children:                                    # nothing but the floor inside the free area
            for p in iter_parts(q):
                b = bbox([p])
                if p is not area and p.name != "Floor" and b[0][1] > x0 + 0.01 and b[0][0] < x1 - 0.01 and b[2][1] > z0 + 0.01 and b[2][0] < z1 - 0.01:
                    errs.append("%s: %s/%s in the free area %s" % (pen.name, q.name, p.name, [tuple(round(v, 1) for v in k) for k in b]))
    for shop in folders["Shops"].children:                        # a player can walk up to the counter of every shop
        (x0, x1), _, (z0, z1) = bbox([next(p for p in shop.children if p.name == "Zone")])
        near = [c for c in reach if math.hypot(c[0] - (x0 + x1) / 2, c[1] - (z0 + z1) / 2) < fm.RING]
        print("%s: %d cells to stand in the circle" % (shop.name, len(near)))
        if len(near) < 30:
            errs.append(shop.name + " is hard to reach")
    for bar in [m for m in folders["Gym"].children if m.name.startswith("Bar")]:
        (x0, x1), _, (z0, z1) = bbox([next(p for p in bar.children if p.name == "Spot")])
        near = [c for c in reach if math.hypot(c[0] - (x0 + x1) / 2, c[1] - (z0 + z1) / 2) < 8]
        if len(near) < 20:
            errs.append(bar.name + " is hard to reach")
        x = (x0 + x1) / 2                                          # the pad where it is bought
        if len([c for c in reach if math.hypot(c[0] - x, c[1] - fm.PAD_Z) < fm.PAD_R]) < 10:
            errs.append(bar.name + ": its pad is hard to reach")
    edge = inside(-fm.PATH_HALF, fm.PATH_HALF, -fm.EDGE_ROWS * fm.BLOCK, 0)
    if edge < fm.PATH_HALF * fm.EDGE_ROWS * fm.BLOCK * 2 / 4 * 0.78:
        errs.append("the edge for throwing is not free: %d cells" % edge)
    down = [c for c in reach if c[1] > 0 or reach[c] < fm.G - 1]
    if down:
        errs.append("a way into the worlds: %s" % down[:3])
    print("cells reached: %d, on the edge: %d, in the worlds: %d" % (len(reach), edge, len(down)))
    # 2. the pens can be entered only through their gates: close them and walk again
    gate = [(tuple(sorted((s * (fm.PEN_X[0] - 2), s * (fm.PEN_X[0] + 2)))), (a + b) / 2) for a, b in fm.ROWS for s in (1, -1)]
    from rbx import T, Node, part
    tmp = Node("Folder", "tmp")
    for (x0, x1), mid in gate:
        part(tmp, "Plug", (x1 - x0, 12, fm.GATE + 2), T((x0 + x1) / 2, 5, mid), (0, 0, 0))
    shut = walk(solids + tmp.children)
    for pen in pens:
        (x0, x1), _, (z0, z1) = bbox([next(p for p in pen.children if p.name == "Area")])
        if any(x0 < x < x1 and z0 < z < z1 for x, z in shut):
            errs.append(pen.name + " has a hole in the fence")
    # 3. the player cannot walk out of the farm
    out = [c for c in reach if abs(c[0]) > fm.EDGE_X or c[1] < fm.SOUTH]
    if out:
        errs.append("a way out of the farm: %s" % out[:3])
    # 4. models stand on something and do not run into each other
    tops = [bbox([p]) for p in iter_parts(folders["Terrain"]) if p.props["collide"]]
    boxes = []
    for m in folders["Decorations"].children:
        vis = [p for p in iter_parts(m) if p.props.get("transparency") != 1]
        if m.cls != "Model" or not vis or m.name in ("EntranceSign", "ShieldL", "ShieldR"):
            continue
        b = bbox(vis)
        x, z = (b[0][0] + b[0][1]) / 2, (b[2][0] + b[2][1]) / 2
        under = [t[1][1] for t in tops if t[0][0] <= x <= t[0][1] and t[2][0] <= z <= t[2][1] and t[1][1] <= b[1][0] + 2]
        if not under or b[1][0] > max(under) + 0.3:
            errs.append("%s floats: bottom %.2f ground %s" % (m.name, b[1][0], under and max(under)))
        boxes.append((m.name, b))
    for i, (n1, a) in enumerate(boxes):
        for n2, b in boxes[i + 1:]:
            d = min(min(a[k][1], b[k][1]) - max(a[k][0], b[k][0]) for k in range(3))
            if d > 0.6:
                errs.append("%s and %s overlap by %.1f" % (n1, n2, d))
    for n, a in boxes:                                           # the middle of the lawn stays free
        if not n.startswith(("Safe", "Entrance")) and a[0][1] > -44 and a[0][0] < 44 and a[1][0] < 10 and a[2][1] > -288 and a[2][0] < -32:
            errs.append(n + " stands in the middle")
    # faces that flicker
    kinds = {}
    for f in ("Decorations", "Pens", "Shops", "Leaderboards", "Gym"):
        for m in folders[f].children:
            kinds.setdefault(m.name if m.name.startswith("Bar") else m.name.rstrip("0123456789"), m)
    for name, node in list(kinds.items()) + [("Terrain+Spawn", None), ("UpdateStand", folders["UpdateStand"])]:
        got = flicker(iter_parts(node) if node else sum((iter_parts(folders[f]) for f in ("Terrain", "Spawn")), []))
        if sum(got.values()) > 4:                                  # single points on hidden edges do not count
            errs.append("%s flickers: %s" % (name, sorted(got.items(), key=lambda k: -k[1])[:4]))
    # 5. spawn stays clear
    for n, a in boxes:
        if a[0][1] > -10 and a[0][0] < 10 and a[2][1] > -190 and a[2][0] < -140 and a[1][0] < 18:
            errs.append(n + " is in the spawn place")
    names = {p.name.lower() for p in parts if p.name != "Goods"} | {m.name.lower() for f in root.children for m in f.children}
    for bad in ("animal", "egg", "cow", "sheep", "chicken", "duck", "goat", "horse"):
        if any(n == bad or n.startswith(bad) for n in names):
            errs.append("animal-like name: " + bad)
    print("parts %d, solid %d, textures %d" % (len(parts), len([p for p in parts if p.props["collide"]]), farm.tex.count))
    for e in errs:
        print("!", e)
    print("errors:", len(errs))
    return 1 if errs else 0


if __name__ == "__main__":
    sys.exit(main())
