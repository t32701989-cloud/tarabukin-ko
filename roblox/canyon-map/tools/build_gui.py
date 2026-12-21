"""Puts the interface (../gui) into the place.

python3 build_gui.py
  ../CanyonGame.rbxlx   copy of CanyonMap.rbxlx + the interface; the map itself stays byte for byte the same
  ../GameGui.rbxmx      only the interface, for a place that was already edited in Studio (see INSTALL)
"""
import os
import xml.etree.ElementTree as ET
from xml.sax.saxutils import escape

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
GUI = os.path.join(ROOT, "gui")

# one line for the Command Bar after "Insert from File" of GameGui.rbxmx
INSTALL = (
    'local box = workspace:FindFirstChild("GameGui_Install") '
    'for _, place in box:GetChildren() do '
    'local to = place.Name == "StarterPlayerScripts" and game:GetService("StarterPlayer").StarterPlayerScripts or game:GetService(place.Name) '
    'for _, item in place:GetChildren() do '
    'local old = to:FindFirstChild(item.Name) if old then old:Destroy() end '
    'if item:IsA("BaseScript") then item.Enabled = true end item.Parent = to end end '
    'box:Destroy() print("GameGui установлен")'
)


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


def build_place(text):
    x = Xml()
    for service, content in (("ReplicatedStorage", game_gui(x)), ("ServerScriptService", server(x))):
        head = '<Properties><string name="Name">%s</string></Properties>' % service
        assert text.count(head) == 1, service
        text = text.replace(head, head + content)
    tail = (x.item("StarterPlayer", "StarterPlayer", x.item("StarterPlayerScripts", "StarterPlayerScripts", client(x)))
            + x.item("TextChatService", "TextChatService", extra='<token name="ChatVersion">1</token>'))
    assert 'class="StarterPlayer"' not in text and 'class="TextChatService"' not in text
    end = text.rindex("</roblox>")
    return text[:end] + tail + text[end:]


def build_model():
    x = Xml()
    box = x.item("Folder", "GameGui_Install", x.item("Folder", "ReplicatedStorage", game_gui(x))
                 + x.item("Folder", "ServerScriptService", server(x, off=True))
                 + x.item("Folder", "StarterPlayerScripts", client(x, off=True)))
    return '<roblox xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" version="4">\n%s</roblox>\n' % box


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

    # nothing that was in the place may be lost or changed
    a, b = tree(ET.fromstring(old.encode())), tree(ET.fromstring(new.encode()))
    lost = [k for k in a if b.get(k) != a[k]]
    assert not lost, lost[:5]
    begin, stop = old.index('<Item class="Workspace"'), old.index('<Item class="ReplicatedStorage"')
    assert old[begin:stop] in new
    added = [k for k in b if k not in a]
    ET.fromstring(build_model().encode())
    print("place: %d old instances unchanged, %d added" % (len(a), len(added)))
    for k in added:
        print("  +", b[k][0], k.replace("#1", ""))


if __name__ == "__main__":
    main()
