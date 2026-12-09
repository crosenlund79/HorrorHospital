#!/usr/bin/env python3
"""R001 - The Foundation: procedural stand-ins for the Hall of Memories' new sounds
(the connected ElevenLabs API key is at its own credit quota). Writes mono 48 kHz OGG
files named template_<name>_<k>.ogg into assets/audio (the documented fallback tier;
files in custom/audio/ still override them). Other new names fall back to existing
sounds through AudioDirector.ALIASES.

  python3 tools/audio/synth_r001.py [out_dir]

mem_portal_hum: a soft, slowly beating chord of detuned sines over breathy band-limited
noise (loops seamlessly: whole periods only); mem_chime: a few inharmonic glassy partials;
mem_lock_click: a short two-part metallic latch click; mem_whoosh: a swelling filtered
noise breath."""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from synth_op011 import SR, RNG, t_axis, lowpass, highpass, bandpass, write  # noqa: E402


def portal_hum():
	secs = 8.0
	t = t_axis(secs)
	x = np.zeros_like(t)
	# frequencies chosen as whole cycles over 8 s so the loop is seamless
	for f, g in ((110.0, 0.5), (110.25, 0.45), (164.875, 0.3), (220.5, 0.22), (329.75, 0.12), (440.125, 0.07)):
		x += g * np.sin(2 * np.pi * f * t)
	trem = 0.75 + 0.25 * np.sin(2 * np.pi * 0.25 * t)
	noise = bandpass(RNG.normal(0, 1, len(t)), 900, 3200)
	# make the noise loop: crossfade its tail into its head
	n = int(SR * 1.0)
	fade = np.linspace(0, 1, n)
	noise[:n] = noise[:n] * fade + noise[-n:] * (1 - fade)
	noise = noise[: len(t)]
	air = noise * (0.06 + 0.04 * np.sin(2 * np.pi * 0.125 * t) ** 2)
	return (x * trem * 0.5 + air)


def chime(seed):
	t = t_axis(2.2)
	base = 880.0 * (1.0 + 0.06 * seed)
	x = np.zeros_like(t)
	for ratio, d, g in ((1.0, 1.2, 1.0), (2.76, 0.7, 0.5), (5.4, 0.35, 0.3), (8.93, 0.2, 0.15)):
		x += g * np.sin(2 * np.pi * base * ratio * t + RNG.uniform(0, 6)) * np.exp(-t / d)
	att = np.minimum(t / 0.004, 1.0)
	return x * att


def lock_click():
	t = t_axis(0.35)
	x = np.zeros_like(t)
	for start, gain in ((0.0, 1.0), (0.055, 0.6)):
		s = int(SR * start)
		n = len(t) - s
		tt = t[:n]
		burst = RNG.normal(0, 1, n) * np.exp(-tt / 0.004)
		ring = sum(np.sin(2 * np.pi * f * tt) * np.exp(-tt / d) for f, d in ((2400, 0.02), (3900, 0.012), (1350, 0.03)))
		x[s:] += gain * (highpass(burst, 1500) * 0.6 + ring * 0.25)
	return x


def whoosh():
	t = t_axis(1.8)
	env = np.sin(np.pi * np.clip(t / 1.8, 0, 1)) ** 2
	n = RNG.normal(0, 1, len(t))
	lo = lowpass(n, 500) * 2.0
	hi = bandpass(n, 600, 2400) * 0.5
	return (lo + hi) * env


def main():
	out = sys.argv[1] if len(sys.argv) > 1 else "assets/audio"
	write(out, "template_mem_portal_hum_1", portal_hum(), 0.5)
	write(out, "template_mem_chime_1", chime(0), 0.6)
	write(out, "template_mem_chime_2", chime(1), 0.6)
	write(out, "template_mem_lock_click_1", lock_click(), 0.7)
	write(out, "template_mem_whoosh_1", whoosh(), 0.5)


if __name__ == "__main__":
	main()
