"""Puts the interface (../gui) and the game itself (../game) into the place.

python3 build_gui.py
  ../CanyonGame.rbxlx   copy of CanyonMap.rbxlx + the interface + the game; the map itself stays byte for byte the same
  ../GameGui.rbxmx      only the interface and the weapons, for a place that was already edited in Studio (see INSTALL)
  ../FarmSpawn.rbxmx    the spawn area + the game, for the same case (see INSTALL_SPAWN)
"""
import os
import xml.etree.ElementTree as ET
from xml.sax.saxutils import escape

import build
import farm
import gear
import rbx
import terrain
import weapons

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
GUI = os.path.join(ROOT, "gui")
GAME = os.path.join(ROOT, "game")
MODULES = ("Config", "PetData", "PetParts1", "PetParts2", "PetParts3", "PetModel", "PlayHud", "ShopWindow", "IndexWindow", "PetsWindow", "SideButtons", "ZoneView", "Fx", "Show", "PetMoves", "PullUp", "Tug", "Aim", "DailyWindow", "RobuxWindow")

# one line for the Command Bar after "Insert from File" of GameGui.rbxmx
INSTALL = (
    'for _, name in {"Тестовый меч", "Тестовый нож", "Тестовый молот", "Деревянный меч", "Нож", "Молот"} do '   # weapons of older versions
    'local old = game:GetService("StarterPack"):FindFirstChild(name) if old then old:Destroy() end end '
    'local box = workspace:FindFirstChild("GameGui_Install") '
    'for _, place in box:GetChildren() do '
    'local to = place.Name == "StarterPlayerScripts" and game:GetService("StarterPlayer").StarterPlayerScripts or game:GetService(place.Name) '
    'for _, item in place:GetChildren() do '
    'local old = to:FindFirstChild(item.Name) if old then old:Destroy() end '
    'if item:IsA("BaseScript") then item.Enabled = true end item.Parent = to end end '
    'box:Destroy() print("GameGui установлен")'
)

# the same for FarmSpawn.rbxmx: moves the spawn area to its place, opens the wall of world 1, puts the scripts into their services
INSTALL_SPAWN = (
    'local box, map = workspace.FarmSpawn_Install, workspace.CanyonMap local farm = box["00_FarmSpawn"] '
    'local shift = Vector3.new(%s) - farm.Spawn.SpawnLocation.Position '
    'for _, part in {farm, box.StartWall, box.CatchZones} do for _, p in part:GetDescendants() do if p:IsA("BasePart") then p.CFrame = p.CFrame + shift end end end '
    'for _, p in map.StripCaps:GetChildren() do if p:IsA("BasePart") and p.Position.Z < 10 then p:Destroy() end end '
    'for _, name in {"Spawn", "00_FarmSpawn", "CatchZones"} do local old = map:FindFirstChild(name) if old then old:Destroy() end end '
    'for _, p in box.StartWall:GetChildren() do p.Parent = map.StripCaps end farm.Parent = map box.CatchZones.Parent = map box.StartWall:Destroy() '
    # an older map was flat or went down: its floors, gates and edges of the path move to the new heights, the earth of the walls
    # and under the floor gets longer or shorter
    'local cfg = game:GetService("ReplicatedStorage"):FindFirstChild("MapConfig") '
    'if cfg then cfg.Source = string.gsub(cfg.Source, "(folder = .(%%d+)([%%w_]+).-floorY = )([%%-%%d%%.]+)", function(head, id, folder, y) '
    'local world = map:FindFirstChild(id .. folder) local new = %g + %g * (tonumber(id) - 1) y = tonumber(y) - new '
    'if world then for _, group in world:GetChildren() do for _, item in group:GetChildren() do '
    'if id == "01" and item.Name == "Gate" then item:Destroy() continue end '
    'if item.Name == "Bedrock" or string.find(item.Name, "Dirt[LR]$") then local at, size = item.Position, item.Size '
    'local low, top = at.Y - size.Y / 2, at.Y + size.Y / 2 if item.Name == "Bedrock" then top = new - %g else low = new - %g end '
    'item.Size = Vector3.new(size.X, top - low, size.Z) item.CFrame = CFrame.new(at.X, (top + low) / 2, at.Z) end '
    'for _, name in {"Pathway", "FieldLine", "Gate", "PathEdge", "FinaleCrown"} do if string.sub(item.Name, 1, #name) == name then '
    'local list = item:GetDescendants() table.insert(list, item) '
    'for _, p in list do if p:IsA("BasePart") then p.CFrame = p.CFrame - Vector3.new(0, y, 0) end end break end end end end end '
    'return head .. new end) end '
    'for _, name in {"Деревянный меч", "Нож", "Молот"} do local old = game:GetService("StarterPack"):FindFirstChild(name) if old then old:Destroy() end end '
    'for _, place in box:GetChildren() do '
    'local to = place.Name == "StarterPlayerScripts" and game:GetService("StarterPlayer").StarterPlayerScripts or game:GetService(place.Name) '
    'for _, item in place:GetChildren() do local old = to:FindFirstChild(item.Name) if old then old:Destroy() end '
    'if item:IsA("BaseScript") then item.Enabled = true end item.Parent = to end end '
    'box:Destroy() print("Спавн, магазины и игра установлены")'
) % (", ".join("%g" % v for v in farm.spawn_position()), terrain.FIRST_FLOOR, terrain.FLOOR_STEP, terrain.FLOOR_THICK, terrain.FLOOR_THICK)


