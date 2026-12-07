"""Import settings and loudness data for the user's delivered audio (Operation 003).

The recordings themselves are never edited. This tool only:
  * sets each delivered/derived WAV's Godot import options: positional (spatial) sounds
    import as mono, non-spatial layers stay stereo, and positional loops get loop points
    found by waveform matching (so a loop with a mismatched seam loops cleanly);
  * measures integrated loudness (EBU R128) of every packaged sound and writes
    assets/audio/loudness.cfg, which the game uses to balance variations and sounds.

Run from the project root after `godot --headless --path . --import`, then import again:
    python3 tools/audio/configure_imports.py && godot --headless --path . --import
Needs ffmpeg and numpy.
"""
import os
import re
import subprocess

import numpy as np

AUDIO = "assets/audio"
OP = "assets/audio/_inbox/OtherPresence/Horror_Voice_Processed"
DIRS = ["assets/audio/_inbox", "assets/audio/_inbox/Theme", "assets/audio/_inbox/carnival", "assets/audio/_derived",
        "assets/audio", OP + "/00_Originals", OP + "/01_Uneasy", OP + "/02_Frightened", OP + "/03_Panicked"]
SR = 48000
# Logical names that stay stereo (non-spatial layers); everything else is positional mono.
STEREO = re.compile(r"^(amb_room_tone|amb_drone_|amb_cabin_room|amb_forest_night|enc_woozy|enc_cane_impact_sub|"
                    r"player_breathing|player_wake|mus_)")
# Positional loops that get computed loop points.
LOOPS = re.compile(r"^(bulb_hum|power_hum|mq_head_roll|enc_fire_roar|enc_fire_crackle|enc_spiders_porcelain)(_\d+)?$")
# Sounds the game reshapes sample by sample at runtime (src/encounters/laugh_envelope.gd)
# import as plain PCM so their samples can be read.
# Operation 008: the Other Presence's voice lines are processed sample by sample when they
# are spoken (src/presence/presence_voice_fx.gd).
PCM = re.compile(r"^(carnival_mannequin_laugh|carnival_mannequin_horn|0[1-5]_.+_(Uneasy|Frightened|Panicked))$")
LOOP_BEGIN = 0.30          # seconds; skips any fade-in at the start
SEAM_WIN = 96              # 2 ms waveform match
ENV_WIN = int(0.1 * SR)    # 100 ms level match


def decode(path, channels=1):
    raw = subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-i", path, "-ac", str(channels), "-ar", str(SR),
                          "-f", "f32le", "-acodec", "pcm_f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).astype(np.float64)


def lufs(path):
    out = subprocess.run(["ffmpeg", "-nostdin", "-v", "info", "-i", path, "-af", "ebur128=framelog=quiet",
                          "-f", "null", "-"], capture_output=True, text=True).stderr
    m = re.findall(r"I:\s+(-?[\d.]+) LUFS", out)
    value = float(m[-1]) if m else None
    if value is None or value <= -69.0:
        # too short for gated integrated loudness: loudest 400 ms window instead
        out = subprocess.run(["ffmpeg", "-nostdin", "-v", "verbose", "-i", path, "-af", "apad=pad_dur=0.5,ebur128",
                              "-f", "null", "-"], capture_output=True, text=True).stderr
        ms = [float(x) for x in re.findall(r"M:\s*(-?[\d.]+)", out)]
        value = max(ms) - 1.0 if ms else None
    return value


def loop_points(a):
    """Returns (begin, end) sample indices with the best-matching seam."""
    b = int(LOOP_BEGIN * SR)
    n = len(a)
    lo, hi = int(n * 0.6), n - SEAM_WIN - 1
    tpl = a[b - SEAM_WIN // 2:b + SEAM_WIN // 2]
    seg = a[lo - SEAM_WIN // 2:hi + SEAM_WIN // 2]
    # sliding SSD via FFT correlation
    m = len(tpl)
    size = 1 << int(np.ceil(np.log2(len(seg) + m)))
    corr = np.fft.irfft(np.fft.rfft(seg, size) * np.conj(np.fft.rfft(tpl, size)), size)[:len(seg) - m + 1]
    sq = np.convolve(seg ** 2, np.ones(m), "valid")
    ssd = sq - 2 * corr + (tpl ** 2).sum()
    energy = (tpl ** 2).sum() + 1e-12
    env = np.sqrt(np.convolve(a ** 2, np.ones(ENV_WIN) / ENV_WIN, "same") + 1e-12)
    env_db = 20 * np.log10(env)
    cand_env = env_db[lo:lo + len(ssd)]
    score = ssd / energy + 0.05 * (cand_env - env_db[b]) ** 2
    e = lo + int(np.argmin(score))
    return b, e, float(np.min(score))


def set_params(import_path, params):
    text = open(import_path).read()
    for k, v in params.items():
        line = "%s=%s" % (k, v)
        if re.search(r"^%s=.*$" % re.escape(k), text, re.M):
            text = re.sub(r"^%s=.*$" % re.escape(k), line, text, flags=re.M)
        else:
            text = text.rstrip("\n") + "\n" + line + "\n"
    open(import_path, "w").write(text)


def logical(stem):
    stem = stem.split(" - ")[0]
    return stem[len("template_"):] if stem.startswith("template_") else stem


def main():
    measured = {}
    for d in DIRS:
        if not os.path.isdir(d):
            continue
        for f in sorted(os.listdir(d)):
            ext = f.rsplit(".", 1)[-1].lower()
            if ext not in ("wav", "ogg", "mp3"):
                continue
            path = os.path.join(d, f)
            stem = f.rsplit(".", 1)[0]
            a = decode(path)
            peak = float(np.abs(a).max()) if a.size else 0.0
            measured[os.path.relpath(path, AUDIO)] = (lufs(path), 20 * np.log10(peak) if peak > 0 else -120.0)
            if ext != "wav" or d == AUDIO or not os.path.exists(path + ".import"):
                continue
            name = logical(stem)
            params = {"force/mono": "false" if STEREO.match(name) else "true",
                      "edit/loop_mode": "0", "edit/loop_begin": "0", "edit/loop_end": "-1"}
            if PCM.match(name):
                params["compress/mode"] = "0"
            if LOOPS.match(name):
                b, e, s = loop_points(a)
                params.update({"edit/loop_mode": "2", "edit/loop_begin": str(b), "edit/loop_end": str(e)})
                print("loop %-28s %.3f..%.3f s (of %.2f) seam score %.3f" % (stem, b / SR, e / SR, len(a) / SR, s))
            set_params(path + ".import", params)
    with open(os.path.join(AUDIO, "loudness.cfg"), "w") as out:
        out.write("; Integrated loudness (LUFS) of packaged audio, by path below res://assets/audio/.\n")
        out.write("; Written by tools/audio/configure_imports.py; used to balance levels.\n[lufs]\n")
        for k in sorted(measured):
            if measured[k][0] is not None:
                out.write('"%s"=%.1f\n' % (k, measured[k][0]))
        out.write("\n; Sample peak (dBFS, mono downmix).\n[peak]\n")
        for k in sorted(measured):
            out.write('"%s"=%.1f\n' % (k, measured[k][1]))
    print(len(measured), "files measured")


if __name__ == "__main__":
    main()
