"""Runs the GUI code in the mock: python3 run.py <luau binary> <api.lua> [out dir for pictures]"""
import json
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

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
    for f in sorted(os.listdir(os.path.join(GUI, "..", "game"))):
        s["shop/" + f.split(".")[0]] = read(os.path.join(GUI, "..", "game", f))
    s["client/GuiClient"] = read(os.path.join(GUI, "client", "GuiClient.client.lua"))
    import build
    s["map/MapConfig"] = build.map_config({})
    return s


base = "API = (function()\n%s\nend)()\nM = (function()\n%s\nend)()\nSOURCES = {}\n" % (read(api), read(os.path.join(HERE, "mock.lua")))
for k, v in sources().items():
    base += "SOURCES[%s] = function(script)\n%s\nend\n" % (json.dumps(k), v)
import build_gui
base += "INSTALL = function()\n%s\nend\n" % build_gui.INSTALL
import gear
import weapons
base += "WEAPONS = {\n"
for w in weapons.build() + weapons.shop() + gear.ropes() + gear.baits():
    base += "[%s] = { tip = %s, accent = Color3.fromRGB(%d,%d,%d), grip = CFrame.Angles(math.rad(%d), 0, 0), parts = {\n" % (
        json.dumps(w.name, ensure_ascii=False), json.dumps(w.tip, ensure_ascii=False), *w.accent, w.tilt)
    for q in w.parts:
        rows = ",".join("{%r,%r,%r}" % tuple(float(v) for v in r) for r in q["rot"])
        base += '{shape=%s,name=%s,size=Vector3.new(%f,%f,%f),color=Color3.fromRGB(%d,%d,%d),cf=CFrame.rows(%f,%f,%f,{%s})},\n' % (
            json.dumps(q["shape"]), json.dumps(q["name"]), *q["size"], *q["color"], *q["pos"], rows)
    base += "} },\n"
base += "}\n"
scenario = read(os.path.join(HERE, "scenario.lua"))
names = re.findall(r"^function SCENARIO\.(\w+)", scenario, re.M)


def scenario_run(job):
    deferred, name, seed = job
    with tempfile.NamedTemporaryFile("w", suffix=".lua", encoding="utf-8", delete=False) as f:
        f.write(base + "math.randomseed(%d)\n" % seed + "NAME, DEFERRED, SHOTS = %s, %s, %s\n" % (json.dumps(name), str(deferred).lower(), str(bool(out) and not deferred).lower()) + scenario)
    try:
        r = subprocess.run([luau, f.name], capture_output=True, text=True, timeout=300)
    finally:
        os.remove(f.name)
    lines = []
    for line in r.stdout.split("\n"):
        if line.startswith("DUMP "):
            n, note, w, h, touch, data = line[5:].split("\t")
            os.makedirs(out, exist_ok=True)
            with open(os.path.join(out, n + ".json"), "w") as f:
                json.dump({"note": note, "w": int(w), "h": int(h), "touch": touch == "true", "items": json.loads(data)}, f)
        elif line:
            lines.append(line[:600])
    if r.returncode or r.stderr:
        lines.append("%s CRASHED %s" % (name, r.stderr[:1500]))
    bad = bool(r.returncode or ", 0 failed" not in r.stdout)
    if bad:
        lines.append("%s has problems with SEEDS=%d-%d ONLY=%s" % (name, seed, seed, name))
    return "\n".join(lines), bad


# pets walk at random: SEEDS=1-40 ONLY=play_ repeats the chosen scenarios with other random numbers
first, last = (int(v) for v in os.environ.get("SEEDS", "1-1").split("-"))
jobs = [(d, n, seed) for seed in range(first, last + 1) for d in (False, True) for n in names if n.startswith(os.environ.get("ONLY", ""))]
with ThreadPoolExecutor(os.cpu_count() or 2) as pool:
    results = list(pool.map(scenario_run, jobs))
print("\n".join(r[0] for r in results))
bad = sum(r[1] for r in results)
print("scenarios with problems:", bad)
sys.exit(1 if bad else 0)
