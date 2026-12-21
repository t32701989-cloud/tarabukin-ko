"""Tiny scene model + .rbxlx writer.

Coordinates are Roblox studs. A CF is (position, 3x3 rotation, row-major) like Roblox CFrame.
"""
import math
from xml.sax.saxutils import escape

I3 = ((1, 0, 0), (0, 1, 0), (0, 0, 1))


class CF:
    __slots__ = ("p", "R")

    def __init__(self, p=(0, 0, 0), R=I3):
        self.p = tuple(float(v) for v in p)
        self.R = R

    def __mul__(a, b):
        R = tuple(tuple(sum(a.R[i][k] * b.R[k][j] for k in range(3)) for j in range(3)) for i in range(3))
        p = tuple(a.p[i] + sum(a.R[i][k] * b.p[k] for k in range(3)) for i in range(3))
        return CF(p, R)

    def point(self, v):
        return tuple(self.p[i] + sum(self.R[i][k] * v[k] for k in range(3)) for i in range(3))


def T(x, y, z):
    return CF((x, y, z))


def RX(a):
    c, s = math.cos(a), math.sin(a)
    return CF((0, 0, 0), ((1, 0, 0), (0, c, -s), (0, s, c)))


def RY(a):
    c, s = math.cos(a), math.sin(a)
    return CF((0, 0, 0), ((c, 0, s), (0, 1, 0), (-s, 0, c)))


def RZ(a):
    c, s = math.cos(a), math.sin(a)
    return CF((0, 0, 0), ((c, -s, 0), (s, c, 0), (0, 0, 1)))


MATERIAL = {"Plastic": 256, "SmoothPlastic": 272, "Neon": 288, "Wood": 512, "Glass": 1568, "Foil": 1072, "Ice": 1536}
SURF = {"Smooth": 0, "Studs": 3, "Inlet": 4}
FACE = {"Right": 0, "Top": 1, "Back": 2, "Left": 3, "Bottom": 4, "Front": 5}
SURF_PROP = {"Right": "RightSurface", "Top": "TopSurface", "Back": "BackSurface", "Left": "LeftSurface", "Bottom": "BottomSurface", "Front": "FrontSurface"}


class Node:
    """Folder / Model / Part / WedgePart / Texture / Script / ModuleScript / SpawnLocation."""

    def __init__(self, cls, name, **props):
        self.cls = cls
        self.name = name
        self.props = props
        self.children = []

    def add(self, node):
        self.children.append(node)
        return node

    def folder(self, name):
        return self.add(Node("Folder", name))

    def model(self, name):
        return self.add(Node("Model", name))


def part(parent, name, size, cf, color, material="SmoothPlastic", wedge=False, collide=True, neon=False,
         studs=None, transparency=0.0, shape=None, cls=None):
    """studs: dict face -> 'Studs'/'Inlet' surfaces."""
    p = Node(cls or ("WedgePart" if wedge else "Part"), name, size=tuple(size), cf=cf, color=tuple(color),
             material="Neon" if neon else material, collide=collide, studs=studs or {}, transparency=transparency, shape=shape)
    parent.add(p)
    return p


def texture(p, face, key, url=None):
    t = Node("Texture", key, face=face, url=url)
    p.add(t)
    return t


# ---------------------------------------------------------------- XML
_ref = [0]


def _r():
    _ref[0] += 1
    return "RBX%06d" % _ref[0]


def _c3u8(c):
    r, g, b = c
    return str(0xFF000000 | (r << 16) | (g << 8) | b)


def _cf(cf):
    (x, y, z) = cf.p
    R = cf.R
    s = "<X>%.4f</X><Y>%.4f</Y><Z>%.4f</Z>" % (x, y, z)
    for i in range(3):
        for j in range(3):
            s += "<R%d%d>%.6f</R%d%d>" % (i, j, R[i][j], i, j)
    return s


def _props(n):
    out = ['<string name="Name">%s</string>' % escape(n.name)]
    pr = n.props
    if n.cls in ("Part", "WedgePart", "SpawnLocation"):
        sx, sy, sz = pr["size"]
        out.append('<bool name="Anchored">true</bool>')
        out.append('<bool name="CanCollide">%s</bool>' % ("true" if pr["collide"] else "false"))
        if not pr["collide"]:
            out.append('<bool name="CanTouch">false</bool><bool name="CanQuery">false</bool>')
        out.append('<bool name="CastShadow">false</bool>')
        out.append('<CoordinateFrame name="CFrame">%s</CoordinateFrame>' % _cf(pr["cf"]))
        out.append('<Color3uint8 name="Color3uint8">%s</Color3uint8>' % _c3u8(pr["color"]))
        out.append('<token name="Material">%d</token>' % MATERIAL[pr["material"]])
        out.append('<Vector3 name="size"><X>%.4f</X><Y>%.4f</Y><Z>%.4f</Z></Vector3>' % (sx, sy, sz))
        if pr.get("transparency"):
            out.append('<float name="Transparency">%.3f</float>' % pr["transparency"])
        surf = {f: "Smooth" for f in SURF_PROP}
        surf.update(pr.get("studs") or {})
        for f, v in surf.items():
            out.append('<token name="%s">%d</token>' % (SURF_PROP[f], SURF[v]))
        if n.cls == "Part" and pr.get("shape"):
            out.append('<token name="shape">%d</token>' % {"Ball": 0, "Block": 1, "Cylinder": 2}[pr["shape"]])
        if n.cls == "SpawnLocation":
            out.append('<bool name="Neutral">true</bool><float name="Duration">0</float>')
    elif n.cls == "Texture":
        out.append('<token name="Face">%d</token>' % FACE[pr["face"]])
        out.append('<float name="StudsPerTileU">8</float><float name="StudsPerTileV">8</float>')
        if pr.get("url"):
            out.append('<Content name="Texture"><url>%s</url></Content>' % escape(pr["url"]))
        else:
            out.append('<Content name="Texture"><null></null></Content>')
    elif n.cls in ("Script", "ModuleScript", "LocalScript"):
        assert "]]>" not in pr["source"]
        out.append('<ProtectedString name="Source"><![CDATA[%s]]></ProtectedString>' % pr["source"])
    if pr.get("raw"):                       # ready-made XML of other classes (SurfaceGui, TextLabel)
        out.append(pr["raw"])
    return "".join(out)


def write_node(n, buf):
    buf.append('<Item class="%s" referent="%s"><Properties>%s</Properties>' % (n.cls, _r(), _props(n)))
    for c in n.children:
        write_node(c, buf)
    buf.append("</Item>\n")


def write_place(path, workspace_children, lighting_xml, extra_services):
    buf = ['<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
           'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">\n']
    buf.append('<Item class="Workspace" referent="%s"><Properties><string name="Name">Workspace</string>'
               '<bool name="StreamingEnabled">false</bool></Properties>' % _r())
    for c in workspace_children:
        write_node(c, buf)
    buf.append("</Item>\n")
    buf.append(lighting_xml)
    for svc, children in extra_services:
        buf.append('<Item class="%s" referent="%s"><Properties><string name="Name">%s</string></Properties>' % (svc, _r(), svc))
        for c in children:
            write_node(c, buf)
        buf.append("</Item>\n")
    buf.append("</roblox>\n")
    with open(path, "w", encoding="utf-8") as f:
        f.write("".join(buf))


def iter_parts(n, out=None):
    if out is None:
        out = []
    if n.cls in ("Part", "WedgePart", "SpawnLocation"):
        out.append(n)
    for c in n.children:
        iter_parts(c, out)
    return out
