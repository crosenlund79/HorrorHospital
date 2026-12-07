class_name PresenceVoiceFX
extends RefCounted
## Operation 008: the Other Presence's voice as a failing analogue signal (there is no
## radio: the voice itself sounds like this). Each spoken line is rendered once, off the
## main thread, from the recording into a new mono stream that a [SpatialEmitter] then
## places in the room (so Steam Audio's distance, occlusion and reverb act on the processed
## voice, as they would on any real sound).
##
## Chain, per sample: band-limiting (two high-pass and two low-pass stages, the low-pass
## corner drifting) with a soft resonance like a small tired speaker; asymmetric soft
## saturation (adjustable distortion, band-limited again after it); signal instability (slow level drift, a little wow,
## short fades where the signal sags); faint irregular static (band-limited hiss in uneven
## gusts and sparse soft crackle, rising as the signal weakens) that starts shortly before
## the speech and lingers after it. No clicks, squelch or bit reduction.
##
## Parameters are a Dictionary with the keys of [constant PROFILES]' entries.

enum Profile { HUMAN, UNSETTLING, CORRUPTED }

const PROFILE_NAMES := ["Human", "Unsettling", "Corrupted"]
## Progressively stronger processing. low_cut/high_cut in Hz, resonance in dB, the rest 0..1
## (lead_in/tail in seconds).
const PROFILES := [
	{"low_cut": 170.0, "high_cut": 6800.0, "resonance": 1.5, "distortion": 0.06, "static": 0.05,
		"instability": 0.10, "lead_in": 0.35, "tail": 0.55},
	{"low_cut": 300.0, "high_cut": 3900.0, "resonance": 4.0, "distortion": 0.26, "static": 0.40,
		"instability": 0.38, "lead_in": 0.55, "tail": 0.85},
	{"low_cut": 460.0, "high_cut": 2700.0, "resonance": 7.0, "distortion": 0.58, "static": 0.62,
		"instability": 0.72, "lead_in": 0.8, "tail": 1.2},
]

## Decoded recordings, by stream (mono samples at [method work_rate]).
static var _decoded: Dictionary = {}


static func profile(p: int) -> Dictionary:
	return (PROFILES[clampi(p, 0, PROFILES.size() - 1)] as Dictionary).duplicate()


## The rate lines are processed and played at: half the mix rate (the voice is band-limited
## far below it, and half the samples keeps the render short).
static func work_rate() -> int:
	return int(AudioServer.get_mix_rate()) / 2


## Mono samples of [param stream] at [method work_rate] (decoded once and cached). Runs on
## the main thread (it uses the stream's playback).
static func decode(stream: AudioStream) -> PackedFloat32Array:
	if _decoded.has(stream):
		return _decoded[stream]
	var out := PackedFloat32Array()
	if stream == null:
		return out
	var pb := stream.instantiate_playback()
	if pb == null:
		return out
	pb.start(0.0)
	var mix := AudioServer.get_mix_rate()
	var total := int(ceil(stream.get_length() * mix)) + 64
	var frames: PackedVector2Array = pb.mix_audio(1.0, total)
	pb.stop()
	# average sample pairs: a crude half-band low-pass, ample for a voice that is then
	# band-limited well below the new Nyquist frequency
	var n := frames.size() / 2
	out.resize(n)
	for i in n:
		var a := frames[2 * i]
		var b := frames[2 * i + 1]
		out[i] = (a.x + a.y + b.x + b.y) * 0.25
	_decoded[stream] = out
	return out


