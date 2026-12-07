#!/usr/bin/env python3
"""Operation 012: procedural stand-ins for the children's ward's sounds (the connected
ElevenLabs API key is still at its own credit quota). Writes mono 48 kHz OGG files named
template_<name>_<k>.ogg into assets/audio (files in custom/audio/ override them).

  python3 tools/audio/synth_op012.py [out_dir]

A rubber ball rolling on linoleum (a seamless loop), dropping and bouncing, tapping a
wall; a worn music box playing a few slow notes of an unremarkable little tune and running
down; the rocking horse's dry creak; a small wooden toy scraped over the floor."""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from synth_op011 import SR, RNG, t_axis, modal, lowpass, highpass, bandpass, roll_loop, write  # noqa: E402


def rubber_hit(strength=1.0, seconds=0.25):
	n_ex = int(SR * 0.006)
	ex = RNG.normal(0, 1, n_ex) * np.hanning(n_ex)
	x = modal(seconds, [(150 * RNG.uniform(0.95, 1.05), 0.035, 1.0), (430, 0.018, 0.45), (980, 0.008, 0.25),
			(2300, 0.003, 0.12)], ex)
	return lowpass(x, 2500) * strength


def bounce():
	seconds = 1.6
	out = np.zeros(int(SR * seconds))
	t, gap, s = 0.02, 0.36, 1.0
	while t < seconds - 0.3 and s > 0.08:
		h = rubber_hit(s)
		i = int(t * SR)
		out[i:i + len(h)] += h[: len(out) - i]
		t += gap
		gap *= 0.62
		s *= 0.6
	# the ball settles and rolls a little
	r = roll_loop(0.5, 1.5, 90, 600, [], 0, 40)
	i = int(min(t, seconds - 0.55) * SR)
	r = r * np.linspace(0.25, 0, len(r))
	out[i:i + len(r)] += r[: len(out) - i]
	return out


def tap():
	out = np.zeros(int(SR * 0.6))
	h = rubber_hit(1.0, 0.3)
	out[200:200 + len(h)] += h
	h2 = rubber_hit(0.18, 0.2)
	j = int(SR * 0.21)
	out[j:j + len(h2)] += h2
	return out


def music_box(notes, tempo_end=1.9):
	"""Steel tines plucked by a slowing cylinder; the last note hesitates."""
	total = 0.0
	ons = []
	gap = 0.55
	for k, (f, g) in enumerate(notes):
		ons.append((total, f, g))
		gap *= 1.0 + (tempo_end - 1.0) / len(notes) * (1.0 + k / len(notes))
		total += gap
	seconds = total + 3.0
	out = np.zeros(int(SR * seconds))
	for (on, f, g) in ons:
		f *= RNG.uniform(0.996, 1.004)              # worn, a little out of tune
		tt = t_axis(2.6)
		tine = (np.sin(2 * np.pi * f * tt) * np.exp(-tt / 1.1) + 0.32 * np.sin(2 * np.pi * f * 2.0 * tt) * np.exp(-tt / 0.5)
				+ 0.18 * np.sin(2 * np.pi * f * 5.4 * tt) * np.exp(-tt / 0.06))
		tine *= np.minimum(1.0, tt / 0.002)
		i = int(on * SR)
		out[i:i + len(tine)] += g * tine[: len(out) - i]
		# the pin's tiny click and the mechanism
		c = RNG.normal(0, 1, 60) * np.hanning(60) * 0.08
		out[i:i + 60] += c
	mech = bandpass(RNG.normal(0, 1, len(out)), 1800, 5000) * 0.012
	mech *= np.linspace(1.0, 0.2, len(out))
	return lowpass(out + mech, 7000)


def creak(seconds=0.55):
	"""Stick-slip friction pulses through a dry wooden body."""
	n = int(SR * seconds)
	ex = np.zeros(n)
	t = 0.0
	rate0, rate1 = RNG.uniform(70, 110), RNG.uniform(140, 220)
	while t < seconds:
		k = t / seconds
		rate = rate0 + (rate1 - rate0) * np.sin(np.pi * k) + RNG.normal(0, 6)
		i = int(t * SR)
		ex[i] += np.sin(np.pi * k) ** 0.6 * RNG.uniform(0.6, 1.0)
		t += 1.0 / max(rate, 30.0)
	klen = int(SR * 0.03)
	tt = np.arange(klen) / SR
	kern = sum(g * np.sin(2 * np.pi * f * tt) * np.exp(-tt / d)
			for f, d, g in [(620, 0.012, 1.0), (1150, 0.008, 0.7), (1900, 0.005, 0.5), (310, 0.02, 0.4)])
	return bandpass(np.convolve(ex, kern)[:n], 200, 4000)


def scrape(seconds=0.45):
	n = int(SR * seconds)
	t = np.arange(n) / SR
	body = bandpass(RNG.normal(0, 1, n), 250, 2600)
	chatter = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * RNG.uniform(28, 45) * t + RNG.normal(0, 0.4, n).cumsum() * 0.01))
	env = np.sin(np.pi * np.clip(t / seconds, 0, 1)) ** 0.7
	return body * (0.55 + 0.45 * chatter) * env


def main():
	out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio")
	write(out, "template_cw_ball_roll_1", roll_loop(4.0, 0.95, 70, 650, [], 0, 55), 0.6)
	for k in range(1, 3):
		write(out, f"template_cw_ball_bounce_{k}", bounce(), 0.75)
		write(out, f"template_cw_ball_tap_{k}", tap(), 0.7)
	A, B, C, D, E, F, G = 880.0, 987.8, 1046.5, 1174.7, 1318.5, 1396.9, 1568.0
	write(out, "template_cw_music_box_1", music_box([(E, 1), (C, .8), (A, .9), (B, .7), (C, .85), (E, .8), (D, .75),
			(B, .7), (A, .9), (A * 0.75, .6)]), 0.6)
	write(out, "template_cw_music_box_2", music_box([(A, .9), (C, .8), (E, 1), (F, .8), (E, .75), (D, .7), (C, .8),
			(B, .6), (C, .55)], 2.3), 0.6)
	for k in range(1, 4):
		write(out, f"template_cw_rock_creak_{k}", creak(RNG.uniform(0.4, 0.7)), 0.6)
	for k in range(1, 3):
		write(out, f"template_cw_toy_scrape_{k}", scrape(RNG.uniform(0.35, 0.6)), 0.55)


if __name__ == "__main__":
	main()
