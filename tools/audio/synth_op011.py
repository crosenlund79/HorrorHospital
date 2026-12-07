#!/usr/bin/env python3
"""Operation 011: procedural stand-ins for sounds ElevenLabs could not produce
(the connected API key reached its own credit quota). Writes mono 48 kHz OGG files
named template_<name>_<k>.ogg into assets/audio (the documented fallback tier; files
in custom/audio/ still override them).

  python3 tools/audio/synth_op011.py [out_dir]

Knocks are modal syntheses of a knuckle on a heavy wooden door (with a faint rattle of
the chain on Claire's side); the rolling loops are periodic (they loop seamlessly);
the pickups are short handling sounds."""
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np

SR = 48000
RNG = np.random.default_rng(1103)


def t_axis(seconds):
	return np.arange(int(SR * seconds)) / SR


def modal(seconds, modes, excite):
	"""Sum of decaying sinusoids [(freq, decay_s, gain)], each convolved with the excitation."""
	t = t_axis(seconds)
	out = np.zeros_like(t)
	for f, d, g in modes:
		ph = RNG.uniform(0, np.pi * 2)
		out += g * np.sin(2 * np.pi * f * t + ph) * np.exp(-t / d)
	return np.convolve(out, excite)[: len(t)]


def lowpass(x, cutoff):
	a = np.exp(-2 * np.pi * cutoff / SR)
	y = np.zeros_like(x)
	acc = 0.0
	for i, v in enumerate(x):
		acc = (1 - a) * v + a * acc
		y[i] = acc
	return y


def highpass(x, cutoff):
	return x - lowpass(x, cutoff)


def bandpass(x, lo, hi):
	return lowpass(highpass(x, lo), hi)


def knock(heavy=False, chain=False):
	"""One knuckle knock on a solid wooden door."""
	n_ex = int(SR * (0.004 if heavy else 0.0025))
	ex = RNG.normal(0, 1, n_ex) * np.hanning(n_ex)
	base = RNG.uniform(0.92, 1.08) * (0.82 if heavy else 1.0)
	modes = [
		(96 * base, 0.075, 1.0), (151 * base, 0.06, 0.8), (227 * base, 0.045, 0.7),
		(318 * base, 0.035, 0.5), (472 * base, 0.025, 0.35), (690 * base, 0.016, 0.22),
		(1040 * base, 0.009, 0.12), (1730 * base, 0.005, 0.06),
	]
	x = modal(0.6, modes, ex)
	click = np.zeros(int(SR * 0.6))
	c = RNG.normal(0, 1, int(SR * 0.0015)) * np.hanning(int(SR * 0.0015))
	click[: len(c)] = highpass(c, 2500) * (0.25 if heavy else 0.4)
	x = x / (np.max(np.abs(x)) + 1e-9) + click
	if heavy:
		x = lowpass(x, 1800) * 1.3
	if chain:
		t = t_axis(0.6)
		ring = np.zeros_like(t)
		start = int(SR * RNG.uniform(0.012, 0.025))
		for f in (2130, 3390, 5180, 6870):
			tt = t[: len(t) - start]
			ring[start:] += np.sin(2 * np.pi * f * RNG.uniform(0.97, 1.03) * tt) * np.exp(-tt / RNG.uniform(0.04, 0.09))
		x += ring * 0.035
	# a short room tail
	tail = RNG.normal(0, 1, int(SR * 0.25)) * np.exp(-t_axis(0.25) / 0.06)
	x = np.convolve(x, np.concatenate([[1.0], np.zeros(80), lowpass(tail, 2500) * 0.04]))[: len(x)]
	return x


def periodic_noise(seconds, lo, hi):
	n = int(SR * seconds)
	spec = np.fft.rfft(RNG.normal(0, 1, n))
	f = np.fft.rfftfreq(n, 1 / SR)
	spec[(f < lo) | (f > hi)] = 0
	return np.fft.irfft(spec, n)


def roll_loop(seconds, rev_hz, body_lo, body_hi, ring, tick_gain, grit):
	"""A seamless rolling loop: band noise modulated at the revolution rate, grit
	clicks, and (for glass) a faint ring the clicks excite; [tick_gain] adds one
	click per revolution (a pen's clip)."""
	n = int(SR * seconds)
	t = np.arange(n) / SR
	rev = round(rev_hz * seconds) / seconds   # whole revolutions per loop
	body = periodic_noise(seconds, body_lo, body_hi)
	body /= np.max(np.abs(body)) + 1e-9
	body *= 0.55 + 0.45 * (0.5 + 0.5 * np.sin(2 * np.pi * rev * t)) ** 2
	ex = np.zeros(n)
	for _ in range(int(grit * seconds)):
		i = RNG.integers(0, n)
		ex[i] += RNG.uniform(0.2, 1.0) * RNG.choice([-1, 1])
	if tick_gain > 0:
		for k in range(int(rev * seconds)):
			i = int((k / rev + RNG.uniform(-0.002, 0.002)) * SR) % n
			ex[i] += tick_gain * RNG.choice([-1, 1])
	# circular convolution keeps the loop seamless
	kern = np.zeros(n)
	klen = int(SR * 0.12)
	tt = np.arange(klen) / SR
	k = np.exp(-tt / 0.0015) * RNG.normal(0, 1, klen) * 0.5
	for f, d, g in ring:
		k += g * np.sin(2 * np.pi * f * tt) * np.exp(-tt / d)
	kern[:klen] = k
	clicks = np.real(np.fft.ifft(np.fft.fft(ex) * np.fft.fft(kern)))
	clicks /= np.max(np.abs(clicks)) + 1e-9
	return body * 0.6 + clicks * 0.55


