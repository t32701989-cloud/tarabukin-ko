"""Faces that lie in one plane, look the same way and cover each other flicker in the game.
pairs() finds them, for boxes that are turned in any way; fix() lets the smaller one stand out by a hair."""
import numpy as np

from scene import CF


def groups(parts):
    """boxes with the same three axes, whatever their order"""
    out = {}
    for k, n in enumerate(parts):
        p = n.props
        if p["shape"] or n.cls != "Part" or p["t"] >= 0.9:
            continue
        axes = []
        for c in range(3):
            v = [p["cf"].R[r][c] for r in range(3)]
            s = next((1 if x > 0 else -1 for x in v if abs(x) > 1e-4), 1)
            axes.append(tuple(round(x * s, 4) + 0.0 for x in v))
        out.setdefault(tuple(sorted(axes)), []).append((k, axes))
    return out


def pairs(parts, low=0.4):
    """(i, j, axis of the group, side, plane, size of the common piece)"""
    for key, group in groups(parts).items():
        if len(group) < 2:
            continue
        E = np.array(key)
        ids = [k for k, _ in group]
        C = np.array([parts[k].props["cf"].p for k in ids]) @ E.T
        half = np.array([[parts[k].props["size"][axes.index(e)] / 2 if axes.count(e) == 1 else parts[k].props["size"][0] / 2 for e in key] for k, axes in group])
        B = np.concatenate([C - half, C + half], axis=1)
        look = [(parts[k].props["color"], parts[k].props["mat"]) for k in ids]
        up = [abs(e[1]) > 0.99 for e in key]
        for axis in range(3):
            o1, o2 = [a for a in range(3) if a != axis]
            for side in (0, 3):
                order = np.argsort(B[:, axis + side], kind="stable")
                S = B[order]
                plane = S[:, axis + side]
                ends = np.searchsorted(plane, plane + 0.012, side="right")
                for a in range(len(order)):
                    z = ends[a]
                    if z - a < 2:
                        continue
                    T = S[a + 1:z]
                    w1 = np.minimum(S[a, o1 + 3], T[:, o1 + 3]) - np.maximum(S[a, o1], T[:, o1])
                    w2 = np.minimum(S[a, o2 + 3], T[:, o2 + 3]) - np.maximum(S[a, o2], T[:, o2])
                    for q in np.nonzero((w1 > 0.05) & (w2 > 0.05) & (w1 * w2 > 0.12))[0]:
                        i, j = order[a], order[a + 1 + q]
                        if look[i] == look[j] or (up[axis] and side == 0 and plane[a] < low):
                            continue
                        mid = [(min(B[i, o + 3], B[j, o + 3]) + max(B[i, o], B[j, o])) / 2 for o in range(3)]
                        mid[axis] = plane[a] + (0.03 if side else -0.03)
                        if ((B[:, :3] <= mid) & (B[:, 3:] >= mid)).all(axis=1).any():     # nobody sees a face inside of a third box
                            continue
                        yield ids[i], ids[j], key[axis], 1 if side else -1, plane[a], float(w1[q]), float(w2[q])


def grow(n, axis, side, by):
    """the face of a box that looks along side * axis goes out"""
    p = n.props
    R = p["cf"].R
    for c in range(3):
        d = sum(R[r][c] * axis[r] for r in range(3))
        if abs(d) > 0.99:
            size = list(p["size"])
            size[c] += by
            p["size"] = tuple(size)
            p["cf"] = CF([p["cf"].p[r] + axis[r] * side * by / 2 for r in range(3)], R)
            return


def area(n):
    s = sorted(n.props["size"])
    return s[1] * s[2]


def fix(parts, rounds=8):
    for k in range(rounds):
        done, found = set(), 0
        for i, j, axis, side, _, _, _ in pairs(parts):
            found += 1
            a = i if area(parts[i]) < area(parts[j]) else j
            if (a, axis, side) not in done:
                done.add((a, axis, side))
                grow(parts[a], axis, side, 0.03 + 0.007 * k)
        if not found:
            break
    return found
