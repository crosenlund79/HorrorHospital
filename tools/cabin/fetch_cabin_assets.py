"""Downloads the CC0 Poly Haven assets of the cabin (Operation 003, End of Prologue).

  models:   wooden_table_02 (writing desk), vintage_oil_lamp           -> assets/models/<id>/
  textures: wood_trunk_wall (log walls), old_wooden_floor_01 (floor)   -> assets/graphics/template_cabin_*.jpg
  sky:      lakeside_night (moonlit lake, seen through the window)    -> assets/graphics/template_cabin_sky.hdr

All from https://polyhaven.com (CC0). Run from the project root: python3 tools/cabin/fetch_cabin_assets.py
"""
import json
import os
import urllib.request

API = "https://api.polyhaven.com/files/"
HEADERS = {"User-Agent": "asset-fetch/1.0"}


def get(url, dst):
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    if os.path.exists(dst):
        return
    print("get", url)
    with urllib.request.urlopen(urllib.request.Request(url, headers=HEADERS)) as r, open(dst, "wb") as f:
        f.write(r.read())


def files(asset):
    with urllib.request.urlopen(urllib.request.Request(API + asset, headers=HEADERS)) as r:
        return json.load(r)


for model in ("wooden_table_02", "vintage_oil_lamp"):
    g = files(model)["gltf"]["1k"]["gltf"]
    base = os.path.join("assets/models", model)
    get(g["url"], os.path.join(base, model + ".gltf"))
    for rel, inc in g["include"].items():
        get(inc["url"], os.path.join(base, rel))

for tex, name in (("wood_trunk_wall", "cabin_wall"), ("old_wooden_floor_01", "cabin_floor")):
    f = files(tex)
    get(f["Diffuse"]["2k"]["jpg"]["url"], "assets/graphics/template_%s_albedo.jpg" % name)
    get(f["nor_gl"]["2k"]["jpg"]["url"], "assets/graphics/template_%s_normal.jpg" % name)
    get(f["arm"]["2k"]["jpg"]["url"], "assets/graphics/template_%s_orm.jpg" % name)

get(files("lakeside_night")["hdri"]["2k"]["hdr"]["url"], "assets/graphics/template_cabin_sky.hdr")
