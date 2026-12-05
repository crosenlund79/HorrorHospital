"""Builds the player's body with MPFB 2 (MakeHuman for Blender) - Operation 003.

A realistically proportioned adult woman (late thirties, average build), rigged with
MPFB's "game_engine" skeleton (fingers with three bones each, thumbs included),
textured with a CC0 MakeHuman skin, eyes, brows, lashes, hair and plain clothes
(fisherman sweater, wool trousers, ankle boots).

Outputs:
  assets/models/player_body/player_body.glb           the game asset (Godot imports it)
  assets/models/player_body/source/player_body.blend  Blender source with the rig
  assets/models/player_body/source/textures/           the textures it uses
  assets/models/player_body/source/player_body.mpfb.json  MPFB character description

Needs Blender (bpy) with the MPFB 2 extension installed and the MakeHuman CC0 asset
packs (makehuman_system_assets, skins01, shirts01, pants01, shoes01) unpacked into
MPFB's user data folder. Run from the project root:
    <blender-python> tools/blender/build_player_body.py
"""
import json
import os
import re
import shutil
import sys

import bpy

OUT_DIR = os.path.abspath("assets/models/player_body")
SRC_DIR = os.path.join(OUT_DIR, "source")
TEX_DIR = os.path.join(SRC_DIR, "textures")

PHENOTYPE = {
    "gender": 0.0,        # female
    "age": 0.62,          # about 38 years (0.5 = 25, 1.0 = 90)
    "muscle": 0.5,
    "weight": 0.48,
    "proportions": 0.6,
    "height": 0.53,
    "cupsize": 0.5,
    "firmness": 0.5,
    "race": {"asian": 0.0, "caucasian": 1.0, "african": 0.0},
}
SKIN = "skins/middleage_caucasian_female/middleage_caucasian_female.mhmat"
BODYPARTS = {
    "eyes": "eyes/high-poly/high-poly.mhclo",
    "eyebrows": "eyebrows/eyebrow010/eyebrow010.mhclo",
    "eyelashes": "eyelashes/eyelashes02/eyelashes02.mhclo",
    "hair": "hair/ponytail01/ponytail01.mhclo",
}
CLOTHES = [
    "clothes/toigo_fisherman_sweater/toigo_fisherman_sweater.mhclo",
    "clothes/toigo_wool_pants/toigo_wool_pants.mhclo",
    "clothes/toigo_ankle_boots_female/toigo_ankle_boots_female.mhclo",
]
EYE_MATERIAL = "eyes/materials/brownlight.mhmat"
# Recolours (multiplied into the textures): dark, worn, period-neutral clothes.
TINT = {
    "toigo_fisherman_sweater": (0.30, 0.33, 0.30),
    "toigo_wool_pants": (0.34, 0.33, 0.33),
    "toigo_ankle_boots_female": (0.26, 0.19, 0.14),
    "ponytail01": (0.36, 0.25, 0.18),
}


def mpfb():
    import importlib
    return importlib.import_module("bl_ext.user_default.mpfb")


def data_root():
    from bl_ext.user_default.mpfb.services.locationservice import LocationService
    return LocationService.get_user_data()


def parse_mhmat(path):
    out = {}
    for line in open(path, encoding="utf-8", errors="ignore"):
        parts = line.strip().split(None, 1)
        if len(parts) == 2:
            out[parts[0]] = parts[1]
    return out


def copy_tex(src_dir, name):
    if not name:
        return None
    src = os.path.join(src_dir, os.path.basename(name))
    if not os.path.exists(src):
        return None
    os.makedirs(TEX_DIR, exist_ok=True)
    dst = os.path.join(TEX_DIR, os.path.basename(src))
    if not os.path.exists(dst):
        shutil.copy(src, dst)
    return dst


