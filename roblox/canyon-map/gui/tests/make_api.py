"""Turns the @rbxts/types declarations (made from the official Roblox API dump) into a Lua table for the mock.

    npm i @rbxts/types ; python3 make_api.py <path to @rbxts/types/include> <out.lua>
"""
import re
import sys

inc, out = sys.argv[1], sys.argv[2]
src = open(inc + "/generated/None.d.ts", encoding="utf-8").read()
src = re.sub(r"/\*.*?\*/", "", src, flags=re.S)
classes = {}
for m in re.finditer(r"^interface (\w+)(?:<[^\n]*>)?(?: extends ([^\n]+?))? \{\n(.*?)^\}", src, re.S | re.M):
    name, base, body = m.groups()
    c = classes.setdefault(name, {"base": None, "p": {}, "m": set(), "e": set()})
    if base:
        c["base"] = re.match(r"\w+", base)[0]
    for line in body.split("\n"):
        line = line.strip()
        k = re.match(r"(readonly )?(\w+)\??: (.+);$", line)
        if k and not k[2].startswith("_"):
            if "RBXScriptSignal" in k[3]:
                c["e"].add(k[2])
            else:
                c["p"][k[2]] = (k[3], bool(k[1]))
            continue
        k = re.match(r"(\w+)(?:<.*?>)?\(this", line)
        if k:
            c["m"].add(k[1])

enums = {}
esrc = open(inc + "/generated/enums.d.ts", encoding="utf-8").read()
for m in re.finditer(r"EnumType: typeof globalThis\.Enum\.(\w+);", esrc):
    enums.setdefault(m[1], None)
for m in re.finditer(r'Name: "(\w+)";\s*Value: (-?\d+);\s*EnumType: typeof globalThis\.Enum\.(\w+);', esrc):
    enums[m[3]] = (enums[m[3]] or {}) | {m[1]: int(m[2])}

L = ["return {classes={"]
for n, c in classes.items():
    L.append("[%r]={base=%s,p={%s},m={%s},e={%s}}," % (
        n, repr(c["base"]) if c["base"] else "nil",
        ",".join("%s={%s,%s}" % (k, '"%s"' % v[0].replace('"', "'"), "true" if v[1] else "false") for k, v in c["p"].items()),
        ",".join("%s=true" % k for k in c["m"] if k not in ("end", "repeat")), ",".join("%s=true" % k for k in c["e"])))
L.append("},enums={")
for n, items in enums.items():
    L.append("%s={%s}," % (n, ",".join('["%s"]=%d' % kv for kv in (items or {}).items())))
L.append("}}")
open(out, "w").write("\n".join(L))
print(len(classes), "classes", len(enums), "enums")
