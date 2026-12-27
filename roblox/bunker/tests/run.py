"""Runs the scripts of the game in the mock: python3 run.py <luau binary> <api.lua> [folder for frames]
ONLY=name runs the scenarios whose names begin with it."""
import json
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(ROOT, "tools"))
from build import CLIENTS, MODULES, STORY, art, lobby, story_map
from scene import lua_scene

luau, api = sys.argv[1], sys.argv[2]
out = sys.argv[3] if len(sys.argv) > 3 else None


def read(p):
    with open(p, encoding="utf-8") as f:
        return f.read()


base = "API = (function()\n%s\nend)()\nM = (function()\n%s\nend)()\nSOURCES = {}\n" % (read(api), read(os.path.join(HERE, "mock.lua")))
base += "PLACES = {}\n"
for names, where, end in ((MODULES, "module", ".lua"), (STORY, "story", ".lua"), (CLIENTS, "client", ".client.lua"), (("LobbyServer",), "server", ".server.lua")):
    for n in names:
        base += "SOURCES[%s] = function(script)\n%s\nend\nPLACES[%s] = %s\n" % (json.dumps(n), read(os.path.join(ROOT, "game", "story" if where == "story" else "", n + end)), json.dumps(n), json.dumps(where))
def light(store):
    """the city in the mock: only the places for things, a few painted parts of every piece and the empty Detail folders"""
    town = store.children[-1]
    for block in town.children:
        for chunk in block.children:
            seen = {}
            keep = []
            for n in chunk.children:
                seen[n.name] = seen.get(n.name, 0) + 1
                if n.cls == "Folder" or n.name.startswith("Spot") or n.name in ("Leaf", "Leaf_", "Roof", "Road", "Lawn") and seen[n.name] < 2:
                    keep.append(n)
                    if n.cls == "Folder":
                        n.children = n.children[:2]
            chunk.children = keep
    return store


for name, node in (("SCENE", lobby.build()), ("ART", art()), ("STORE", light(story_map()))):
    base += name + " = function() return " + lua_scene(node) + " end\n"
common, finish = read(os.path.join(HERE, "common.lua")), read(os.path.join(HERE, "finish.lua"))
names = {}
for f in ("lobby.lua", "story.lua"):
    body = read(os.path.join(HERE, f))
    for n in re.findall(r"^function SCENARIO\.(\w+)", body, re.M):
        names[n] = body


def run(job):
    name, deferred = job
    with tempfile.NamedTemporaryFile("w", suffix=".lua", encoding="utf-8", delete=False) as f:
        f.write(base + "NAME, DEFERRED, SHOTS = %s, %s, %s\n" % (json.dumps(name), str(deferred).lower(), str(bool(out) and not deferred).lower()) + "\n".join((common, names[name], finish)))
    try:
        r = subprocess.run([luau, "--codegen", f.name], capture_output=True, text=True, timeout=400)
    finally:
        os.remove(f.name)
    lines = []
    for line in r.stdout.split("\n"):
        if line.startswith("FRAME "):
            n, data = line[6:].split("\t", 1)
            os.makedirs(out, exist_ok=True)
            with open(os.path.join(out, n + ".json"), "w") as g:
                g.write(data)
        elif line:
            lines.append(line[:500])
    bad = bool(r.returncode or r.stderr or ", 0 failed" not in r.stdout)
    if bad:
        lines.append("%s%s HAS PROBLEMS %s" % (name, " (deferred)" if deferred else "", r.stderr[:1500]))
    return "\n".join(lines), bad


ways = (False,) if os.environ.get("FAST") else (False, True)       # True: signals come a little later, like in new places of Roblox
jobs = [(n, d) for n in names if n.startswith(os.environ.get("ONLY", "")) for d in ways]
with ThreadPoolExecutor(4) as pool:
    results = list(pool.map(run, jobs))
print("\n".join(r[0] for r in results))
print("scenarios with problems:", sum(r[1] for r in results), "of", len(jobs))
sys.exit(1 if any(r[1] for r in results) else 0)
