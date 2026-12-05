"""Fetches the Operation 005 texture sets (elevator and basement), all CC0 from
https://polyhaven.com, as 1k JPGs: albedo, OpenGL normal and packed AO/roughness/metal.
Run from the project root: python3 tools/basement/fetch_op005_textures.py
"""
import json
import os
import urllib.request

API = "https://api.polyhaven.com/files/"
HEADERS = {"User-Agent": "godot-project-asset-fetch"}
SETS = {
    "bsm_wall": "concrete_wall_006",
    "bsm_floor": "concrete_floor_worn_001",
    "bsm_ceiling": "concrete_wall_004",
    "elev_wall": "green_metal_rust",
    "elev_floor": "metal_plate",
    "elev_door": "rusty_painted_metal",
    "bsm_pipe": "rusty_metal_02",
}


def get(url, dst):
    if os.path.exists(dst):
        return
    print("get", url)
    with urllib.request.urlopen(urllib.request.Request(url, headers=HEADERS)) as r, open(dst, "wb") as f:
        f.write(r.read())


for name, asset in SETS.items():
    with urllib.request.urlopen(urllib.request.Request(API + asset, headers=HEADERS)) as r:
        f = json.load(r)
    get(f["Diffuse"]["1k"]["jpg"]["url"], "assets/graphics/template_%s_albedo.jpg" % name)
    get(f["nor_gl"]["1k"]["jpg"]["url"], "assets/graphics/template_%s_normal.jpg" % name)
    get(f["arm"]["1k"]["jpg"]["url"], "assets/graphics/template_%s_orm.jpg" % name)
