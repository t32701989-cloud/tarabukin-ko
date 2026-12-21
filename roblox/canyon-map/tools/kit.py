"""Building kit for decorations: blocky boxes and wedges in a model's local frame.

Local frame of every model: origin on the ground in its middle, +Y up, -Z looks at the pathway.
Decorations never collide. Faces of 2 studs and more get Roblox stud surfaces (no stud parts);
very small parts stay plain.
"""
import math
from rbx import CF, T, RX, RY, RZ, part

PI = math.pi


def lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def dk(c, k=0.18):
    return lerp(c, (0, 0, 0), k)


def lt(c, k=0.25):
    return lerp(c, (255, 255, 255), k)


class M:
    def __init__(self, parent, name, cf, k=1.0):
        self.node = parent.model(name)
        self.cf = cf
        self.k = k

    def b(self, size, pos, color, rot=None, wedge=False, neon=False, glass=False, name="Block", plain=False):
        k = self.k
        sz = tuple(max(0.2, v * k) for v in size)
        local = T(pos[0] * k, pos[1] * k, pos[2] * k)
        if rot is not None:
            local = local * rot
        studs = {}
        if not (neon or glass or plain):
            sx, sy, sz_ = sz
            if sx >= 2 and sz_ >= 2:
                studs["Top"] = "Studs"
                studs["Bottom"] = "Inlet"
            if sy >= 2 and sz_ >= 2 and not wedge:
                studs["Left"] = studs["Right"] = "Studs"
            if sx >= 2 and sy >= 2:
                studs["Back"] = "Studs"
                if not wedge:
                    studs["Front"] = "Studs"
        return part(self.node, name, sz, self.cf * local, color,
                    material="Glass" if glass else "SmoothPlastic", wedge=wedge, collide=False, neon=neon, studs=studs,
                    transparency=0.35 if glass else 0.0)

    # ---- shortcuts
    def pillar(self, x, z, w, h, color, y=0, d=None, **kw):
        return self.b((w, h, d or w), (x, y + h / 2, z), color, **kw)

    def roof(self, L, W, h, y, color, x=0, z=0, yaw=0.0):
        """Gable roof, ridge along local X (after yaw)."""
        base = RY(yaw)
        for sd in (-1, 1):
            off = base.point((0, 0, sd * W / 4))
            rot = base * (RY(PI) if sd > 0 else CF())
            self.b((L, h, W / 2), (x + off[0], y + h / 2, z + off[2]), color, rot=rot, wedge=True)

    def hip(self, W, h, y, color, x=0, z=0):
        """Four-sided pointed roof of four wedges (pyramid-ish)."""
        for i in range(4):
            r = RY(i * PI / 2)
            off = r.point((0, 0, -W / 4))
            self.b((W, h, W / 2), (x + off[0], y + h / 2, z + off[2]), color, rot=r, wedge=True)

    def stack(self, sizes, y, color, x=0, z=0, shade_step=0.0):
        """Stacked boxes (w, h, d) going up from y; returns the top y."""
        for i, (w, h, d) in enumerate(sizes):
            c = lt(color, shade_step * i) if shade_step >= 0 else dk(color, -shade_step * i)
            self.b((w, h, d), (x, y + h / 2, z), c)
            y += h
        return y

    def arch(self, r, y, thick, depth, color, n=9, x=0, z=0, glow=None):
        """Half-ring of blocks in the local X-Y plane, centered at (x, y, z)."""
        for j in range(n + 1):
            a = PI * j / n
            seg = 2 * r * math.sin(PI / (2 * n)) + 0.8
            self.b((thick, seg, depth), (x + math.cos(a) * r, y + math.sin(a) * r, z), color, rot=RZ(a))
            if glow:
                self.b((0.6, seg, depth * 0.6), (x + math.cos(a) * (r - thick / 2 - 0.3), y + math.sin(a) * (r - thick / 2 - 0.3), z),
                       glow, rot=RZ(a), neon=True)

    def spokes(self, n, length, w, h, y, color, tilt=0.0, x=0, z=0, wedge=False, start=0.0):
        """n boxes radiating out horizontally (palm leaves, petals, star arms)."""
        for i in range(n):
            a = start + 2 * PI * i / n
            r = RY(a) * RX(tilt)
            off = r.point((0, 0, -length / 2))
            self.b((w, h, length), (x + off[0], y + off[1], z + off[2]), color, rot=r, wedge=wedge)

    def ring_box(self, W, H, t, d, y, color, neon=False):
        """Square frame (portal) in the local X-Y plane, bottom at y."""
        self.b((W, t, d), (0, y + H - t / 2, 0), color, neon=neon)
        self.b((W, t, d), (0, y + t / 2, 0), color, neon=neon)
        for sd in (-1, 1):
            self.b((t, H, d), (sd * (W / 2 - t / 2), y + H / 2, 0), color, neon=neon)
