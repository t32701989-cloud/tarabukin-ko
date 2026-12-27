"""Runs the scripts of the lobby in the mock: python3 run.py <luau binary> <api.lua> [folder for frames]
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
import lobby
from scene import lua_scene

luau, api = sys.argv[1], sys.argv[2]
out = sys.argv[3] if len(sys.argv) > 3 else None


def read(p):
    with open(p, encoding="utf-8") as f:
        return f.read()


base = "API = (function()\n%s\nend)()\nM = (function()\n%s\nend)()\nSOURCES = {}\n" % (read(api), read(os.path.join(HERE, "mock.lua")))
for f in sorted(os.listdir(os.path.join(ROOT, "game"))):
    base += "SOURCES[%s] = function(script)\n%s\nend\n" % (json.dumps(f.split(".")[0]), read(os.path.join(ROOT, "game", f)))
base += "SCENE = function() return " + lua_scene(lobby.build()) + " end\n"
scenario = read(os.path.join(HERE, "scenario.lua"))
names = re.findall(r"^function SCENARIO\.(\w+)", scenario, re.M)


def run(job):
    name, deferred = job
    with tempfile.NamedTemporaryFile("w", suffix=".lua", encoding="utf-8", delete=False) as f:
        f.write(base + "NAME, DEFERRED, SHOTS = %s, %s, %s\n" % (json.dumps(name), str(deferred).lower(), str(bool(out) and not deferred).lower()) + scenario)
    try:
        r = subprocess.run([luau, f.name], capture_output=True, text=True, timeout=200)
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


jobs = [(n, d) for n in names if n.startswith(os.environ.get("ONLY", "")) for d in (False, True)]
with ThreadPoolExecutor(4) as pool:
    results = list(pool.map(run, jobs))
print("\n".join(r[0] for r in results))
print("scenarios with problems:", sum(r[1] for r in results), "of", len(jobs))
sys.exit(1 if any(r[1] for r in results) else 0)
