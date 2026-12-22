"""Finds faces of different colours that lie in one plane in the stalls, bars, guns, ropes and baits, and makes one of the two
parts a hair bigger. The result is flicker_fix.json, read by spawn_models.py and gear.py. Run it after changing these models.
"""
import json
import os
import sys

import farm
import farm_qc
import gear
import spawn_models as S
from rbx import CF, Node, part

PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "flicker_fix.json")


def volume(p):
    a, b, c = p.props["size"]
    return a * b * c


def solve(name, parts, eps, step):
    """parts: Nodes; grows them in place, returns { number: growth }"""
    grown = {}
    for turn in range(14):
        pairs = []
        farm_qc.flicker(parts, eps, pairs)
        if not pairs:
            break
        number = {id(p): i for i, p in enumerate(parts)}
        for i in {min((number[id(p)] for p in pair), key=lambda i: volume(parts[i])) for pair in pairs}:
            d = step * (1 + (i + turn) % 3 * 0.5)
            grown[i] = round(grown.get(i, 0) + d, 4)
            parts[i].props["size"] = tuple(v + d for v in parts[i].props["size"])
    return {str(i): d for i, d in sorted(grown.items())}


def main():
    S.FIX.clear()
    out = {}
    root = farm.build_farm()[0]
    folders = {f.name: f for f in root.children}
    for model in folders["Shops"].children + [m for m in folders["Gym"].children if m.name.startswith("Bar")]:
        body = next(m for m in model.children if m.name in ("Stall", "Frame"))
        out[model.name] = solve(model.name, S.own_parts(body), 0.015, 0.036)
    for w in gear.guns() + gear.gifts() + gear.ropes() + gear.baits():
        box = Node("Folder", w.name)
        for p in w.parts:
            part(box, "Goods", p["size"], CF(tuple(v + 50 * (k == 1) for k, v in enumerate(p["pos"])), p["rot"]), p["color"], wedge=p["shape"] == "Wedge",
                 shape="Cylinder" if p["shape"] == "Cylinder" else None)
        out[w.name] = solve(w.name, box.children, 0.004, 0.012)
    with open(PATH, "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=0)
    print({k: len(v) for k, v in out.items()})


if __name__ == "__main__":
    sys.exit(main())