## Renders a line: [param src] (from [method decode]) through the chain with [param params],
## seeded by [param seed_]. Safe on a worker thread (plain data only). Peak about -1 dBFS.
static func render(src: PackedFloat32Array, rate: int, params: Dictionary, seed_: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var sr := float(rate)
	var lo := clampf(float(params.get("low_cut", 300.0)), 40.0, 2000.0)
	var hi := clampf(float(params.get("high_cut", 3900.0)), lo * 1.6, sr * 0.45)
	var res_db := clampf(float(params.get("resonance", 3.0)), 0.0, 15.0)
	var dist := clampf(float(params.get("distortion", 0.25)), 0.0, 1.0)
	var stat := clampf(float(params.get("static", 0.3)), 0.0, 1.0)
	var inst := clampf(float(params.get("instability", 0.35)), 0.0, 1.0)
	var lead := maxf(0.0, float(params.get("lead_in", 0.5))) * rng.randf_range(0.75, 1.3)
	var tail := maxf(0.0, float(params.get("tail", 0.8))) * rng.randf_range(0.8, 1.35)

	# trim digital silence around the recording, so the static leads the first sound
	var first := 0
	var last := src.size() - 1
	while first < last and absf(src[first]) < 0.0008:
		first += 1
	while last > first and absf(src[last]) < 0.0008:
		last -= 1
	var voice_len := maxi(last - first + 1, 1)
	var peak_in := 0.0001
	for i in range(first, last + 1):
		peak_in = maxf(peak_in, absf(src[i]))
	var in_gain := 0.9 / peak_in
	var pre := int(lead * sr)
	var post := int(tail * sr)
	var n := pre + voice_len + post
	var out := PackedFloat32Array()
	out.resize(n)

	# filters (transposed direct form II biquads)
	var hp1 := _biquad_hp(lo, 0.707, sr)
	var hp2 := _biquad_hp(lo * 1.08, 0.6, sr)
	var lp1 := _biquad_lp(hi, 0.707, sr)
	var lp2 := _biquad_lp(hi * 0.92, 0.55, sr)
	var f_res := clampf(sqrt(lo * hi) * 0.85, lo * 1.3, hi * 0.8)
	var pk := _biquad_peak(f_res, 1.1, res_db, sr)
	var sh1 := _biquad_hp(lo * 0.7, 0.707, sr)        # static band
	var sl1 := _biquad_lp(minf(hi * 1.25, sr * 0.45), 0.707, sr)
	var st := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]

	var drive := 1.0 + dist * 13.0
	var bias := dist * 0.18
	var norm_d := 1.0 / tanh(drive)
	var dc_bias := tanh(drive * bias)
	# instability: slow drift, wow, sags; smoothed random walks
	var drift := 0.0
	var drift_t := 0.0
	var wow := 0.0
	var wow_t := 0.0
	var hi_mod := 0.0
	var hi_mod_t := 0.0
	var gust := 0.6
	var gust_t := 0.6
	var sag := 1.0
	var sag_left := 0
	var sag_len := 1
	var sag_depth := 0.0
	var sag_rate := inst * inst * 0.9          # sags a second
	var crackle_rate := 4.0 + stat * 34.0      # crackles a second
	# static level relative to the voice's peak: about -42 dB (barely there) to -12 dB;
	# white noise (rms 0.577) loses the share of the spectrum outside its band
	var s_lo := lo * 0.7
	var s_hi := minf(hi * 1.25, sr * 0.45)
	var bw := clampf((s_hi - s_lo) / (sr * 0.5), 0.05, 1.0)
	# (saturation lifts the voice's average level, so the static follows it up)
	var hiss_level := 0.0 if stat <= 0.0 else pow(10.0, (-42.0 + 30.0 * stat) / 20.0) / (0.577 * sqrt(bw)) * (1.0 + 2.2 * dist)
	var wow_depth := inst * 0.0011 * sr        # samples (up to ~1 ms)
	var coef_every := 64
	var lp_cur := hi
	for i in n:
		# random walks (retargeted irregularly)
		if rng.randf() < 1.6 / sr:
			drift_t = rng.randf()
		if rng.randf() < 2.5 / sr:
			wow_t = rng.randf_range(-1.0, 1.0)
		if rng.randf() < 1.2 / sr:
			hi_mod_t = rng.randf()
		if rng.randf() < 5.0 / sr:
			gust_t = rng.randf_range(0.3, 1.0)
		drift += (drift_t - drift) * (3.0 / sr)
		wow += (wow_t - wow) * (4.0 / sr)
		hi_mod += (hi_mod_t - hi_mod) * (2.0 / sr)
		gust += (gust_t - gust) * (14.0 / sr)
		# sags: the signal fades briefly as if it were losing its carrier
		if sag_left <= 0 and rng.randf() < sag_rate / sr:
			sag_len = int(rng.randf_range(0.03, 0.22) * sr)
			sag_left = sag_len
			sag_depth = rng.randf_range(0.4, 0.95) * inst
		if sag_left > 0:
			var ph := 1.0 - float(sag_left) / float(sag_len)
			sag = 1.0 - sag_depth * sin(PI * ph)
			sag_left -= 1
		else:
			sag = 1.0
		var level := (1.0 - inst * 0.4 * drift) * sag

		# the voice, read with a little wow (fractional delay)
		var v := 0.0
		var k := i - pre
		if k >= -4 and k < voice_len + 4:
			var pos := float(k) - wow_depth * (0.5 + 0.5 * wow)
			var j := int(floor(pos))
			var fr := pos - j
			var a := _at(src, first + j, first, last)
			var b := _at(src, first + j + 1, first, last)
			v = (a + (b - a) * fr) * in_gain
		# the low-pass corner drifts with the instability
		if i % coef_every == 0:
			var target := hi * (1.0 - 0.28 * inst * hi_mod)
			if absf(target - lp_cur) > 4.0:
				lp_cur = target
				lp1 = _biquad_lp(lp_cur, 0.707, sr)
				lp2 = _biquad_lp(lp_cur * 0.92, 0.55, sr)
		var x := v * level
		x = _run(hp1, st, 0, x)
		x = _run(pk, st, 4, x)
		# asymmetric saturation, blended in with the amount; the band-limiting after it
		# removes what it adds outside the band (and the asymmetry's offset)
		var y := (tanh(drive * (x + bias)) - dc_bias) * norm_d
		x = lerpf(x, y, minf(1.0, dist * 1.6))
		x = _run(hp2, st, 2, x)
		x = _run(lp1, st, 6, x)
		x = _run(lp2, st, 8, x)

		# static: envelope over the whole line, rising as the signal sags
		var env := 1.0
		if i < pre:
			var t := float(i) / maxf(1.0, float(pre))
			env = smoothstep(0.0, 1.0, t) * (0.85 + 0.15 * sin(t * 23.0 + drift * 6.0))
		elif k >= voice_len:
			var t2 := float(k - voice_len) / maxf(1.0, float(post))
			env = (1.0 - smoothstep(0.25, 1.0, t2)) * (0.8 + 0.2 * gust)
		env *= (0.55 + 0.45 * gust) * (1.0 + (1.0 - level) * 1.8)
		var hiss := rng.randf_range(-1.0, 1.0)
		if rng.randf() < crackle_rate / sr:
			hiss += rng.randf_range(-1.0, 1.0) * rng.randf_range(2.0, 6.0)
		hiss = _run(sh1, st, 10, hiss)
		hiss = _run(sl1, st, 12, hiss)
		out[i] = x + hiss * hiss_level * env

	# peak -1 dBFS; soft edges (no click at the start or end of the stream)
	var peak := 0.0001
	for i in n:
		peak = maxf(peak, absf(out[i]))
	var g := 0.89 / peak
	var edge := mini(int(0.01 * sr), n / 2)
	for i in n:
		var e := 1.0
		if i < edge:
			e = float(i) / edge
		elif i >= n - edge:
			e = float(n - 1 - i) / edge
		out[i] *= g * e
	return out