class Xml:
    def __init__(self):
        self.n = 0

    def item(self, cls, name, children="", source=None, off=False, extra=""):
        self.n += 1
        props = '<string name="Name">%s</string>%s' % (escape(name), extra)
        if off:
            props += '<bool name="Disabled">true</bool>'
        if source is not None:
            assert "]]>" not in source
            props += '<ProtectedString name="Source"><![CDATA[%s]]></ProtectedString>' % source
        return '<Item class="%s" referent="GUI%05d"><Properties>%s</Properties>%s</Item>\n' % (cls, self.n, props, children)


def read(*path):
    with open(os.path.join(GUI, *path), encoding="utf-8") as f:
        return f.read()


def shop_source(name):
    with open(os.path.join(GAME, name), encoding="utf-8") as f:
        return f.read()


def shop_folder(x):
    return x.item("Folder", "Shop", "".join(x.item("ModuleScript", n, source=shop_source(n + ".lua")) for n in MODULES)
                  + x.item("RemoteFunction", "Action") + x.item("RemoteEvent", "Play") + x.item("Folder", "Items", "".join(tool(x, w) for w in goods())))


def goods():
    return weapons.shop() + weapons.gifts() + gear.ropes() + gear.baits()


def shop_server(x, off=False):
    return x.item("ModuleScript", "PlayerData", source=shop_source("PlayerData.lua")) + "".join(
        x.item("Script", n, source=shop_source(n + ".server.lua"), off=off) for n in ("ShopServer", "GameServer"))


def shop_client(x, off=False):
    return "".join(x.item("LocalScript", n, source=shop_source(n + ".client.lua"), off=off) for n in ("ShopClient", "PlayClient", "WinterClient"))


def modules(x, sub=""):
    return "".join(x.item("ModuleScript", f[:-4], source=read("shared", sub, f))
                   for f in sorted(os.listdir(os.path.join(GUI, "shared", sub))) if f.endswith(".lua"))


def game_gui(x):
    remotes = x.item("RemoteFunction", "GetSettings") + x.item("RemoteEvent", "SaveSettings")
    return x.item("Folder", "GameGui", modules(x) + x.item("Folder", "Components", modules(x, "Components"))
                  + x.item("Folder", "Controllers", modules(x, "Controllers")) + x.item("Folder", "Remotes", remotes))


def server(x, off=False):
    return x.item("Script", "GuiServer", source=read("server", "GuiServer.server.lua"), off=off)


