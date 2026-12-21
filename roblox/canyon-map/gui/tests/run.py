"""Runs the GUI code in the mock: python3 run.py <luau binary> <api.lua> [out dir for pictures]"""
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
GUI = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(GUI, "..", "tools"))
luau, api = sys.argv[1], sys.argv[2]
out = sys.argv[3] if len(sys.argv) > 3 else None


def read(p):
    with open(p, encoding="utf-8") as f:
        return f.read()


def sources():
    s = {}
    for sub in ("", "Components", "Controllers"):
        d = os.path.join(GUI, "shared", sub)
        for f in sorted(os.listdir(d)):
            if f.endswith(".lua"):
                s[os.path.join(sub, f[:-4])] = read(os.path.join(d, f))
    s["server/GuiServer"] = read(os.path.join(GUI, "server", "GuiServer.server.lua"))
    s["client/GuiClient"] = read(os.path.join(GUI, "client", "GuiClient.client.lua"))
    import build
    s["map/MapConfig"] = build.map_config({})
    return s


base = "API = (function()\n%s\nend)()\nM = (function()\n%s\nend)()\nSOURCES = {}\n" % (read(api), read(os.path.join(HERE, "mock.lua")))
for k, v in sources().items():
    base += "SOURCES[%s] = function(script)\n%s\nend\n" % (json.dumps(k), v)
import build_gui
base += "INSTALL = function()\n%s\nend\n" % build_gui.INSTALL
scenario = read(os.path.join(HERE, "scenario.lua"))
names = re.findall(r"^function SCENARIO\.(\w+)", scenario, re.M)
bad = 0
for deferred in (False, True):
    for name in names:
        path = os.path.join("/tmp", "gui_test_%d.lua" % os.getpid())
        with open(path, "w", encoding="utf-8") as f:
            f.write(base + "NAME, DEFERRED, SHOTS = %s, %s, %s\n" % (json.dumps(name), str(deferred).lower(), str(bool(out) and not deferred).lower()) + scenario)
        r = subprocess.run([luau, path], capture_output=True, text=True, timeout=300)
        os.remove(path)
        for line in r.stdout.split("\n"):
            if line.startswith("DUMP "):
                n, note, w, h, touch, data = line[5:].split("\t")
                os.makedirs(out, exist_ok=True)
                with open(os.path.join(out, n + ".json"), "w") as f:
                    json.dump({"note": note, "w": int(w), "h": int(h), "touch": touch == "true", "items": json.loads(data)}, f)
            elif line:
                print(line[:600])
        if r.returncode or r.stderr:
            print(name, "CRASHED", r.stderr[:1500])
        if r.returncode or ", 0 failed" not in r.stdout:
            bad += 1
print("scenarios with problems:", bad)
sys.exit(1 if bad else 0)