## A playable mono stream from [method render]'s samples.
static func to_stream(samples: PackedFloat32Array, rate: int) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	return w


static func _at(src: PackedFloat32Array, i: int, first: int, last: int) -> float:
	return src[i] if i >= first and i <= last else 0.0


## One biquad step: coefficients c = [b0, b1, b2, a1, a2], state st[o], st[o + 1].
static func _run(c: PackedFloat32Array, st: Array, o: int, x: float) -> float:
	var y: float = c[0] * x + st[o]
	st[o] = c[1] * x - c[3] * y + st[o + 1]
	st[o + 1] = c[2] * x - c[4] * y
	return y


static func _norm(b0: float, b1: float, b2: float, a0: float, a1: float, a2: float) -> PackedFloat32Array:
	return PackedFloat32Array([b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0])


static func _biquad_lp(f: float, q: float, sr: float) -> PackedFloat32Array:
	var w := TAU * f / sr
	var al := sin(w) / (2.0 * q)
	var c := cos(w)
	return _norm((1.0 - c) * 0.5, 1.0 - c, (1.0 - c) * 0.5, 1.0 + al, -2.0 * c, 1.0 - al)


static func _biquad_hp(f: float, q: float, sr: float) -> PackedFloat32Array:
	var w := TAU * f / sr
	var al := sin(w) / (2.0 * q)
	var c := cos(w)
	return _norm((1.0 + c) * 0.5, -(1.0 + c), (1.0 + c) * 0.5, 1.0 + al, -2.0 * c, 1.0 - al)


static func _biquad_peak(f: float, q: float, gain_db: float, sr: float) -> PackedFloat32Array:
	var a := pow(10.0, gain_db / 40.0)
	var w := TAU * f / sr
	var al := sin(w) / (2.0 * q)
	var c := cos(w)
	return _norm(1.0 + al * a, -2.0 * c, 1.0 - al * a, 1.0 + al / a, -2.0 * c, 1.0 - al / a)
