"""Checks the farm: free ground to walk on, reachable pens, nothing floating, no leaks. python3 farm_qc.py"""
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
    seen = {start: top(*start, fm.HILL + 1)}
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
    if not inside(-40, 40, -4, 6):
        errs.append("no way into world 1")
    print("cells reached: %d, way into world 1: %s" % (len(reach), bool(inside(-40, 40, -4, 6))))
    # 2. the pens can be entered only through their gates: close them and walk again
    gate = [((26 * s - 2, 26 * s + 2) if s > 0 else (-28, -24), (a + b) / 2) for a, b in fm.ROWS for s in (1, -1)]
    from rbx import T, Node, part
    tmp = Node("Folder", "tmp")
    for (x0, x1), mid in gate:
        part(tmp, "Plug", (x1 - x0, 12, 16), T((x0 + x1) / 2, 5, mid), (0, 0, 0))
    shut = walk(solids + tmp.children)
    for pen in pens:
        (x0, x1), _, (z0, z1) = bbox([next(p for p in pen.children if p.name == "Area")])
        if any(x0 < x < x1 and z0 < z < z1 for x, z in shut):
            errs.append(pen.name + " has a hole in the fence")
    # 3. the player cannot walk out of the farm
    out = [c for c in reach if abs(c[0]) > fm.IN_X or c[1] < fm.SOUTH]
    if out:
        errs.append("a way out of the farm: %s" % out[:3])
    # 4. models stand on something and do not run into each other
    tops = [bbox([p]) for p in iter_parts(folders["Terrain"]) + iter_parts(folders["Paths"]) if p.props["collide"]]
    boxes = []
    for m in folders["Decorations"].children:
        vis = [p for p in iter_parts(m) if p.props.get("transparency") != 1]
        if not vis or m.name.startswith("Flags"):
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
    for n, a in boxes:                                           # paths and gates stay free
        if n == "MainEntrance":
            continue
        for x0, x1, z0, z1 in farm.path_rects:
            if x0 < -100 or (x0, x1) == (-32, 32) or z1 <= -276 or z1 == 0 or z1 == -16:
                continue
            d = min(a[0][1] - x0, x1 - a[0][0], a[2][1] - z0, z1 - a[2][0])
            if d > 1.2 and a[1][0] < 6:
                errs.append("%s stands on a path (%.1f)" % (n, d))
    # 5. spawn stays clear
    for n, a in boxes:
        if a[0][1] > -10 and a[0][0] < 10 and a[2][1] > -350 and a[2][0] < -310 and a[1][0] < 18:
            errs.append(n + " is in the spawn place")
    names = {p.name.lower() for p in parts} | {m.name.lower() for f in root.children for m in f.children}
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