def client(x, off=False):
    return x.item("LocalScript", "GuiClient", source=read("client", "GuiClient.client.lua"), off=off)


def frame(name, cf):
    return '<CoordinateFrame name="%s">%s</CoordinateFrame>' % (name, rbx._cf(cf))


def tool(x, weapon):
    """Tool with an invisible Handle; every visible part is welded to it"""
    flags = "".join('<bool name="%s">%s</bool>' % (k, v) for k, v in (
        ("Anchored", "false"), ("CanCollide", "false"), ("CanTouch", "false"), ("CanQuery", "false"), ("CastShadow", "false"), ("Massless", "true")))
    smooth = "".join('<token name="%s">0</token>' % p for p in rbx.SURF_PROP.values())

    def part(cls, name, size, cf, color, extra="", children=""):
        return x.item(cls, name, children, extra=flags + smooth + frame("CFrame", cf) + '<Color3uint8 name="Color3uint8">%s</Color3uint8>' % rbx._c3u8(color)
                      + '<token name="Material">%d</token>' % (288 if name == "Glow" else 272) + '<Vector3 name="size"><X>%.4f</X><Y>%.4f</Y><Z>%.4f</Z></Vector3>' % tuple(size) + extra)

    out = part("Part", "Handle", (0.3, 0.9, 0.3), rbx.CF(), (120, 80, 50), '<float name="Transparency">1</float><token name="shape">1</token>')
    handle = "GUI%05d" % x.n
    for p in weapon.parts:
        cf = rbx.CF(p["pos"], p["rot"])
        x.n += 1
        ref = x.n                                         # the weld is written inside the part, so its number is taken first
        weld = x.item("Weld", "Weld", extra='<Ref name="Part0">%s</Ref><Ref name="Part1">GUI%05d</Ref>' % (handle, ref) + frame("C0", cf) + frame("C1", rbx.CF()))
        keep, x.n = x.n, ref - 1
        shape = {"Block": '<token name="shape">1</token>', "Cylinder": '<token name="shape">2</token>', "Wedge": ""}[p["shape"]]
        out += part("WedgePart" if p["shape"] == "Wedge" else "Part", p["name"], p["size"], cf, p["color"], shape, weld)
        x.n = keep
    out += x.item("Color3Value", "GuiColor", extra='<Color3 name="Value"><R>%.4f</R><G>%.4f</G><B>%.4f</B></Color3>' % tuple(c / 255 for c in weapon.accent))
    return x.item("Tool", weapon.name, out, extra='<string name="ToolTip">%s</string><bool name="CanBeDropped">false</bool><bool name="RequiresHandle">true</bool>' % escape(weapon.tip)
                  + frame("Grip", rbx.CF()))


def tools(x):
    return "".join(tool(x, w) for w in weapons.build())


def build_place(text):
    x = Xml()
    for service, content in (("ReplicatedStorage", game_gui(x) + shop_folder(x)), ("ServerScriptService", server(x) + shop_server(x))):
        head = '<Properties><string name="Name">%s</string></Properties>' % service
        assert text.count(head) == 1, service
        text = text.replace(head, head + content)
    tail = (x.item("StarterPlayer", "StarterPlayer", x.item("StarterPlayerScripts", "StarterPlayerScripts", client(x) + shop_client(x)))
            + x.item("StarterPack", "StarterPack", tools(x))
            + x.item("TextChatService", "TextChatService", extra='<token name="ChatVersion">1</token>'))
    assert 'class="StarterPack"' not in text and 'class="StarterPlayer"' not in text and 'class="TextChatService"' not in text
    end = text.rindex("</roblox>")
    return text[:end] + tail + text[end:]


def build_model():
    x = Xml()
    box = x.item("Folder", "GameGui_Install", x.item("Folder", "ReplicatedStorage", game_gui(x))
                 + x.item("Folder", "ServerScriptService", server(x, off=True))
                 + x.item("Folder", "StarterPlayerScripts", client(x, off=True)) + x.item("Folder", "StarterPack", tools(x)))
    return '<roblox xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" version="4">\n%s</roblox>\n' % box


