"""A small model of a Roblox scene: parts, lights, signs, and the writers of the place file and of the test scene.

Coordinates are studs, a CF is a position and a rotation like the CFrame of Roblox. Players look along -Z.
"""
import json
import math
from xml.sax.saxutils import escape

I3 = ((1, 0, 0), (0, 1, 0), (0, 0, 1))


class CF:
    __slots__ = ("p", "R")

    def __init__(self, p=(0, 0, 0), R=I3):
        self.p, self.R = tuple(float(v) for v in p), R

    def __mul__(a, b):
        R = tuple(tuple(sum(a.R[i][k] * b.R[k][j] for k in range(3)) for j in range(3)) for i in range(3))
        return CF(a.point(b.p), R)

    def point(self, v):
        return tuple(self.p[i] + sum(self.R[i][k] * v[k] for k in range(3)) for i in range(3))


def T(x, y, z):
    return CF((x, y, z))


def RX(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return CF((0, 0, 0), ((1, 0, 0), (0, c, -s), (0, s, c)))


def RY(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return CF((0, 0, 0), ((c, 0, s), (0, 1, 0), (-s, 0, c)))


def RZ(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return CF((0, 0, 0), ((c, -s, 0), (s, c, 0), (0, 0, 1)))


MATERIAL = dict(SmoothPlastic=272, Neon=288, Wood=512, WoodPlanks=528, Marble=784, Slate=800, Concrete=816, Granite=832, Brick=848,
                Pebble=864, Cobblestone=880, Rock=896, CorrodedMetal=1040, DiamondPlate=1056, Foil=1072, Metal=1088, Grass=1280,
                LeafyGrass=1284, Sand=1296, Fabric=1312, Snow=1328, Mud=1344, Ground=1360, Asphalt=1376, Glass=1568)
FACE = dict(Right=0, Top=1, Back=2, Left=3, Bottom=4, Front=5)
OSWALD, ROBOTO = "rbxasset://fonts/families/Oswald.json", "rbxasset://fonts/families/RobotoCondensed.json"


class Node:
    """Folder, Model, Part, WedgePart, SpawnLocation, scripts. `at` is the frame in which children are placed."""

    def __init__(self, cls, name, at=None, **props):
        self.cls, self.name, self.at, self.props, self.children = cls, name, at or CF(), props, []

    def add(self, node):
        self.children.append(node)
        return node

    def folder(self, name):
        return self.add(Node("Folder", name, self.at))

    def model(self, name, at=None):
        return self.add(Node("Model", name, self.at * (at or CF())))

    # ---- shapes. `at`: centre in the frame of this node (x, y, z) or a CF
    def _part(self, cls, name, size, at, color, mat, shape=None, t=0, refl=0, solid=True, shadow=True):
        at = at if isinstance(at, CF) else T(*at)
        assert all(s > 0 for s in size), (name, size)
        assert mat in MATERIAL, mat
        return self.add(Node(cls, name, size=tuple(float(s) for s in size), cf=self.at * at, color=tuple(int(round(c)) for c in color),
                             mat=mat, shape=shape, t=t, refl=refl, solid=solid, shadow=shadow and t < 0.5))

    def box(self, name, size, at, color, mat="Concrete", **k):
        return self._part("Part", name, size, at, color, mat, **k)

    def wedge(self, name, size, at, color, mat="Concrete", **k):
        return self._part("WedgePart", name, size, at, color, mat, **k)

    def ball(self, name, d, at, color, mat="SmoothPlastic", **k):
        return self._part("Part", name, (d, d, d), at, color, mat, shape="Ball", **k)

    def cyl(self, name, length, d, at, color, mat="Metal", axis="y", **k):
        at = at if isinstance(at, CF) else T(*at)
        turn = {"x": CF(), "y": RZ(90), "z": RY(90)}[axis]
        return self._part("Part", name, (length, d, d), at * turn, color, mat, shape="Cylinder", **k)

    def rod(self, name, a, b, d, color, mat="Metal", square=False, **k):
        """a bar from the point a to the point b"""
        v = [b[i] - a[i] for i in range(3)]
        n = math.sqrt(sum(x * x for x in v))
        x = [c / n for c in v]
        up = (0, 1, 0) if abs(x[1]) < 0.95 else (0, 0, 1)
        z = (x[1] * up[2] - x[2] * up[1], x[2] * up[0] - x[0] * up[2], x[0] * up[1] - x[1] * up[0])
        m = math.sqrt(sum(c * c for c in z))
        z = [c / m for c in z]
        y = (z[1] * x[2] - z[2] * x[1], z[2] * x[0] - z[0] * x[2], z[0] * x[1] - z[1] * x[0])
        cf = CF([(a[i] + b[i]) / 2 for i in range(3)], tuple((x[i], y[i], z[i]) for i in range(3)))
        return self._part("Part", name, (n, d, d), cf, color, mat, shape=None if square else "Cylinder", **k)

    # ---- things on a part
    def light(self, kind, color, brightness, reach, name=None, angle=90, face="Bottom", shadows=False):
        assert reach <= 60, "a light of Roblox reaches 60 studs at most"
        return self.add(Node(kind, name or kind, color=color, brightness=brightness, range=reach, angle=angle, face=face, shadows=shadows))

    def sign(self, face, labels, glow=1.0, back=None, name="Sign", density=50):
        """labels: dicts name, text, x, y, w, h (parts of the face from 0 to 1), color, font, align"""
        return self.add(Node("SurfaceGui", name, face=face, labels=labels, glow=glow, back=back, density=density))


def label(text, x=0, y=0, w=1, h=1, color=(255, 255, 255), font="title", align="Center", name="Text", back=None, turn=0, t=0):
    return dict(text=text, x=x, y=y, w=w, h=h, color=tuple(color), font=font, align=align, name=name, back=back, turn=turn, t=t)


PARTS = ("Part", "WedgePart", "SpawnLocation")
LIGHTS = ("PointLight", "SpotLight", "SurfaceLight")


def walk(node, path=""):
    for c in node.children:
        yield c, node, path
        yield from walk(c, path + c.name + ".")


# ---------------------------------------------------------------- the place file
_ref = [0]


def ref():
    _ref[0] += 1
    return "RBX%06d" % _ref[0]


def c3(c):
    return "<R>%.4f</R><G>%.4f</G><B>%.4f</B>" % tuple(v / 255 for v in c)


def num(v, n=3):
    """a short number: 1.500 -> 1.5"""
    t = ("%.*f" % (n, v)).rstrip("0").rstrip(".")
    return "0" if t in ("-0", "") else t


def udim2(name, x, y):
    return '<UDim2 name="%s"><XS>%.4f</XS><XO>0</XO><YS>%.4f</YS><YO>0</YO></UDim2>' % (name, x, y)


def gui_xml(n):
    p = n.props
    out = ['<Item class="SurfaceGui" referent="%s"><Properties><string name="Name">%s</string><token name="Face">%d</token>'
           '<token name="SizingMode">1</token><float name="PixelsPerStud">%d</float><float name="LightInfluence">%.2f</float>'
           '<bool name="ResetOnSpawn">false</bool><bool name="Active">false</bool><float name="MaxDistance">260</float></Properties>'
           % (ref(), n.name, FACE[p["face"]], p["density"], 1 - p["glow"])]
    if p["back"]:
        out.append('<Item class="Frame" referent="%s"><Properties><string name="Name">Back</string><bool name="BorderSizePixel">false</bool>'
                   '<int name="BorderSizePixel">0</int><int name="ZIndex">0</int><Color3 name="BackgroundColor3">%s</Color3>%s</Properties></Item>'
                   .replace('<bool name="BorderSizePixel">false</bool>', '') % (ref(), c3(p["back"]), udim2("Size", 1, 1)))
    for q in p["labels"]:
        out.append('<Item class="TextLabel" referent="%s"><Properties><string name="Name">%s</string><string name="Text">%s</string>'
                   '<bool name="TextScaled">true</bool><bool name="TextWrapped">true</bool><int name="BorderSizePixel">0</int>'
                   '<float name="BackgroundTransparency">%d</float><Color3 name="BackgroundColor3">%s</Color3><float name="TextTransparency">%.2f</float>'
                   '<Color3 name="TextColor3">%s</Color3><token name="TextXAlignment">%d</token><float name="Rotation">%.1f</float>'
                   '<Font name="FontFace"><Family><url>%s</url></Family><Weight>700</Weight><Style>Normal</Style></Font>%s%s</Properties></Item>'
                   % (ref(), q["name"], escape(q["text"]), 0 if q["back"] else 1, c3(q["back"] or (0, 0, 0)), q["t"], c3(q["color"]),
                      {"Left": 0, "Right": 1, "Center": 2}[q["align"]], q["turn"], OSWALD if q["font"] == "title" else ROBOTO,
                      udim2("Position", q["x"], q["y"]), udim2("Size", q["w"], q["h"])))
    out.append("</Item>")
    return "".join(out)


def node_xml(n, buf):
    p = n.props
    if n.cls == "SurfaceGui":
        buf.append(gui_xml(n))
        return
    buf.append('<Item class="%s" referent="%s"><Properties><string name="Name">%s</string>' % (n.cls, ref(), escape(n.name)))
    if n.cls in PARTS:
        cf = p["cf"]
        rows = "".join("<R%d%d>%s</R%d%d>" % (i, j, num(cf.R[i][j], 6), i, j) for i in range(3) for j in range(3))
        buf.append('<bool name="Anchored">true</bool><bool name="CastShadow">%s</bool>' % str(bool(p["shadow"])).lower())
        if not p["solid"]:
            buf.append('<bool name="CanCollide">false</bool><bool name="CanTouch">false</bool><bool name="CanQuery">false</bool>')
        buf.append('<CoordinateFrame name="CFrame"><X>%s</X><Y>%s</Y><Z>%s</Z>%s</CoordinateFrame>' % (*(num(v) for v in cf.p), rows))
        r, g, b = p["color"]
        buf.append('<Color3uint8 name="Color3uint8">%d</Color3uint8><token name="Material">%d</token>' % (0xFF000000 | r << 16 | g << 8 | b, MATERIAL[p["mat"]]))
        buf.append('<Vector3 name="size"><X>%s</X><Y>%s</Y><Z>%s</Z></Vector3>' % tuple(num(v) for v in p["size"]))
        for f in ("Top", "Bottom"):                                          # the other sides are smooth by themselves
            buf.append('<token name="%sSurface">0</token>' % f)
        if p["t"]:
            buf.append('<float name="Transparency">%.3f</float>' % p["t"])
        if p["refl"]:
            buf.append('<float name="Reflectance">%.3f</float>' % p["refl"])
        if p["shape"]:
            buf.append('<token name="shape">%d</token>' % {"Ball": 0, "Cylinder": 2}[p["shape"]])
        if n.cls == "SpawnLocation":
            buf.append('<bool name="Neutral">true</bool><int name="Duration">0</int>')
    elif n.cls in LIGHTS:
        buf.append('<Color3 name="Color">%s</Color3><float name="Brightness">%.3f</float><float name="Range">%.2f</float><bool name="Shadows">%s</bool>'
                   % (c3(p["color"]), p["brightness"], p["range"], str(p["shadows"]).lower()))
        if n.cls != "PointLight":
            buf.append('<float name="Angle">%.1f</float><token name="Face">%d</token>' % (p["angle"], FACE[p["face"]]))
    elif "source" in p:
        assert "]]>" not in p["source"]
        buf.append('<ProtectedString name="Source"><![CDATA[%s]]></ProtectedString>' % p["source"])
    buf.append("</Properties>")
    for c in n.children:
        node_xml(c, buf)
    buf.append("</Item>\n")


def write_place(path, services, lighting):
    """services: name -> (xml of the properties, list of nodes)"""
    buf = ['<roblox xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" version="4">\n']
    for name, (props, nodes) in services.items():
        buf.append('<Item class="%s" referent="%s"><Properties><string name="Name">%s</string>%s</Properties>\n' % (name, ref(), name, props))
        for n in nodes:
            node_xml(n, buf)
        if name == "StarterPlayer":
            pass
        buf.append("</Item>\n")
    buf.append(lighting)
    buf.append("</roblox>\n")
    with open(path, "w", encoding="utf-8") as f:
        f.write("".join(buf))


# ---------------------------------------------------------------- the same scene as a Lua table for the tests
def lua(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if v is None:
        return "nil"
    if isinstance(v, (int, float)):
        return "%.6g" % v
    if isinstance(v, str):
        return json.dumps(v, ensure_ascii=False).replace("\\u", "\\u")
    if isinstance(v, dict):
        return "{" + ",".join('[%s]=%s' % (lua(k), lua(x)) for k, x in v.items() if x is not None) + "}"
    return "{" + ",".join(lua(x) for x in v) + "}"


def lua_scene(node):
    """nested tables: {class, name, props, children}"""
    p = dict(node.props)
    if "cf" in p:
        cf = p.pop("cf")
        p["at"] = [*cf.p, *(cf.R[i][j] for i in range(3) for j in range(3))]
    p.pop("source", None)
    return "{%s,%s,%s,{%s}}" % (lua(node.cls), lua(node.name), lua(p), ",\n".join(lua_scene(c) for c in node.children))
