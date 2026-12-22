"""Bricks for weapons, ropes and baits: Roblox Tools built from ordinary Parts (nothing to upload). The models are in gear.py.

The space of a Handle: (0, 0, 0) is the middle of the fist, -Z is forward, +Y is up, the flat sides look to +X / -X.
1 unit = 1 stud. All weapons shoot.
"""
import math

COS45 = math.sqrt(0.5)


def sub(a, b): return tuple(p - q for p, q in zip(a, b))
def add(a, b): return tuple(p + q for p, q in zip(a, b))
def mul(a, k): return tuple(p * k for p in a)
def dot(a, b): return sum(p * q for p, q in zip(a, b))
def cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
def unit(a): return mul(a, 1 / math.sqrt(dot(a, a)))


def columns(x, y, z):
    return tuple((x[i], y[i], z[i]) for i in range(3))


def turn(axis, degrees):
    c, s = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))
    return {"x": ((1, 0, 0), (0, c, -s), (0, s, c)), "y": ((c, 0, s), (0, 1, 0), (-s, 0, c)), "z": ((c, -s, 0), (s, c, 0), (0, 0, 1))}[axis]


I3 = ((1, 0, 0), (0, 1, 0), (0, 0, 1))


class Weapon:
    def __init__(self, name, tip, accent):
        self.name, self.tip, self.accent = name, tip, accent
        self.parts = []

    def put(self, shape, size, pos, rot, color, name="Part"):
        size = tuple(max(0.05, s) for s in size)
        self.parts.append({"shape": shape, "size": size, "pos": tuple(pos), "rot": rot, "color": color, "name": name})

    def box(self, size, pos, color, rot=I3, name="Part"):
        self.put("Block", size, pos, rot, color, name)

    def rod(self, length, diameter, pos, color, axis="x", name="Part"):
        """cylinder; Roblox cylinders lie along X"""
        self.put("Cylinder", (length, diameter, diameter), pos, {"x": I3, "y": turn("z", 90), "z": turn("y", 90)}[axis], color, name)

    def tri(self, a, b, c, thick, color, name="Part"):
        """flat triangle of the given thickness: one or two wedges"""
        ab, ac, bc = sub(b, a), sub(c, a), sub(c, b)
        la, lb, lc = dot(ab, ab), dot(ac, ac), dot(bc, bc)
        if la > lb and la > lc:
            a, c = c, a
        elif lb > lc and lb > la:
            a, b = b, a
        ab, ac, bc = sub(b, a), sub(c, a), sub(c, b)
        if abs(dot(unit(ab), unit(ac))) < 1e-6:          # right angle: one wedge is enough
            up, back = unit(ab), mul(unit(ac), -1)
            size = (thick, math.sqrt(dot(ab, ab)), math.sqrt(dot(ac, ac)))
            self.parts.append({"shape": "Wedge", "size": size, "pos": mul(add(b, c), 0.5), "rot": columns(cross(up, back), up, back),
                               "color": color, "name": name})
            return
        right = unit(cross(ac, ab))
        up = unit(cross(bc, right))
        back = unit(bc)
        height = abs(dot(ab, up))
        for p, d, r, bk in ((b, abs(dot(ab, back)), right, back), (c, abs(dot(ac, back)), mul(right, -1), mul(back, -1))):
            if d > 0.012:
                mid = mul(add(a, p), 0.5)
                size = (thick, height, d)
                self.parts.append({"shape": "Wedge", "size": size, "pos": mid, "rot": columns(r, up, bk), "color": color, "name": name})

    def poly(self, points, thick, color, x=0.0, name="Part"):
        """convex outline of (y, z) points, extruded along X"""
        p = [(x, y, z) for y, z in points]
        for i in range(1, len(p) - 1):
            self.tri(p[0], p[i], p[i + 1], thick, color, name)

    def bevel(self, w, h, length, cut, pos, color, axis="z", name="Part"):
        """box with four cut edges along the axis (z or y)"""
        def place(v):
            return add(pos, v if axis == "z" else (v[0], v[2], v[1]))

        def size(v):
            return v if axis == "z" else (v[0], v[2], v[1])
        self.box(size((w, h - 2 * cut, length)), pos, color, name=name)
        self.box(size((w - 2 * cut, h, length)), pos, color, name=name)
        for sx in (-1, 1):
            for sy in (-1, 1):
                x0, y0 = sx * (w / 2 - cut), sy * (h / 2 - cut)
                self.tri(place((x0, y0, 0)), place((x0 + sx * cut, y0, 0)), place((x0, y0 + sy * cut, 0)), length, color, name)

    def gem(self, side, y, z, color, rim=None, thick=0.08, x=0.0):
        """diamond on both flat sides"""
        r = turn("x", 45)
        if rim:
            self.box((x * 2 + thick, side * 1.45, side * 1.45), (0, y, z), rim, r, "Rim")
        self.box((x * 2 + thick + 0.06, side, side), (0, y, z), color, r, "Gem")


def build():
    """the starter weapon: it lies in StarterPack, every player gets it for free"""
    import gear
    return [gear.guns()[0]]


def shop():
    """weapons of the shop in the order of their price"""
    import gear
    return gear.guns()[1:]


def gifts():
    """weapons that are not sold: the last daily reward"""
    import gear
    return gear.gifts()


if __name__ == "__main__":
    import json
    import sys
    data = [{"name": w.name, "accent": w.accent, "parts": w.parts} for w in build()]
    for w in build():
        print(w.name, len(w.parts), "parts")
    if len(sys.argv) > 1:
        with open(sys.argv[1], "w") as f:
            json.dump(data, f)