def add_shop(path):
    """the shops go into the box of FarmSpawn.rbxmx, next to the spawn area"""
    x = Xml()
    with open(path, encoding="utf-8") as f:
        text = f.read()
    more = (x.item("Folder", "ReplicatedStorage", shop_folder(x)) + x.item("Folder", "ServerScriptService", shop_server(x, off=True))
            + x.item("Folder", "StarterPlayerScripts", shop_client(x, off=True)) + x.item("Folder", "StarterPack", tools(x)))
    end = text.rindex("</Item>")
    with open(path, "w", encoding="utf-8") as f:
        f.write(text[:end] + more + text[end:])


def tree(element, path=""):
    """path -> (class, all own properties as text) for every instance"""
    out = {}
    count = {}
    for item in element.findall("Item"):
        name = item.find("Properties/string[@name='Name']").text
        count[name] = count.get(name, 0) + 1
        key = "%s/%s#%d" % (path, name, count[name])
        out[key] = (item.get("class"), ET.tostring(item.find("Properties")))
        out.update(tree(item, key))
    return out


def main():
    with open(os.path.join(ROOT, "CanyonMap.rbxlx"), encoding="utf-8", newline="") as f:
        old = f.read()
    new = build_place(old)
    with open(os.path.join(ROOT, "CanyonGame.rbxlx"), "w", encoding="utf-8", newline="") as f:
        f.write(new)
    with open(os.path.join(ROOT, "GameGui.rbxmx"), "w", encoding="utf-8", newline="") as f:
        f.write(build_model())
    spawn = os.path.join(ROOT, "FarmSpawn.rbxmx")
    build.write_farm_model(spawn, build.load_ids())
    add_shop(spawn)

    # nothing that was in the place may be lost or changed
    a, b = tree(ET.fromstring(old.encode())), tree(ET.fromstring(new.encode()))
    lost = [k for k in a if b.get(k) != a[k]]
    assert not lost, lost[:5]
    begin, stop = old.index('<Item class="Workspace"'), old.index('<Item class="ReplicatedStorage"')
    assert old[begin:stop] in new
    added = [k for k in b if k not in a]
    ET.fromstring(build_model().encode())
    print("place: %d old instances unchanged, %d added" % (len(a), len(added)))
    check_tools(ET.fromstring(new.encode()), weapons.build() + goods())
    check_tools(ET.fromstring(build_model().encode()), weapons.build())
    check_tools(ET.parse(spawn).getroot(), weapons.build() + goods())
    with open(os.path.join(ROOT, "README.md"), encoding="utf-8") as f:
        assert INSTALL_SPAWN in f.read(), "README.md has an old line for the Command Bar:\n" + INSTALL_SPAWN


def check_tools(root, wanted):
    refs = [i.get("referent") for i in root.iter("Item")]
    assert len(refs) == len(set(refs)), "referents repeat"
    found = {t.find("Properties/string[@name='Name']").text: t for t in root.iter("Item") if t.get("class") == "Tool"}
    assert set(found) == {w.name for w in wanted}
    for w in wanted:
        children = found[w.name].findall("Item")
        handle, parts = children[0], children[1:-1]
        assert len(parts) == len(w.parts)
        for p, want in zip(parts, w.parts):
            weld = p.find("Item[@class='Weld']/Properties")
            assert weld.find("Ref[@name='Part0']").text == handle.get("referent") and weld.find("Ref[@name='Part1']").text == p.get("referent")
            place = [v.text for v in p.find("Properties/CoordinateFrame[@name='CFrame']")]
            assert place == [v.text for v in weld.find("CoordinateFrame[@name='C0']")], "the weld would move the part"
            assert all(abs(float(a) - b) < 1e-3 for a, b in zip(place, want["pos"]))
    print("  %d tools, welds are right" % len(wanted))


if __name__ == "__main__":
    main()