def rattle(seconds, shakes):
	"""Tablets in a small bottle: clusters of tiny impacts inside a hollow resonance."""
	n = int(SR * seconds)
	ex = np.zeros(n)
	for s in shakes:
		for _ in range(RNG.integers(14, 26)):
			i = int((s + abs(RNG.normal(0, 0.035))) * SR)
			if i < n:
				ex[i] += RNG.uniform(0.3, 1.0) * RNG.choice([-1, 1])
	klen = int(SR * 0.05)
	tt = np.arange(klen) / SR
	k = sum(g * np.sin(2 * np.pi * f * RNG.uniform(0.95, 1.05) * tt) * np.exp(-tt / d)
			for f, d, g in [(2900, 0.006, 1.0), (4300, 0.004, 0.7), (6100, 0.003, 0.5), (1450, 0.01, 0.4)])
	x = np.convolve(ex, k)[:n]
	# the bottle lifted off the surface: a soft low thump first
	thump = modal(0.15, [(180, 0.02, 1.0), (420, 0.01, 0.5)], np.hanning(96))
	x[: len(thump)] += thump / (np.max(np.abs(thump)) + 1e-9) * 0.25
	return x


def paper(seconds):
	n = int(SR * seconds)
	noise = highpass(RNG.normal(0, 1, n), 900)
	env = np.zeros(n)
	pos = 0
	while pos < n:
		ln = int(SR * RNG.uniform(0.01, 0.06))
		amp = RNG.uniform(0.1, 1.0) ** 2
		seg = np.hanning(ln * 2)[:ln] if RNG.random() < 0.5 else np.ones(ln)
		env[pos: pos + ln] += amp * seg[: max(0, min(ln, n - pos))]
		pos += ln + int(SR * RNG.uniform(0.0, 0.03))
	fade = np.minimum(1, np.minimum(np.arange(n) / (SR * 0.05), (n - np.arange(n)) / (SR * 0.2)))
	crackle = np.zeros(n)
	for _ in range(int(seconds * 40)):
		i = RNG.integers(0, n)
		crackle[i] = RNG.uniform(-1, 1)
	crackle = highpass(crackle, 3000)
	return (noise * env * 0.5 + crackle * 0.6) * fade


def write(out_dir, name, x, peak=0.7):
	x = x / (np.max(np.abs(x)) + 1e-9) * peak
	fade = int(SR * 0.004)
	if not name.startswith("template_tmp_roll"):
		x[-fade:] *= np.linspace(1, 0, fade)
	pcm = (np.clip(x, -1, 1) * 32767).astype(np.int16)
	with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
		path = tmp.name
	with wave.open(path, "wb") as w:
		w.setnchannels(1)
		w.setsampwidth(2)
		w.setframerate(SR)
		w.writeframes(pcm.tobytes())
	dst = os.path.join(out_dir, name + ".ogg")
	subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-c:a", "libvorbis", "-q:a", "6", dst], check=True)
	os.unlink(path)
	print("wrote", dst)


def main():
	out = sys.argv[1] if len(sys.argv) > 1 else "assets/audio"
	for k in range(1, 6):
		write(out, f"template_lr_knock_claire_{k}", knock(chain=True), 0.75)
	for k in range(1, 5):
		write(out, f"template_lr_knock_inside_{k}", knock(heavy=True), 0.75)
	write(out, "template_tmp_roll_glass_1",
		roll_loop(6.0, 9.5, 150, 1800, [(2810, 0.05, 0.25), (4170, 0.035, 0.18), (6330, 0.02, 0.1)], 0.0, 70), 0.5)
	write(out, "template_tmp_roll_pen_1",
		roll_loop(5.0, 29.0, 600, 4500, [(3900, 0.008, 0.15)], 0.55, 50), 0.45)
	for k, shakes in enumerate([[0.05, 0.32], [0.04, 0.27, 0.52], [0.06]], 1):
		write(out, f"template_tmp_pickup_pills_{k}", rattle(1.0, shakes), 0.6)
	for k in range(1, 4):
		write(out, f"template_tmp_pickup_paper_{k}", paper(RNG.uniform(0.7, 1.0)), 0.55)


if __name__ == "__main__":
	main()
