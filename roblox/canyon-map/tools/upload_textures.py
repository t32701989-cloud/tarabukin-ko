"""Uploads the 90 stud textures to Roblox (Open Cloud) and writes ../texture_ids.json.

    python3 upload_textures.py --user-id 123456          (or --group-id 7890)
    API key: environment variable ROBLOX_API_KEY (Creator Dashboard -> Open Cloud -> API keys,
    permission "Assets: read + write", your IP allowed).

Each PNG becomes a Decal. The script then tries to read the image id behind each decal
(Asset Delivery API); if that is not allowed for the key, only the decal id is saved and
ApplyTextures in Studio finds the image id itself (InsertService).
After uploading: python3 build.py  -> the new CanyonMap.rbxlx already has the texture ids.
Already uploaded keys are skipped, so the script can be run again after an error.
"""
import argparse
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
import uuid

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
TEX_DIR = os.path.join(ROOT, "textures")
IDS = os.path.join(ROOT, "texture_ids.json")
API = "https://apis.roblox.com/assets/v1/"


def request(method, url, key, body=None, ctype=None):
    req = urllib.request.Request(url, data=body, method=method)
    req.add_header("x-api-key", key)
    if ctype:
        req.add_header("Content-Type", ctype)
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read()


def upload(path, name, key, creator):
    meta = {"assetType": "Decal", "displayName": name, "description": "Canyon map stud texture",
            "creationContext": {"creator": creator}}
    b = uuid.uuid4().hex
    with open(path, "rb") as f:
        png = f.read()
    body = (("--%s\r\nContent-Disposition: form-data; name=\"request\"\r\n\r\n%s\r\n" % (b, json.dumps(meta))).encode()
            + ("--%s\r\nContent-Disposition: form-data; name=\"fileContent\"; filename=\"%s.png\"\r\n"
               "Content-Type: image/png\r\n\r\n" % (b, name)).encode() + png + ("\r\n--%s--\r\n" % b).encode())
    op = json.loads(request("POST", API + "assets", key, body, "multipart/form-data; boundary=" + b))
    for _ in range(60):
        if op.get("done"):
            return int(op["response"]["assetId"])
        time.sleep(1.5)
        op = json.loads(request("GET", API + op["path"], key))
    raise RuntimeError("upload did not finish: %s" % name)


def image_id(decal_id, key):
    """Decal -> image id via Asset Delivery (needs the key to allow it). None if not possible."""
    try:
        info = json.loads(request("GET", "https://apis.roblox.com/asset-delivery-api/v1/assetId/%d" % decal_id, key))
        loc = info.get("location")
        if not loc:
            return None
        with urllib.request.urlopen(loc, timeout=60) as r:
            xml = r.read().decode("utf-8", "ignore")
        m = re.search(r"\?id=(\d+)", xml)
        return int(m.group(1)) if m else None
    except Exception:
        return None


def main():
    ap = argparse.ArgumentParser()
    g = ap.add_mutually_exclusive_group(required=True)
    g.add_argument("--user-id")
    g.add_argument("--group-id")
    args = ap.parse_args()
    key = os.environ.get("ROBLOX_API_KEY")
    if not key:
        sys.exit("set ROBLOX_API_KEY first")
    creator = {"userId": str(args.user_id)} if args.user_id else {"groupId": str(args.group_id)}
    ids = {}
    if os.path.exists(IDS):
        with open(IDS) as f:
            ids = json.load(f)
    files = sorted(f for f in os.listdir(TEX_DIR) if f.endswith(".png"))
    for i, fn in enumerate(files, 1):
        k = fn[:-4]
        e = ids.get(k) or {}
        try:
            if not e.get("decal"):
                e["decal"] = upload(os.path.join(TEX_DIR, fn), k, key, creator)
            if not e.get("image"):
                e["image"] = image_id(e["decal"], key)
        except urllib.error.HTTPError as err:
            print("%s: HTTP %d %s" % (k, err.code, err.read()[:300]))
            if err.code == 429:
                time.sleep(30)
            continue
        ids[k] = e
        with open(IDS, "w") as f:
            json.dump(ids, f, indent=1, sort_keys=True)
        print("[%d/%d] %s decal %s image %s" % (i, len(files), k, e["decal"], e["image"]))
    print("saved", IDS, "- now run: python3 build.py")


if __name__ == "__main__":
    main()
