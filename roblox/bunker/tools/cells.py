"""Where a zombie cannot walk: cells of 2 studs of the city, of every set piece and of the bunker -> game/Cells.lua.
The plan of the city for the map of a player -> game/Town.lua"""
import os

import city
import shelter
import street
from scene import Node

HERE = os.path.dirname(os.path.abspath(__file__))
SX, SZ, SNX, SNZ = -46, -258, 46, 129                              # the grid of the bunker
CX, CZ, CNX, CNZ = -344, 0, 344, 347                                # the grid of the city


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
    for lot in street.build().children:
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


def town():
    """the city; what cannot be reached from the gate counts as a wall. Also: places for things that nobody can reach"""
    from scene import walk
    ground, root = city.build()
    rows = [list(r) for r in street.solid_cells(root, CX, CZ, CNX, CNZ)]
    for r in range(CNZ):
        for i in range(CNX):
            if not 2 <= i < CNX - 2 or r > CNZ - 3:
                rows[r][i] = "1"
    seen, todo = {(2, 172)}, [(2, 172)]
    while todo:
        j, i = todo.pop()
        for a, b in ((j + 1, i), (j - 1, i), (j, i + 1), (j, i - 1)):
            if 0 <= a < CNZ and 0 <= b < CNX and rows[a][b] == "0" and (a, b) not in seen:
                seen.add((a, b))
                todo.append((a, b))
    lost = sum(rows[j][i] == "0" and (j, i) not in seen for j in range(CNZ) for i in range(CNX))
    rows = ["".join("0" if (j, i) in seen else "1" for i in range(CNX)) for j in range(CNZ)]
    far = []
    for s, _, path in walk(root):
        if s.name.startswith("Spot") and s.cls == "Part":
            x, _, z = s.props["cf"].p
            j, i = int((z - CZ) // 2), int((x - CX) // 2)
            if not any((j + a, i + b) in seen for a in range(-3, 4) for b in range(-3, 4)):
                far.append((path, round(x), round(z)))
    return rows, far, lost


def write_town():
    q = lambda v: ("%.0f" % v)
    row = lambda t: "{ %s }" % ", ".join('"%s"' % v if isinstance(v, str) else q(v) for v in t)
    city.build()
    out = ["--!strict", "-- Made by tools/cells.py: the plan of the city. ReplicatedStorage.Bunker.Town", "return {", "\tLeft = %d, Top = %d," % (city.EDGE + 14, city.Z_END),
           "\tSlots = {"] + ["\t\t{ x = %d, z = %d, turn = %d, wild = %s }," % (x, z, t, str(bool(w)).lower()) for x, z, t, w in city.SLOTS]
    out += ["\t},", "\tRoads = {                                                   -- x1, x2, z1, z2, name"]
    out += ["\t\t%s," % row((-city.EDGE - 14, city.EDGE + 14, z - h, z + h, city.STREETS[z])) for z, h in city.EW.items()]
    out += ["\t\t%s," % row((x - h, x + h, 97 if x else 90, 654 if x else 612, "" if x else "Проспект")) for x, h in city.NS.items()]
    out += ["\t},", "\tDistricts = {                                               -- name, kind, x1, x2, z1, z2"] + ["\t\t%s," % row(d) for d in city.DISTRICTS]
    out += ["\t},", "\tHouses = {                                                  -- x1, x2, z1, z2, kind"] + ["\t\t%s," % row(h) for h in city.HOUSES]
    out += ["\t},", "}", ""]
    with open(os.path.join(HERE, "..", "game", "Town.lua"), "w", encoding="utf-8") as f:
        f.write("\n".join(out))


def write():
    out = ["--!strict", "-- Made by tools/cells.py: 1 = a wall for a zombie. Rows of 2 studs along z, hexadecimal, a 1 stands in front.", "return {", "\tLots = {"]
    for name, rows in lots().items():
        out.append('\t\t%s = "%s",' % (name, pack(rows)))
    rows, far, lost = town()
    out += ["\t},", '\tCity = "%s",' % pack(rows), "\tCityX = %d, CityZ = %d, CityNX = %d, CityNZ = %d," % (CX, CZ, CNX, CNZ)]
    for f in far:
        print("a place for things that cannot be reached:", *f)
    print("free cells of the city %d, shut in %d" % (sum(r.count("0") for r in rows), lost))
    rows, things = bunker()
    out += ['\tBunker = "%s",' % pack(rows), "\tThings = {"]
    for name, cells in things.items():
        out.append("\t\t%s = { %s }," % (name, ", ".join(str(j * SNX + i) for j, i in cells)))
    out += ["\t},", "\tX = %d, Z = %d, NX = %d, NZ = %d," % (SX, SZ, SNX, SNZ), "}", ""]
    with open(os.path.join(HERE, "..", "game", "Cells.lua"), "w") as f:
        f.write("\n".join(out))


if __name__ == "__main__":
    write()
    write_town()
    if "show" in __import__("sys").argv:
        for r in town()[0][::-3]:
            print("".join("#" if "1" in r[i:i + 3] else "." for i in range(0, CNX, 3))[::-1])
