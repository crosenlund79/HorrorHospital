"""Cuts single running footsteps out of the user's sprint takes (Operation 003).

The takes in assets/audio/_inbox/ are left untouched. The steps are written, mono and at
their original level, to assets/audio/_derived/<name>_<n>.wav:

    enc_run_adult_1/2.wav -> enc_run_adult_step_<n>.wav
    enc_run_child_1.wav   -> enc_run_child_step_<n>.wav

Run from the project root: python3 tools/audio/extract_run_steps.py (needs ffmpeg, numpy).
"""
import os
import subprocess
import wave

import numpy as np

SR = 48000
INBOX = "assets/audio/_inbox"
OUT = "assets/audio/_derived"
TAKES = {
    "enc_run_adult_step": ["enc_run_adult_1.wav", "enc_run_adult_2.wav"],
    "enc_run_child_step": ["enc_run_child_1.wav"],
}
HOP = 240                 # 5 ms
PRE = int(0.008 * SR)     # keep 8 ms before the transient
MAX_LEN = 0.42            # seconds
FADE_OUT = int(0.025 * SR)
MIN_GAP = 0.18            # seconds between two steps (shorter = heel/toe of one step)
KEEP_WITHIN_DB = 17.0     # drop onsets this far below the take's loudest step


def load_mono(path):
    raw = subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-i", path, "-ac", "1", "-ar", str(SR),
                          "-f", "f32le", "-acodec", "pcm_f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).copy()


def onsets(a):
    n = len(a) // HOP
    env = np.sqrt(np.array([(a[i * HOP:(i + 1) * HOP] ** 2).mean() for i in range(n)]))
    db = 20 * np.log10(env + 1e-9)
    found = []
    for i in range(12, n):
        if db[i] > -42 and db[i] - db[i - 12:i].min() > 12 and (not found or i - found[-1] > 30):
            found.append(i)
    peaks = [float(db[o:o + 20].max()) for o in found]
    loudest = max(peaks) if peaks else 0.0
    out = []
    for o, pk in zip(found, peaks):
        if pk < loudest - KEEP_WITHIN_DB:
            continue
        t = o * HOP
        if out and (t - out[-1]) < MIN_GAP * SR:
            continue
        out.append(t)
    return out


def write(path, x):
    x = np.clip(x, -1.0, 1.0)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767.0).astype("<i2").tobytes())


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, takes in TAKES.items():
        for f in os.listdir(OUT):
            if f.startswith(name + "_") and f.endswith(".wav"):
                os.remove(os.path.join(OUT, f))
        n = 0
        for take in takes:
            a = load_mono(os.path.join(INBOX, take))
            ts = onsets(a)
            for i, t in enumerate(ts):
                start = max(0, t - PRE)
                end = min(len(a), start + int(MAX_LEN * SR))
                if i + 1 < len(ts):
                    end = min(end, ts[i + 1] - PRE)
                seg = a[start:end].astype(np.float64)
                if len(seg) < int(0.08 * SR):
                    continue
                seg[:96] *= np.linspace(0.0, 1.0, 96)
                k = min(FADE_OUT, len(seg) // 3)
                seg[-k:] *= np.linspace(1.0, 0.0, k) ** 2
                n += 1
                write(os.path.join(OUT, "%s_%d.wav" % (name, n)), seg)
        print(name, n, "steps")


if __name__ == "__main__":
    main()
