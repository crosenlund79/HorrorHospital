#!/usr/bin/env python3
"""R002 - The First Memories: procedural stand-ins for the six memories' missing sounds
(the connected ElevenLabs API key is still at its own credit quota). Writes mono 48 kHz OGG
files named template_<name>_<k>.ogg into assets/audio (the documented fallback tier; files
in custom/audio/ override them). Loops are cross-faded into their own start so they repeat
without a seam. Afterwards: godot --import, tools/audio/configure_imports.py, --import.

  python3 tools/audio/synth_r002.py [out_dir]
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from synth_op011 import SR, RNG, t_axis, lowpass, highpass, bandpass, write  # noqa: E402


def seamless(x, xf=1.0):
	"""Cross-fades the tail into the head so the sound loops (length shrinks by xf s)."""
	n = int(SR * xf)
	fade = np.linspace(0.0, 1.0, n)
	y = x[:-n].copy()
	y[:n] = x[:n] * fade + x[-n:] * (1.0 - fade)
	return y


def smooth_noise(seconds, rate):
	"""Slow random control signal in 0..1 (rate: changes per second)."""
	k = max(2, int(seconds * rate) + 2)
	pts = RNG.uniform(0, 1, k)
	xs = np.linspace(0, seconds, k)
	t = t_axis(seconds)
	return np.interp(t, xs, pts)


# ---------------------------------------------------------------- M001: heights

def wind_open(seconds=14.0):
	t = t_axis(seconds)
	n = RNG.normal(0, 1, len(t))
	low = lowpass(n, 380)
	mid = bandpass(RNG.normal(0, 1, len(t)), 500, 1800)
	gust = 0.35 + 0.65 * smooth_noise(seconds, 0.45) ** 1.6
	whistle = np.sin(2 * np.pi * (620 + 140 * smooth_noise(seconds, 0.3)) * t) * 0.02 * gust
	return seamless(low * (0.6 + 0.5 * gust) + mid * 0.25 * gust ** 2 + whistle, 1.5)


def gust(seed):
	secs = 3.2 + seed * 0.4
	t = t_axis(secs)
	env = np.sin(np.pi * np.clip(t / secs, 0, 1)) ** 1.5
	n = bandpass(RNG.normal(0, 1, len(t)), 200, 2400)
	return n * env


def fall_rush(seconds=6.0):
	t = t_axis(seconds)
	n = RNG.normal(0, 1, len(t))
	roar = lowpass(n, 900) + bandpass(RNG.normal(0, 1, len(t)), 900, 4000) * 0.5
	flutter = 0.8 + 0.2 * np.sin(2 * np.pi * 7.0 * t + 3 * smooth_noise(seconds, 2))
	return seamless(roar * flutter, 1.0)


def rope_strain(seed):
	secs = 1.1
	t = t_axis(secs)
	f0 = 90 + seed * 14
	stick = (RNG.uniform(0, 1, len(t)) < 0.012 + 0.01 * np.sin(np.pi * t / secs)).astype(float)
	stick = lowpass(stick, 1800)
	tone = np.sin(2 * np.pi * (f0 + 25 * t) * t) * 0.15
	env = np.sin(np.pi * t / secs) ** 0.7
	return (stick * 2.0 + tone) * env


# ---------------------------------------------------------------- M002: spiders

def skitter_mass(seconds=8.0):
	t = t_axis(seconds)
	clicks = (RNG.uniform(0, 1, len(t)) < 0.02).astype(float) * RNG.uniform(0.2, 1.0, len(t))
	clicks = highpass(clicks, 2500)
	dens = 0.4 + 0.6 * smooth_noise(seconds, 1.5)
	return seamless(clicks * dens, 0.8)


# ---------------------------------------------------------------- M005: water

def water_pour(seconds=10.0):
	t = t_axis(seconds)
	n = RNG.normal(0, 1, len(t))
	body = bandpass(n, 150, 2200)
	splash = highpass(RNG.normal(0, 1, len(t)), 2500) * (0.3 + 0.7 * smooth_noise(seconds, 6))
	return seamless(body * (0.8 + 0.2 * smooth_noise(seconds, 3)) + splash * 0.35, 1.0)


def water_lap(seconds=9.0):
	t = t_axis(seconds)
	x = np.zeros_like(t)
	for start in np.sort(RNG.uniform(0, seconds - 0.6, 14)):
		s = int(start * SR)
		n = int(SR * RNG.uniform(0.25, 0.5))
		e = min(len(t), s + n)
		tt = np.arange(e - s) / SR
		burst = bandpass(RNG.normal(0, 1, e - s), 250, 1400) * np.sin(np.pi * tt / (n / SR)) ** 2
		x[s:e] += burst * RNG.uniform(0.3, 1.0)
	return seamless(x, 0.6)


def underwater(seconds=10.0):
	t = t_axis(seconds)
	n = lowpass(RNG.normal(0, 1, len(t)), 220)
	hum = np.sin(2 * np.pi * 55 * t) * 0.12 + np.sin(2 * np.pi * 82.5 * t) * 0.05
	return seamless(n * (0.7 + 0.3 * smooth_noise(seconds, 0.6)) + hum, 1.2)


def bubbles(seed):
	secs = 1.6
	t = t_axis(secs)
	x = np.zeros_like(t)
	for _ in range(6 + seed * 3):
		s = int(RNG.uniform(0, secs - 0.15) * SR)
		n = int(SR * 0.08)
		tt = np.arange(n) / SR
		f = RNG.uniform(500, 1400) * (1 + tt * 6)
		x[s:s + n] += np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt / 0.02)
	return lowpass(x, 3000)


def heartbeat(seconds=6.0):
	t = t_axis(seconds)
	x = np.zeros_like(t)
	period = 60.0 / 92.0
	beat = 0.0
	while beat < seconds - 0.4:
		for off, g in ((0.0, 1.0), (0.17, 0.6)):
			s = int((beat + off) * SR)
			n = int(SR * 0.18)
			tt = np.arange(n) / SR
			x[s:s + n] += g * np.sin(2 * np.pi * (52 - 60 * tt) * tt) * np.exp(-tt / 0.05)
		beat += period
	return lowpass(x, 180)


def valve(seed):
	secs = 1.4
	t = t_axis(secs)
	f = 380 + seed * 60 + 140 * np.sin(np.pi * t / secs)
	squeal = np.sin(2 * np.pi * np.cumsum(f) / SR) * (0.5 + 0.5 * (RNG.uniform(0, 1, len(t)) < 0.3))
	grind = bandpass(RNG.normal(0, 1, len(t)), 200, 900)
	env = np.sin(np.pi * t / secs) ** 0.5
	return (lowpass(squeal, 2500) * 0.4 + grind * 0.6) * env


# ---------------------------------------------------------------- M006: signals and steps

def bell_high(seed):
	t = t_axis(2.6)
	base = 1320.0
	x = np.zeros_like(t)
	for ratio, d, g in ((1.0, 1.4, 1.0), (2.0, 0.9, 0.35), (2.9, 0.6, 0.3), (4.2, 0.35, 0.18)):
		x += g * np.sin(2 * np.pi * base * ratio * t) * np.exp(-t / d)
	# a hand bell: two quick strokes
	y = x.copy()
	s = int(SR * 0.32)
	y[s:] += x[:-s] * 0.8
	return y * np.minimum(t / 0.002, 1.0)


def chime_low(seed):
	t = t_axis(4.5)
	base = 196.0
	x = np.zeros_like(t)
	for ratio, d, g in ((1.0, 3.0, 1.0), (2.76, 1.6, 0.4), (5.4, 0.8, 0.2), (1.5, 2.0, 0.25)):
		x += g * np.sin(2 * np.pi * base * ratio * t + seed) * np.exp(-t / d)
	beat = 1.0 + 0.15 * np.sin(2 * np.pi * 1.3 * t)
	return x * beat * np.minimum(t / 0.004, 1.0)


def bare_step(seed):
	t = t_axis(0.35)
	thud = np.sin(2 * np.pi * (70 + seed * 6) * t) * np.exp(-t / 0.03)
	slap = highpass(RNG.normal(0, 1, len(t)), 900) * np.exp(-t / 0.008) * 0.35
	scuff = bandpass(RNG.normal(0, 1, len(t)), 800, 3000) * np.exp(-((t - 0.06) / 0.04) ** 2) * 0.12
	return thud + slap + scuff


# ---------------------------------------------------------------- the reveal

def tape_hiss(seconds=6.0):
	t = t_axis(seconds)
	hiss = highpass(RNG.normal(0, 1, len(t)), 3000) * 0.3
	wow = np.sin(2 * np.pi * 50 * t) * 0.03
	return hiss + wow


def origin_tone(personal):
	t = t_axis(4.0)
	freqs = (261.6, 329.6, 392.0) if personal else (233.1, 277.2, 349.2)
	x = sum(np.sin(2 * np.pi * f * t + i) * (0.5 / (i + 1)) for i, f in enumerate(freqs))
	env = np.minimum(t / 0.8, 1.0) * np.exp(-t / 1.6)
	return lowpass(x * env, 1800)


def main():
	out = sys.argv[1] if len(sys.argv) > 1 else "assets/audio"
	write(out, "template_m1_wind_open_1", wind_open(), 0.6)
	for k in range(3):
		write(out, f"template_m1_gust_{k + 1}", gust(k), 0.7)
	write(out, "template_m1_fall_rush_1", fall_rush(), 0.7)
	for k in range(4):
		write(out, f"template_m1_rope_strain_{k + 1}", rope_strain(k), 0.6)
	write(out, "template_m2_skitter_mass_1", skitter_mass(), 0.6)
	write(out, "template_m5_water_pour_1", water_pour(), 0.6)
	write(out, "template_m5_water_lap_1", water_lap(), 0.6)
	write(out, "template_m5_underwater_1", underwater(), 0.6)
	for k in range(3):
		write(out, f"template_m5_bubbles_{k + 1}", bubbles(k), 0.6)
	write(out, "template_m5_heartbeat_1", heartbeat(), 0.8)
	for k in range(2):
		write(out, f"template_m5_valve_{k + 1}", valve(k), 0.6)
	write(out, "template_m6_bell_high_1", bell_high(0), 0.6)
	write(out, "template_m6_chime_low_1", chime_low(0), 0.6)
	for k in range(4):
		write(out, f"template_m6_bare_step_{k + 1}", bare_step(k), 0.6)
	write(out, "template_mem_tape_hiss_1", tape_hiss(), 0.4)
	write(out, "template_mem_origin_personal_1", origin_tone(True), 0.5)
	write(out, "template_mem_origin_fictional_1", origin_tone(False), 0.5)


if __name__ == "__main__":
	main()
