"""Builds Bunker.rbxlx, the place with the lobby, the bunker and the city: python3 tools/build.py"""
import os
from collections import Counter

import city
import figures
import items
import lobby
import shelter
import street
from scene import LIGHTS, PARTS, Node, c3, ref, walk, write_place

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def source(name):
    with open(os.path.join(ROOT, "game", name), encoding="utf-8") as f:
        return f.read()


def lighting():
    """night, mist, lamps with shadows"""
    def item(cls, props):
        return '<Item class="%s" referent="%s"><Properties><string name="Name">%s</string>%s</Properties></Item>\n' % (cls, ref(), cls, props)
    f = lambda **k: "".join('<float name="%s">%.4f</float>' % (n, v) for n, v in k.items())
    color = lambda n, *c: '<Color3 name="%s">%s</Color3>' % (n, c3(c))
    return ('<Item class="Lighting" referent="%s"><Properties><string name="Name">Lighting</string><string name="TimeOfDay">00:00:00</string>'
            '<bool name="GlobalShadows">true</bool><token name="Technology">4</token>%s%s%s</Properties>\n%s%s%s%s</Item>\n') % (
        ref(), f(Brightness=2, ExposureCompensation=0.35, GeographicLatitude=38, EnvironmentDiffuseScale=0.4, EnvironmentSpecularScale=0.5),
        color("Ambient", 74, 74, 80), color("OutdoorAmbient", 78, 90, 112),
        item("Atmosphere", f(Density=0.34, Offset=0.1, Glare=0, Haze=1.8) + color("Color", 96, 112, 128) + color("Decay", 40, 48, 58)),
        item("Sky", f(MoonAngularSize=15, SunAngularSize=11) + '<int name="StarCount">2600</int><bool name="CelestialBodiesShown">true</bool>'),
        item("BloomEffect", f(Intensity=0.55, Size=26, Threshold=1.4)),
        item("ColorCorrectionEffect", f(Brightness=0.02, Contrast=0.1, Saturation=-0.08) + color("TintColor", 240, 247, 255)))


MODULES = ("Config", "Kit", "Picture", "SetupWindow", "PartyPanel", "LiftView", "Ride", "Ambience",
           "Goods", "Foes", "Builds", "World", "Town", "Cells", "Detail", "Hud", "Windows", "Pads", "Swarm", "Guns", "Sky", "Guide")
STORY = ("Story", "Save", "Base", "Horde", "Bag", "Street", "Trade")
CLIENTS = ("LobbyClient", "StoryClient")


def folder(name, children):
    f = Node("Folder", name)
    for c in children:
        f.add(c)
    return f


def art():
    """what the clients need too: things, weapons, zombies, people"""
    return folder("Art", [*items.build(), *figures.build()])


def story_map():
    """what only the server needs: it puts copies of it into the world"""
    home, builds = shelter.build()
    ground, town = city.build()
    return folder("StoryMap", [home, builds, ground, street.build(), town])


def build(path):
    root, pictures, store = lobby.build(), art(), story_map()
    shared = folder("Bunker", [Node("ModuleScript", n, source=source(n + ".lua")) for n in MODULES] + [pictures])
    starter = folder("x", [Node("LocalScript", n, source=source(n + ".client.lua")) for n in CLIENTS])
    starter.cls = starter.name = "StarterPlayerScripts"
    body = Node("StarterCharacterScripts", "StarterCharacterScripts")
    body.add(Node("Script", "Health", source="-- the game heals by itself: an empty script takes the place of the usual one\n"))
    write_place(path, {
        "Workspace": ('<bool name="StreamingEnabled">false</bool><float name="FallenPartsDestroyHeight">-200</float>', [root]),
        "ReplicatedStorage": ("", [shared]),
        "ServerStorage": ("", [store]),
        "ServerScriptService": ("", [Node("Script", "LobbyServer", source=source("LobbyServer.server.lua")),
                                     folder("Story", [Node("ModuleScript", n, source=source("story/" + n + ".lua")) for n in STORY])]),
        "StarterPlayer": ('<float name="CameraMaxZoomDistance">24</float>', [starter, body]),
    }, lighting())
    for name, node in (("lobby", root), ("story", store), ("art", pictures)):
        count = Counter(n.cls for n, _, _ in walk(node))
        print("%s: parts %d, lights %d, signs %d" % (name, sum(count[c] for c in PARTS), sum(count[c] for c in LIGHTS), count["SurfaceGui"]))


if __name__ == "__main__":
    build(os.path.join(ROOT, "Bunker.rbxlx"))