def simple_material(name, mhmat_path, tint=None, alpha=False):
    """A plain Principled BSDF material (glTF-exportable) from an .mhmat file."""
    mh = parse_mhmat(mhmat_path)
    d = os.path.dirname(mhmat_path)
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    out = nt.nodes.get("Material Output")
    diffuse = copy_tex(d, mh.get("diffuseTexture"))
    normal = copy_tex(d, mh.get("normalmapTexture") or mh.get("bumpTexture"))
    if diffuse:
        img = nt.nodes.new("ShaderNodeTexImage")
        img.image = bpy.data.images.load(diffuse)
        if tint:
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs[0].default_value = 1.0
            nt.links.new(img.outputs["Color"], mix.inputs[6])
            mix.inputs[7].default_value = (*tint, 1.0)
            nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
        else:
            nt.links.new(img.outputs["Color"], bsdf.inputs["Base Color"])
        if alpha:
            nt.links.new(img.outputs["Alpha"], bsdf.inputs["Alpha"])
            mat.blend_method = "HASHED" if hasattr(mat, "blend_method") else None
    elif "diffuseColor" in mh:
        c = [float(x) for x in mh["diffuseColor"].split()[:3]]
        if tint:
            c = [c[i] * tint[i] for i in range(3)]
        bsdf.inputs["Base Color"].default_value = (*c, 1.0)
    if normal:
        img = nt.nodes.new("ShaderNodeTexImage")
        img.image = bpy.data.images.load(normal)
        img.image.colorspace_settings.name = "Non-Color"
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(img.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Roughness"].default_value = 0.85
    return mat


def split_head(body):
    """Separates the head and upper neck into their own object ("Head"): the first-person
    camera does not draw it, mirrors and shadows do (see src/player/player_body.gd)."""
    import bmesh
    groups = {g.name: g.index for g in body.vertex_groups}
    hi = [groups[n] for n in ("head", "neck_01") if n in groups]
    me = body.data
    bm = bmesh.new()
    bm.from_mesh(me)
    deform = bm.verts.layers.deform.verify()
    head_verts = set()
    for v in bm.verts:
        w = sum(v[deform].get(i, 0.0) for i in hi)
        if w > 0.5:
            head_verts.add(v.index)
    for f in bm.faces:
        f.select = all(v.index in head_verts for v in f.verts)
    bm.to_mesh(me)
    bm.free()
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")
    for o in bpy.context.selected_objects:
        if o is not body:
            o.name = "Head"
            print("head split:", len(o.data.vertices), "vertices")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    import addon_utils
    addon_utils.enable("bl_ext.user_default.mpfb", default_set=True)
    from bl_ext.user_default.mpfb.services.humanservice import HumanService

    root = data_root()
    info = HumanService._create_default_human_info_dict()
    info["name"] = "PlayerBody"
    info["phenotype"] = PHENOTYPE
    info["rig"] = "game_engine"
    for k, v in BODYPARTS.items():
        info[k] = v
    info["clothes"] = list(CLOTHES)
    info["skin_mhmat"] = SKIN
    info["skin_material_type"] = "GAMEENGINE"
    info["eyes_material_type"] = "MAKESKIN"
    settings = HumanService.get_default_deserialization_settings()
    settings["subdiv_levels"] = 0
    settings["material_instances"] = "NEVER"
    os.makedirs(SRC_DIR, exist_ok=True)
    with open(os.path.join(SRC_DIR, "player_body.mpfb.json"), "w") as f:
        json.dump(info, f, indent=2)
    basemesh = HumanService.deserialize_from_dict(info, settings)

    rig = basemesh.parent if basemesh.parent and basemesh.parent.type == "ARMATURE" else None
    if rig is None:
        rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    rig.name = "PlayerRig"
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("objects:", [(o.name, len(o.data.vertices)) for o in meshes])

    # bake the phenotype (shape keys) and the clothes' hidden-body masks into the meshes
    for o in meshes:
        bpy.context.view_layer.objects.active = o
        for s in bpy.context.selected_objects:
            s.select_set(False)
        o.select_set(True)
        if o.data.shape_keys:
            bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
        for m in list(o.modifiers):
            if m.type in ("MASK", "SUBSURF"):
                if m.type == "SUBSURF":
                    o.modifiers.remove(m)
                    continue
                bpy.ops.object.modifier_apply(modifier=m.name)

    # glTF-friendly materials from the .mhmat sources
    def src_of(o):
        for k in ("asset_source", "mpfb_asset_source"):
            for key in o.keys():
                if key.endswith(k):
                    return str(o[key])
        return ""

    for o in meshes:
        src = src_of(o)
        role = "body"
        if o is basemesh:
            mhmat = os.path.join(root, SKIN)
        else:
            role = src.split("/")[0] if src else o.name.split(".", 1)[-1]
            asset_dir = None
            for sub in ("clothes", "hair", "eyes", "eyebrows", "eyelashes"):
                cand = os.path.join(root, sub, role)
                if os.path.isdir(cand):
                    asset_dir = cand
                    break
            if asset_dir is None:
                print("no asset dir for", o.name, src)
                continue
            mhmats = [f for f in os.listdir(asset_dir) if f.endswith(".mhmat")]
            mhmat = os.path.join(asset_dir, mhmats[0]) if mhmats else None
            if "eyes" in asset_dir:
                mhmat = os.path.join(root, EYE_MATERIAL)
        if not mhmat or not os.path.exists(mhmat):
            continue
        name = {"body": "player_skin"}.get(role, "player_" + role)
        alpha = any(x in role for x in ("hair", "eyebrow", "eyelash", "ponytail"))
        mat = simple_material(name, mhmat, TINT.get(role), alpha)
        o.data.materials.clear()
        o.data.materials.append(mat)
        o.name = "Body" if o is basemesh else role
    for o in meshes:
        print("mesh", o.name, len(o.data.vertices), [m.name for m in o.data.materials])

    top = max((basemesh.matrix_world @ v.co).z for v in basemesh.data.vertices)
    print("stature (m): %.3f" % top)
    split_head(basemesh)

    dims = basemesh.dimensions
    print("body dimensions (m):", tuple(round(x, 3) for x in dims))

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(SRC_DIR, "player_body.blend"), relative_remap=True)
    for o in bpy.data.objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT_DIR, "player_body.glb"),
        export_format="GLB",
        export_apply=False,
        export_skins=True,
        export_morph=False,
        export_animations=False,
        export_yup=True,
        export_image_format="AUTO",
    )
    print("exported")


if __name__ == "__main__":
    main()
