"""Where a zombie cannot walk: cells of 2 studs of every lot and of the bunker -> game/Cells.lua"""
import os

import shelter
import street
from scene import Node

HERE = os.path.dirname(os.path.abspath(__file__))
SX, SZ, SNX, SNZ = -46, -258, 46, 129                              # the grid of the bunker


def pack(rows):
    return "/".join("%x" % int("1" + r, 2) for r in rows)              # one number for a row, with a 1 in front


def reachable(rows):
    """cells that can be reached from the edge of the lot"""
    n, m = len(rows), len(rows[0])
    seen, todo = set(), [(j, i) for j in range(n) for i in range(m) if (j in (0, n - 1) or i in (0, m - 1)) and rows[j][i] == "0"]
    seen.update(todo)
    while todo:
        j, i = todo.pop()
        for a, b in ((j + 1, i), (j - 1, i), (j, i + 1), (j, i - 1)):
            if 0 <= a < n and 0 <= b < m and rows[a][b] == "0" and (a, b) not in seen:
                seen.add((a, b))
                todo.append((a, b))
    return seen


def lots():
    out = {}
    for lot in street.build()[0].children:
        out[lot.name] = street.solid_cells(lot, -20, -20, 20, 20)
    return out


def bunker():
    root, builds = shelter.build()
    base = Node("Folder", "Base")
    for f in root.children:
        if f.name in ("Shell", "Start"):
            base.add(f)
    rows = street.solid_cells(base, SX, SZ, SNX, SNZ)
    things = {}
    for m in builds.children:
        cells = [(j, i) for j, r in enumerate(street.solid_cells(m, SX, SZ, SNX, SNZ)) for i, c in enumerate(r) if c == "1" and rows[j][i] == "0"]
        if cells:
            things[m.name] = cells
    return rows, things


def write():
    out = ["--!strict", "-- Made by tools/cells.py: 1 = a wall for a zombie. Rows of 2 studs along z, hexadecimal, a 1 stands in front.", "return {", "\tLots = {"]
    for name, rows in lots().items():
        out.append('\t\t%s = "%s",' % (name, pack(rows)))
    rows, things = bunker()
    out += ["\t},", '\tBunker = "%s",' % pack(rows), "\tThings = {"]
    for name, cells in things.items():
        out.append("\t\t%s = { %s }," % (name, ", ".join(str(j * SNX + i) for j, i in cells)))
    out += ["\t},", "\tX = %d, Z = %d, NX = %d, NZ = %d," % (SX, SZ, SNX, SNZ), "}", ""]
    with open(os.path.join(HERE, "..", "game", "Cells.lua"), "w") as f:
        f.write("\n".join(out))


if __name__ == "__main__":
    write()
    from scene import walk
    nodes = {n.name: n for n in street.build()[0].children}
    for name, rows in lots().items():
        ok = reachable(rows)
        far = []
        for s, _, _ in walk(nodes[name]):
            if s.name.startswith("Spot"):
                x, _, z = s.props["cf"].p
                j, i = int((z + 20) // 2), int((x + 20) // 2)
                if not any((j + a, i + b) in ok for a in range(-2, 3) for b in range(-2, 3)):
                    far.append((round(x), round(z)))
        if far:
            print(name, "not reached", far)
            print("\n".join(rows))
    rows, things = bunker()
    print("\n".join(r.replace("0", ".").replace("1", "#") for r in rows[60:]))
