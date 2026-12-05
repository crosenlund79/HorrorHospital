"""Cuts the ElevenLabs takes for Operation 001 into dry mono one-shots and a drip loop.

Usage: python3 tools/process_mannequin_audio.py <dir with the generated mp3 takes>
Writes assets/audio/template_mannequin_{step,creak,friction,settle}_<n>.ogg and
template_drip.ogg (mono, 44.1 kHz, peak -1 dBFS, short fades). Cut points were chosen from
an energy analysis of each take (separated events with silence between them).
"""
import os
import subprocess
import sys

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")

# name -> list of (take, start s, end s)
CUTS = {
    "mannequin_step": [("m_steps_tile", 0.11, 0.55), ("m_steps_tile", 1.68, 2.15), ("m_steps_tile", 2.52, 3.0),
                       ("m_steps_tile", 4.17, 4.62), ("m_steps_tile", 5.74, 6.2), ("m_steps_tile", 6.58, 7.1)],
    "mannequin_creak": [("m_creak_a", 0.0, 0.62), ("m_creak_a", 4.83, 5.85), ("m_creak_a", 7.03, 7.85),
                        ("m_creak_b", 0.25, 1.05), ("m_creak_b", 3.23, 4.25), ("m_neck", 2.54, 3.6)],
    "mannequin_settle": [("m_settle", 0.55, 1.25), ("m_settle", 1.64, 2.35), ("m_settle", 3.96, 4.6)],
}
FRICTION_TAKE = "m_friction"
FRICTION_COUNT = 4


def load(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).copy()


def fade(x, fin=0.004, fout=0.12):
    n_in = min(len(x), int(fin * SR))
    n_out = min(len(x), int(fout * SR))
    x[:n_in] *= np.linspace(0.0, 1.0, n_in)
    x[len(x) - n_out:] *= np.linspace(1.0, 0.0, n_out) ** 2
    return x


def write(name, x, peak_db=-1.0):
    x = x - np.mean(x)
    x = x / (np.max(np.abs(x)) + 1e-9) * 10 ** (peak_db / 20.0)
    path = os.path.join(OUT, "template_%s.ogg" % name)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "6", path], input=x.astype(np.float32).tobytes(), check=True)
    print("wrote", path, "%.2f s" % (len(x) / SR))


def envelope(x, hop=441):
    return np.sqrt(np.convolve(x ** 2, np.ones(hop) / hop, "same"))[::hop]


def friction_cuts(x):
    """Four ~0.9 s scrapes around the loudest, well separated moments of the take."""
    env = envelope(x)
    order = np.argsort(env)[::-1]
    picks = []
    for i in order:
        t = i / 100.0
        if 0.45 < t < len(x) / SR - 0.6 and all(abs(t - p) > 1.3 for p in picks):
            picks.append(t)
        if len(picks) == FRICTION_COUNT:
            break
    return [(t - 0.4, t + 0.5) for t in sorted(picks)]


def main():
    src = sys.argv[1]
    takes = {}

    def take(n):
        if n not in takes:
            takes[n] = load(os.path.join(src, n + ".mp3"))
        return takes[n]

    for name, cuts in CUTS.items():
        for k, (t, a, b) in enumerate(cuts, 1):
            x = take(t)[int(a * SR):int(b * SR)].copy()
            write("%s_%d" % (name, k), fade(x))
    fx = take(FRICTION_TAKE)
    for k, (a, b) in enumerate(friction_cuts(fx), 1):
        x = fx[int(a * SR):int(b * SR)].copy()
        write("mannequin_friction_%d" % k, fade(x, 0.08, 0.25))
    # drip loop: the take starts and ends between drips; short fades make the seam silent
    d = take("drip")[: int(13.95 * SR)].copy()
    write("drip", fade(d, 0.01, 0.05), peak_db=-3.0)


if __name__ == "__main__":
    main()
