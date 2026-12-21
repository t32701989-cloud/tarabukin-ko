"""Собирает BeastCatcher.rbxlx из двух скриптов: python3 build_rbxlx.py"""
import os
here = os.path.dirname(os.path.abspath(__file__))
server = open(os.path.join(here, "BeastCatcher.server.lua"), encoding="utf-8").read()
client = open(os.path.join(here, "BeastCatcherUI.client.lua"), encoding="utf-8").read()
assert "]]>" not in server and "]]>" not in client

def item(cls, ref, name, children="", source=None, extra=""):
    props = f'<string name="Name">{name}</string>' + extra
    if source is not None:
        props += f'<ProtectedString name="Source"><![CDATA[{source}]]></ProtectedString>'
    return f'<Item class="{cls}" referent="{ref}"><Properties>{props}</Properties>{children}</Item>\n'

xml = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
       'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
       'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">\n'
       + item("Workspace", "RBX0001", "Workspace", extra='<bool name="StreamingEnabled">false</bool>')
       + item("Lighting", "RBX0007", "Lighting", extra='<token name="Technology">4</token>')
       + item("ServerScriptService", "RBX0002", "ServerScriptService",
              item("Script", "RBX0003", "BeastCatcher", source=server))
       + item("StarterPlayer", "RBX0004", "StarterPlayer",
              item("StarterPlayerScripts", "RBX0005", "StarterPlayerScripts",
                   item("LocalScript", "RBX0006", "BeastCatcherUI", source=client)))
       + '</roblox>\n')
open(os.path.join(here, "BeastCatcher.rbxlx"), "w", encoding="utf-8").write(xml)
print("BeastCatcher.rbxlx готов")
