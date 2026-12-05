"""Turns the Operation 005 ElevenLabs takes into packaged template_ sounds.

Input: the raw takes written by tools/audio/elevenlabs_generate.py (<dir>/<name>__t<k>.mp3).
Output: assets/audio/template_<name>_<k>.ogg (mono, 44.1 kHz, Vorbis q6).

  * one-shots: leading/trailing silence trimmed (short fades), peak-normalised to -1 dBFS;
  * loops (LOOPS): the tail is crossfaded into the head so the file loops without a seam;
  * Claire's calm breathing is high-passed (the takes carry low rumble) and only the takes
    judged usable are kept (TAKES); takes that read as laughter are dropped.

The game balances levels from loudness.cfg, so afterwards run:
    python3 tools/audio/configure_imports.py && godot --headless --path . --import
Usage: python3 tools/audio/process_op005_audio.py <raw dir>
Needs ffmpeg and numpy.
"""
import os
import subprocess
import sys

import numpy as np

SR = 44100
OUT = "assets/audio"
LOOPS = {"elev_motor_loop", "elev_rattle_loop", "lighter_flame_loop", "claire_breathing"}
# Takes kept per name (default: all). Chosen by listening analysis (see the audio report).
TAKES = {
    "claire_breathing": [3, 1],          # t2: fast, shallow, reads as panting
    "claire_breathing_heavy": [1],       # t2: rhythmic "ha ha" (laugh risk)
}
HIGHPASS = {"claire_breathing": 180.0, "claire_breathing_heavy": 120.0}
LOOP_XFADE = 1.2


def decode(path):
    raw = subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-i", path, "-ac", "1", "-ar", str(SR),
                          "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64)


def highpass(a, hz):
    # 4th-order (two cascaded 2nd-order) Butterworth-ish high-pass via FFT mask with a soft knee
    n = len(a)
    f = np.fft.rfftfreq(n, 1 / SR)
    h = 1.0 / np.sqrt(1.0 + (hz / np.maximum(f, 1e-3)) ** 8)
    return np.fft.irfft(np.fft.rfft(a) * h, n)


def trim(a, floor_db=-48.0, pad=0.06):
    env = np.sqrt(np.convolve(a * a, np.ones(441) / 441, "same"))
    thr = np.abs(a).max() * 10 ** (floor_db / 20)
    idx = np.where(env > thr)[0]
    if idx.size == 0:
        return a
    s = max(0, idx[0] - int(pad * SR))
    e = min(len(a), idx[-1] + int(pad * 2 * SR))
    a = a[s:e].copy()
    fi, fo = min(int(0.005 * SR), len(a) // 4), min(int(0.08 * SR), len(a) // 4)
    a[:fi] *= np.linspace(0, 1, fi)
    a[-fo:] *= np.linspace(1, 0, fo)
    return a


def make_loop(a):
    x = int(LOOP_XFADE * SR)
    if len(a) < 3 * x:
        return a
    head, body, tail = a[:x], a[x:-x], a[-x:]
    t = np.linspace(0, np.pi / 2, x)
    # equal-power crossfade of the tail into the head; the result starts where the old
    # body started and ends with the blended seam, so playback wraps continuously
    seam = tail * np.cos(t) + head * np.sin(t)
    return np.concatenate([body, seam])


def write_ogg(a, path):
    pcm = (np.clip(a, -1, 1) * 32767).astype(np.int16).tobytes()
    subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "6", path], input=pcm, check=True)


def main(raw):
    groups = {}
    for f in sorted(os.listdir(raw)):
        if not f.endswith(".mp3") or "__t" not in f:
            continue
        name, k = f[:-4].rsplit("__t", 1)
        groups.setdefault(name, []).append((int(k), os.path.join(raw, f)))
    written = 0
    for name, takes in sorted(groups.items()):
        keep = TAKES.get(name)
        takes = sorted(takes, key=lambda t: keep.index(t[0]) if keep and t[0] in keep else t[0])
        if keep:
            takes = [t for t in takes if t[0] in keep]
        for old in os.listdir(OUT):
            if old.startswith("template_%s_" % name) and old[len("template_%s_" % name):].split(".")[0].isdigit():
                os.remove(os.path.join(OUT, old))
        for i, (_, path) in enumerate(takes, 1):
            a = decode(path)
            a -= a.mean()
            if name in HIGHPASS:
                a = highpass(a, HIGHPASS[name])
            a = make_loop(a) if name in LOOPS else trim(a)
            a *= 10 ** (-1 / 20) / max(np.abs(a).max(), 1e-6)
            dst = os.path.join(OUT, "template_%s_%d.ogg" % (name, i))
            write_ogg(a, dst)
            written += 1
            print("%-44s %5.2f s" % (dst, len(a) / SR))
    print(written, "files")


if __name__ == "__main__":
    main(sys.argv[1])
