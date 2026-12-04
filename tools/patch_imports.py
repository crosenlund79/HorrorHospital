"""Sets import options Godot cannot infer headlessly: VRAM-compressed mipmapped
textures (normal maps flagged) and external PBR materials for the Blender models."""
import glob, os, re

ROOT = os.path.join(os.path.dirname(__file__), "..")


def set_param(text, key, value):
    pat = re.compile(r"^%s=.*$" % re.escape(key), re.M)
    if pat.search(text):
        return pat.sub("%s=%s" % (key, value), text)
    return text.replace("[params]\n", "[params]\n\n%s=%s\n" % (key, value), 1)


for p in glob.glob(ROOT + "/assets/**/*.jpg.import", recursive=True) + glob.glob(ROOT + "/assets/**/*.png.import", recursive=True):
    t = open(p).read()
    t = set_param(t, "compress/mode", "2")
    t = set_param(t, "mipmaps/generate", "true")
    t = set_param(t, "detect_3d/compress_to", "0")
    is_normal = "_normal." in p or "_nor_gl." in p
    t = set_param(t, "compress/normal_map", "1" if is_normal else "2")
    open(p, "w").write(t)

MATS = sorted(os.path.basename(m)[:-5] for m in glob.glob(ROOT + "/assets/materials/*.tres"))
for p in glob.glob(ROOT + "/assets/models/*.glb.import"):
    t = open(p).read()
    entries = ",\n".join(
        '"%s": {\n"use_external/enabled": true,\n"use_external/path": "res://assets/materials/%s.tres"\n}' % (m, m)
        for m in MATS)
    t = re.sub(r"^_subresources=.*?(?=^gltf/)", '_subresources={\n"materials": {\n%s\n}\n}\n' % entries, t, flags=re.M | re.S)
    open(p, "w").write(t)
print("patched")
