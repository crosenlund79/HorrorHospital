"""Generates ElevenLabs takes (resumable: existing takes are skipped).

Usage: python3 tools/audio/elevenlabs_generate.py <raw output dir> [--only name,name] [--spec <spec.json>]
Reads tools/audio/op005_audio_spec.json (or the given spec) and assets/dialogue/claire_monologue.json
(a spec's "lines_only" limits the lines to those ids; "voice_other" lists takes in other voices). Each take is
saved as <dir>/<name>__t<k>.mp3; every call's Character-Cost header is appended to
<dir>/costs.jsonl. Requests go through curl so the environment's proxy and CA apply; the API
key is supplied by that proxy (the header value here is a placeholder).
"""
import json
import os
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
API = "https://api.elevenlabs.io/v1"


def jobs(spec, lines):
    out = []
    vid = spec["voice_id"]
    only_ids = spec.get("lines_only")
    for l in lines:
        if only_ids is not None and l["id"] not in only_ids:
            continue
        if l.get("sound", "").startswith("vo_claire_"):
            text = (l["tags"] + " " + l["text"]).strip()
            for k in range(1, spec["line_takes"] + 1):
                out.append((l["sound"], k, "tts", {"text": text, "model_id": "eleven_v3",
                            "voice_settings": {"stability": 0.5, "similarity_boost": 0.75}}, vid))
    for v in spec["voice_nonverbal"]:
        for k in range(1, v["takes"] + 1):
            out.append((v["name"], k, "tts", {"text": v["text"], "model_id": "eleven_v3",
                        "voice_settings": {"stability": 0.5, "similarity_boost": 0.75}}, vid))
    for v in spec.get("voice_other", []):
        for k in range(1, v["takes"] + 1):
            out.append((v["name"], k + v.get("take_offset", 0), "tts", {"text": v["text"], "model_id": "eleven_v3",
                        "voice_settings": {"stability": 0.5, "similarity_boost": 0.75}}, v["voice_id"]))
    for s in spec["sfx"]:
        for k in range(1, s["takes"] + 1):
            body = {"text": s["text"], "duration_seconds": s["seconds"], "prompt_influence": s["influence"],
                    "model_id": "eleven_text_to_sound_v2"}
            if s.get("loop"):
                body["loop"] = True
            out.append((s["name"], k, "sfx", body, None))
    return out


def run(job, outdir):
    name, k, kind, body, vid = job
    path = os.path.join(outdir, "%s__t%d.mp3" % (name, k))
    if os.path.exists(path) and os.path.getsize(path) > 2000:
        return name, k, "skip", 0
    url = API + ("/text-to-speech/%s?output_format=mp3_44100_128" % vid if kind == "tts"
                 else "/sound-generation?output_format=mp3_44100_128")
    hdr = path + ".hdr"
    for attempt in range(4):
        r = subprocess.run(["curl", "-s", "-D", hdr, "-o", path, "-X", "POST", url, "-H", "xi-api-key: placeholder",
                            "-H", "Content-Type: application/json", "--data-binary", json.dumps(body)])
        head = open(hdr).read() if os.path.exists(hdr) else ""
        ok = r.returncode == 0 and "audio/mpeg" in head.lower()
        cost = 0
        for line in head.splitlines():
            if line.lower().startswith("character-cost:"):
                cost = int(line.split(":")[1])
        if ok:
            with open(os.path.join(outdir, "costs.jsonl"), "a") as f:
                f.write(json.dumps({"name": name, "take": k, "kind": kind, "cost": cost, "t": time.time()}) + "\n")
            os.remove(hdr)
            return name, k, "ok", cost
        err = open(path, errors="replace").read(400) if os.path.exists(path) else ""
        if os.path.exists(path):
            os.remove(path)
        time.sleep(3 * (attempt + 1))
    return name, k, "FAILED " + err, 0


def main():
    outdir = sys.argv[1]
    only = None
    if "--only" in sys.argv:
        only = set(sys.argv[sys.argv.index("--only") + 1].split(","))
    os.makedirs(outdir, exist_ok=True)
    spec_path = sys.argv[sys.argv.index("--spec") + 1] if "--spec" in sys.argv else os.path.join(ROOT, "tools/audio/op005_audio_spec.json")
    spec = json.load(open(spec_path))
    lines = json.load(open(os.path.join(ROOT, "assets/dialogue/claire_monologue.json")))["lines"]
    todo = [j for j in jobs(spec, lines) if only is None or j[0] in only]
    total = 0
    with ThreadPoolExecutor(2) as ex:
        for name, k, status, cost in ex.map(lambda j: run(j, outdir), todo):
            total += cost
            print(name, k, status, cost, flush=True)
    print("TOTAL_COST", total, flush=True)


if __name__ == "__main__":
    main()
